import SwiftUI

func runDashboardCheck() {
  for (name, body) in [("Mortgage", Examples.mortgage), ("College", Examples.college)] {
    let path = dir.appendingPathComponent(name + ".md")
    try! body.write(to: path, atomically: true, encoding: .utf8)
    try! projects.save(ContextProfile(name: name, files: [path.path]))
  }
  app.appearance = NSAppearance(
    named: ProcessInfo.processInfo.environment["BRAIN_LIGHT"] == "1" ? .aqua : .darkAqua)
  controller.show()
  for p in Page.allCases {
    ui.page = p
    RunLoop.current.run(until: Date().addingTimeInterval(0.22))
    let v = controller.window!.contentView!
    let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
    v.cacheDisplay(in: v.bounds, to: rep)
    let sampled = stride(from: 230, to: 810, by: 4).flatMap { x in
      stride(from: 42, to: 520, by: 4).compactMap { y in rep.colorAt(x: x, y: y)?.description }
    }
    precondition(Set(sampled).count > 10, "Blank page " + p.rawValue)
    try! rep.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent(p.rawValue + ".png"))
  }
  ui.page = .projects
  projects.query = "College robotics"
  projects.search()
  RunLoop.current.run(until: Date().addingTimeInterval(0.35))
  precondition(
    projects.result?.excerpts.first?.text.contains("robotics_log") == true,
    "unexpected result " + (projects.result?.summary ?? projects.message))
  projects.query = "College mortgage"
  projects.search()
  RunLoop.current.run(until: Date().addingTimeInterval(0.15))
  precondition(projects.result == nil && !projects.message.isEmpty)
  projects.clear()
  precondition(brain.apps.isEmpty)
  controller.toggle()
  precondition(brain.paused)
  controller.toggle()
  precondition(!brain.paused)
  draftTools.demo()
  precondition(!draftTools.drafts.isEmpty)
  safety.shutdown()
  draftTools.shutdown()
  exports.shutdown()
  store.flush()
  print("PASS · eight dashboard pages, pause/resume, example draft and shutdown")
}
