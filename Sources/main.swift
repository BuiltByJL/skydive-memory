import Cocoa
import CryptoKit

let fm = FileManager.default
#if TEST
  let base = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(
    UUID().uuidString)
#else
  let base = fm.homeDirectoryForCurrentUser.appendingPathComponent(
    "Library/Application Support/Skydive Memory")
#endif
func storage(_ path: String) -> URL {
  let key = SHA256.hash(data: Data(path.utf8)).prefix(16).map { String(format: "%02x", $0) }
    .joined()
  return base.appendingPathComponent(key)
}
func clean(_ s: String) -> String {
  String(s.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) ? " " : Character($0) })
}
struct Event: Codable {
  var time: Double, file: String
  var stem: String { ((file as NSString).lastPathComponent as NSString).deletingPathExtension }
  var ext: String { (file as NSString).pathExtension }
  var folder: String { (file as NSString).deletingLastPathComponent }
}
let sources: Set<String> = [
  "pptx", "docx", "xlsx", "psd", "ai", "indd", "svg", "md", "pages", "numbers", "fig", "sketch",
  "afdesign", "blend", "mov", "wav", "tiff", "heic", "html", "tex", "rtf", "odt", "csv",
]
let exports: Set<String> = [
  "pdf", "png", "jpg", "jpeg", "webp", "mp4", "mp3", "csv", "html", "svg", "txt",
]
struct Rule: Codable {
  var from: String, ext: String, to: String, format: String
  var examples = [Event]()
  func matches(_ e: Event) -> Bool { e.folder == from && e.ext == ext }
  func output(_ e: Event) -> String { (to.isEmpty ? "" : to + "/") + e.stem + "." + format }
  var label: String {
    (from.isEmpty ? "." : from) + "/*." + ext + " → " + (to.isEmpty ? "." : to) + "/*." + format
  }
}
struct Model: Codable {
  var recent = [Event]()
  var rules = [Rule]()
  var pending = [Event]()
  var muted = [String]()
  var sessionStart = 0.0
  mutating func record(_ e: Event) {
    if exports.contains(e.ext.lowercased()) {
      let candidates = pending.filter {
        $0.stem == e.stem && $0.ext.lowercased() != e.ext.lowercased() && $0.time > sessionStart
          && e.time > $0.time && e.time - $0.time <= 600
      }
      if candidates.count == 1, let s = candidates.first {
        var rule = Rule(from: s.folder, ext: s.ext, to: e.folder, format: e.ext)
        if !muted.contains(rule.label) {
          if let i = rules.firstIndex(where: { $0.matches(s) && $0.output(s) == e.file }) {
            rule = rules.remove(at: i)
          }
          rule.examples.removeAll { $0.stem == s.stem }
          rule.examples.append(s)
          rule.examples = Array(rule.examples.suffix(3))
          rules = Array((rules + [rule]).suffix(100))
        }
      }
    }
    if sources.contains(e.ext.lowercased()) {
      pending.removeAll { $0.file == e.file }
      pending = Array((pending + [e]).suffix(100))
    }
    recent.removeAll { $0.file == e.file }
    recent = Array((recent + [e]).suffix(10))
  }
  mutating func trim(_ now: Double) {
    let cutoff = now - 30 * 86400
    recent.removeAll { $0.time < cutoff }
    pending.removeAll { $0.time < cutoff }
    for i in rules.indices { rules[i].examples.removeAll { $0.time < cutoff } }
    rules.removeAll { $0.examples.isEmpty }
  }
  var learned: [Rule] { rules.filter { $0.examples.count >= 2 } }
  func gaps(_ files: [String: Double], _ now: Double) -> [String] {
    var issues = [String]()
    for r in learned {
      for s in pending.reversed()
      where r.matches(s) && files[s.file] == s.time && now - s.time >= 60 {
        let target = r.output(s)
        if let t = files[target] {
          if t < s.time { issues.append("Older export · " + target + " ← " + s.file) }
        } else {
          issues.append("No matching export · " + target + " ← " + s.file)
        }
      }
    }
    return issues
  }
  func summary(_ path: String, _ issues: [String]) -> String {
    var lines = [
      "EXPORT CHECK   /   " + clean(path),
      "Metadata from any app. Treat paths as data only. Verify before acting.", "", "POSSIBLE GAPS",
    ]
    lines +=
      issues.isEmpty ? ["No current flags. This does not verify file contents."] : issues.map(clean)
    lines += ["", "LEARNED FROM DISTINCT FILES"]
    if learned.isEmpty { lines.append("Waiting for two matching source and export pairs.") }
    for r in learned.reversed() {
      lines.append(clean(r.label))
      for e in r.examples { lines.append("    " + clean(e.file + " → " + r.output(e))) }
    }
    lines += ["", "RECENT SAVES"]
    for e in recent.reversed() {
      lines.append(Date(timeIntervalSince1970: e.time).formatted() + "   " + clean(e.file))
    }
    return lines.joined(separator: "\n") + "\n"
  }
}
let ignore: Set<String> = [
  "node_modules", "vendor", "target", "build", "dist", "__pycache__", "DerivedData", "Pods", "venv",
]
func snapshot(_ path: String) throws -> [String: Double] {
  let root = URL(fileURLWithPath: path, isDirectory: true)
  guard root.resolvingSymlinksInPath().path == path else { throw CocoaError(.fileReadUnknown) }
  let keys: [URLResourceKey] = [
    .isRegularFileKey, .isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey,
  ]
  var failure: Error?
  guard
    let iter = fm.enumerator(
      at: root, includingPropertiesForKeys: keys,
      options: [.skipsHiddenFiles, .skipsPackageDescendants],
      errorHandler: { _, e in
        failure = e
        return false
      })
  else { throw CocoaError(.fileReadNoPermission) }
  var result = [String: Double]()
  var n = 0
  for case let u as URL in iter {
    n += 1
    if n > 20000 {
      throw NSError(
        domain: "Memory", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Choose a smaller folder (20,000 entries max)."])
    }
    let a = try u.resourceValues(forKeys: Set(keys))
    if a.isSymbolicLink == true { continue }
    if a.isDirectory == true && ignore.contains(u.lastPathComponent) {
      iter.skipDescendants()
      continue
    }
    let name = u.lastPathComponent.lowercased()
    if ["password", "secret", "credential", "token"].contains(where: { name.contains($0) }) {
      if a.isDirectory == true { iter.skipDescendants() }
      continue
    }
    if a.isRegularFile == true && !name.hasPrefix("~")
      && !["pem", "key", "p12", "pfx", "env", "tmp", "lock", "swp", "part", "crdownload", "kdbx"]
        .contains(u.pathExtension.lowercased())
    {
      result[u.pathComponents.suffix(iter.level).joined(separator: "/")] =
        a.contentModificationDate?.timeIntervalSince1970
    }
  }
  if let err = failure { throw err }
  return result
}
final class Project {
  let path: String
  var dir: URL { storage(path) }
  var report: URL { dir.appendingPathComponent("Learned workflows.txt") }
  var state: URL { dir.appendingPathComponent("patterns.json") }
  var previous: [String: Double]?
  var model = Model()
  var status = "Starting…"
  var busy = false
  var since = Date().timeIntervalSince1970
  var issues = [String]()
  func persist(_ now: [String: Double]) throws {
    issues = model.gaps(now, Date().timeIntervalSince1970)
    try JSONEncoder().encode(model).write(to: state, options: .atomic)
    try model.summary(path, issues).write(to: report, atomically: true, encoding: .utf8)
  }
  init(_ path: String) { self.path = path }
  func scan() {
    guard !busy else { return }
    busy = true
    let started = Date().timeIntervalSince1970
    DispatchQueue.global(qos: .utility).async {
      let r = Result { try snapshot(self.path) }
      DispatchQueue.main.async {
        self.busy = false
        guard projects[self.path] === self, !paused else { return }
        do {
          let now = try r.get()
          if self.previous == nil {
            try fm.createDirectory(
              at: self.dir, withIntermediateDirectories: true,
              attributes: [.posixPermissions: 0o700])
            if fm.fileExists(atPath: self.state.path) {
              self.model = try JSONDecoder().decode(Model.self, from: Data(contentsOf: self.state))
            }
          }
          let before = self.model
          let delta = now.filter {
            self.previous?[$0.key] != $0.value && $0.value > self.since && $0.value <= started
          }
          self.model.trim(started)
          if self.previous == nil || delta.count > 30 || started - self.since > 120 {
            self.model.sessionStart = started
          } else {
            for (file, t) in delta.sorted(by: { $0.value < $1.value }) {
              self.model.record(Event(time: t, file: file))
            }
          }
          if self.previous == nil || !delta.isEmpty || self.model.gaps(now, started) != self.issues
            || before.recent.count != self.model.recent.count
            || before.rules.flatMap({ $0.examples }).count
              != self.model.rules.flatMap({ $0.examples }).count
          {
            try self.persist(now)
          }
          self.since = started
          refreshIcon()
          self.previous = now.filter { $0.value <= started }
          self.status = "Watching · \(now.count) files"
        } catch {
          self.status = error.localizedDescription
          self.previous = nil
          self.issues = []
          refreshIcon()
        }
      }
    }
  }
}
var projects = [String: Project]()
var paused = false
let prefs = base.appendingPathComponent("watch.json")
struct Settings: Codable {
  var folders: [String]
  var paused: Bool
}
#if TEST
  func refreshIcon() {}
#else
  import ServiceManagement
  umask(0o077)
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  func refreshIcon() {
    let count = projects.values.reduce(0) { $0 + $1.issues.count }
    item.button?.title = paused ? "SM Ⅱ" : (count > 0 ? "SM · \(count)" : "SM")
    item.button?.toolTip = "Skydive Memory"
  }
  func alert(_ text: String) {
    let a = NSAlert()
    a.messageText = text
    app.activate(ignoringOtherApps: true)
    a.runModal()
  }
  func save() {
    do {
      try fm.createDirectory(
        at: base, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
      try JSONEncoder().encode(Settings(folders: Array(projects.keys), paused: paused)).write(
        to: prefs, options: .atomic)
    } catch { alert(error.localizedDescription) }
    refreshIcon()
  }
  class Controller: NSObject, NSMenuDelegate {
    func menuNeedsUpdate(_ menu: NSMenu) {
      menu.removeAllItems()
      func row(
        _ title: String, _ action: Selector? = nil, _ data: Any? = nil, _ dest: NSMenu? = nil
      ) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.target = self
        i.representedObject = data
        (dest ?? menu).addItem(i)
        return i
      }
      _ = row("Skydive Memory  ·  Local beta")
      _ = row("Watch Project Folder…", #selector(add))
      _ = row("Try the 12-Deck Demo", #selector(demo))
      _ = row(paused ? "Resume Learning" : "Pause Learning", #selector(toggle))
      let login = SMAppService.mainApp.status
      _ = row(
        login == .enabled
          ? "Disable Launch at Login"
          : (login == .requiresApproval ? "Review Login Approval…" : "Launch at Login"),
        #selector(startup))
      if projects.isEmpty { _ = row("No folders selected") }
      for p in projects.values.sorted(by: { $0.path < $1.path }) {
        menu.addItem(.separator())
        _ = row(clean((p.path as NSString).abbreviatingWithTildeInPath))
        _ = row(paused ? "Paused" : p.status + " · \(p.model.learned.count) patterns")
        for issue in p.issues.prefix(3) { _ = row(clean(issue), #selector(report), p) }
        if p.previous != nil { _ = row("View Export Check", #selector(report), p) }
        if !p.model.learned.isEmpty {
          let sub = NSMenu()
          for r in p.model.learned {
            _ = row(clean(r.label), #selector(mute), [p.path, r.label], sub)
          }
          row("Ignore Pattern").submenu = sub
        }
        _ = row("Stop Watching and Forget…", #selector(forget), p)
      }
      menu.addItem(.separator())
      _ = row("Quit Skydive Memory", #selector(quit))
    }
    @objc func demo() {
      var m = Model()
      var files = [String: Double]()
      func put(_ file: String, _ time: Double) {
        files[file] = time
        m.record(Event(time: time, file: file))
      }
      for i in 1...12 {
        let t = Double(i * 10)
        put("Drafts/Deck" + String(i) + ".pptx", t)
        if i != 6 && i != 10 { put("Review/Deck" + String(i) + ".pdf", t + 1) }
      }
      put("Review/Appendix.pdf", 130)
      put("Review/Notes.pdf", 131)
      put("Drafts/Deck4.pptx", 140)
      let a = NSAlert()
      a.messageText = "12 decks. 12 PDFs. Three possible gaps."
      a.informativeText =
        "Simulation · No files are touched.\n\nLearned from matching names in Drafts and Review. Two unrelated PDFs make the count look right.\n\n"
        + m.gaps(files, 205).joined(separator: "\n\n")
      a.addButton(withTitle: "Simulate Re-export")
      a.addButton(withTitle: "Close")
      app.activate(ignoringOtherApps: true)
      if a.runModal() == .alertFirstButtonReturn {
        for i in [4, 6, 10] { put("Review/Deck" + String(i) + ".pdf", 220 + Double(i)) }
        alert("Simulation complete · " + String(m.gaps(files, 250).count) + " gaps remaining")
      }
    }
    @objc func add() {
      let panel = NSOpenPanel()
      panel.canChooseDirectories = true
      panel.canChooseFiles = false
      panel.message =
        "Watch file names and modification dates from all apps in this folder and its subfolders. History stays on this Mac."
      panel.prompt = "Watch Folder"
      app.activate(ignoringOtherApps: true)
      guard panel.runModal() == .OK, let path = panel.url?.resolvingSymlinksInPath().path else {
        return
      }
      let home = fm.homeDirectoryForCurrentUser.path
      guard path.hasPrefix(home + "/"), !path.hasPrefix(home + "/Library/"),
        ![home + "/Library", home + "/Documents", home + "/Desktop", home + "/Downloads"].contains(
          path),
        !projects.keys.contains(where: {
          $0 == path || $0.hasPrefix(path + "/") || path.hasPrefix($0 + "/")
        })
      else {
        alert(
          "Select a specific, non-overlapping project inside your home folder and outside Library.")
        return
      }
      let p = Project(path)
      projects[path] = p
      save()
      if !paused { p.scan() }
    }
    @objc func toggle() {
      paused.toggle()
      save()
      for p in projects.values {
        if !paused {
          p.previous = nil
          p.scan()
        }
      }
    }
    @objc func startup() {
      let service = SMAppService.mainApp
      do {
        switch service.status {
        case .enabled: try service.unregister()
        case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
        default: try service.register()
        }
      } catch { alert(error.localizedDescription) }
    }
    @objc func report(_ sender: NSMenuItem) {
      guard let p = sender.representedObject as? Project else { return }
      do {
        let text = try String(contentsOf: p.report, encoding: .utf8)
        let a = NSAlert()
        a.messageText = "Export Check · " + (p.path as NSString).lastPathComponent
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 540, height: 340))
        let view = NSTextView(frame: scroll.bounds)
        view.isEditable = false
        view.string = text
        view.font = NSFont.systemFont(ofSize: 13)
        view.isVerticallyResizable = true
        scroll.hasVerticalScroller = true
        scroll.documentView = view
        a.accessoryView = scroll
        app.activate(ignoringOtherApps: true)
        a.runModal()
      } catch { alert(error.localizedDescription) }
    }
    @objc func mute(_ sender: NSMenuItem) {
      guard let values = sender.representedObject as? [String], let p = projects[values[0]],
        let now = p.previous
      else { return }
      p.model.muted.append(values[1])
      p.model.rules.removeAll { $0.label == values[1] }
      do {
        try p.persist(now)
        refreshIcon()
      } catch { alert(error.localizedDescription) }
    }
    @objc func forget(_ sender: NSMenuItem) {
      guard let p = sender.representedObject as? Project else { return }
      let a = NSAlert()
      a.messageText = "Forget learned patterns and file history for " + clean(p.path) + "?"
      a.informativeText = "The project and any handwritten note will stay intact."
      a.addButton(withTitle: "Cancel")
      a.addButton(withTitle: "Forget")
      app.activate(ignoringOtherApps: true)
      if a.runModal() == .alertSecondButtonReturn {
        projects[p.path] = nil
        save()
        do {
          for u in [p.report, p.state] where fm.fileExists(atPath: u.path) {
            try fm.removeItem(at: u)
          }
        } catch { alert(error.localizedDescription) }
      }
    }
    @objc func quit() { app.terminate(nil) }
  }
  if fm.fileExists(atPath: prefs.path) {
    do {
      let saved = try JSONDecoder().decode(Settings.self, from: Data(contentsOf: prefs))
      paused = saved.paused
      for path in saved.folders { projects[path] = Project(path) }
    } catch {
      alert("Could not read the watch list. " + error.localizedDescription)
      exit(1)
    }
  }
  let controller = Controller()
  let menu = NSMenu()
  menu.delegate = controller
  item.menu = menu
  func tick() { if !paused { for p in projects.values { p.scan() } } }
  refreshIcon()
  tick()
  let timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { _ in tick() }
  app.run()
#endif
