import ApplicationServices
import Cocoa
import UniformTypeIdentifiers

/// Main-thread controller owned by the host. Only metadata probes leave the main thread.
final class SafetyTools: NSObject {
  private let layout = SafetyLayout()
  var layoutStatus: String { layout.status }
  var arranged: Bool { layout.arranged }
  var pinned: Bool { url != nil }
  private let editor = "com.apple.TextEdit"
  private let ws = NSWorkspace.shared
  private func clock() -> TimeInterval { ProcessInfo.processInfo.systemUptime }
  private var away = false

  var guardStatus: String {
    guard let file = url else { return "Guard off" }
    if demo { return "Demo · Example.txt" }
    let status: String
    if away {
      status = "Away"
    } else {
      switch model.mode {
      case .idle: status = "Guard off"
      case .waiting: status = "Checking…"
      case .watching: status = strict ? "File ✓" : "Window only"
      case .returning: status = "Returning…"
      case .changed: status = strict ? "Different file" : "Window changed"
      case .failed: status = strict ? "Path unavailable" : "Window unconfirmed"
      }
    }
    let name = file.lastPathComponent.components(separatedBy: .newlines).joined(separator: " ")
    let label = name.count <= 36 ? name : String(name.prefix(17)) + "…" + String(name.suffix(17))
    return status + " · " + label + (warnings == 0 ? "" : " · ⚠ \(warnings)")
  }

  func arrange() { layout.toggle() }

  func shutdown() {
    stopGuard()
    layout.discard()
  }

  static func explain(_ heading: String, _ detail: String) {
    let alert = NSAlert()
    alert.messageText = heading
    alert.informativeText = detail
    NSApplication.shared.activate(ignoringOtherApps: true)
    alert.runModal()
  }
  static func explainAccess(_ title: String, reason: String) {
    let name =
      (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String) ?? "Skycall"
    explain(
      title,
      reason + " Accessibility grants broad control of your Mac. To opt in, add " + name
        + " under System Settings → Privacy & Security → Accessibility, then retry. Window-only Guard works without this access."
    )
  }

  struct WindowID: Equatable {
    let pid: Int32
    let number: UInt32
  }
  struct Monitor {
    enum Mode: String { case idle, waiting, watching, changed, returning, failed }
    var mode: Mode = .idle
    var pinned: WindowID?
    var since = 0.0
    var candidate: WindowID?
    var first = 0.0
    var visibleAlert: Bool { mode == .changed || mode == .failed }
    mutating func begin(_ t: Double, returning: Bool = false) {
      mode = returning ? .returning : .waiting
      since = t
      candidate = nil
      if !returning { pinned = nil }
    }
    mutating func observe(_ front: WindowID?, at t: Double) {
      guard mode != .idle, mode != .failed else { return }
      if (mode == .waiting || mode == .returning) && t - since > 4 {
        mode = .failed
        return
      }
      guard let id = front else {
        candidate = nil
        return
      }
      if id == pinned && mode != .waiting {
        mode = .watching
        candidate = nil
        return
      }
      if candidate != id {
        candidate = id
        first = t
        return
      }
      if mode == .waiting {
        if t - first >= 0.30 {
          pinned = id
          mode = .watching
          candidate = nil
        }
      } else if mode == .watching && t - first >= 0.12 {
        mode = .changed
      }
    }
  }

