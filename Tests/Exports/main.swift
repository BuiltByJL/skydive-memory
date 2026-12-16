import Foundation

typealias Model = ExportTools.Model
typealias Event = ExportTools.Event
let fm = FileManager.default

func verifyBatch() throws {
  var m = Model()
  var files = [String: Double]()
  func save(_ name: String, _ t: Double) {
    files[name] = t
    m.record(Event(time: t, file: name))
  }
  for i in 1...12 {
    let t = Double(i * 10)
    save("Drafts/Deck\(i).pptx", t)
    if ![6, 10].contains(i) { save("Review/Deck\(i).pdf", t + 1) }
    if i == 1 { precondition(m.learned.isEmpty) }
    if i == 2 { precondition(m.learned.count == 1) }
  }
  save("Review/Unrelated.pdf", 130)
  save("Review/Extra.pdf", 131)
  save("Drafts/Deck4.pptx", 140)
  precondition(files.count == 24)
  precondition(m.gaps(files, 150).count == 1)
  let reopened = try JSONDecoder().decode(Model.self, from: JSONEncoder().encode(m))
  let result = reopened.gaps(files, 205)
  precondition(result.count == 3)
  for i in [6, 10, 4] {
    precondition(
      result.contains {
        $0.contains("Review/Deck\(i).pdf") && $0.contains(i == 4 ? "Older" : "No matching")
      })
    save("Review/Deck\(i).pdf", 210 + Double(i))
  }
  precondition(m.gaps(files, 240).isEmpty)
  print(
    "PASS · 12 sources and 12 PDFs. All 3 planted gaps detected. All cleared after correction.")
  for issue in result { print(issue) }
  m.trim(31 * 86400)
  precondition(m.pending.isEmpty && m.rules.isEmpty && m.recent.isEmpty)
  var b = Model()
  for i in 1...5 {
    b.record(Event(time: Double(i * 10), file: "A.docx"))
    b.record(Event(time: Double(i * 10 + 1), file: "A.pdf"))
  }
  b.record(Event(time: 80, file: "B.docx"))
  b.record(Event(time: 80, file: "B.pdf"))
  b.record(Event(time: 81, file: "elsewhere/B.docx"))
  b.record(Event(time: 82, file: "B.pdf"))
  b.record(Event(time: 83, file: "C.docx"))
  b.record(Event(time: 800, file: "C.pdf"))
  precondition(b.learned.isEmpty)
  print("PASS · expiration, autosaves, equal times, ambiguous origins, delayed saves")
}
func exerciseSnapshot() throws {
  let project = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
    .appendingPathComponent("test-\(UUID().uuidString)", isDirectory: true)
  try fm.createDirectory(at: project, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: project) }
  let watch = project.appendingPathComponent("North & West", isDirectory: true)
  let privateFile = project.appendingPathComponent("outside.txt")
  let bytes = Data("example".utf8)
  try bytes.write(to: privateFile)
  for name in [
    "Drafts/input.csv", "Reports/summary.pdf", ".hidden/a.txt", ".env", "~draft.txt",
    "token.json", "build/x.txt", "vendor/data.csv", "node_modules/pkg/test.txt", "sign.PEM",
    "cache.tmp", "Secret/inner.txt", "Auth/Credentials/inner.csv",
  ] {
    let file = watch.appendingPathComponent(name)
    try fm.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try bytes.write(to: file)
  }
  try fm.createSymbolicLink(
    at: watch.appendingPathComponent("linked.txt"), withDestinationURL: privateFile)
  try fm.createSymbolicLink(at: watch.appendingPathComponent("loop"), withDestinationURL: project)
  let original = try ExportTools.snapshot(watch.path)
  precondition(
    Set(original.keys) == ["Drafts/input.csv", "Reports/summary.pdf"],
    "Unexpected fixture paths: \(original.keys)")
  let draft = watch.appendingPathComponent("Drafts/input.csv")
  try fm.setAttributes(
    [.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: draft.path)
  let updated = try ExportTools.snapshot(watch.path)
  precondition(updated["Drafts/input.csv"] == 1_700_000_000)
  precondition(original["Reports/summary.pdf"] == updated["Reports/summary.pdf"])

  print("PASS: scoped metadata, exclusions, symlinks, modification, project isolation")

  let alias = project.appendingPathComponent("alias")
  try fm.createSymbolicLink(at: alias, withDestinationURL: watch)
  do {
    _ = try ExportTools.snapshot(alias.path)
    preconditionFailure("Symlink root must be rejected")
  } catch {}
}
func eventually(_ message: String, _ ok: () -> Bool) {
  let end = Date().addingTimeInterval(5)
  while !ok(), Date() < end {
    RunLoop.current.run(until: Date().addingTimeInterval(0.01))
  }
  precondition(ok(), message)
}

