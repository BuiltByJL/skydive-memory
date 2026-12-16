import AppKit
import ApplicationServices

/// Kept in memory. Restoring uses the original window references, even if focus changes.
final class SafetyLayout {
  struct Split {
    let preview: CGRect
    let textEdit: CGRect

    // Accessibility uses a downward y axis with origin on the primary display.
    static func accessibility(_ frame: CGRect, primaryTop: CGFloat) -> CGRect {
      CGRect(
        x: frame.minX, y: primaryTop - frame.maxY,
        width: frame.width, height: frame.height)
    }

    static func bestScreen(for frame: CGRect, visible: [CGRect]) -> CGRect? {
      func area(_ candidate: CGRect) -> CGFloat {
        let overlap = candidate.intersection(frame)
        return overlap.isNull ? 0 : overlap.width * overlap.height
      }
      return visible.max { area($0) < area($1) }
    }

    init?(visible: CGRect) {
      let left = ceil(visible.minX)
      let top = ceil(visible.minY)
      let height = floor(visible.maxY) - top
      let available = floor(visible.maxX) - left - 8
      guard height >= 320, available >= 720 else { return nil }
      let half = floor(available / 2)
      preview = CGRect(x: left, y: top, width: half, height: height)
      textEdit = CGRect(x: left + half + 8, y: top, width: available - half, height: height)
    }

    static func close(_ a: CGRect, _ b: CGRect) -> Bool {
      [a.minX - b.minX, a.minY - b.minY, a.maxX - b.maxX, a.maxY - b.maxY]
        .allSatisfy { abs($0) <= 2 }
    }
  }
  private static func read(_ item: AXUIElement, _ key: String) -> CFTypeRef? {
    var result: CFTypeRef?
    guard AXUIElementCopyAttributeValue(item, key as CFString, &result) == .success else {
      return nil
    }
    return result
  }

  private static func frame(_ item: AXUIElement) -> CGRect? {
    var origin = CGPoint.zero
    var size = CGSize.zero
    guard let p = read(item, kAXPositionAttribute), CFGetTypeID(p) == AXValueGetTypeID(),
      let s = read(item, kAXSizeAttribute), CFGetTypeID(s) == AXValueGetTypeID(),
      AXValueGetValue(p as! AXValue, .cgPoint, &origin),
      AXValueGetValue(s as! AXValue, .cgSize, &size),
      size.width > 0, size.height > 0
    else { return nil }
    return CGRect(origin: origin, size: size)
  }

  private struct Target {
    let app: NSRunningApplication
    let window: AXUIElement
    let original: CGRect

    init?(_ id: String) {
      let matches = NSRunningApplication.runningApplications(withBundleIdentifier: id)
      guard matches.count == 1, let app = matches.first, !app.isHidden else { return nil }
      let process = AXUIElementCreateApplication(app.processIdentifier)
      AXUIElementSetMessagingTimeout(process, 0.25)
      guard
        let value = read(process, kAXFocusedWindowAttribute)
          ?? read(process, kAXMainWindowAttribute),
        CFGetTypeID(value) == AXUIElementGetTypeID()
      else { return nil }
      let w = value as! AXUIElement
      AXUIElementSetMessagingTimeout(w, 0.25)
      guard read(w, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
        read(w, kAXMinimizedAttribute) as? Bool == false,
        read(w, "AXFullScreen") as? Bool != true,
        let rect = frame(w)
      else { return nil }
      for attr in [kAXSizeAttribute, kAXPositionAttribute] {
        var ok = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(w, attr as CFString, &ok) == .success, ok.boolValue
        else { return nil }
      }
      self.app = app
      window = w
      original = rect
    }

    func move(_ rect: CGRect) -> Bool {
      guard !app.isTerminated, read(window, "AXFullScreen") as? Bool != true,
        read(window, kAXMinimizedAttribute) as? Bool == false,
        let old = frame(window)
      else { return false }
      if Split.close(old, rect) { return true }
      var point = rect.origin
      var size = rect.size
      guard let p = AXValueCreate(.cgPoint, &point), let s = AXValueCreate(.cgSize, &size) else {
        return false
      }
      // Shrink before moving so macOS can fit windows crossing displays.
      let sizeKey = kAXSizeAttribute as CFString
      AXUIElementSetAttributeValue(window, sizeKey, s)
      AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
      AXUIElementSetAttributeValue(window, sizeKey, s)
      guard let actual = frame(window) else { return false }
      return Split.close(actual, rect)
    }
  }

