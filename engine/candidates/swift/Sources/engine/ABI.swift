typealias Bytes = UnsafeMutablePointer<UInt8>
@_expose(wasm, "silicon_abi") @_cdecl("silicon_abi") public func abi() -> UInt32 { 1 }
@_expose(wasm, "silicon_reserve") @_cdecl("silicon_reserve") public func reserve(_ n: Int) -> UnsafeMutablePointer<UInt8> { let p = Bytes.allocate(capacity: max(n, 1)); p.initialize(repeating: 0, count: n); return p }
@_expose(wasm, "silicon_release") @_cdecl("silicon_release") public func release(_ p: UnsafeMutablePointer<UInt8>?, _ n: Int) { p?.update(repeating: 0, count: n); p?.deallocate() }
@_expose(wasm, "silicon_release_answer") @_cdecl("silicon_release_answer") public func releaseAnswer(_ p: UnsafeMutablePointer<UInt8>?) { if let p { release(p, 4 + Int(p[0]) + Int(p[1]) << 8 + Int(p[2]) << 16) } }
func frame(_ t: Text) -> Bytes { let p = Bytes.allocate(capacity: t.count + 4); for i in 0..<4 { p[i] = UInt8(truncatingIfNeeded: t.count >> (8 * i)) }; t.withUnsafeBufferPointer { b in if let s = b.baseAddress { (p + 4).initialize(from: s, count: b.count) } }; return p }
func answer(_ p: UnsafePointer<UInt8>, _ n: Int, _ work: (UnsafeBufferPointer<UInt8>) throws(Fault) -> Text) -> Bytes {
  do throws(Fault) { if n > 1 << 20 { throw .exhaustedMemory }; let t = try work(UnsafeBufferPointer(start: p, count: n)); if t.count > 1 << 20 { throw .exhaustedMemory }; return frame(t) }
  catch { var w = Writer(); w.raw("{\"cause\":\""); w.raw(error.name); w.raw("\",\"result\":\"fault\"}"); return frame(w.o) }
}
@_expose(wasm, "silicon_describe") @_cdecl("silicon_describe") public func describeC() -> UnsafeMutablePointer<UInt8> { frame(bytes("{\"abiMajor\":1,\"engineBuild\":\"swift-1.0.0\",\"features\":[],\"limits\":{\"inputBytes\":1048576,\"outputBytes\":1048576},\"ruleVersions\":[1],\"stateVersions\":[1]}")) }
@_expose(wasm, "silicon_evaluate") @_cdecl("silicon_evaluate") public func evaluateC(_ p: UnsafePointer<UInt8>, _ n: Int) -> UnsafeMutablePointer<UInt8> { answer(p, n, evaluate) }
@_expose(wasm, "silicon_quote") @_cdecl("silicon_quote") public func quoteC(_ p: UnsafePointer<UInt8>, _ n: Int) -> UnsafeMutablePointer<UInt8> { answer(p, n, quote) }
