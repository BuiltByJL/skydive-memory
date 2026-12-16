import ApplicationServices
import SwiftUI

/// Dashboard entry point. Construct and call on the main thread. Discovery always starts off.
final class SkillTools {
  private let store: SkillDraftStore
  private var capture: SkillCapture?
  private var review: NSWindow?
  private var status =
    "Discovery is off. Start it and repeat 3–8 menu actions twice in TextEdit, Notes or Preview."
  private(set) var drafts: [URL]
  var listening: Bool { capture != nil }
  var summary: String {
    let count = drafts.count == 1 ? "1 local draft" : "\(drafts.count) local drafts"
    return status + "  ·  " + count
  }
  var routines: () -> [ApprovedRoutine] = { [] }
  var updateRoutine: (ApprovedRoutine, String?) -> Bool = { _, _ in false }
  var onChange: (() -> Void)?

  init(root: URL) {
    store = SkillDraftStore(root: root)
    drafts = store.folders()
  }

  deinit { capture?.stop() }

  private func changed() {
    onChange?()
    NotificationCenter.default.post(name: Notification.Name("BrainRefresh"), object: self)
  }

  private func showStatus(_ text: String, newest: URL? = nil) {
    guard text != status || newest != nil else { return }
    if let newest {
      drafts.removeAll { $0.path == newest.path }
      drafts.insert(newest, at: 0)
    }
    status = text
    changed()
  }

  func toggle() {
    if let capture {
      capture.stop()
      self.capture = nil
      showStatus("Discovery is off. Unsaved menu patterns have been cleared.")
      return
    }
    let prompt = NSAlert()
    guard AXIsProcessTrusted() else {
      prompt.messageText = "Accessibility access is off"
      prompt.informativeText =
        "To use menu discovery, allow this app under System Settings → Privacy & Security → Accessibility. This gives broad control of your Mac. You can try the example without granting access."
      prompt.addButton(withTitle: "OK")
      prompt.runModal()
      showStatus("Discovery is off. The example works without Accessibility access.")
      return
    }
    prompt.messageText = "Learn menu routines for this session?"
    prompt.informativeText = """
      Skycall checks selected menu titles only in the foreground app, limited to TextEdit, Notes and Preview. It keeps only recognized English commands. It never records typing or the screen.

      Repeating 3–8 actions twice can create a local draft. Drafts may reveal work habits. Stop listening or quit to discard unsaved patterns. Saved drafts stay on this Mac.
      """
    prompt.addButton(withTitle: "Start discovery")
    prompt.addButton(withTitle: "Cancel")
    guard prompt.runModal() == .alertFirstButtonReturn else { return }
    let session = SkillCapture(store: store) { [weak self] message, folder in
      self?.showStatus(message, newest: folder)
    }
    capture = session
    session.start()
  }

  func demo() {
    do {
      let folder = try SkillPipeline.demonstration(in: store)
      let note = listening ? " Discovery remains on." : " Discovery is off."
      showStatus(
        "TextEdit example ready. Two simulated runs produced a draft." + note, newest: folder)
    } catch {
      showStatus("Couldn’t create the example. " + error.localizedDescription)
    }
  }

  func reveal() {
    let preferred = drafts.first
    drafts = store.folders()
    changed()
    guard let first = drafts.first else {
      let info = NSAlert()
      info.messageText = "No skill drafts yet"
      info.informativeText =
        "Try the example or repeat a three-step menu routine twice while discovery is on. Drafts appear here for you to review."
      info.addButton(withTitle: "OK")
      info.runModal()
      return
    }
    let initial = drafts.first { $0.path == preferred?.path } ?? first
    let view = SkillReview(
      store: store, folders: drafts, initial: initial, routines: routines, update: updateRoutine)
    let window =
      review
      ?? NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 675, height: 615),
        styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    window.title = "Review skill drafts"
    window.isReleasedWhenClosed = false
    window.contentViewController = NSHostingController(rootView: view)
    window.contentMinSize = NSSize(width: 565, height: 495)
    if review == nil { window.center() }
    review = window
    window.makeKeyAndOrderFront(nil)
  }

  func shutdown() {
    capture?.stop()
    capture = nil
    review?.close()
    review = nil
    status = "Discovery is off."
  }
}

