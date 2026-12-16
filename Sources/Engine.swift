import Foundation

struct Cue: Codable {
  var path: [String]
  var next: String
  var reason: String
  var task: String?
  var expires: Double
}
struct Engine: Codable {
  var apps = [String: String]()
  var routes = Routes()
  var paused = false
  var show = true
  var ignored = [[String]]()
  var tasks = [String: String]()
  var recent = [String]()
  var last = 0.0
  var recovery = [String]()
  var recoverUntil = 0.0
  enum CodingKeys: String, CodingKey { case apps, routes, paused, show, ignored, tasks }
  mutating func clear() {
    routes.boundary()
    recent = []
    last = 0
    recovery = []
    recoverUntil = 0
  }
  mutating func forget() {
    clear()
    routes = Routes()
    ignored = []
    tasks = [:]
  }
  mutating func observe(_ id: String, at t: Double) {
    if paused {
      clear()
      return
    }
    if last > 0 && t - last >= 300 || t < last { clear() }
    guard let name = apps[id] else {
      let saved = recent
      let old = recovery
      let expiry = recoverUntil
      clear()
      if saved.count >= 2 {
        recovery = saved
        recoverUntil = t + 180
      } else if t < expiry {
        recovery = old
        recoverUntil = expiry
      }
      return
    }
    if recent.last == name { return }
    if let previous = recent.last {
      recent = [previous, name]
    } else {
      recent = [name]
    }
    last = t
    routes.visit(name, at: t)
  }
  func cue(at t: Double) -> Cue? {
    guard !paused && show && recent.count == 2 && t >= last && t < last + 90,
      let name = routes.suggestion(now: t), apps.values.contains(name),
      !ignored.contains(recent + [name])
    else { return nil }
    return Cue(
      path: recent, next: name, reason: routes.evidence(now: t),
      task: tasks[(recent + [name]).joined(separator: "\u{1f}")], expires: last + 90)
  }
}

// Calls originate on the main queue. Only the serial worker touches pending
// state or disk, and its scheduled flush cannot be starved by new updates.
final class BrainStore {
  private let queue = DispatchQueue(label:"brain.persist",qos:.utility)
  private let stateURL:URL, liveURL:URL
  private var pending:Engine?
  private var scheduled=false
  private(set) var saved=0
  var failed:((String)->Void)?
  init(_ state:URL,_ live:URL){stateURL=state;liveURL=live}
  private func write<T: Encodable>(_ value:T,to url:URL) {
    do { try JSONEncoder().encode(value).write(to:url,options:.atomic) }
    catch {
      let message=error.localizedDescription
      DispatchQueue.main.async {self.failed?(message)}
    }
  }
  private func commit(){
    if let model=pending {
      pending=nil
      write(model,to:stateURL)
      saved+=1
    }
  }
  func update(_ model:Engine){
    queue.async {
      self.pending=model
      guard !self.scheduled else{return}
      self.scheduled=true
      self.queue.asyncAfter(deadline:.now()+0.12){
        self.scheduled=false
        self.commit()
      }
    }
  }
  func cue(_ value:Cue?){
    queue.async {
      if let v=value {self.write(v,to:self.liveURL)}
      else { try? FileManager.default.removeItem(at:self.liveURL) }
    }
  }
  func flush(){queue.sync{commit()}}
}
