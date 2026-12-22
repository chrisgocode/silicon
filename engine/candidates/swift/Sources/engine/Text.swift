typealias Text = [UInt8]   // canonical JSON text between its quotes. Equal bytes mean equal values.
enum Fault: Error { case versionMismatch, malformed, numericLimit, invalidState, exhaustedMemory
  var name: StaticString { switch self { case .versionMismatch: "versionMismatch"; case .malformed: "malformed"; case .numericLimit: "numericLimit"; case .invalidState: "invalidState"; case .exhaustedMemory: "exhaustedMemory" } }
}
let maxInteger: UInt64 = (1 << 53) - 1
func bytes(_ s: StaticString) -> Text { Text(UnsafeBufferPointer(start: s.utf8Start, count: s.utf8CodeUnitCount)) }
func same(_ a: Text, _ s: StaticString) -> Bool {
  guard a.count == s.utf8CodeUnitCount else { return false }
  for i in 0..<a.count where a[i] != s.utf8Start[i] { return false }
  return true
}

/// Unsigned decimal big number, nine digits a limb, little-endian, no leading zero limbs.
struct Big: Equatable {
  static let base: UInt64 = 1_000_000_000
  var limbs: [UInt32] = []
  init() {}
  init(_ v: UInt64) { var v = v; while v > 0 { limbs.append(UInt32(v % Big.base)); v /= Big.base } }
  init(amount t: Text) throws(Fault) {
    guard t.count >= 1, t.count <= 256, t[0] != 48 || t.count == 1 else { throw .malformed }
    var end = t.count
    limbs.reserveCapacity(end / 9 + 2)
    while end > 0 { let start = max(0, end - 9); var v: UInt32 = 0
      for i in start..<end { guard t[i] >= 48, t[i] <= 57 else { throw .malformed }; v = v * 10 + UInt32(t[i] - 48) }
      limbs.append(v); end = start }
    if limbs == [0] { limbs = [] }
  }
  mutating func trim() { while limbs.last == 0 { limbs.removeLast() } }
  static func < (a: Big, b: Big) -> Bool {
    if a.limbs.count != b.limbs.count { return a.limbs.count < b.limbs.count }
    var i = a.limbs.count; while i > 0 { i -= 1; if a.limbs[i] != b.limbs[i] { return a.limbs[i] < b.limbs[i] } }
    return false
  }
  static func += (a: inout Big, b: Big) {
    var carry: UInt32 = 0, i = 0
    while i < b.limbs.count || carry > 0 {
      if i == a.limbs.count { a.limbs.append(0) }
      var v = a.limbs[i] + (i < b.limbs.count ? b.limbs[i] : 0) + carry
      if v >= 1_000_000_000 { v -= 1_000_000_000; carry = 1 } else { carry = 0 }
      a.limbs[i] = v; i += 1
    }
  }
  static func -= (a: inout Big, b: Big) { // a >= b
    var borrow: UInt32 = 0, i = 0
    while i < b.limbs.count || borrow > 0 {
      let take = (i < b.limbs.count ? b.limbs[i] : 0) + borrow
      if a.limbs[i] < take { a.limbs[i] += 1_000_000_000 - take; borrow = 1 } else { a.limbs[i] -= take; borrow = 0 }
      i += 1
    }
    a.trim()
  }
  static func * (a: Big, b: Big) -> Big {
    var r = Big(); if a.limbs.isEmpty || b.limbs.isEmpty { return r }
    r.limbs = [UInt32](repeating: 0, count: a.limbs.count + b.limbs.count)
    for i in 0..<b.limbs.count { var carry: UInt64 = 0; let m = UInt64(b.limbs[i])
      for j in 0..<a.limbs.count { let v = UInt64(a.limbs[j]) * m + UInt64(r.limbs[i + j]) + carry; r.limbs[i + j] = UInt32(v % base); carry = v / base }
      r.limbs[i + a.limbs.count] = UInt32(carry) }
    r.trim(); return r
  }
  static func * (a: Big, b: UInt64) -> Big { a * Big(b) }
  func divided(by d: UInt64) -> (Big, UInt64) { // d < 2^32
    var q = self, rest: UInt64 = 0, i = limbs.count
    while i > 0 { i -= 1; let v = rest * Big.base + UInt64(limbs[i]); q.limbs[i] = UInt32(v / d); rest = v % d }
    q.trim(); return (q, rest)
  }
  /// Only an estimate. Every use corrects it exactly.
  var double: Double { var r = 0.0, i = limbs.count; while i > 0 { i -= 1; r = r * 1e9 + Double(limbs[i]) }; return r }
  func write(_ o: inout Text) {
    guard let top = limbs.last else { o.append(48); return }
    writeInteger(UInt64(top), &o)
    var i = limbs.count - 1
    while i > 0 { i -= 1; var v = limbs[i], d: UInt32 = 100_000_000; while d > 0 { o.append(UInt8(48 + v / d)); v %= d; d /= 10 } }
  }
  var text: Text { var o = Text(); o.reserveCapacity(limbs.count * 9); write(&o); return o }
}
func writeInteger(_ v: UInt64, _ o: inout Text) {
  if v >= 10 { writeInteger(v / 10, &o) }
  o.append(UInt8(48 + v % 10))
}

func sha256(_ input: Text) -> Text {
  let k: [UInt32] = [0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2]
  var h: [UInt32] = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]
  var m = input; m.append(0x80); while m.count % 64 != 56 { m.append(0) }
  var s = 56; while s >= 0 { m.append(UInt8(truncatingIfNeeded: UInt64(input.count) * 8 >> UInt64(s))); s -= 8 }
  var w = [UInt32](repeating: 0, count: 64)
  func r(_ x: UInt32, _ n: UInt32) -> UInt32 { x >> n | x << (32 - n) }
  var at = 0
  while at < m.count {
    for i in 0..<16 { let p = at + i * 4; w[i] = UInt32(m[p]) << 24 | UInt32(m[p+1]) << 16 | UInt32(m[p+2]) << 8 | UInt32(m[p+3]) }
    for i in 16..<64 { let a = w[i-15], b = w[i-2]; w[i] = w[i-16] &+ (r(a,7) ^ r(a,18) ^ a >> 3) &+ w[i-7] &+ (r(b,17) ^ r(b,19) ^ b >> 10) }
    var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], z = h[7]
    for i in 0..<64 {
      let x = z &+ (r(e,6) ^ r(e,11) ^ r(e,25)) &+ (e & f ^ ~e & g) &+ k[i] &+ w[i], y = (r(a,2) ^ r(a,13) ^ r(a,22)) &+ (a & b ^ a & c ^ b & c)
      z = g; g = f; f = e; e = d &+ x; d = c; c = b; b = a; a = x &+ y }
    h[0] &+= a; h[1] &+= b; h[2] &+= c; h[3] &+= d; h[4] &+= e; h[5] &+= f; h[6] &+= g; h[7] &+= z; at += 64
  }
  var o = Text(); for v in h { var s: UInt32 = 32; while s > 0 { s -= 4; let n = UInt8(v >> s & 15); o.append(n < 10 ? 48 + n : 87 + n) } }
  return o
}
