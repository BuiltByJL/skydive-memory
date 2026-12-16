import SwiftUI

func runDashboardCheck() {
  let light = ProcessInfo.processInfo.environment["BRAIN_LIGHT"] == "1"
  app.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
  for name in ["College", "Studio"] {
    let path = FileManager.default.currentDirectoryPath + "/examples/" + name + ".md"
    try! projects.save(ContextProfile(name: name, files: [path]))
  }
  controller.show()
  func capture(_ name: String, _ delay: TimeInterval = 0.11) {
    RunLoop.current.run(until: Date().addingTimeInterval(delay))
    let view = controller.window!.contentView!
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    view.cacheDisplay(in: view.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent(name + ".png"))
  }
  capture("projects", 0.5)
  for (id, q, expected) in [
    ("college", "College robotics", "robotics_log_v2.md"),
    ("studio", "Studio client", "speaker notes"),
  ] {
    projects.clear()
    for count in 1...q.count {
      projects.query = String(q.prefix(count))
      capture(id + String(format: "%02d", count))
    }
    projects.search()
    capture(id + "-result", 0.5)
    precondition(projects.result?.summary.contains(expected) == true)
  }
  projects.clear()
  ui.page = .memory
  capture("memory", 0.3)
  ui.page = .skills
  draftTools.demo()
  capture("skills", 0.3)
  safety.shutdown()
  draftTools.shutdown()
  exports.shutdown()
  store.flush()
}