/// Draft text is never run or turned into a hint without review.
private struct SkillReview: View {
  let store: SkillDraftStore
  let folders: [URL]
  @State private var selected: URL
  @State private var contents = ""
  @State private var readable = false

  let routines: () -> [ApprovedRoutine]
  let update: (ApprovedRoutine, String?) -> Bool
  @State private var options = [ApprovedRoutine]()
  @State private var key = ""
  @State private var label = ""
  @State private var feedback = ""
  @State private var copied = false
  var current: ApprovedRoutine? { options.first { $0.id == key } }

  init(
    store: SkillDraftStore, folders: [URL], initial: URL,
    routines: @escaping () -> [ApprovedRoutine],
    update: @escaping (ApprovedRoutine, String?) -> Bool
  ) {
    self.routines = routines
    self.update = update
    self.store = store
    self.folders = folders
    _selected = State(initialValue: initial)
  }

  private func refresh() {
    options = routines()
    if current == nil { key = options.first?.id ?? "" }
    label = current?.label ?? ""
    feedback = ""
  }

  private func apply(_ value: String?) {
    guard let option = current else { return }
    let ok = update(option, value)
    refresh()
    feedback =
      ok
      ? (value == nil ? "Hint cleared." : "Saved for this sequence.")
      : "Sequence changed. Check your selection and retry."
  }

  private func load() {
    copied = false
    refresh()
    do {
      contents = try store.read(selected)
      readable = true
    } catch {
      contents = "Couldn’t read this draft. " + error.localizedDescription
      readable = false
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Picker("Draft", selection: $selected) {
        ForEach(folders, id: \.self) { folder in
          Text(
            folder.lastPathComponent == SkillDraftStore.example
              ? "TextEdit example" : folder.lastPathComponent
          ).tag(folder)
        }
      }
      ScrollView {
        Text(verbatim: contents)
          .font(.system(.body, design: .monospaced))
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(16)
      }
      .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
      HStack {
        Button(copied ? "Copied" : "Copy draft") {
          NSPasteboard.general.clearContents()
          copied = NSPasteboard.general.setString(contents, forType: .string)
        }.disabled(!readable)
        Text("Edit the file in Finder.").foregroundStyle(.secondary)
        Spacer()
        Button("Show in Finder") {
          guard store.valid(selected) else {
            load()
            return
          }
          NSWorkspace.shared.activateFileViewerSelecting([
            selected.appendingPathComponent("SKILL.md")
          ])
        }.disabled(!readable)
      }
      Divider()
      HStack {
        Text("Remember a step").font(.headline)
        Spacer()
        Button("Refresh sequences") { refresh() }
      }
      if options.isEmpty {
        Text(
          "Choose apps in Memory and repeat the same app sequence twice. Refresh to add your own hint."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      } else {
        Picker("App sequence", selection: $key) {
          ForEach(options) { option in Text(verbatim: option.title).tag(option.id) }
        }
        .onChange(of: key) { _, _ in
          label = current?.label ?? ""
          feedback = ""
        }
        Text(
          "Write a short summary for this sequence. It can appear on screen even after deleting this draft. Avoid sensitive details."
        ).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        HStack {
          TextField("Example: Release codes only, top to bottom", text: $label)
            .disabled(current?.available != true)
            .onChange(of: label) { _, _ in if current?.label != label { feedback = "" } }
          Text("\(label.count)/42").monospacedDigit().foregroundStyle(.secondary)
          Button(current?.label == nil ? "Approve hint" : "Replace hint") { apply(label) }
            .disabled(
              current?.available != true || label == current?.label || !ApprovedRoutine.valid(label)
            )
          Button("Clear hint") { apply(nil) }.disabled(current?.label == nil)
        }
        Text(feedback).font(.callout).foregroundStyle(.secondary)
      }
    }
    .padding(20)
    .frame(minWidth: 565, idealWidth: 675, minHeight: 495, idealHeight: 615)
    .onChange(of: selected, initial: true) { _, _ in load() }
  }
}