func exerciseWatcher() throws {
  let home = fm.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(
    UUID().uuidString)
  let root = home.appendingPathComponent("Library/Application Support/Skydive Memory")
  let project = home.appendingPathComponent("Documents/Test Project")
  let path = project.path
  let prefs = root.appendingPathComponent("watch.json")
  try fm.createDirectory(at: project, withIntermediateDirectories: true)
  defer { try? fm.removeItem(at: home) }
  func touch(_ file: String) throws {
    Thread.sleep(forTimeInterval: 0.025)
    try Data("Fixture".utf8).write(to: project.appendingPathComponent(file))
  }
  func rejected(_ f: () throws -> Void) {
    do {
      try f()
      preconditionFailure("Unsafe operation succeeded")
    } catch {}
  }
  try touch("Old.docx")
  let watcher = ExportTools(root: root, home: home)
  let dir = watcher.storage(path)
  let report = dir.appendingPathComponent("Learned workflows.txt")
  let state = dir.appendingPathComponent("patterns.json")
  let note = dir.appendingPathComponent("Project memory.txt")
  precondition(
    watcher.storage("/Users/fixture/Example").lastPathComponent
      == "0d139d9b4d3b0756e884654afc1e368f")
  precondition(watcher.folders.isEmpty && !fm.fileExists(atPath: prefs.path))
  try watcher.watch(path)
  for invalid in [
    path, path + "/Subfolder", home.path, home.path + "/Documents", home.path + "/Library/Other",
    "/",
  ] {
    rejected { try watcher.watch(invalid) }
  }
  func readModel() -> Model? {
    try? JSONDecoder().decode(Model.self, from: Data(contentsOf: state))
  }
  func contents(_ file: URL) -> String? { try? String(contentsOf: file, encoding: .utf8) }
  eventually("initial scan") { contents(report) != nil }
  precondition(readModel()?.recent.isEmpty == true)
  for name in ["A.docx", "A.pdf", "B.docx", "B.pdf", "C.docx"] { try touch(name) }
  watcher.tick()
  eventually("learned pattern") { contents(report)?.contains("./*.docx → ./*.pdf") == true }
  precondition(contents(report)?.contains("Old.docx") == false)
  for file in [prefs, report, state] {
    let attrs = try fm.attributesOfItem(atPath: file.path)
    precondition(attrs[.posixPermissions] as? Int == 0o600)
  }
  try Data("Private notes".utf8).write(to: note)
  watcher.tick()
  watcher.pause(true)
  watcher.shutdown()
  try touch("While paused.docx")
  let baseline = readModel()
  precondition(baseline?.learned.count == 1)
  let restored = ExportTools(root: root, home: home)
  precondition(restored.folders == [path] && restored.isPaused)
  restored.tick()
  precondition(readModel() == baseline)
  restored.pause(false)
  eventually("fresh baseline") { readModel()?.sessionStart != baseline?.sessionStart }
  precondition(readModel()?.recent.contains(where: { $0.file == "While paused.docx" }) == false)
  restored.mute(path, baseline!.learned[0].label)
  eventually("mute") { readModel()?.muted.count == 1 }
  for name in ["D.docx", "D.pdf", "E.docx", "E.pdf"] { try touch(name) }
  restored.tick()
  eventually("additional saves") { readModel()?.recent.last?.file == "E.pdf" }
  precondition(readModel()?.learned.isEmpty == true)
  restored.tick()
  try restored.remove(path)
  restored.shutdown()
  precondition(
    contents(note) == "Private notes"
      && contents(project.appendingPathComponent("E.pdf")) == "Fixture")
  precondition(!fm.fileExists(atPath: report.path) && !fm.fileExists(atPath: state.path))
  let settings = try JSONDecoder().decode(ExportTools.Settings.self, from: Data(contentsOf: prefs))
  precondition(settings.folders.isEmpty && !settings.paused)
  print(
    "PASS · background scans, legacy names, pause, suppression, private permissions and selective removal"
  )
  try Data("bad watch list".utf8).write(to: prefs)
  let broken = ExportTools(root: root, home: home)
  rejected { try broken.watch(path) }
  broken.shutdown()
  precondition(contents(prefs) == "bad watch list")
  try fm.removeItem(at: prefs)
  try fm.createSymbolicLink(at: prefs, withDestinationURL: note)
  let linked = ExportTools(root: root, home: home)
  rejected { try linked.watch(path) }
  linked.shutdown()
  precondition(contents(note) == "Private notes")
  try fm.removeItem(at: prefs)
  try fm.createSymbolicLink(at: state, withDestinationURL: note)
  let guarded = ExportTools(root: root, home: home)
  try guarded.watch(path)
  eventually("linked state must be rejected") { guarded.summary.contains("unavailable") }
  rejected { try guarded.remove(path) }
  guarded.shutdown()
  precondition(contents(note) == "Private notes" && contents(state) == "Private notes")
  print("PASS · unreadable and linked settings, protected history and notes")
}
try verifyBatch()
try exerciseSnapshot()
try exerciseWatcher()
