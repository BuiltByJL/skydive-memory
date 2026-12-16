import Dispatch

public func checkRouting(_ resolve: (String) -> String?) {
  let cases: [(String, String?)] = [
    ("Mortgage", "Mortgage"), ("Check my mortgage statement", "Mortgage"),
    ("MORTGAGE rate lock expires.", "Mortgage"), ("Update Mortgage, please!", "Mortgage"),
    ("Compare loan offers today", "Mortgage"), ("Is this a LOAN?", "Mortgage"),
    ("Start a refinance quote", "Mortgage"), ("ReFiNaNcE closing costs.", "Mortgage"),
    ("College", "College"), ("Apply to college soon", "College"),
    ("COLLEGE essay feedback", "College"), ("Open (College) checklist?", "College"),
    ("Open admissions portal", "College"), ("ADMISSIONS deadline!", "College"),
    ("Pay tuition balance", "College"), ("Check TuItIoN, then email.", "College"),
    ("Compare mortgage and college", nil), ("College or mortgage priority", nil),
    ("Use a loan for tuition", nil), ("Tuition and refinance budget", nil),
    ("Refinance before admissions", nil), ("LOAN and Admissions status", nil),
    ("College loan application", nil), ("Mortgage tuition escrow", nil),
    ("Review mortgagee clause", nil), ("Borrow a loaner car", nil),
    ("Preloan checklist notes", nil), ("Already refinanced last year", nil),
    ("Local colleges ranked", nil), ("Readmissions policy update", nil),
    ("General admission ticket", nil), ("Trust your intuition here", nil),
    ("Intuition about this loan", "Mortgage"), ("Loaner car for college move", "College"),
    ("Schedule dentist visit", nil), ("", nil), ("   ", nil),
  ]
  for (query, expected) in cases {
    let actual = resolve(query)
    precondition(
      actual == expected,
      "Expected \(String(describing: expected)) for \(query), got \(String(describing: actual))")
  }
  let queries: [(String, String?)] = (0..<1000).map { i in
    let base = cases[i % cases.count]
    return (base.0.isEmpty ? "note \(i)" : "\(base.0) \(i)", base.1)
  }
  let start = DispatchTime.now().uptimeNanoseconds
  var matched = 0
  for (query, expected) in queries {
    let actual = resolve(query)
    precondition(actual == expected, "Benchmark mismatch for \(query)")
    if actual != nil { matched += 1 }
  }
  let end = DispatchTime.now().uptimeNanoseconds
  let elapsedNs = end >= start ? end - start : 0
  precondition(matched > 0, "Expected non-empty benchmark matches")
  print("Routing 1,000 queries in \(elapsedNs / 1_000_000) ms")
}
