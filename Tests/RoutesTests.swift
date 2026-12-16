// Concatenate after Routes.swift and run with swift.
func testRoutes() throws {
  var routes = Routes()
  var now: Double = 1_000
  func observe(_ names: String...) {
    for name in names {
      now += 5
      routes.visit(name, at: now)
    }
  }
  observe("Finder", "Finder", "Numbers", "Preview")
  precondition(routes.catalog().isEmpty)
  observe("Finder", "Numbers")
  precondition(routes.suggestion(now: now) == nil)
  observe("Preview")
  precondition(routes.catalog().count == 1)
  precondition(routes.suggestion(now: now) == nil)
  observe("Finder", "Numbers", "Numbers")
  let heldOut = "Preview"
  precondition(routes.suggestion(now: now) == heldOut)
  precondition(routes.evidence(now: now).contains("2 times"))
  precondition(routes.suggestion(now: now + 300) == nil)
  precondition(routes.suggestion(now: now - 1) == nil)
  let data = try JSONEncoder().encode(routes)
  routes = try JSONDecoder().decode(Routes.self, from: data)
  precondition(routes.suggestion(now: now) == nil && routes.catalog().count == 1)
  observe("Finder")
  routes.boundary()
  observe("Numbers")
  precondition(routes.suggestion(now: now) == nil)
  observe("Finder")
  now += 300
  observe("Numbers")
  precondition(routes.suggestion(now: now) == nil)
  observe("Finder", "", "Numbers")
  precondition(routes.suggestion(now: now) == nil)
  routes.boundary()
  observe("Finder", "Numbers", "Mail", "Finder", "Numbers")
  precondition(routes.suggestion(now: now) == nil && routes.catalog().isEmpty)
  routes = Routes()
  for _ in 0..<3 {
    observe("Finder", "Pages", "Preview", "Mail")
  }
  precondition(routes.catalog().count == 2)
  observe("Finder", "Pages")
  precondition(routes.suggestion(now: now) == "Preview")
  observe("Preview")
  precondition(routes.suggestion(now: now) == "Mail")
  observe("Mail")
  precondition(routes.suggestion(now: now) == nil)
  for i in 0..<200 {
    routes.boundary()
    observe("A\(i)", "B", "C")
    observe("A\(i)", "B", "C")
  }
  precondition(routes.catalog().count == 128)
  print(
    "PASS: held-out next app, ambiguity, duplicate visits, cycles, gaps, privacy boundaries, persistence, chain and cap"
  )
}
try testRoutes()

func testLookup() {
 var r=Routes()
 let samples:[(String,Double)]=[("TextEdit",0),("Preview",3.582847),("TextEdit",4.944096)]
 for (app,t) in samples {r.visit(app,at:t)}
 precondition(r.catalog().isEmpty)
 for (app,t) in samples {r.visit(app,at:t+10)}
 precondition(r.catalog()==["TextEdit → Preview → TextEdit · 2×"])
 r.visit("Preview",at:20)
 precondition(r.suggestion(now:21)=="TextEdit")
 r.visit("Finder",at:22)
 r.boundary()
 r.visit("TextEdit",at:23)
 r.visit("Preview",at:24)
 precondition(r.suggestion(now:25)==nil)
 print("PASS · recorded lookup replay twice, next return prediction and conflict suppression")
}
testLookup()
