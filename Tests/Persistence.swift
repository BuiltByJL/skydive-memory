func testPersistence() throws {
 let root=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
 try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
 defer{try? FileManager.default.removeItem(at:root)}
 let state=root.appendingPathComponent("state")
 let live=root.appendingPathComponent("cue")
 let store=BrainStore(state,live)
 var m=Engine()
 for i in 0..<100 {
   m.tasks["a"]="v"+String(i)
   store.update(m)
 }
 store.cue(Cue(path:["A","B"],next:"A",reason:"",expires:12))
 store.flush()
 let decoded=try JSONDecoder().decode(Engine.self,from:Data(contentsOf:state))
 precondition(decoded.tasks["a"]=="v99" && store.saved==1)
 precondition(FileManager.default.fileExists(atPath:live.path))
 store.cue(nil)
 m.forget()
 store.update(m)
 store.flush()
 Thread.sleep(forTimeInterval:0.16)
 store.flush()
 let erased=try JSONDecoder().decode(Engine.self,from:Data(contentsOf:state))
 precondition(erased.tasks.isEmpty && !FileManager.default.fileExists(atPath:live.path))
 print("PASS · coalesced 100 rapid updates to one write, explicit flush, forget and cue invalidation")
}
try testPersistence()
