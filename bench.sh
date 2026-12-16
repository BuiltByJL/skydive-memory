#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat Sources/Routes.swift Sources/Engine.swift > "$tmp/main.swift"
cat >>"$tmp/main.swift" <<'SWIFT'
func test(_ fast:Bool)throws{
 let folder=URL(fileURLWithPath:CommandLine.arguments[1])
 let state=folder.appendingPathComponent("state")
 let store=BrainStore(state,folder.appendingPathComponent("live"))
 var m=Engine()
 m.apps=["t":"TextEdit","p":"Preview"]
 var times=[Double]()
 for i in 0..<1000 {
   let before=m.routes.revision
   let start=DispatchTime.now().uptimeNanoseconds
   m.observe(i%2==0 ? "t":"p",at:Double(i))
   if fast {
     if m.routes.revision != before {store.update(m)}
   } else {try JSONEncoder().encode(m).write(to:state,options:.atomic)}
   times.append(Double(DispatchTime.now().uptimeNanoseconds-start)/1e3)
   if i%2==0 {store.flush()}
 }
 store.flush()
 let data=try JSONDecoder().decode(Engine.self,from:Data(contentsOf:state))
 precondition(data.routes.catalog()==m.routes.catalog())
 times.sort()
 print(fast ? "optimized":"baseline","main µs median",times[499],"p95",times[949],"writes",fast ? store.saved : 1000)
}
try test(false)
try test(true)
SWIFT
swiftc -O "$tmp/main.swift" -o "$tmp/test"
"$tmp/test" "$tmp"