  enum Identity: Equatable {
    case match, different, unknown
    static func compare(_ raw: String?, to target: URL) -> Identity {
      guard let raw, let u = URL(string: raw), u.isFileURL,
        u.host == nil || u.host == "" || u.host == "localhost", u.path.hasPrefix("/")
      else { return .unknown }
      return u.standardizedFileURL.path.utf8.elementsEqual(target.standardizedFileURL.path.utf8)
        ? .match : .different
    }
  }
  static func identity(_ pid: pid_t, _ target: URL) -> Identity {
    guard AXIsProcessTrusted() else { return .unknown }
    let a = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(a, 0.04)
    var focused: CFTypeRef?
    guard
      AXUIElementCopyAttributeValue(a, kAXFocusedWindowAttribute as CFString, &focused) == .success,
      let focused, CFGetTypeID(focused) == AXUIElementGetTypeID()
    else { return .unknown }
    let w = focused as! AXUIElement
    AXUIElementSetMessagingTimeout(w, 0.04)
    var doc: CFTypeRef?
    guard AXUIElementCopyAttributeValue(w, kAXDocumentAttribute as CFString, &doc) == .success
    else {
      return .unknown
    }
    return Identity.compare((doc as? URL)?.absoluteString ?? (doc as? String), to: target)
  }
  struct Check {
    var last: Identity?
    var first: Double = 0
    var began: Double
    var current: Identity?
    var mode: Monitor.Mode = .waiting
    mutating func sample(_ value: Identity?, at t: Double) {
      guard let value else {
        last = nil
        current = nil
        mode = .waiting
        began = t
        return
      }
      if value != last {
        first = t
        last = value
        current = nil
        mode = .waiting
      }
      if t - first >= 0.12 {
        current = value
        switch value {
        case .match: mode = .watching
        case .different: mode = .changed
        case .unknown: mode = .failed
        }
      } else if t - began > 4 && value == .unknown {
        mode = .failed
      }
    }
  }
  private func display(_ id: WindowID?) -> NSScreen? {
    guard let id, let top = NSScreen.screens.first?.frame.maxY,
      let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id.number) as? [[String: Any]],
      let row = list.first, let bounds = row["kCGWindowBounds"] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds)
    else { return NSScreen.main }
    let center = CGPoint(x: frame.midX, y: top - frame.midY)
    return NSScreen.screens.first(where: { $0.frame.contains(center) }) ?? NSScreen.main
  }
  static func window(_ pid: pid_t) -> WindowID? {
    guard
      let entries = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    else { return nil }
    for w in entries
    where w["kCGWindowOwnerPID"] as? Int32 == pid && w["kCGWindowLayer"] as? Int == 0 {
      guard let number = w["kCGWindowNumber"] as? UInt32,
        let rect = w["kCGWindowBounds"] as? NSDictionary,
        let r = CGRect(dictionaryRepresentation: rect), r.width > 200, r.height > 120
      else { continue }
      return WindowID(pid: pid, number: number)
    }
    return nil
  }
  private var model = Monitor()
  private var strict = false
  private var check = Check(began: 0)
  private var activeID: WindowID?
  private var reading = false
  private let probe = DispatchQueue(label: "brain.guard.metadata", qos: .utility)
  private var warnings = 0
  private var demo = false
  private var url: URL?
  private var timer: Timer?
  private var generation = 0
  private var previouslyActive = false
  private let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 364, height: 143),
    styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
  private let heading = NSTextField(labelWithString: "Check your TextEdit window")
  private let detail = NSTextField(wrappingLabelWithString: "")
  private let back = NSButton(title: "Return to file", target: nil, action: nil)
  private let end = NSButton(title: "Stop Guard", target: nil, action: nil)
  override init() {
    super.init()
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.hasShadow = true
    panel.level = .floating
    panel.hidesOnDeactivate = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    let v = panel.contentView!
    v.wantsLayer = true
    v.layer?.cornerRadius = 16
    v.layer?.backgroundColor = NSColor(srgbRed: 0.08, green: 0.12, blue: 0.19, alpha: 0.98).cgColor
    heading.frame = NSRect(x: 18, y: 98, width: 328, height: 26)
    heading.font = .boldSystemFont(ofSize: 17)
    heading.textColor = .systemYellow
    detail.frame = NSRect(x: 18, y: 49, width: 328, height: 46)
    detail.textColor = .white
    detail.font = .systemFont(ofSize: 13)
    back.frame = NSRect(x: 12, y: 11, width: 170, height: 32)
    end.frame = NSRect(x: 193, y: 11, width: 152, height: 32)
    back.target = self
    back.action = #selector(recover)
    end.target = self
    end.action = #selector(stopGuard)
    for control in [heading, detail, back, end] { v.addSubview(control) }

  }
  @objc func preview() {
    guard !pinned else { return }
    demo = true
    url = URL(fileURLWithPath: "/Example.txt")
    model.mode = .changed
    render(true)
  }
  func pin(_ exact: Bool) {
    guard !exact || AXIsProcessTrusted() else {
      Self.explainAccess(
        "File verification needs Accessibility",
        reason: "Guard checks the focused TextEdit document URL. It does not read document text.")
      return
    }
    let p = NSOpenPanel()
    p.allowedContentTypes = [.plainText, .rtf]
    p.canChooseDirectories = false
    p.allowsMultipleSelection = false
    p.prompt = "Open and Pin"
    p.message =
      exact
      ? "Guard checks the active TextEdit file path and warns if it changes or becomes unavailable. It cannot prevent typing or pasting."
      : "Guard remembers the first stable TextEdit window. Check the file yourself. Tabs can share a window, and warnings cannot prevent typing or pasting."
    NSApplication.shared.activate(ignoringOtherApps: true)
    if p.runModal() == .OK, let u = p.url { start(u, exact) }
  }
  private func start(_ u: URL, _ exact: Bool) {
    stopGuard()
    strict = exact
    url = u
    open(false)
  }
  private func open(_ returning: Bool) {
    guard let file = url else { return }
    generation += 1
    let g = generation
    away = false
    previouslyActive = false
    timer?.invalidate()
    panel.orderOut(nil)
    model.begin(clock(), returning: returning)
    render(false)
    guard FileManager.default.fileExists(atPath: file.path),
      let target = ws.urlForApplication(withBundleIdentifier: editor)
    else {
      model.mode = .failed
      render(true)
      return
    }
    let options = NSWorkspace.OpenConfiguration()
    options.activates = true
    ws.open([file], withApplicationAt: target, configuration: options) { [weak self] _, err in
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == g else { return }
        if err != nil {
          self.model.mode = .failed
          self.render(true)
          return
        }
        self.check = Check(began: self.clock())
        self.model.begin(self.clock(), returning: returning)
        self.timer = Timer.scheduledTimer(withTimeInterval: 0.10, repeats: true) { [weak self] _ in
          self?.tick()
        }
      }
    }
  }
  private func tick() {
    let a = ws.frontmostApplication
    let active = a?.bundleIdentifier == editor
    if !active {
      away = true
      if previouslyActive {
        generation += 1
        model.candidate = nil
        if strict {
          check.sample(nil, at: clock())
          model.mode = .waiting
        }
        panel.orderOut(nil)
      }
      previouslyActive = false
      return
    }
    guard !reading, let file = url, let pid = a?.processIdentifier else { return }
    let g = generation
    let exact = strict
    reading = true
    probe.async {
      let id = SafetyTools.window(pid)
      let result: Identity = exact ? SafetyTools.identity(pid, file) : .unknown
      DispatchQueue.main.async {
        self.reading = false
        guard self.generation == g, self.ws.frontmostApplication?.processIdentifier == pid else {
          return
        }
        self.away = false
        let before = self.model.mode
        let moved = self.activeID != id
        self.activeID = id
        if exact {
          self.check.sample(result, at: self.clock())
          self.model.mode = self.check.mode
        } else {
          self.model.observe(id, at: self.clock())
        }
        if before != self.model.mode || !self.previouslyActive || (moved && self.model.visibleAlert)
        {
          if self.model.visibleAlert && before != self.model.mode { self.warnings += 1 }
          self.render(true)
        }
        self.previouslyActive = true
      }
    }
  }
  private func render(_ active: Bool) {
    guard model.visibleAlert, active, let file = url else {
      panel.orderOut(nil)
      return
    }
    let failed = model.mode == .failed
    heading.stringValue = failed ? "Couldn’t confirm the window" : "TextEdit window changed"
    detail.stringValue =
      "Pinned file · " + file.lastPathComponent + "\nCheck the destination before continuing."
    back.title = failed ? "Reopen and pin" : "Return to file"
    if strict {
      heading.stringValue = failed ? "File path unavailable" : "Different TextEdit file"
      back.title = "Return to file"
    }
    if demo {
      heading.stringValue = "Demo · Different TextEdit file"
      back.title = "End demo"
    }
    end.isHidden = demo
    let s = display(activeID) ?? NSScreen.screens.first
    if let f = s?.visibleFrame {
      panel.setFrameOrigin(NSPoint(x: max(f.minX, f.maxX - 380), y: max(f.minY, f.maxY - 158)))
      panel.orderFrontRegardless()
    }
  }
  @objc func recover() {
    if demo {
      stopGuard()
      return
    }
    open(model.pinned != nil && model.mode != .failed)
  }
  @objc func stopGuard() {
    generation += 1
    timer?.invalidate()
    timer = nil
    strict = false
    away = false
    demo = false
    activeID = nil
    warnings = 0
    previouslyActive = false
    check = Check(began: 0)
    model = Monitor()
    url = nil
    render(false)
  }
}
