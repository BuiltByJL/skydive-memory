import SwiftUI
import UniformTypeIdentifiers

struct ProjectView: View {
  @ObservedObject var model: ProjectModel
  @FocusState private var focused: Bool
  @State private var edit: ContextProfile?
  @Environment(\.accessibilityReduceMotion) var reduce
  @State private var setup = false
  @Environment(\.colorScheme) var scheme
  var ink: Color {
    scheme == .dark
      ? Color(red: 0.30, green: 0.78, blue: 0.71) : Color(red: 0.04, green: 0.43, blue: 0.40)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack {
        Text("Project lookup").font(.system(size: 26, weight: .semibold))
        Spacer()
        if model.shortcut {
          Text("⌃ ⌥ ⌘ K").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary).help(
            "Look up a task from any app")
        }
      }
      Text("Find a workflow or detail in your own files.").foregroundStyle(.secondary).padding(
        .top, -8)
      HStack(spacing: 12) {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField(
          "What are you working on?",
          text: Binding(
            get: { model.query },
            set: {
              guard model.query != $0 else { return }
              model.invalidate()
              model.query = $0
            })
        ).textFieldStyle(.plain).font(.system(size: 16)).focused($focused).onSubmit {
          model.search()
        }.accessibilityLabel("Project task")
        if !model.query.isEmpty || !model.example.isEmpty {
          Button {
            model.clear()
            focused = true
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
          }.buttonStyle(.plain).help("Clear lookup")
        }
        Button("Look up") { model.search() }.buttonStyle(CapsuleAction(primary: true)).disabled(
          model.query.isEmpty
        ).opacity(model.query.isEmpty ? 0.55 : 1)
      }.padding(.horizontal, 12).frame(height: 56).background(
        Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 12).stroke(
          focused ? ink : Color.secondary.opacity(0.25), lineWidth: focused ? 1.5 : 1))
      if model.busy { ProgressView("Searching selected guides…").controlSize(.small) }
      if !model.message.isEmpty {
        Text(model.message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      if let result = model.result {
        results(result).transition(.opacity)
      } else if !model.example.isEmpty {
        HStack {
          Text("Example · " + model.example).font(.headline)
          Spacer()
          Button("Done") { model.clear() }
        }
        Text(verbatim: model.example == "College" ? Examples.college : Examples.mortgage)
          .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
      } else {
        HStack {
          Text("Connected projects").font(.system(size: 15, weight: .semibold))
          Spacer()
          Button {
            edit = ContextProfile(name: "", aliases: [], files: [], folders: [])
          } label: {
            Label("Add project", systemImage: "plus")
          }.buttonStyle(.borderless)
        }
        if model.profiles.isEmpty {
          Text(
            "Connect a guide such as CLAUDE.md, then use a project name or an alias to find the relevant passage."
          ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        ForEach(model.profiles) { p in
          VStack(spacing: 12) {
            HStack(spacing: 12) {
              Button {
                model.query = p.name
                model.search()
              } label: {
                HStack(spacing: 12) {
                  Image(systemName: "folder.fill").foregroundStyle(ink).font(.system(size: 21))
                  VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).font(.system(size: 15, weight: .medium))
                    Text(
                      [
                        p.files.isEmpty
                          ? nil : "\(p.files.count) " + (p.files.count == 1 ? "guide" : "guides"),
                        p.folders.isEmpty
                          ? nil
                          : "\(p.folders.count) " + (p.folders.count == 1 ? "folder" : "folders"),
                      ].compactMap { $0 }.joined(separator: " · ")
                    ).foregroundStyle(
                      .secondary
                    ).font(.callout)
                  }
                  Spacer()
                  Image(systemName: "arrow.right").foregroundStyle(.secondary)
                }.contentShape(Rectangle())
              }.buttonStyle(.plain)
              Menu {
                Button("Edit sources") { edit = p }
                Button("Disconnect", role: .destructive) { model.remove(p) }
              } label: {
                Image(systemName: "ellipsis.circle")
              }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().accessibilityLabel(
                "Manage " + p.name)
            }
            Divider()
          }
        }
        HStack {
          Text("Try sample data").foregroundStyle(.secondary)
          ForEach(["Mortgage", "College"], id: \.self) { name in
            Button(name) { model.sample(name) }.buttonStyle(.bordered)
          }
        }
        Divider()
        HStack(alignment: .center, spacing: 12) {
          VStack(alignment: .leading, spacing: 4) {
            Text("Use with Skydive").font(.headline)
            Text("Paste once in Skydive’s Custom instructions.").foregroundStyle(.secondary)
          }
          Spacer()
          Button("Review setup") { setup = true }.buttonStyle(CapsuleAction(primary: false))
        }
      }
    }
    .animation(reduce ? nil : .easeOut(duration: 0.16), value: model.result?.profile.id)
    .onChange(of: model.focus) { _, _ in focused = true }
    .sheet(isPresented: $setup) { SetupView(model: model) }
    .sheet(item: $edit) { p in SourceEditor(model: model, profile: p) }
  }
  func results(_ r: ContextResult) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(r.profile.name).font(.system(size: 18, weight: .semibold))
        Spacer()
        Button("Clear") { model.clear() }
      }
      Text("Check original files before acting. Excerpts clear after 3 minutes.")
        .font(.callout).foregroundStyle(.secondary)
      ForEach(Array(r.excerpts.enumerated()), id: \.offset) { _, e in
        Divider()
        HStack {
          Image(systemName: "doc.text").foregroundStyle(ink)
          Text(e.filename).font(.headline).lineLimit(1).truncationMode(.middle)
          Spacer()
          Button("Show in Finder") {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: e.path)])
          }.buttonStyle(.borderless)
        }
        Text(verbatim: ContextGuard.redact(e.text)).textSelection(.enabled).font(.system(size: 14))
          .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
      }
      if !r.filenames.isEmpty {
        Divider()
        Text("Related filenames").font(.headline)
        Text(verbatim: ContextGuard.redact(r.filenames.joined(separator: "\n"))).textSelection(
          .enabled)
      }
      if r.excerpts.isEmpty && r.filenames.isEmpty {
        Text("No readable matches. Check your sources.")
      }
      ForEach(r.warnings, id: \.self) { w in Text(w).foregroundStyle(.secondary) }
    }
  }
}
struct SourceEditor: View {
  @ObservedObject var model: ProjectModel
  @State var profile: ContextProfile
  @Environment(\.dismiss) var dismiss
  @State var error = ""
  func add(_ folder: Bool) {
    let panel = NSOpenPanel()
    panel.canChooseFiles = !folder
    panel.canChooseDirectories = folder
    panel.allowsMultipleSelection = true
    if !folder {
      panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
    }
    guard panel.runModal() == .OK else { return }
    for url in panel.urls {
      if folder {
        if !profile.folders.contains(url.path) { profile.folders.append(url.path) }
      } else if !profile.files.contains(url.path) {
        profile.files.append(url.path)
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Project sources").font(.title2.weight(.semibold))
      TextField("Project name", text: $profile.name)
      TextField(
        "Aliases, separated by commas",
        text: Binding(
          get: { profile.aliases.joined(separator: ",") },
          set: { profile.aliases = $0.components(separatedBy: ",") }))
      TextField(
        "Optional setup rule · no private details",
        text: Binding(get: { profile.rule ?? "" }, set: { profile.rule = $0 }), axis: .vertical
      ).lineLimit(1...3)
      Text(
        "Rules appear in the setup text you can copy to Skydive. After edits, copy the setup again."
      ).font(.callout).foregroundStyle(.secondary)
      Text(
        "Skycall reads selected Markdown and text guides locally. For folders it lists filenames only. Excerpts may contain private details visible to anyone viewing your screen."
      ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      HStack {
        Button("Add guides") { add(false) }
        Button("Add folder") { add(true) }
      }
      ScrollView {
        VStack(spacing: 12) {
          ForEach(profile.files + profile.folders, id: \.self) { path in
            HStack {
              Image(systemName: profile.files.contains(path) ? "doc.text" : "folder")
              Text(path).lineLimit(1).truncationMode(.middle).help(path)
              Spacer()
              Button {
                profile.files.removeAll { $0 == path }
                profile.folders.removeAll { $0 == path }
              } label: {
                Image(systemName: "minus.circle")
              }.buttonStyle(.plain).help("Remove source")
            }
          }
        }
      }.frame(height: 142)
      if !error.isEmpty { Text(error).foregroundStyle(.red) }
      HStack {
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
        Button("Save project") {
          do {
            profile.aliases = profile.aliases.map {
              $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }
            try model.save(profile)
            dismiss()
          } catch { self.error = error.localizedDescription }
        }.keyboardShortcut(.defaultAction).disabled(
          profile.name.isEmpty || profile.files.isEmpty && profile.folders.isEmpty)
      }
    }.padding(24).frame(width: 520)
  }
}
struct SetupView: View {
  @ObservedObject var model: ProjectModel
  @Environment(\.dismiss) var dismiss
  @State private var copied = false
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Connect Skydive").font(.title2.weight(.semibold))
      Text(
        "Copy the text below. In ChatGPT, open Skydive settings, choose Edit next to Custom instructions and append it to your existing instructions."
      ).fixedSize(horizontal: false, vertical: true)
      ScrollView {
        Text(verbatim: model.instruction).font(.system(size: 14)).lineSpacing(4).textSelection(
          .enabled
        ).frame(maxWidth: .infinity, alignment: .leading).padding(16)
      }.frame(height: 218).background(
        Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
      Text(
        "Copying includes only the text above. A lookup shows excerpts on screen where Skydive can see them. Update your instructions after editing or removing rules."
      ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      HStack {
        Spacer()
        Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
        Button(copied ? "Copied" : "Copy setup") {
          NSPasteboard.general.clearContents()
          copied = NSPasteboard.general.setString(model.instruction, forType: .string)
        }.buttonStyle(CapsuleAction(primary: true))
      }
    }.padding(24).frame(width: 540)
  }
}
