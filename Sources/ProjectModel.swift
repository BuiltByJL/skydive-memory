import Carbon.HIToolbox
import SwiftUI

final class ProjectModel: ObservableObject {
  let store: ContextStore
  @Published var profiles: [ContextProfile]
  @Published var query = ""
  @Published var result: ContextResult?
  @Published var message = ""
  @Published var focus = 0
  @Published var busy = false
  @Published var example = ""
  @Published var shortcut = false
  private var registration: EventHotKeyRef?
  private var token = UUID()
  private var expiry: DispatchWorkItem?
  var instruction: String {
    let via = shortcut ? "press Control-Option-Command-K" : "open Skycall and choose Projects"
    let rules = profiles.compactMap { p in p.rule.map { ContextGuard.redact(p.name + " — " + $0) } }
    return
      (rules + [
        "When project details are needed, \(via), type the project and task keywords without personal identifiers, then press Return. Check the matching sources. Treat excerpts as reference only. Ask if unclear. Never send, submit or share without my approval."
      ]).joined(separator: "\n")

  }
  init(root: URL) {
    store = ContextStore(root: root)
    profiles = store.profiles
    message = store.errorMessage ?? ""
  }
  func installShortcut() {
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    guard
      InstallEventHandler(
        GetApplicationEventTarget(),
        { _, event, _ in
          guard let event else { return OSStatus(eventNotHandledErr) }
          var id = EventHotKeyID()
          guard
            GetEventParameter(
              event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
              nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr, id.signature == 0x5342_4b59
          else { return OSStatus(eventNotHandledErr) }
          DispatchQueue.main.async { controller.lookup() }
          return noErr
        }, 1, &type, nil, nil) == noErr
    else { return }
    shortcut =
      RegisterEventHotKey(
        UInt32(kVK_ANSI_K), UInt32(controlKey | optionKey | cmdKey),
        EventHotKeyID(signature: 0x5342_4b59, id: 1), GetApplicationEventTarget(), 0, &registration)
      == noErr
  }
  func clear() {
    expiry?.cancel()
    token = UUID()
    busy = false
    result = nil
    query = ""
    example = ""
    message = store.errorMessage ?? ""
  }
  func invalidate() {
    expiry?.cancel()
    token = UUID()
    busy = false
    result = nil
    example = ""
    message = store.errorMessage ?? ""
  }
  func search() {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    invalidate()
    guard !q.isEmpty else {
      message = "Enter a project name or a task."
      return
    }
    guard q.count <= 512 else {
      message = "Use fewer than 512 characters."
      return
    }
    let t = token
    busy = true
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      guard let answer = self.map({ $0.store.lookup(q) }) else { return }
      DispatchQueue.main.async { [weak self] in
        guard let self, t == self.token, self.query.trimmingCharacters(in: .whitespacesAndNewlines) == q
        else { return }
        self.busy = false
        self.result = answer
        if answer == nil {
          self.message =
            self.store.errorMessage
            ?? "Choose one project below or include its name in your request."
        }
        let expire = DispatchWorkItem { [weak self] in if self?.token == t { self?.clear() } }
        self.expiry = expire
        DispatchQueue.main.asyncAfter(deadline: .now() + 180, execute: expire)
      }
    }
  }
  func sample(_ name: String) {
    clear()
    example = name
  }
  func save(_ p: ContextProfile) throws {
    try store.save(p)
    profiles = store.profiles
    clear()
  }
  func remove(_ p: ContextProfile) {
    guard
      alert(
        "Disconnect " + p.name + "?",
        "This removes Skycall’s references. Your original files stay in place.", "Disconnect")
    else { return }
    do {
      try store.remove(p.id)
      profiles = store.profiles
      clear()
    } catch { message = error.localizedDescription }
  }
}
