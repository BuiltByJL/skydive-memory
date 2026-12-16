import Foundation

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let state = dir.appendingPathComponent("learning.json")
let fm = FileManager.default
let original = Data("{corrupt".utf8)
func noPrompt(_ message: String, _ backup: URL) -> Bool { fatalError(message) }
func mustFail(_ action: () throws -> Void) {
  do { try action(); fatalError("Expected failure") } catch {}
}
let empty = try BrainRecovery.load(state, confirm: noPrompt)
precondition(empty?.apps.isEmpty == true && !fm.fileExists(atPath: state.path))
var old = Engine()
old.apps = ["test": "Test"]
try JSONEncoder().encode(old).write(to: state)
let loaded = try BrainRecovery.load(state, confirm: noPrompt)
precondition(loaded?.apps == old.apps)
try original.write(to: state)
let cancelled = try BrainRecovery.load(state) { _, _ in false }
let kept = try Data(contentsOf: state)
precondition(cancelled == nil && kept == original)
mustFail {
  _ = try BrainRecovery.load(state) { _, _ in
    try! Data("changed".utf8).write(to: state, options: .atomic)
    return true
  }
}
mustFail {
  _ = try BrainRecovery.load(state) { _, backup in
    try! Data("collision".utf8).write(to: backup)
    return true
  }
}
let preserved = try Data(contentsOf: state)
precondition(preserved == Data("changed".utf8))
func recover() throws {
  var destination: URL?
  let fresh = try BrainRecovery.load(state) { _, backup in destination = backup; return true }
  let reread = try BrainRecovery.load(state, confirm: noPrompt)
  precondition(fresh?.apps.isEmpty == true && reread?.apps.isEmpty == true)
  let backup = destination!
  try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
  let saved = try Data(contentsOf: backup)
  precondition(saved == original)
}
try original.write(to: state)
try recover()
try original.write(to: state)
try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: state.path)
try recover()
try fm.removeItem(at: state)
try fm.createSymbolicLink(at: state, withDestinationURL: dir.appendingPathComponent("missing"))
mustFail { _ = try BrainRecovery.load(state, confirm: noPrompt) }
try fm.removeItem(at: state)
try fm.createDirectory(at: state, withIntermediateDirectories: false)
mustFail { _ = try BrainRecovery.load(state, confirm: noPrompt) }
print("PASS · new, intact, corrupt, unreadable, cancelled, changed, collision, linked and directory memory")