  struct Placement {
    let original: CGRect
    let requested: CGRect
    let move: (CGRect) -> Bool
  }

  private var saved: [Placement] = []
  var arranged: Bool { !saved.isEmpty }
  private(set) var status = "Preview left · TextEdit right"

  func discard() {
    saved.removeAll()
    status = "Preview left · TextEdit right"
  }

  // Keep only unresolved snapshots on a partial restore. A retry never
  // disturbs a window the user already got back and may have moved again.
  @discardableResult func restore() -> Bool {
    saved = saved.filter { !$0.move($0.original) }
    return saved.isEmpty
  }

  @discardableResult func apply(_ placements: [Placement]) -> Bool {
    guard saved.isEmpty else { return false }
    for placement in placements {
      saved.append(placement)
      guard placement.move(placement.requested) else {
        restore()
        return false
      }
    }
    return true
  }

  func toggle() {
    let start = ProcessInfo.processInfo.systemUptime
    guard AXIsProcessTrusted() else {
      status = "Layout needs Accessibility"
      SafetyTools.explainAccess(
        "Window layout needs Accessibility",
        reason:
          "The app uses it to read and change window sizes and positions in Preview and TextEdit.")
      return
    }
    if arranged {
      if restore() {
        status = "Original positions restored"
      } else {
        status = "Restore incomplete · retry"
        let alert = NSAlert()
        alert.messageText = "Couldn’t restore both windows"
        alert.informativeText =
          "Check that the original windows are open, unminimized and out of full screen, then try Restore again. If a window was closed, you can discard the remaining saved positions."
        alert.addButton(withTitle: "Keep for Retry")
        alert.addButton(withTitle: "Discard Positions")
        NSApplication.shared.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertSecondButtonReturn { discard() }
      }
      return
    }
    guard let preview = Target("com.apple.Preview"), let editor = Target("com.apple.TextEdit")
    else {
      status = "Check Preview and TextEdit"
      SafetyTools.explain(
        status,
        "Bring the intended document forward in each app on the same desktop. Exit full screen, close dialogs and make sure both windows are visible. Then try arranging again."
      )
      return
    }
    let screens = NSScreen.screens
    guard let top = screens.first?.frame.maxY,
      let bounds = Split.bestScreen(
        for: editor.original,
        visible: screens.map({ Split.accessibility($0.visibleFrame, primaryTop: top) })),
      let split = Split(visible: bounds)
    else {
      status = "Screen too small"
      SafetyTools.explain(status, "Move TextEdit to a larger display and try again.")
      return
    }
    guard
      apply([
        Placement(original: preview.original, requested: split.preview, move: preview.move),
        Placement(original: editor.original, requested: split.textEdit, move: editor.move),
      ])
    else {
      status = arranged ? "Restore incomplete · retry" : "Layout unchanged"
      SafetyTools.explain(
        "The windows couldn’t fit side by side",
        arranged
          ? "A window couldn’t be restored. Check both windows and choose Restore to retry."
          : "Both windows are back in their original positions.")
      return
    }
    for target in [preview, editor] {
      AXUIElementPerformAction(target.window, kAXRaiseAction as CFString)
    }
    editor.app.activate(options: [])
    let ms = (ProcessInfo.processInfo.systemUptime - start) * 1000
    status = String(format: "Side by side · %.0f ms setup", ms)
  }
}
