import Foundation

/// Snapshot the previous label so an open review cannot overwrite a newer edit.
struct ApprovedRoutine: Identifiable, Equatable {
  let steps: [String]
  let label: String?
  let available: Bool
  var id: String { steps.joined(separator: "\u{1f}") }
  var title: String { steps.joined(separator: " → ") + (available ? "" : " (inactive)") }

  static func options(_ brain: Engine) -> [Self] {
    let learned = brain.routes.learnedSteps().filter { !brain.ignored.contains($0) }
    let extra = brain.tasks.keys.sorted().map { $0.components(separatedBy: "\u{1f}") }
      .filter { $0.count == 3 && !learned.contains($0) }
    return (learned + extra).map {
      Self(
        steps: $0, label: brain.tasks[$0.joined(separator: "\u{1f}")],
        available: learned.contains($0))
    }
  }
  static func valid(_ text: String) -> Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.count <= 42
      && text.utf8.count <= 256
      && text.rangeOfCharacter(from: CharacterSet.controlCharacters.union(.newlines)) == nil
  }
  static func update(_ brain: inout Engine, _ option: Self, _ label: String?) -> Bool {
    guard options(brain).contains(option) else { return false }
    if let label {
      guard option.available, valid(label) else { return false }
      brain.tasks[option.id] = label.trimmingCharacters(in: .whitespaces)
    } else {
      brain.tasks[option.id] = nil
    }
    return true
  }
}
