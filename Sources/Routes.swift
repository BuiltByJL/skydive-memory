import Foundation

/// Learns ordered triples of allowed app names only. Call boundary() whenever
/// observation pauses, an unapproved app appears, or the active project changes.
struct Routes: Codable {
  private struct Path: Codable {
    let first: String
    let second: String
    let third: String
    var count: Int

    var label: String { "\(first) → \(second) → \(third)" }
  }

  // Least recently seen first. Store neither visit times nor unfinished routes.
  private(set) var revision:UInt64=0
  private var paths: [Path] = []
  private var active: [String] = []
  private var last: Double?
  private static let gap: Double = 300
  private enum CodingKeys: String, CodingKey { case paths }

  init() {}

  mutating func boundary() {
    active.removeAll()
    last = nil
  }

  mutating func visit(_ app: String, at time: Double) {
    guard time.isFinite, !app.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      app.utf8.count <= 256, app.rangeOfCharacter(from: .controlCharacters) == nil
    else {
      boundary()
      return
    }
    if let t = last, time < t || time - t >= Self.gap {
      boundary()
    }
    last = time
    guard active.last != app else { return }

    // A repeated app often marks a restart. A B C A B C teaches A B C,
    // without teaching B C A or C A B as incidental transitions.
    // Returning to the immediately preceding source is a real lookup loop.
    // Keep its closing visit as the start of the next independent lookup.
    let returns = active.count >= 2 && active[active.count-2] == app
    if active.contains(app) && !returns { active.removeAll() }
    active.append(app)
    if active.count > 12 { active.removeFirst() }
    let n = active.count
    guard n >= 3 else { return }
    let a = active[n - 3]
    let b = active[n - 2]
    var route = Path(first: a, second: b, third: app, count: 1)
    if let i = paths.firstIndex(where: { $0.first == a && $0.second == b && $0.third == app }) {
      route.count = min(paths.remove(at: i).count + 1, 9999)
    }
    if returns { active = [app] }
    revision &+= 1
    paths.append(route)
    if paths.count > 128 { paths.removeFirst() }
  }

  private func learned(_ a: String, _ b: String) -> Path? {
    let matches = paths.filter { $0.first == a && $0.second == b }
    guard matches.count == 1, let p = matches.first, p.count >= 2 else { return nil }
    return p
  }

  private func prediction(_ now: Double) -> Path? {
    let n = active.count
    guard let t = last, now >= t, now - t < Self.gap, n >= 2,
      let p = learned(active[n - 2], active[n - 1]),
      p.third == p.first || !active.contains(p.third)
    else { return nil }
    return p
  }

  func suggestion(now: Double) -> String? {
    prediction(now)?.third
  }

  func evidence(now: Double) -> String {
    guard let p = prediction(now) else { return "No clear next app." }
    return "\(p.label) · observed \(p.count) times"
  }

  func learnedSteps() -> [[String]] {
    paths.reversed().compactMap { p in
      guard p.count >= 2, learned(p.first, p.second) != nil else { return nil }
      return [p.first, p.second, p.third]
    }
  }

  func catalog() -> [String] {
    paths.reversed().compactMap { p in
      guard p.count >= 2, learned(p.first, p.second) != nil else { return nil }
      return "\(p.label) · \(p.count)×"
    }
  }
}
