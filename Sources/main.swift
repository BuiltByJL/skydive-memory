import Cocoa
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

umask(0o077)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
// An accessory app has no standard Edit menu unless we supply one.
let bar = NSMenu()
let appEntry = bar.addItem(withTitle: "Skydive Brain", action: nil, keyEquivalent: "")
let mainMenu = NSMenu(title: "Skydive Brain")
mainMenu.addItem(
  withTitle: "Quit Skydive Brain", action: #selector(NSApplication.terminate(_:)),
  keyEquivalent: "q")
appEntry.submenu = mainMenu
let editEntry = bar.addItem(withTitle: "Edit", action: nil, keyEquivalent: "")
let editMenu = NSMenu(title: "Edit")
for (name, action, key) in [
  ("Undo", "undo:", "z"), ("Redo", "redo:", "Z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"),
  ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a"),
] {
  editMenu.addItem(withTitle: name, action: NSSelectorFromString(action), keyEquivalent: key)
}
editEntry.submenu = editMenu
app.mainMenu = bar
let ws = NSWorkspace.shared
let fm = FileManager.default
#if UI_TEST
  let fixture = true
  var injected = ""
#else
  let fixture = false
#endif
let dir =
  fixture
  ? URL(fileURLWithPath: CommandLine.arguments.last!, isDirectory: true)
  : fm.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Application Support/Skydive Brain")
let state = dir.appendingPathComponent("learning.json")
let live = dir.appendingPathComponent("cue.json")
func now() -> Double { Date().timeIntervalSince1970 }
func alert(_ title: String, _ details: String, _ confirm: String? = nil) -> Bool {
  let a = NSAlert()
  a.messageText = title
  a.informativeText = details
  a.addButton(withTitle: confirm ?? "OK")
  if confirm != nil { a.addButton(withTitle: "Cancel") }
  app.activate(ignoringOtherApps: true)
  return a.runModal() == .alertFirstButtonReturn
}
var brain = Engine()
do {
  try fm.createDirectory(
    at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
  guard
    let loaded = try BrainRecovery.load(
      state,
      confirm: { reason, backup in
        alert(
          "Can’t read saved memory",
          "\(reason)\n\nStart fresh? Brain will first preserve the original at \(backup.path). Cancel quits without changes.",
          "Back Up and Reset")
      })
  else { exit(0) }
  brain = loaded
} catch {
  _ = alert("Could not load Skydive Brain", error.localizedDescription)
  exit(1)
}
let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
let panel = NSPanel(
  contentRect: NSRect(x: 0, y: 0, width: 350, height: 105),
  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
panel.level = .floating
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
panel.ignoresMouseEvents = true
panel.hidesOnDeactivate = false
panel.isOpaque = false
panel.backgroundColor = .clear
panel.hasShadow = true
let box = NSView(frame: panel.contentView!.bounds)
box.wantsLayer = true
box.layer?.cornerRadius = 16
box.layer?.backgroundColor = NSColor(srgbRed: 0.06, green: 0.11, blue: 0.18, alpha: 0.97).cgColor
panel.contentView = box
func label(_ str: String, _ y: Int, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor)
  -> NSTextField
{
  let l = NSTextField(labelWithString: str)
  l.frame = NSRect(x: 17, y: y, width: 315, height: Int(size) + 6)
  l.font = .systemFont(ofSize: size, weight: weight)
  l.textColor = color
  l.lineBreakMode = .byTruncatingTail
  box.addSubview(l)
  return l
}
let head = label(
  "SKYDIVE BRAIN    /    SUGGESTION", 72, 11, .bold,
  NSColor(srgbRed: 0.42, green: 0.90, blue: 0.83, alpha: 1))
let next = label("", 39, 21, .semibold, .white)
let evidence = label("", 14, 12, .medium, .lightGray)
let store = BrainStore(state, live)
var lastRendered = ""
func hide() {
  guard !lastRendered.isEmpty else { return }
  panel.orderOut(nil)
  lastRendered = ""
  store.cue(nil)
}
func render() {
  defer { if controller.window?.isVisible == true { ui.refresh() } }
  let t = now()

  guard let cue = brain.cue(at: t) else {
    setIcon("brain.head.profile")
    if !lastRendered.isEmpty { hide() }
    return
  }
  setIcon("brain.head.profile")
  if lastRendered == cue.reason + (cue.task ?? "") && t < cue.expires { return }
  hide()
  store.cue(cue)
  lastRendered = cue.reason + (cue.task ?? "")
  next.stringValue = cue.task ?? ("Usually next · " + cue.next)
  next.font = .systemFont(ofSize: cue.task == nil ? 21 : 15, weight: .semibold)
  evidence.stringValue = cue.reason
  if let screen = NSScreen.main {
    let f = screen.visibleFrame
    panel.setFrameOrigin(NSPoint(x: f.maxX - 368, y: f.maxY - 120))
    panel.orderFrontRegardless()
  }
}
func save() {
  store.update(brain)
  store.flush()  // explicit changes (including forget) are durable before return
  render()
}
var work: DispatchWorkItem?
func activation(_ id: String) {
  work?.cancel()
  guard !brain.paused else { return }
  // ChatGPT can take focus while the user asks about an existing cue.
  // Keep it visible until expiry without treating ChatGPT as a learned step.
  if id == Bundle.main.bundleIdentifier || id == "com.openai.codex" || id == "com.openai.chat" {
    return
  }
  if brain.apps[id] == nil {
    brain.observe("", at: now())
    hide()
    render()
    return
  }
  hide()
  let task = DispatchWorkItem {
    #if UI_TEST
      guard !brain.paused, injected == id else { return }
    #else
      guard !brain.paused, ws.frontmostApplication?.bundleIdentifier == id else { return }
    #endif
    let before = brain.routes.revision
    brain.observe(id, at: now())
    if brain.routes.revision != before { store.update(brain) }
    render()
  }
  work = task
  DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: task)
}
var iconName = ""
func setIcon(_ name: String) {
  guard iconName != name else { return }
  iconName = name
  item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "Skydive Brain")
}
let safety = SafetyTools()
let draftTools = SkillTools(root: dir)
draftTools.routines = { ApprovedRoutine.options(brain) }
draftTools.updateRoutine = { option, label in
  guard ApprovedRoutine.update(&brain, option, label) else { return false }
  save()
  return true
}
let projects = ProjectModel(root: dir)
let exports = ExportTools(
  root: dir.deletingLastPathComponent().appendingPathComponent(
    fixture ? "test-exports" : "Skydive Memory"))
