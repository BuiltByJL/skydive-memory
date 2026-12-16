// Run with Tests/Skills/test.sh. Synthetic menu events only, no app or AX sessions.
import Foundation

let files = FileManager.default
let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let store = SkillDraftStore(root: root)
let tools = SkillTools(root: root)
precondition(!tools.listening && tools.drafts.isEmpty && !files.fileExists(atPath: root.path))
var refreshes = 0
tools.onChange = { refreshes += 1 }
tools.demo()
precondition(tools.drafts.count == 1 && !tools.listening && refreshes == 1)
let example = tools.drafts[0]
let text = try store.read(example)
let order = text.split(separator: "\n").filter { $0.first?.isNumber == true }
precondition(
  order == ["1. `TextEdit • New`", "2. `TextEdit • Make Plain Text`", "3. `TextEdit • Find…`"])
precondition(
  text.hasPrefix("---\nname: \(example.lastPathComponent)\n") && text.contains("simulated"))
let sample = example.appendingPathComponent("SKILL.md")
let permissions = try files.attributesOfItem(atPath: sample.path)[.posixPermissions] as? Int
precondition(permissions == 0o600)
try (text + "\nReviewed by hand.\n").write(to: sample, atomically: true, encoding: .utf8)
tools.demo()
let after = try store.read(example)
precondition(tools.drafts.count == 1 && after.hasSuffix("Reviewed by hand.\n"))
tools.shutdown()
precondition(!tools.listening)
print(
  "PASS · disabled at startup, simulated runs, draft identity and content, no overwrite, shutdown")

let textID = "com.apple.TextEdit"
let notesID = "com.apple.Notes"
let seq = [(textID, "New"), (textID, "Make Plain Text"), (notesID, "New Note")]
func feed(_ stream: [(String, String)], start: Double, into model: inout SkillPipeline) throws
  -> [URL]
{
  var urls = [URL]()
  for (index, item) in stream.enumerated() {
    if let url = try model.receive(app: item.0, title: item.1, at: start + Double(index)) {
      urls.append(url)
    }
  }
  return urls
}
var model = SkillPipeline(store: store)
let first = try feed(seq, start: 0, into: &model)
precondition(first.isEmpty)
model.boundary()
let second = try feed(seq, start: 10, into: &model)
precondition(second.count == 1 && second[0] != example)
let observed = try store.read(second[0])
precondition(observed.contains("3. `Notes • New Note`") && !observed.contains("simulated"))
model.boundary()
let third = try feed(seq, start: 20, into: &model)
precondition(third.isEmpty)
let reopened = SkillTools(root: root)
precondition(!reopened.listening && reopened.drafts.count == 2)
print("PASS · two independent cross-app repetitions, deduplication and review after relaunch")

for invalid in [
  (textID, "Private doc title"), ("unknown", "New"), (notesID, "Make Plain Text"),
  (textID, "New\n---"),
] {
  precondition(SkillMenu.sanitized(invalid.0, invalid.1) == nil)
  var privateModel = SkillPipeline(store: store)
  for i in 0..<2 {
    let test = [seq[0], seq[1], invalid, seq[2]]
    let urls = try feed(test, start: Double(i * 10), into: &privateModel)
    precondition(urls.isEmpty)
    privateModel.boundary()
  }
}
let invalidDraft = try? store.save(
  ["TextEdit • New", "Notes • Private doc title", "Notes • New Note"], example: false)
precondition(invalidDraft == nil && store.folders().count == 2)
let onlyDrafts = try files.contentsOfDirectory(atPath: root.path)
precondition(onlyDrafts == ["Skill Drafts"])
print(
  "PASS · unrecognized app, title and malformed label rejected, private steps break the sequence")

var discovery = SkillDiscovery()
for i in 0..<2 {
  let time = Double(i * 600)
  discovery.record("a", at: time)
  discovery.record("b", at: time + 1)
  discovery.record("c", at: time + 301)
  discovery.boundary()
}
precondition(discovery.candidates().isEmpty)
for (i, action) in ["a", "b", "a", "b", "a"].enumerated() {
  discovery.record(action, at: Double(i + 1000))
}
precondition(discovery.candidates().isEmpty)
discovery.boundary()
for (i, action) in ["a", "b", "a"].enumerated() { discovery.record(action, at: Double(i + 1200)) }
precondition(discovery.candidates() == [["a", "b", "a"]])
for i in 0..<600 { discovery.record("noise \(i)", at: Double(i + 1300)) }
precondition(discovery.candidates().isEmpty)
print("PASS · five-minute timeout, overlapping matches rejected, old pattern eviction")

let linked = root.deletingLastPathComponent().appendingPathComponent("links", isDirectory: true)
let unsafeStore = SkillDraftStore(root: linked)
try files.createDirectory(at: linked, withIntermediateDirectories: true)
try files.createSymbolicLink(at: unsafeStore.directory, withDestinationURL: store.directory)
precondition(unsafeStore.folders().isEmpty)
let badRoot = try? SkillPipeline.demonstration(in: unsafeStore)
precondition(badRoot == nil)
try files.removeItem(at: unsafeStore.directory)
try files.createDirectory(at: unsafeStore.directory, withIntermediateDirectories: true)
let link = unsafeStore.directory.appendingPathComponent(SkillDraftStore.example, isDirectory: true)
try files.createSymbolicLink(at: link, withDestinationURL: example)
let badFolder = try? SkillPipeline.demonstration(in: unsafeStore)
precondition(unsafeStore.folders().isEmpty && badFolder == nil)
try files.removeItem(at: link)
try files.createDirectory(at: link, withIntermediateDirectories: true)
let linkedFile = link.appendingPathComponent("SKILL.md")
try files.createSymbolicLink(at: linkedFile, withDestinationURL: sample)
let badFile = try? SkillPipeline.demonstration(in: unsafeStore)
precondition(unsafeStore.folders().isEmpty && badFile == nil)
let preserved = try store.read(example)
precondition(preserved == after)
try files.removeItem(at: linkedFile)
try Data(repeating: 65, count: 65537).write(to: linkedFile)
let oversized = try? unsafeStore.read(link)
precondition(oversized == nil)
print("PASS · linked directories, folders, files and oversized preview rejected")
