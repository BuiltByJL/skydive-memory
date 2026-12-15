#if TEST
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
  func verifyScanner() throws {
    let root = base.appendingPathComponent("demo")
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: base) }
    let p = Project(root.path)
    projects[p.path] = p
    func scan() {
      p.scan()
      let end = Date().addingTimeInterval(5)
      while p.busy && Date() < end { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
      precondition(!p.busy && p.previous != nil, p.status)
    }
    func touch(_ file: String) throws {
      Thread.sleep(forTimeInterval: 0.03)
      try Data().write(to: root.appendingPathComponent(file))
    }
    try touch("Old.docx")
    scan()
    precondition(p.model.recent.isEmpty)
    for name in ["A.docx", "A.pdf", "B.docx", "B.pdf", "C.docx"] { try touch(name) }
    scan()
    precondition(p.model.learned.count == 1 && p.issues.isEmpty)
    let summary = try String(contentsOf: p.report, encoding: .utf8)
    precondition(summary.contains("*.docx") && !summary.contains("Old.docx"))
    paused = true
    try touch("Ignored.docx")
    p.scan()
    while p.busy { RunLoop.current.run(until: Date().addingTimeInterval(0.01)) }
    paused = false
    p.previous = nil
    scan()
    precondition(
      !p.model.recent.contains { $0.file == "Ignored.docx" } && p.model.learned.count == 1)
    print("PASS · background scan, initial baseline, report, pause and persistence")
  }
  try verifyBatch()
  try verifyScanner()
#endif
