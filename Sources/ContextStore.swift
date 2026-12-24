import Darwin
import Foundation

struct ContextProfile: Codable, Identifiable, Equatable {
  var id = UUID()
  var name: String
  var aliases: [String] = []
  var files: [String] = []
  var folders: [String] = []
  var rule: String? = nil
}
struct ContextExcerpt: Equatable {
  let filename: String
  let text: String
  let path: String
}
struct ContextResult {
  let profile: ContextProfile
  let excerpts: [ContextExcerpt]
  let filenames: [String]
  let warnings: [String]
  var summary: String {
    var lines = [profile.name]
    if !excerpts.isEmpty {
      lines.append("Reference excerpts only. Check against your request before using.")
      lines += excerpts.map { "• \($0.filename) — \($0.text)" }
    }
    if !filenames.isEmpty { lines.append("Files · " + filenames.joined(separator: ", ")) }
    return (lines + warnings).joined(separator: "\n")
  }
}
private struct ContextError: LocalizedError {
  var errorDescription: String?
  init(_ message: String) { errorDescription = message }
}
final class ContextStore {
  private let lock = NSLock()
  private var records = [ContextProfile]()
  private var failure: String?
  private let root: URL
  private var config: URL { root.appendingPathComponent("context-profiles.json") }
  var profiles: [ContextProfile] { lock.withLock { records } }
  var errorMessage: String? { lock.withLock { failure } }
  private struct Row {
    let value: String
    let tokens: Set<String>
    let priority: Int
    init(_ value: String, _ priority: Int = 0) {
      self.value = value
      self.priority = priority
      tokens = Set(ContextStore.words(value))
    }
  }
  private var cache = [String: (String, [Row])]()
  private var active: UUID?
  private static let invalid = ContextError("Choose readable local files or folders without links.")
  private static let damaged = ContextError(
    "Cannot read saved projects. Check context-profiles.json. No data was replaced.")
  init(root: URL) {
    self.root = root
    refresh()
  }
  private static func words(_ s: String) -> [String] {
    s.folding(
      options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")
    ).split { !$0.isLetter && !$0.isNumber }.map(String.init)
  }
  private static func clean(_ s: String, _ limit: Int) -> Bool {
    !s.isEmpty && s.utf8.count <= limit
      && s.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
  }
  private static func checked(_ input: ContextProfile) throws -> ContextProfile {
    var p = input
    p.name = input.name.trimmingCharacters(in: .whitespacesAndNewlines)
    p.aliases = input.aliases.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter {
      !$0.isEmpty
    }
    if let rule = p.rule {
      let text = rule.trimmingCharacters(in: .whitespacesAndNewlines)
      guard text.isEmpty || (text.count <= 220 && clean(text, 880)) else {
        throw ContextError("Keep the setup rule to one line of 220 characters or fewer.")
      }
      p.rule = text.isEmpty ? nil : text
    }
    guard p.aliases.count <= 16,
      ([p.name] + p.aliases).allSatisfy({ clean($0, 120) && !words($0).isEmpty })
    else { throw ContextError("Enter a project name and up to 16 short aliases.") }
    guard p.files.count <= 8, p.folders.count <= 4 else {
      throw ContextError("Choose up to 8 instruction files and 4 folders per project.")
    }
    for path in p.files + p.folders {
      guard !path.split(separator: "/").contains(where: { $0.hasPrefix(".") }) else {
        throw ContextError(
          "Skycall does not read hidden folders or files (names that start with a dot, such as .claude or .codex). Keep a copy of the guide in a normal folder."
        )
      }
      guard clean(path, 1024), path.hasPrefix("/"), !path.split(separator: "/").isEmpty,
        !path.hasPrefix("/Volumes/"), !path.hasPrefix("/net/")
      else { throw invalid }
    }
    guard
      p.files.allSatisfy({ ["md", "txt"].contains(($0 as NSString).pathExtension.lowercased()) })
    else { throw ContextError("Choose Markdown or plain text instruction files.") }
    return p
  }
  private static func opened<T>(
    _ path: String, directory: Bool = false, _ body: (Int32, stat) throws -> T
  ) throws -> T {
    let canonical = path.hasPrefix("/var/") || path.hasPrefix("/tmp/") ? "/private" + path : path
    let fd = open(
      canonical, O_RDONLY | O_NONBLOCK | O_NOFOLLOW_ANY | O_CLOEXEC | (directory ? O_DIRECTORY : 0))
    guard fd >= 0 else { throw invalid }
    defer { close(fd) }
    var info = stat()
    var fs = statfs()
    guard fstat(fd, &info) == 0, fstatfs(fd, &fs) == 0, fs.f_flags & UInt32(MNT_LOCAL) != 0,
      info.st_flags & UInt32(SF_DATALESS) == 0,
      info.st_mode & S_IFMT == (directory ? S_IFDIR : S_IFREG), directory || info.st_nlink == 1
    else { throw invalid }
    return try body(fd, info)
  }
  private static func read(_ fd: Int32, _ info: stat, limit: Int) throws -> Data {
    guard info.st_size > 0, info.st_size <= limit else { throw invalid }
    let data = try FileHandle(fileDescriptor: fd, closeOnDealloc: false).read(upToCount: limit + 1)
    guard let data, data.count == info.st_size else { throw invalid }
    return data
  }
  func refresh() {
    lock.withLock {
      records = []
      cache.removeAll()
      failure = nil
      var st = stat()
      if lstat(config.path, &st) != 0 && errno == ENOENT { return }
      do {
        let list = try Self.opened(config.path) { fd, info in
          try JSONDecoder().decode(
            [ContextProfile].self, from: Self.read(fd, info, limit: 1_048_576))
        }
        guard list.count <= 64, Set(list.map(\.id)).count == list.count else { throw Self.damaged }
        records = try list.map(Self.checked)
      } catch { failure = Self.damaged.localizedDescription }
    }
  }
  private func commit(_ list: [ContextProfile]) throws {
    guard failure == nil else { throw Self.damaged }
    let data = try JSONEncoder().encode(list)
    guard list.count <= 64, data.count <= 1_048_576 else {
      throw ContextError("Project storage is full.")
    }
    try FileManager.default.createDirectory(
      at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    try Self.opened(root.path, directory: true) { fd, _ in
      let tmp = ".profiles-" + UUID().uuidString
      let out = openat(fd, tmp, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
      guard out >= 0 else { throw Self.invalid }
      defer {
        close(out)
        unlinkat(fd, tmp, 0)
      }
      try FileHandle(fileDescriptor: out, closeOnDealloc: false).write(contentsOf: data)
      guard renameat(fd, tmp, fd, config.lastPathComponent) == 0 else { throw Self.invalid }
    }
    records = list
    cache.removeAll()
  }
  func save(_ profile: ContextProfile) throws {
    try lock.withLock {
      let p = try Self.checked(profile)
      var list = records
      if let i = list.firstIndex(where: { $0.id == p.id }) { list[i] = p } else { list.append(p) }
      try commit(list)
    }
  }
  func remove(_ id: UUID) throws {
    try lock.withLock { try commit(records.filter { $0.id != id }) }
  }
  private func matched(_ request: String) -> ContextProfile? {
    guard request.utf8.count <= 8192 else { return nil }
    let phrase = " " + Self.words(request).joined(separator: " ") + " "
    let hits = records.filter { p in
      ([p.name] + p.aliases).contains {
        phrase.contains(" " + Self.words($0).joined(separator: " ") + " ")
      }
    }
    return hits.count == 1 ? hits.first : nil
  }
  func match(_ request: String) -> ContextProfile? { lock.withLock { matched(request) } }

  private static func fileRows(_ fd: Int32, _ info: stat) throws -> [Row] {
    let bytes = try read(fd, info, limit: 131072)
    guard !bytes.contains(0), let text = String(data: bytes, encoding: .utf8) else { throw invalid }
    var rows = [Row]()
    for line in text.split(whereSeparator: \.isNewline).prefix(1024) {
      let value = line.prefix(512).split(whereSeparator: \.isWhitespace).joined(separator: " ")
      guard clean(value, 2048) else { continue }
      let row = Row(value, value.hasPrefix("#") ? 0 : 1)
      if !row.tokens.isEmpty { rows.append(row) }
    }
    return rows
  }
  private static func folderRows(_ fd: Int32) throws -> [Row] {
    let copy = dup(fd)
    guard copy >= 0 else { throw invalid }
    guard let dir = fdopendir(copy) else {
      close(copy)
      throw invalid
    }
    defer { closedir(dir) }
    var rows = [Row]()
    for _ in 0..<256 {
      guard let entry = readdir(dir) else { break }
      let name = withUnsafeBytes(of: entry.pointee.d_name) {
        String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
      }
      guard !name.hasPrefix("."), clean(name, 200),
        !["key", "pem", "p12", "pfx", "env"].contains((name as NSString).pathExtension.lowercased())
      else { continue }
      var info = stat()
      guard fstatat(fd, name, &info, AT_SYMLINK_NOFOLLOW) == 0, info.st_mode & S_IFMT == S_IFREG,
        info.st_nlink == 1
      else { continue }
      rows.append(Row(name))
    }
    return rows.sorted { $0.value < $1.value }
  }
  private func index(_ path: String, directory: Bool) throws -> [Row] {
    try Self.opened(path, directory: directory) { fd, info in
      let stamp =
        "\(info.st_dev)-\(info.st_ino)-\(info.st_size)-\(info.st_ctimespec.tv_sec)-\(info.st_ctimespec.tv_nsec)"
      let key = (directory ? "d" : "f") + path
      if let hit = cache[key], hit.0 == stamp { return hit.1 }
      let rows = try directory ? Self.folderRows(fd) : Self.fileRows(fd, info)
      cache[key] = (stamp, rows)
      return rows
    }
  }
  func lookup(_ request: String) -> ContextResult? {
    lock.withLock {
      guard let p = matched(request) else { return nil }
      if active != p.id {
        cache.removeAll()
        active = p.id
      }
      let noise = Set([
        "the", "a", "an", "of", "and", "to", "in", "for", "on", "at", "please", "my", "with",
        "project", "this", "do", "what", "is", "my", "i", "some", "from", "me", "it", "go", "how",
        "you", "can", "could", "would", "that", "should", "need", "use", "using", "find", "show",
        "give", "your", "about", "into", "our", "run", "which", "are", "get", "want", "where",
      ])
      let query = Set(Self.words(request)).subtracting(noise).subtracting(Self.words(p.name))
      var warnings = [String]()
      var snippets = [(Int, ContextExcerpt)]()
      var names = [(Int, String)]()
      func score(_ row: Row) -> Int { row.tokens.intersection(query).count * 10 + row.priority }
      for path in p.files {
        let name = (path as NSString).lastPathComponent
        do {
          let rows = try index(path, directory: false)
          guard let first = rows.first(where: { $0.priority > 0 }) ?? rows.first else {
            throw Self.invalid
          }
          names.append((score(Row(name, 1)), name))
          for row in rows {
            let rank = score(row)
            if rank > 1 || (snippets.isEmpty && row.value == first.value) {
              let text = String(row.value.prefix(260)) + (row.value.count > 260 ? "…" : "")
              snippets.append((rank, ContextExcerpt(filename: name, text: text, path: path)))
            }
          }
        } catch {
          warnings.append(
            "Skipped \(name). Check local access, UTF-8 encoding and the 128 KiB limit.")
        }
      }
      for path in p.folders {
        do { names += try index(path, directory: true).map { (score($0), $0.value) } } catch {
          warnings.append("Skipped folder \((path as NSString).lastPathComponent).")
        }
      }
      var seen = Set<String>()
      let files = names.sorted { $0.0 > $1.0 }.compactMap {
        seen.insert($0.1).inserted ? $0.1 : nil
      }
      let hits = snippets.filter { $0.0 > 1 }
      let excerpts = (hits.isEmpty ? snippets : hits).sorted { $0.0 > $1.0 }.prefix(4).map { $0.1 }
      return ContextResult(
        profile: p, excerpts: excerpts, filenames: Array(files.prefix(8)), warnings: warnings)
    }
  }
}
