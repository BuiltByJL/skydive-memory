import AppKit

@main enum SafetySmoke {
  typealias Split = SafetyLayout.Split
  typealias Identity = SafetyTools.Identity
  typealias Monitor = SafetyTools.Monitor
  typealias Check = SafetyTools.Check

  static func geometry() {
    let screen = CGRect(x: 0, y: 45, width: 1440, height: 830)
    let visible = Split.accessibility(screen, primaryTop: 900)
    precondition(visible == CGRect(x: 0, y: 25, width: 1440, height: 830))
    let upper = CGRect(x: -900, y: 900, width: 1080, height: 800)
    let upperAX = Split.accessibility(upper, primaryTop: 900)
    precondition(upperAX.minY == -800 && upperAX.minX == -900)
    precondition(Split.bestScreen(for: upperAX, visible: [visible, upperAX]) == upperAX)
    precondition(Split.bestScreen(for: upperAX, visible: []) == nil)
    precondition(Split(visible: CGRect(x: 0, y: 0, width: 650, height: 390)) == nil)
    precondition(Split(visible: CGRect(x: 0, y: 0, width: 900, height: 200)) == nil)
    precondition(!Split.close(screen, visible))
    precondition(Split.close(screen.offsetBy(dx: 1, dy: -2), screen))
    for width in 728...4096 {
      let box = CGRect(x: -553, y: -801, width: width, height: 731)
      let split = Split(visible: box)!
      precondition(split.preview.minX == box.minX && split.textEdit.maxX == box.maxX)
      precondition(split.preview.maxX + 8 == split.textEdit.minX)
      precondition(split.textEdit.height == box.height && split.preview.height == box.height)
      precondition(abs(split.preview.width - split.textEdit.width) <= 1)
      precondition(box.contains(split.preview) && box.contains(split.textEdit))
    }
    print("Geometry passed for 3,369 widths, multiple displays, Dock insets and minimum sizes.")
  }

  static func transaction() {
    let layout = SafetyLayout()
    let original = CGRect(x: 32, y: 40, width: 531, height: 380)
    let split = Split(visible: CGRect(x: 0, y: 23, width: 1400, height: 807))!
    var first: [CGRect] = []
    var second: [CGRect] = []
    var refuseSecond = false
    let moves = [
      SafetyLayout.Placement(
        original: original, requested: split.preview,
        move: {
          first.append($0)
          return true
        }),
      SafetyLayout.Placement(
        original: original, requested: split.textEdit,
        move: {
          second.append($0)
          return !refuseSecond
        }),
    ]
    precondition(layout.apply(moves) && layout.arranged)
    precondition(!layout.apply(moves))
    precondition(layout.restore() && !layout.arranged)
    precondition(first == [split.preview, original] && second == [split.textEdit, original])
    refuseSecond = true
    precondition(!layout.apply(moves) && layout.arranged)
    precondition(first.count == 4 && second.count == 4)
    refuseSecond = false
    precondition(layout.restore() && !layout.arranged)
    precondition(first.count == 4 && second.count == 5 && second.last == original)
    precondition(layout.apply(moves) && layout.arranged)
    layout.discard()
    precondition(!layout.arranged && first.last == split.preview && second.last == split.textEdit)
    print("PASS · snapshots, rollback, partial failure, retry, discard")
  }

  static func monitor() {
    var model = Monitor()
    let first = SafetyTools.WindowID(pid: 10, number: 151)
    let other = SafetyTools.WindowID(pid: 10, number: 152)
    model.begin(0)
    model.observe(first, at: 0.1)
    model.observe(first, at: 0.6)
    precondition(model.mode == .watching && model.pinned == first)
    model.observe(other, at: 1)
    model.observe(first, at: 1.05)
    precondition(!model.visibleAlert)
    model.observe(other, at: 2)
    model.observe(other, at: 2.2)
    precondition(model.visibleAlert)
    model.observe(first, at: 3)
    precondition(model.mode == .watching && !model.visibleAlert)
    model.begin(4, returning: true)
    model.observe(other, at: 4.2)
    model.observe(other, at: 8.5)
    precondition(model.mode == .failed)
    print("PASS · window ID debounce, switch, recovery and timeout")
  }

  static func path() {
    let target = URL(fileURLWithPath: "/A/Weekly Report.txt")
    precondition(Identity.compare("file:///A/Weekly%20Report.txt", to: target) == .match)
    precondition(Identity.compare("file:///B/Weekly%20Report.txt", to: target) == .different)
    precondition(Identity.compare("file:///A/weekly%20Report.txt", to: target) == .different)
    for bad in [nil, "", "https://invalid.example", "file://remote/A/Weekly%20Report.txt"]
      as [String?]
    { precondition(Identity.compare(bad, to: target) == .unknown) }
    var c = Check(began: 0)
    for (i, value) in [Identity.match, .different, .unknown, .match].enumerated() {
      let start = Double(i)
      c.sample(value, at: start)
      precondition(c.mode == .waiting)
      c.sample(value, at: start + 0.2)
      precondition(c.mode == [Monitor.Mode.watching, .changed, .failed, .watching][i])
    }
    c.sample(nil, at: 5)
    precondition(c.mode == .waiting)

    print("PASS · same-window path changes, unavailable and ambiguous paths")
  }

  static func main() {
    geometry()
    transaction()
    monitor()
    path()
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let controller = SafetyTools()
    precondition(!controller.pinned && !controller.arranged)
    precondition(
      controller.guardStatus == "Guard off" && controller.layoutStatus.contains("Preview"))
    controller.preview()
    precondition(controller.pinned && controller.guardStatus.contains("Demo"))
    precondition(app.windows.contains(where: { $0 is NSPanel && $0.isVisible }))
    controller.recover()
    precondition(!controller.pinned)
    precondition(!app.windows.contains(where: { $0 is NSPanel && $0.isVisible }))
    controller.preview()
    controller.stopGuard()
    precondition(!controller.pinned)
    controller.preview()
    controller.shutdown()
    precondition(!controller.pinned && !controller.arranged)
    print("PASS · warning preview, End demo, Stop Guard, shutdown")
  }
}