final class DashboardWindow: NSWindow {
  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown, event.keyCode == 36 || event.keyCode == 76, attachedSheet == nil,
      ui.page == .projects, let editor = firstResponder as? NSTextView, editor.isFieldEditor,
      !editor.hasMarkedText(), !projects.query.isEmpty
    {
      projects.search()
      return
    }
    super.sendEvent(event)
  }
}
class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
  func windowWillClose(_ notification: Notification) { projects.clear() }
  var window: NSWindow?
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    show()
    return true
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if safety.arranged
      && !alert(
        "Keep the current window layout?",
        "Quit to leave the windows in place, or cancel and choose Restore in Speed first.",
        "Keep and Quit")
    {
      return .terminateCancel
    }
    return .terminateNow
  }
  @objc func show() {
    if window == nil {
      let w = DashboardWindow(
        contentRect: NSRect(x: 0, y: 0, width: 852, height: 570),
        styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered,
        defer: false)
      w.delegate = self
      w.title = "Skydive Brain"
      w.titlebarAppearsTransparent = true
      w.titleVisibility = .hidden
      w.isMovableByWindowBackground = true
      w.isReleasedWhenClosed = false
      w.contentView = NSHostingView(rootView: Dashboard(model: ui))
      w.center()
      window = w
    }
    ui.refresh()
    if window?.isMiniaturized == true { window?.deminiaturize(nil) }
    window?.makeKeyAndOrderFront(nil)
    app.activate(ignoringOtherApps: true)
  }
  func lookup() {
    projects.clear()
    ui.page = .projects
    show()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { projects.focus += 1 }
  }
  @objc func click() {
    if window?.isKeyWindow == true {
      projects.clear()
      window?.orderOut(nil)
    } else {
      show()
    }
  }
  @objc func login() {
    let svc = SMAppService.mainApp
    do {
      if svc.status == .enabled {
        try svc.unregister()
      } else if svc.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      } else {
        try svc.register()
      }
    } catch { _ = alert("Login item", error.localizedDescription) }
  }
  @objc func toggle() {
    work?.cancel()
    brain.paused.toggle()
    brain.clear()
    save()
  }
  @objc func visible() {
    brain.show.toggle()
    save()
  }
  @objc func nameStep() {
    guard let c = brain.cue(at: now()) else { return }
    let key = (c.path + [c.next]).joined(separator: "\u{1f}")
    let a = NSAlert()
    a.messageText = "What do you usually do in " + c.next + "?"
    a.informativeText =
      "Optional label shown on screen. Keep it generic. Clear the field to remove it."
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 315, height: 26))
    field.placeholderString = "Summarize the meeting in Notes"
    field.stringValue = brain.tasks[key] ?? ""
    a.accessoryView = field
    a.window.initialFirstResponder = field
    a.addButton(withTitle: "Save")
    a.addButton(withTitle: "Cancel")
    app.activate(ignoringOtherApps: true)
    if a.runModal() == .alertFirstButtonReturn {
      let value = String(
        field.stringValue.filter {
          !$0.isNewline && String($0).rangeOfCharacter(from: .controlCharacters) == nil
        }.prefix(42)
      ).trimmingCharacters(in: .whitespaces)
      brain.tasks[key] = value.isEmpty ? nil : value
      save()
    }
  }
  @objc func mute() {
    if let c = brain.cue(at: now()) {
      brain.ignored.append(c.path + [c.next])
      save()
    }
  }
  @objc func reset() {
    if alert(
      "Forget all sequences?",
      "The app list stays. Counts, suggestions and ignored patterns will be removed.", "Forget")
    {
      work?.cancel()
      brain.forget()
      save()
    }
  }
  @objc func resume(_ s: NSMenuItem) {
    guard now() < brain.recoverUntil, let name = s.representedObject as? String,
      let id = brain.apps.first(where: { $0.value == name })?.key,
      let running = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
    else { return }
    brain.recovery = []
    running.activate(options: [])
  }
  @objc func add() {
    let p = NSOpenPanel()
    p.directoryURL = URL(fileURLWithPath: "/Applications")
    p.allowedContentTypes = [.applicationBundle]
    p.allowsMultipleSelection = true
    p.prompt = "Include Apps"
    app.activate(ignoringOtherApps: true)
    if p.runModal() == .OK {
      for u in p.urls {
        guard let id = Bundle(url: u)?.bundleIdentifier, id != Bundle.main.bundleIdentifier,
          id != "com.openai.codex", id != "com.openai.chat"
        else { continue }
        let name = u.deletingPathExtension().lastPathComponent
        guard !name.isEmpty, name.count <= 48,
          name.rangeOfCharacter(from: CharacterSet.controlCharacters.union(.newlines)) == nil,
          !brain.apps.values.contains(name)
        else { continue }
        brain.apps[id] = name
      }
      brain.clear()
      save()
    }
  }
  @objc func remove(_ s: NSMenuItem) {
    guard let id = s.representedObject as? String, let name = brain.apps[id] else { return }
    if alert(
      "Remove " + name + "?", "Removing an app resets all learned sequences and muted patterns.",
      "Remove and Reset")
    {
      work?.cancel()
      brain.apps[id] = nil
      brain.forget()
      save()
    }
  }
}
let ui = ViewModel()
let controller = Controller()
app.delegate = controller
item.button?.toolTip = "Skydive Brain"
item.button?.target = controller
item.button?.action = #selector(Controller.click)
store.failed = { message in
  if brain.paused { return }
  brain.paused = true
  brain.clear()
  hide()
  render()
  _ = alert("Learning paused", message)
}
let shutdown = NotificationCenter.default.addObserver(
  forName: NSApplication.willTerminateNotification, object: nil, queue: .main
) { _ in
  safety.shutdown()
  draftTools.shutdown()
  exports.shutdown()
  hide()
  store.flush()
}
store.cue(nil)
save()
#if UI_TEST
  _ = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) { _ in
    runDashboardCheck()
    exit(0)
  }
  app.run()
#else
  projects.installShortcut()
  let monitor = ws.notificationCenter.addObserver(
    forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
  ) { n in
    let a = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    activation(a?.bundleIdentifier ?? "")
  }
  for name in [
    NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
    NSWorkspace.sessionDidResignActiveNotification,
  ] {
    _ = ws.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { _ in
      projects.clear()
      work?.cancel()
      brain.clear()
      hide()
      render()
    }
  }
  let timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
    if controller.window?.isVisible == true { ui.refresh() }
    if !lastRendered.isEmpty && brain.cue(at: now()) == nil {
      hide()
      render()
    }
  }
  if let id = ws.frontmostApplication?.bundleIdentifier { activation(id) }

  if !UserDefaults.standard.bool(forKey: "introduced")
    || CommandLine.arguments.contains("--welcome")
  {
    if CommandLine.arguments.contains("--projects") {
      controller.lookup()
    } else {
      controller.show()
    }
    UserDefaults.standard.set(true, forKey: "introduced")
  }
  app.run()

#endif
