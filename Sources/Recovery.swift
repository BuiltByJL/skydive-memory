import Foundation

enum BrainRecovery {
  private enum UnsafeState: LocalizedError {
    case unexpectedFile
    case changed
    var errorDescription: String? {
      switch self {
      case .unexpectedFile: return "Expected a regular memory file. Check learning.json before reopening Skycall."
      case .changed: return "Memory changed while the recovery dialog was open. Reopen Skycall to load it again."
      }
    }
  }

  // Never conflate a permission failure with a missing file. Directories, links and
  // other special files are left alone, even when the link target is missing.
  static func load(_ url: URL, confirm: (String, URL) -> Bool) throws -> Engine? {
    let files = FileManager.default
    let attrs: [FileAttributeKey: Any]
    do {
      attrs = try files.attributesOfItem(atPath: url.path)
    } catch CocoaError.fileReadNoSuchFile {
      return Engine()
    }
    guard attrs[.type] as? FileAttributeType == .typeRegular else { throw UnsafeState.unexpectedFile }
    do {
      return try JSONDecoder().decode(Engine.self, from: Data(contentsOf: url))
    } catch {
      let backup = url.deletingLastPathComponent()
        .appendingPathComponent("learning-backup-\(UUID().uuidString).json")
      guard confirm(error.localizedDescription, backup) else { return nil }
      let current = try files.attributesOfItem(atPath: url.path)
      for key: FileAttributeKey in [.type, .systemFileNumber, .size, .modificationDate] {
        guard let old = attrs[key] as? NSObject, old.isEqual(current[key]) else {
          throw UnsafeState.changed
        }
      }
      // Rename in the same private folder. No read permission on the old file
      // is needed, and a pre-existing backup will not be overwritten.
      let fresh = Engine()
      let encoded = try JSONEncoder().encode(fresh)
      try files.moveItem(at: url, to: backup)
      do {
        try encoded.write(to: url, options: .withoutOverwriting)
      } catch {
        throw NSError(domain: "BrainRecovery", code: 1, userInfo: [
          NSLocalizedDescriptionKey:
            "Couldn’t create new memory. Your original is at \(backup.path). \(error.localizedDescription)"
        ])
      }
      return fresh
    }
  }
}
