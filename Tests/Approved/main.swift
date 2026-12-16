import Foundation

var engine = Engine()
engine.apps = ["t": "TextEdit", "p": "Preview", "f": "Finder"]
func visit(_ ids: String) {
  for c in ids { engine.observe(String(c), at: engine.last + 1) }
}
visit("tpt")
precondition(ApprovedRoutine.options(engine).isEmpty)
visit("ptp")
let route = ApprovedRoutine.options(engine).first!
precondition(route.steps == ["TextEdit", "Preview", "TextEdit"])
for bad in ["", "   ", "a\nb", "ok\u{202e}", String(repeating: "x", count: 43)] {
  precondition(!ApprovedRoutine.update(&engine, route, bad))
}
let label = "Release codes only, top to bottom"
precondition(ApprovedRoutine.update(&engine, route, label))
precondition(engine.cue(at: engine.last)?.task == label)
precondition(!ApprovedRoutine.update(&engine, route, "stale"))
var restored = try JSONDecoder().decode(Engine.self, from: JSONEncoder().encode(engine))
engine = restored
visit("tp")
precondition(engine.cue(at: engine.last)?.task == label)
let saved = ApprovedRoutine.options(engine).first!
precondition(ApprovedRoutine.update(&engine, saved, nil))
precondition(engine.cue(at: engine.last)?.task == nil)
precondition(ApprovedRoutine.update(&engine, route, label))
visit("f")
let inactive = ApprovedRoutine.options(engine).first!
precondition(!inactive.available && !ApprovedRoutine.update(&engine, inactive, label))
precondition(ApprovedRoutine.update(&engine, inactive, nil))
engine.forget()
precondition(!ApprovedRoutine.update(&engine, route, label))
print(
  "PASS · approved cue, invalid label rejection, stale edits, persistence, conflict, clearing and forget"
)
