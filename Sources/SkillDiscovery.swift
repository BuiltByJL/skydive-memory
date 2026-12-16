import Foundation

/// Mine contiguous action sequences from approved, sanitized labels.
/// Call boundary() on pause, project change, or an unobserved/private step.
/// Storage includes short patterns seen just once, but no times or active cursor.
struct SkillDiscovery {
  private struct Entry {
    var steps: [String]
    var count: Int
  }
  private var entries: [Entry] = []
  private static let limit = 512
  private var tail: [String] = []
  private var lastTime: Double?
  private var position = 0
  private var lastEnd: [[String]: Int] = [:]

  init() {}

  mutating func boundary() {
    tail.removeAll()
    lastTime = nil
    position = 0
    lastEnd.removeAll()
  }

  mutating func record(_ action: String, at time: Double) {
    guard time.isFinite, action.utf8.count <= 256,
      !action.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      action.rangeOfCharacter(from: .controlCharacters) == nil
    else {
      boundary()
      return
    }
    if let last = lastTime, time < last || time - last >= 300 { boundary() }
    lastTime = time
    position += 1
    tail.append(action)
    if tail.count > 8 { tail.removeFirst() }
    lastEnd = lastEnd.filter { position - $0.value < 8 }
    guard tail.count >= 3 else { return }
    for n in 3...tail.count {
      let steps = Array(tail.suffix(n))
      // Earliest finishing match is optimal for disjoint equal-length spans.
      if let end = lastEnd[steps], position - end < n { continue }
      lastEnd[steps] = position
      var entry = Entry(steps: steps, count: 1)
      if let i = entries.firstIndex(where: { $0.steps == steps }) {
        entry.count = min(entries.remove(at: i).count + 1, 9999)
      }
      entries.append(entry)
    }
    if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
  }

  private static func contains(_ longer: [String], _ shorter: [String]) -> Bool {
    guard longer.count >= shorter.count else { return false }
    return (0...(longer.count - shorter.count)).contains {
      longer[$0..<($0 + shorter.count)].elementsEqual(shorter)
    }
  }

  func candidates() -> [[String]] {
    let repeated = entries.filter { $0.count >= 2 }
    let counts = Dictionary(repeated.map { ($0.steps, $0.count) }, uniquingKeysWith: max)
    let ranked = repeated.filter { entry in
      let s = entry.steps
      guard entry.count >= 2, (3...8).contains(s.count), Set(s).count > 1 else { return false }
      // Ignore a loop repeated inside a longer window, e.g. ABCABC or ABCABCA.
      return !(1..<s.count).contains { period in
        guard s.dropFirst(period).elementsEqual(s.dropLast(period)) else { return false }
        return period * 2 <= s.count || (counts[Array(s.prefix(period))] ?? 0) > entry.count
      }
    }.sorted {
      if $0.steps.count != $1.steps.count { return $0.steps.count > $1.steps.count }
      if $0.count != $1.count { return $0.count > $1.count }
      return $0.steps.lexicographicallyPrecedes($1.steps)
    }
    var result = [[String]]()
    for entry in ranked {
      let s = entry.steps
      if result.contains(where: { longer in
        Self.contains(longer, s) || (longer.count == s.count && Self.contains(longer + longer, s))
      }) {
        continue
      }
      result.append(s)
    }
    return result
  }
}
