// Append to main.swift and compile with -D TEST. Isolated fixtures only.
#if TEST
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
    let original = try snapshot(watch.path)
    precondition(
      Set(original.keys) == ["Drafts/input.csv", "Reports/summary.pdf"],
      "Unexpected fixture paths: \(original.keys)")
    let draft = watch.appendingPathComponent("Drafts/input.csv")
    try fm.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: draft.path)
    let updated = try snapshot(watch.path)
    precondition(updated["Drafts/input.csv"] == 1_700_000_000)
    precondition(original["Reports/summary.pdf"] == updated["Reports/summary.pdf"])
    precondition(storage(watch.path) != storage(project.path))
    print("PASS: scoped metadata, exclusions, symlinks, modification, project isolation")

    let alias = project.appendingPathComponent("alias")
    try fm.createSymbolicLink(at: alias, withDestinationURL: watch)
    do {
      _ = try snapshot(alias.path)
      preconditionFailure("Symlink root must be rejected")
    } catch {}
  }
  try exerciseSnapshot()
#endif
