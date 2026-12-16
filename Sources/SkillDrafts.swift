import CryptoKit
import Foundation

/// Only fixed menu labels can enter the discovery model.
/// A discarded title is a boundary, even when it looks like harmless text.
enum SkillMenu {
  static let supported: [String: (String, Set<String>)] = [
    "com.apple.TextEdit": (
      "TextEdit",
      [
        "New", "Open…", "Make Plain Text", "Make Rich Text", "Bold", "Italic", "Underline",
        "Show Fonts", "Show Ruler", "Hide Ruler", "Align Left", "Center", "Align Right", "Save…",
        "Save", "Find…",
      ]
    ),
    "com.apple.Preview": (
      "Preview",
      [
        "Open…", "Thumbnails", "Contact Sheet", "Zoom In", "Zoom Out", "Actual Size", "Single Page",
        "Two Pages", "Continuous Scroll", "Show Markup Toolbar", "Hide Markup Toolbar",
        "Rotate Left",
        "Rotate Right",
      ]
    ),
    "com.apple.Notes": (
      "Notes",
      [
        "New Note", "New Folder", "Title", "Heading", "Subheading", "Body", "Checklist",
        "Bulleted List", "Numbered List", "Insert Table", "Bold", "Italic", "Underline", "Find…",
      ]
    ),
  ]
  static func sanitized(_ id: String, _ title: String) -> String? {
    guard let (app, labels) = supported[id], labels.contains(title) else { return nil }
    return app + " • " + title
  }

  static let labels = Set(
    supported.values.flatMap { app, names in
      names.map { app + " • " + $0 }
    })
}

struct SkillDraftStore {
  let directory: URL
  private let files = FileManager.default
  static let example = "example-textedit"

  init(root: URL) { directory = root.appendingPathComponent("Skill Drafts", isDirectory: true) }

  private func matches(_ url: URL, _ kind: FileAttributeType) -> Bool {
    (try? files.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType) == kind
  }

  // Include drafts from previous versions of the Lab. Never follow a symlink.
  func valid(_ folder: URL) -> Bool {
    let name = folder.lastPathComponent
    let prefix = "discovery-"
    let suffix = name.dropFirst(prefix.count)
    guard
      name == Self.example
        || (name.hasPrefix(prefix) && suffix.count == 16 && suffix.allSatisfy({ $0.isHexDigit })),
      folder.deletingLastPathComponent().standardizedFileURL.path
        == directory.standardizedFileURL.path,
      matches(directory, .typeDirectory), matches(folder, .typeDirectory)
    else { return false }
    return matches(folder.appendingPathComponent("SKILL.md"), .typeRegular)
  }

  func folders() -> [URL] {
    guard matches(directory, .typeDirectory),
      let children = try? files.contentsOfDirectory(
        at: directory, includingPropertiesForKeys: [.contentModificationDateKey],
        options: [.skipsHiddenFiles])
    else { return [] }
    return children.filter(valid).map { folder in
      let date = try? folder.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
      return (folder, date ?? .distantPast)
    }.sorted { $0.1 > $1.1 }.map { $0.0 }
  }

  func read(_ folder: URL) throws -> String {
    let url = folder.appendingPathComponent("SKILL.md")
    guard valid(folder) else { throw CocoaError(.fileReadNoSuchFile) }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let data = try handle.read(upToCount: 65537) ?? Data()
    guard data.count <= 65536 else { throw CocoaError(.fileReadTooLarge) }
    guard let text = String(data: data, encoding: .utf8) else {
      throw CocoaError(.fileReadInapplicableStringEncoding)
    }
    return text
  }

  func save(_ steps: [String], example: Bool) throws -> URL {
    guard (3...8).contains(steps.count), steps.allSatisfy(SkillMenu.labels.contains) else {
      throw CocoaError(.fileWriteInvalidFileName)
    }
    // Preserve stable Lab identifiers so an existing reviewed draft is never overwritten.
    let hash = SHA256.hash(data: Data(steps.joined(separator: "\n").utf8))
    let name =
      example
      ? Self.example : "discovery-" + hash.prefix(8).map { String(format: "%02x", $0) }.joined()
    let folder = directory.appendingPathComponent(name, isDirectory: true)
    let file = folder.appendingPathComponent("SKILL.md")
    if valid(folder) { return folder }

    try files.createDirectory(
      at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    guard matches(directory, .typeDirectory) else { throw CocoaError(.fileWriteNoPermission) }
    if !matches(folder, .typeDirectory) {
      try files.createDirectory(
        at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    }
    guard matches(folder, .typeDirectory) else { throw CocoaError(.fileWriteNoPermission) }
    let preview = steps.prefix(3).joined(separator: " → ") + (steps.count > 3 ? " …" : "")
    let sequence = steps.enumerated().map { "\($0.offset + 1). `\($0.element)`" }.joined(
      separator: "\n")
    let origin =
      example
      ? "Local example from two simulated runs."
      : "Observed at least twice in the selected app menus."
    let text = """
      ---
      name: \(name)
      description: "Use when the user requests a routine matching \(preview)"
      ---

      # \(example ? "TextEdit example" : "Resume the menu routine")

      \(origin) The steps may be incomplete. They record only menu choices. Use the current request to determine the target, content and intended outcome.

      ## Menu order

      \(sequence)

      ## Verify the result

      Match the active app and target to the first unfinished step. Check for existing work before repeating an action. Perform only actions the user authorized. If a control or the current state differs, reassess before proceeding. Check the outcome against the user's goal and report any unfinished step.

      """
    try Data(text.utf8).write(to: file, options: .withoutOverwriting)
    try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    return folder
  }
}

/// Confine each session to its serial reader. The demo owns a separate instance.
struct SkillPipeline {
  let store: SkillDraftStore
  let example: Bool
  private var discovery = SkillDiscovery()
  private var issued = Set<[String]>()

  init(store: SkillDraftStore, example: Bool = false) {
    self.store = store
    self.example = example
  }

  mutating func boundary() { discovery.boundary() }

  mutating func receive(app: String, title: String, at time: Double) throws -> URL? {
    guard let label = SkillMenu.sanitized(app, title) else {
      boundary()
      return nil
    }
    discovery.record(label, at: time)
    // Only the longest new routine ending at this action needs a draft.
    guard
      let candidate = discovery.candidates().first(where: {
        $0.last == label && !issued.contains($0)
      })
    else { return nil }
    let folder = try store.save(candidate, example: example)
    if issued.count >= 512, let old = issued.first { issued.remove(old) }
    issued.insert(candidate)
    return folder
  }

  static func demonstration(in store: SkillDraftStore) throws -> URL {
    var demo = SkillPipeline(store: store, example: true)
    var draft: URL?
    for round in 0..<2 {
      for (index, title) in ["New", "Make Plain Text", "Find…"].enumerated() {
        draft = try demo.receive(
          app: "com.apple.TextEdit", title: title, at: Double(round * 10 + index))
      }
      demo.boundary()
    }
    guard let result = draft else { throw CocoaError(.fileWriteUnknown) }
    return result
  }
}
