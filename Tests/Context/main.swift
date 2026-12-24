import Foundation

let base = URL(fileURLWithPath: CommandLine.arguments[1])
let root = base.appendingPathComponent("data")
let folder = base.appendingPathComponent("docs")
let fm = FileManager.default
try fm.createDirectory(at: folder, withIntermediateDirectories: true)
let doc = base.appendingPathComponent("CLAUDE.md")
let other = base.appendingPathComponent("AGENTS.md")
let hidden = folder.appendingPathComponent(".private.txt")
let sample = folder.appendingPathComponent("Launch report.pdf")
let link = folder.appendingPathComponent("linked.txt")
func put(_ url: URL, _ s: String) throws { try Data(s.utf8).write(to: url) }
try put(doc, "# ACME\nKeep dates short.\nLaunch report uses green.\n")
try put(other, "DO NOT SHARE")
try put(hidden, "private")
try put(sample, "never read this")
try fm.createSymbolicLink(at: link, withDestinationURL: other)
let a = ContextProfile(name: "Acme", aliases: ["A-Team"], files: [doc.path], folders: [folder.path])
let b = ContextProfile(name: "Mars", files: [other.path])
let store = ContextStore(root: root)
try store.save(a)
try store.save(b)
let config = root.appendingPathComponent("context-profiles.json")
let attrs = try fm.attributesOfItem(atPath: config.path)
precondition(attrs[.posixPermissions] as? Int == 0o600)
let raw = try String(contentsOf: config, encoding: .utf8)
precondition(!raw.contains("green"))
let fresh = ContextStore(root: root)
precondition(fresh.profiles == [a, b])
precondition(fresh.match("Do ACME and MARS") == nil && fresh.lookup("acmeology") == nil)
let context = fresh.lookup("Please prepare A team launch report")!
precondition(context.profile == a && context.excerpts.first?.text.contains("green") == true)
precondition(context.filenames == ["Launch report.pdf", "CLAUDE.md"])
precondition(!context.summary.contains("never") && !context.summary.contains("SHARE"))
print("PASS · aliases, isolation, ambiguity, local selector persistence and ranking")
try put(doc, "New launch preference")
precondition(fresh.lookup("Acme launch")?.excerpts.first?.text == "New launch preference")
try fm.removeItem(at: sample)
precondition(fresh.lookup("Acme")?.filenames == ["CLAUDE.md"])
let t = DispatchTime.now().uptimeNanoseconds
for _ in 0..<1000 { precondition(fresh.lookup("Acme launch")?.profile == a) }
print(
  "PASS · automatic refresh, 1000 cached synthetic lookups in",
  (DispatchTime.now().uptimeNanoseconds - t) / 1_000_000, "ms")
try fm.removeItem(at: doc)
precondition(fresh.lookup("Acme")?.excerpts.isEmpty == true)
try fm.createSymbolicLink(at: doc, withDestinationURL: other)
precondition(fresh.lookup("Acme")?.excerpts.isEmpty == true)
try fm.removeItem(at: doc)
try Data([255, 255]).write(to: doc)
precondition(fresh.lookup("Acme")?.warnings.count == 1)
try Data(repeating: 65, count: 131073).write(to: doc)
precondition(fresh.lookup("Acme")?.warnings.count == 1)
try fresh.remove(a.id)
precondition(ContextStore(root: root).profiles == [b])
try put(config, "bad")
fresh.refresh()
precondition(fresh.errorMessage != nil)
do {
  try fresh.save(a)
  fatalError()
} catch {}
let old = try String(contentsOf: config, encoding: .utf8)
precondition(old == "bad")
print(
  "PASS · stale, missing, linked and oversized files, invalid UTF-8, removal and config protection")
var project = a
project.rule = "Review before drafting."
let samples = ContextStore(root: base.appendingPathComponent("checks"))
try samples.save(project)
precondition(
  ContextStore(root: base.appendingPathComponent("checks")).profiles.first?.rule == project.rule)
for sample in [
  "123-45-6789", "4111 1111 1111 1111", "Bearer abcd1234", "account: 1234567",
  "password: abcdefghij", "sk-0123456789abcdefghij",
] {
  precondition(ContextGuard.redact(sample).contains("REDACTED"), "failed masking test")
}
precondition(
  ContextGuard.redact("Use the latest college guide.") == "Use the latest college guide.")
print("PASS · project rule persistence and six sensitive data patterns")
let router = ContextStore(root: base.appendingPathComponent("router"))
try router.save(
  ContextProfile(name: "Mortgage", aliases: ["loan", "refinance"], files: [doc.path]))
try router.save(
  ContextProfile(name: "College", aliases: ["admissions", "tuition"], files: [other.path]))
checkRouting { router.match($0)?.name }
print("PASS · 37 routing cases and 1,000 mixed queries including ambiguous inputs")

// The README's "Try the example" steps, run with the guides from examples/.
let guides = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("examples")
let demo = ContextStore(root: base.appendingPathComponent("readme"))
for name in ["Studio", "College"] {
  let copy = folder.appendingPathComponent(name + ".md")
  try Data(contentsOf: guides.appendingPathComponent(name + ".md")).write(to: copy)
  try demo.save(ContextProfile(name: name, files: [copy.path]))
}
func top(_ q: String) -> String { demo.lookup(q)?.excerpts.first?.text ?? "" }
precondition(top("Studio client").contains("export a PDF"))
precondition(top("Studio internal").contains("include speaker notes"))
precondition(top("College robotics").contains("robotics_log_v2.md"))
precondition(demo.lookup("College Studio") == nil)
print("PASS · README example searches")

// ~/.claude/CLAUDE.md and ~/.codex/AGENTS.md are common places: the refusal must name the real reason.
do {
  try demo.save(ContextProfile(name: "Mine", files: ["/Users/you/.claude/CLAUDE.md"]))
  preconditionFailure("a file in a hidden folder was accepted")
} catch {
  precondition(error.localizedDescription.contains("hidden folder"), error.localizedDescription)
}
print("PASS · a guide in a hidden folder is refused with the reason")
