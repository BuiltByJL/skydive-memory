import ServiceManagement
import SwiftUI

enum Page: String, CaseIterable {
  case projects = "Projects"
  case home = "Overview"
  case memory = "Memory"
  case guarding = "Guard"
  case speed = "Speed"
  case skills = "Skills"
  case files = "Exports"
  case settings = "Settings"
  var symbol: String {
    switch self {
    case .home: return "square.grid.2x2"
    case .projects: return "books.vertical"
    case .memory: return "arrow.triangle.branch"
    case .guarding: return "shield.lefthalf.filled"
    case .speed: return "gauge.with.dots.needle.50percent"
    case .skills: return "list.bullet.rectangle"
    case .files: return "folder"
    case .settings: return "gearshape"
    }
  }
}
class ViewModel: ObservableObject {
  @Published var page = Page.projects
  @Published var revision = 0
  var signature = ""
  func refresh() {
    let value = [
      safety.guardStatus, safety.layoutStatus, draftTools.summary, exports.summary,
      exports.folders.joined(), brain.paused.description, brain.apps.count.description,
      brain.show.description, brain.routes.revision.description, brain.cue(at: now())?.reason ?? "",
      brain.recoverUntil > now() ? "recover" : "", draftTools.drafts.count.description,
      SMAppService.mainApp.status.rawValue.description,
    ].joined(separator: "|")
    if signature != value {
      signature = value
      revision += 1
    }
  }
}
struct CapsuleAction: ButtonStyle {
  var primary: Bool
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.font(.system(size: 13, weight: .semibold)).padding(.horizontal, 13).frame(
      height: 32
    )
    .foregroundStyle(primary ? Color.white : Color.primary)
    .background(
      primary ? Color(red: 0.04, green: 0.41, blue: 0.39) : Color.secondary.opacity(0.11),
      in: RoundedRectangle(cornerRadius: 9)
    ).opacity(configuration.isPressed ? 0.6 : 1)
  }
}
struct Dashboard: View {
  @ObservedObject var model: ViewModel
  @State private var setup = false
  let tint = Color(red: 0.04, green: 0.42, blue: 0.40)
  func button(_ name: String, _ primary: Bool = false, _ action: @escaping () -> Void) -> some View
  {
    Button(name) {
      action()
      model.refresh()
    }.buttonStyle(CapsuleAction(primary: primary))
  }
  func nav(_ p: Page) -> some View {
    Button {
      model.page = p
    } label: {
      HStack(spacing: 12) {
        Image(systemName: p.symbol).frame(width: 18)
        Text(p.rawValue)
        Spacer()
      }
      .font(.system(size: 14, weight: model.page == p ? .semibold : .regular)).padding(
        .horizontal, 12
      ).frame(height: 36)
      .foregroundStyle(model.page == p ? Color.white : Color.primary)
      .background(model.page == p ? tint : Color.clear, in: RoundedRectangle(cornerRadius: 9))
      .contentShape(Rectangle())
    }.buttonStyle(.plain)
  }
  func title(_ s: String, _ sub: String) -> some View {
    VStack(alignment: .leading, spacing: 7) {
      Text(s).font(.system(size: 26, weight: .semibold))
      Text(sub).font(.system(size: 14)).foregroundStyle(.secondary).fixedSize(
        horizontal: false, vertical: true)
    }
  }
  func card<Actions: View>(
    _ icon: String, _ header: String, _ summary: String, @ViewBuilder actions: () -> Actions
  ) -> some View {
    HStack(alignment: .top, spacing: 14) {
      Image(systemName: icon).font(.system(size: 17, weight: .medium)).foregroundStyle(tint).frame(
        width: 36, height: 36
      ).background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
      VStack(alignment: .leading, spacing: 6) {
        Text(header).font(.system(size: 15, weight: .semibold))
        Text(summary).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(
          horizontal: false, vertical: true)
        HStack(spacing: 8) { actions() }.padding(.top, 4)
      }
      Spacer(minLength: 0)
    }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(
      Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14)
    ).overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.15)))
  }
  func apps() { controller.add() }
  var canLearn: Bool { !brain.paused && brain.apps.count >= 2 }
  var body: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 9) {
          Image(systemName: "brain.head.profile").font(.system(size: 22, weight: .semibold))
            .foregroundStyle(tint)
          Text("Skydive Brain").font(.system(size: 16, weight: .bold))
        }.padding(.bottom, 22).padding(.leading, 8)
        ForEach(Page.allCases.dropLast(), id: \.self) { nav($0) }
        Spacer()
        nav(.settings)
        Divider().padding(.vertical, 9)
        HStack {
          Image(systemName: "lock").foregroundStyle(.secondary)
          Text("On this Mac").font(.callout).foregroundStyle(.secondary)
          Spacer()
          Button {
            app.terminate(nil)
          } label: {
            Image(systemName: "power")
          }.buttonStyle(.plain).help("Quit Skydive Brain")
        }.padding(.horizontal, 10)
      }.padding(.horizontal, 14).padding(.top, 54).padding(.bottom, 22).frame(width: 204)
        .background(Color(nsColor: .controlBackgroundColor))
      Divider()
      ViewThatFits(in: .vertical) {
        content.fixedSize(horizontal: false, vertical: true)
        ScrollView { content }
      }.id(model.page).frame(width: 647, height: 570, alignment: .topLeading)
    }.frame(width: 852, height: 570).background(Color(nsColor: .windowBackgroundColor))
      .ignoresSafeArea()
      .onChange(of: model.page) { old, _ in if old == .projects { projects.clear() } }

  }
  var content: some View {
    VStack(alignment: .leading, spacing: 14) { page }
      .padding(.horizontal, 30).padding(.top, 42).padding(.bottom, 24).frame(
        maxWidth: .infinity, alignment: .leading)
  }
  @ViewBuilder var page: some View {
    switch model.page {
    case .home:
      title("Your workspace", "Learn app routines and show next steps while you work with Skydive.")
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Circle().fill(canLearn ? Color.mint : .orange).frame(width: 8, height: 8)
          Text(brain.paused ? "Memory paused" : canLearn ? "Memory active" : "Get started").font(
            .system(size: 11, weight: .bold)
          )
          Spacer()
          Image(systemName: "point.3.connected.trianglepath.dotted").font(.title2)
        }
        Text(canLearn ? "Learning from \(brain.apps.count) apps" : "Remember your next step").font(
          .system(size: 22, weight: .semibold))
        Text(
          canLearn
            ? "After the same sequence happens twice, Brain can suggest which app to open next."
            : "Select two or more apps. Brain learns their order without reading your documents."
        ).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true)
        HStack {
          Button(brain.paused ? "Resume memory" : canLearn ? "Manage apps" : "Choose apps") {
            if brain.paused {
              controller.toggle()
            } else if canLearn {
              model.page = .memory
            } else {
              apps()
            }
          }.buttonStyle(.borderedProminent).tint(tint)
          if brain.apps.isEmpty && !brain.paused {
            Button("Use Finder, Preview & TextEdit") {
              brain.apps = [
                "com.apple.finder": "Finder", "com.apple.Preview": "Preview",
                "com.apple.TextEdit": "TextEdit",
              ]
              save()
            }.buttonStyle(.bordered)
          }
          if canLearn { Button("Pause") { controller.toggle() }.buttonStyle(.bordered) }
        }
      }.padding(20).foregroundStyle(.white).background(
        Color(red: 0.08, green: 0.23, blue: 0.25), in: RoundedRectangle(cornerRadius: 12))
      if let c = brain.cue(at: now()) {
        card("arrow.right", c.task ?? "Next · " + c.next, c.reason) {
          button("Name step") { controller.nameStep() }
          button("Mute") { controller.mute() }
        }
      } else if !brain.paused && brain.recoverUntil > now(), let name = brain.recovery.last {
        card("arrow.uturn.left", "Return to " + name, brain.recovery.joined(separator: " → ")) {
          button("Return", true) {
            let i = NSMenuItem()
            i.representedObject = name
            controller.resume(i)
          }
        }
      }
      card(
        "books.vertical", "Bring your own workflow",
        "Ask a question using your project guides. Review the sources before sharing."
      ) {
        button("Look up a task", true) { controller.lookup() }
        button("Try an example") {
          model.page = .projects
          projects.sample("College")
        }
      }
      HStack(spacing: 12) {
        button("Protect a file") { model.page = .guarding }
        button("Arrange windows") { model.page = .speed }
        button("Skydive setup") { model.page = .settings }
      }
    case .projects:
      ProjectView(model: projects)
    case .memory:
      title("Memory", "Only selected app switches count. Leaving the list breaks a sequence.")
      card(
        "apps.iphone", "Selected apps",
        brain.apps.isEmpty
          ? "Choose apps you regularly use together."
          : brain.apps.values.sorted().joined(separator: "  ·  ")
      ) {
        button("Add apps", true) { apps() }
        if !brain.apps.isEmpty {
          Menu("Remove") {
            ForEach(brain.apps.keys.sorted(), id: \.self) { key in
              Button(brain.apps[key] ?? key) {
                let i = NSMenuItem()
                i.representedObject = key
                controller.remove(i)
              }
            }
          }.fixedSize()
        }
        button(brain.paused ? "Resume" : "Pause") { controller.toggle() }
      }
      card(
        "bubble.left", "On-screen hints",
        "Suggestions can be seen by anyone looking at your display."
      ) { button(brain.show ? "Hide hints" : "Show hints") { controller.visible() } }
      let list = brain.routes.catalog()
      card(
        "arrow.triangle.branch", "Learned sequences",
        list.isEmpty
          ? "Try Finder → Preview → Finder twice with both apps selected."
          : list.joined(separator: "\n")
      ) { button("Forget sequences") { controller.reset() } }
    case .guarding:
      title("Guard", "Check the destination before you paste into TextEdit.")
      card(
        "shield", safety.guardStatus,
        "Window mode follows a window ID. File mode checks the path and needs Accessibility access. A warning cannot block a paste."
      ) {
        if safety.pinned {
          button("Return to file", true) { safety.recover() }
          button("Stop Guard") { safety.stopGuard() }
        } else {
          button("Pin window", true) { safety.pin(false) }
          button("Verify file path") { safety.pin(true) }
          button("Preview warning") { safety.preview() }
        }
      }
    case .speed:
      title("Speed", "Keep both working areas visible when a task needs repeated lookups.")
      card("rectangle.split.2x1", "Preview and TextEdit", safety.layoutStatus) {
        button(safety.arranged ? "Restore windows" : "Arrange side by side", true) {
          safety.arrange()
        }
      }
      card(
        "info.circle", "When to skip setup",
        "If you can read everything in one pass, leave the windows in place. Layout changes require Accessibility access."
      ) { EmptyView() }
    case .skills:
      title("Skills", "Turn repeated menu actions into editable instructions.")
      card("list.bullet.rectangle", "Discover routines", draftTools.summary) {
        button(draftTools.listening ? "Stop listening" : "Start discovery", true) {
          draftTools.toggle()
        }
        button("Try example") { draftTools.demo() }
      }
      card(
        "doc.text", "Review drafts",
        "Review each suggestion before using it. Brain never runs a draft automatically."
      ) { button("View drafts", true) { draftTools.reveal() } }
    case .files:
      title("Exports", "Check for missing or older exports in folders you choose.")
      card(
        "folder", exports.summary,
        "Learn from two matching source and export names. File names and dates from any app in a selected folder can contribute."
      ) {
        button("Choose folder", true) { exports.add() }
        button(exports.isPaused ? "Resume checks" : "Pause checks") {
          exports.pause(!exports.isPaused)
        }
      }
      ForEach(exports.folders, id: \.self) { path in
        card("folder", URL(fileURLWithPath: path).lastPathComponent, path) {
          button("View report") { exports.report(path) }
          button("Forget") { exports.forget(path) }
        }
      }
    case .settings:
      title("Settings", "Control what runs and what Skydive can see.")
      card(
        "power", "Launch at login",
        "Start this copy when you sign in. Move it to Applications first."
      ) {
        button(SMAppService.mainApp.status == .enabled ? "Disable" : "Enable") {
          controller.login()
        }
      }
      card(
        "bubble.left", "Connect Skydive once",
        "In ChatGPT → Skydive settings → Custom instructions, add your setup text. Brain cannot hear requests directly."
      ) {
        button("Review setup") { setup = true }
      }.sheet(isPresented: $setup) { SetupView(model: projects) }
      card(
        "lock", "Local controls",
        "Memory, menu discovery, Guard and export checks run independently. Stop them on their own pages or quit to stop everything."
      ) { button("Quit Brain") { app.terminate(nil) } }
    }
  }
}
