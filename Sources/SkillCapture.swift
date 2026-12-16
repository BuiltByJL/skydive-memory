import ApplicationServices
import Cocoa

private func skillMenuEvent(
  _ observer: AXObserver, _ item: AXUIElement, _ note: CFString, _ pointer: UnsafeMutableRawPointer?
) {
  guard let pointer, note as String == kAXMenuItemSelectedNotification else { return }
  Unmanaged<SkillCapture>.fromOpaque(pointer).takeUnretainedValue().selected(item)
}

/// One opt-in session. Main owns the run loop source, reader owns the learner.
/// There is no timer, input tap, clipboard access or background app enumeration.
final class SkillCapture {
  private let reader = DispatchQueue(label: "brain.skills.menu", qos: .utility)
  private var pipeline: SkillPipeline
  private var observer: AXObserver?
  private var token: NSObjectProtocol?
  private var pid: pid_t = 0
  private var bundle = ""
  private var generation = 0
  private let update: (String, URL?) -> Void
  // Stop can race a queued AX read. Only a live session may commit a label.
  private let lock = NSLock()
  private var stopped = false

  init(store: SkillDraftStore, update: @escaping (String, URL?) -> Void) {
    pipeline = SkillPipeline(store: store)
    self.update = update
  }

  func start() {
    guard token == nil else { return }
    token = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.attach() }
    attach()
  }

  private func detach() {
    generation &+= 1
    if let observer {
      CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
    }
    observer = nil
    bundle = ""
    pid = 0
  }

  func stop() {
    lock.withLock { stopped = true }
    if let token { NSWorkspace.shared.notificationCenter.removeObserver(token) }
    token = nil
    detach()
  }

  deinit { if token != nil { stop() } }

  private func attach() {
    guard token != nil else { return }
    detach()
    guard let app = NSWorkspace.shared.frontmostApplication,
      let key = app.bundleIdentifier, let (name, _) = SkillMenu.supported[key]
    else {
      reader.async { [weak self] in self?.pipeline.boundary() }
      update("Waiting for TextEdit, Notes or Preview", nil)
      return
    }

    let target = app.processIdentifier
    let current = generation
    // Register away from the UI thread. A quick switch invalidates pending work.
    reader.async { [weak self] in
      guard let self, !self.lock.withLock({ self.stopped }) else { return }
      var candidate: AXObserver?
      let ax = AXUIElementCreateApplication(target)
      AXUIElementSetMessagingTimeout(ax, 0.08)
      guard AXObserverCreate(target, skillMenuEvent, &candidate) == .success,
        let candidate,
        AXObserverAddNotification(
          candidate, ax, kAXMenuItemSelectedNotification as CFString,
          Unmanaged.passUnretained(self).toOpaque()) == .success
      else {
        self.pipeline.boundary()
        DispatchQueue.main.async { [weak self] in
          guard let self, self.generation == current else { return }
          self.update("Menus unavailable in " + name, nil)
        }
        return
      }
      DispatchQueue.main.async { [weak self] in
        guard let self, self.generation == current, self.token != nil,
          NSWorkspace.shared.frontmostApplication?.processIdentifier == target
        else { return }
        self.pid = target
        self.bundle = key
        self.observer = candidate
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(candidate), .commonModes)
        self.update("Learning menus in " + name, nil)
      }
    }
  }

  fileprivate func selected(_ item: AXUIElement) {
    var source: pid_t = 0
    guard token != nil, pid > 0, AXUIElementGetPid(item, &source) == .success, source == pid,
      NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    else { return }
    let key = bundle
    let timestamp = ProcessInfo.processInfo.systemUptime
    reader.async { [weak self] in
      guard let self, !self.lock.withLock({ self.stopped }) else { return }
      AXUIElementSetMessagingTimeout(item, 0.04)
      var role: CFTypeRef?
      var raw: CFTypeRef?
      guard AXUIElementCopyAttributeValue(item, kAXRoleAttribute as CFString, &role) == .success,
        role as? String == kAXMenuItemRole,
        AXUIElementCopyAttributeValue(item, kAXTitleAttribute as CFString, &raw) == .success,
        let title = raw as? String
      else {
        self.pipeline.boundary()
        return
      }
      do {
        let result = try self.lock.withLock { () -> URL? in
          guard !self.stopped else { return nil }
          return try self.pipeline.receive(app: key, title: title, at: timestamp)
        }
        if let folder = result {
          DispatchQueue.main.async { [weak self] in
            guard let self, self.token != nil else { return }
            self.update("Menu routine ready for review", folder)
          }
        }
      } catch {
        DispatchQueue.main.async { [weak self] in
          guard let self, self.token != nil else { return }
          self.update("Couldn’t save the menu draft", nil)
        }
      }
    }
  }
}
