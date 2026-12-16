func testEngine() throws {
  var e = Engine()
  e.apps = ["a": "Research", "b": "Writing", "c": "Calendar", "d": "Chat"]
  var time = 1000.0
  func visit(_ id: String) {
    time += 4
    e.observe(id, at: time)
  }
  func train() {
    for _ in 0..<3 {
      visit("a")
      visit("b")
      visit("c")
      visit("unselected")
    }
  }
  train()
  visit("a")
  visit("b")
  precondition(e.cue(at: time)?.next == "Calendar")
  precondition(e.cue(at: time + 91) == nil)
  let data = try JSONEncoder().encode(e)
  precondition(!String(decoding: data, as: UTF8.self).contains("unselected"))
  e = try JSONDecoder().decode(Engine.self, from: data)
  precondition(e.cue(at: time) == nil)
  visit("a")
  visit("b")
  precondition(e.cue(at: time)?.next == "Calendar")
  visit("private")
  precondition(e.cue(at: time) == nil && e.recovery == ["Research", "Writing"])
  visit("a")
  visit("b")
  e.ignored = [["Research", "Writing", "Calendar"]]
  precondition(e.cue(at: time) == nil)
  e.paused = true
  visit("a")
  precondition(e.recovery.isEmpty && e.recent.isEmpty)
  e.paused = false
  e.forget()
  precondition(e.routes.catalog().isEmpty)
  print("PASS · filtering, next app, expiration, restart, interruption, ignore, pause, erase")
}
try testEngine()
