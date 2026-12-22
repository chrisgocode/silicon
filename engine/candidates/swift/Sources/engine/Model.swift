/// Canonical JSON has one spelling, so a reader can ask for each key in order instead of building a tree.
struct Reader {
  let b: UnsafeBufferPointer<UInt8>; var at = 0
  init(_ b: UnsafeBufferPointer<UInt8>) { self.b = b }
  mutating func has(_ s: StaticString) -> Bool {
    let n = s.utf8CodeUnitCount; guard at + n <= b.count else { return false }
    for i in 0..<n where b[at + i] != s.utf8Start[i] { return false }
    at += n; return true
  }
  mutating func need(_ s: StaticString) throws(Fault) { if !has(s) { throw .malformed } }
  mutating func int(_ key: StaticString) throws(Fault) -> UInt64 { try need(key)
    let start = at; var v: UInt64 = 0
    while at < b.count, b[at] >= 48, b[at] <= 57 {
      let (m, o) = v.multipliedReportingOverflow(by: 10), (s, p) = m.addingReportingOverflow(UInt64(b[at] - 48))
      if o || p { throw .malformed }; v = s; at += 1 }
    guard at > start, b[start] != 48 || at == start + 1 else { throw .malformed }
    return v
  }
  mutating func text(_ key: StaticString) throws(Fault) -> Text { try need(key); try need("\"")
    let start = at
    while true {
      guard at < b.count else { throw .malformed }
      let c = b[at]
      if c == 34 { break }
      if c < 32 { throw .malformed }
      if c < 128 { at += 1; if c == 92 { try escape() }; continue }
      // UTF-8, without surrogates, overlong forms or values past U+10FFFF
      let n = c >= 0xF0 ? 3 : c >= 0xE0 ? 2 : 1
      guard c >= 0xC2, c <= 0xF4, at + n < b.count else { throw .malformed }
      let d = b[at + 1]
      if c == 0xE0 && d < 0xA0 || c == 0xED && d > 0x9F || c == 0xF0 && d < 0x90 || c == 0xF4 && d > 0x8F { throw .malformed }
      for i in 1...n where b[at + i] & 0xC0 != 0x80 { throw .malformed }
      at += n + 1
    }
    let t = Text(UnsafeBufferPointer(rebasing: b[start..<at])); at += 1; return t
  }
  mutating func escape() throws(Fault) {
    if has("\"") || has("\\") || has("b") || has("f") || has("n") || has("r") || has("t") { return }
    try need("u00"); guard at + 1 < b.count else { throw .malformed }
    let h = b[at], l = b[at + 1]; at += 2
    guard h == 48 || h == 49, l >= 48 && l <= 57 || l >= 97 && l <= 102 else { throw .malformed }
    if h == 48, l == 56 || l == 57 || l == 97 || l == 99 || l == 100 { throw .malformed }
  }
}
struct Unlock { var catalogID: Text, feature: Text, source: Text, tick: UInt64 }
struct Absence { var allowance: UInt64, used: UInt64 }
struct Boost { var cyclesFactor: UInt64, endTick: UInt64, opsFactor: UInt64, startID: Text }
struct Job { var bonus: UInt64, due: UInt64, level: UInt64, paid: Text, startID: Text }
struct State {
  var away: Absence?, boost: Boost?, cooldownUntil: UInt64 = 0, cores: UInt64 = 1, cycles: Text, cyclesRemainder: UInt64 = 0, job: Job?, memory: UInt64 = 1
  var operations: Text = [48], opsRemainder: UInt64 = 0, ceiling: Text?, bonus: UInt64 = 0, level: UInt64 = 0, version: UInt64 = 1, tick: UInt64 = 0, unlocks: [Unlock] = []
  init(cycles: Text) { self.cycles = cycles }
  init(_ r: inout Reader) throws(Fault) {
    try r.need("{")
    if r.has("\"away\":{") { let a = try r.int("\"allowance\":"), u = try r.int(",\"used\":"); try r.need("},"); away = Absence(allowance: a, used: u) }
    if r.has("\"boost\":{") { let c = try r.int("\"cyclesFactor\":"), e = try r.int(",\"endTick\":"), o = try r.int(",\"opsFactor\":"), s = try r.text(",\"startId\":"); try r.need("},"); boost = Boost(cyclesFactor: c, endTick: e, opsFactor: o, startID: s) }
    cooldownUntil = try r.int("\"cooldownUntil\":"); cores = try r.int(",\"cores\":"); cycles = try r.text(",\"cycles\":"); cyclesRemainder = try r.int(",\"cyclesRemainder\":")
    if r.has(",\"job\":{") { let b = try r.int("\"bonusBps\":"), d = try r.int(",\"dueTick\":"), l = try r.int(",\"level\":"), p = try r.text(",\"paid\":"), s = try r.text(",\"startId\":"); try r.need("}"); job = Job(bonus: b, due: d, level: l, paid: p, startID: s) }
    memory = try r.int(",\"memory\":"); operations = try r.text(",\"operations\":"); opsRemainder = try r.int(",\"opsRemainder\":")
    if r.has(",\"repeatCeiling\"") { ceiling = try r.text(":") }
    bonus = try r.int(",\"researchBonusBps\":"); level = try r.int(",\"researchLevel\":"); version = try r.int(",\"stateVersion\":"); tick = try r.int(",\"tick\":")
    try r.need(",\"unlocks\":[")
    if !r.has("]") { repeat { try r.need("{"); let c = try r.text("\"catalogId\":"), f = try r.text(",\"feature\":"), s = try r.text(",\"source\":"), t = try r.int(",\"tick\":"); try r.need("}"); unlocks.append(Unlock(catalogID: c, feature: f, source: s, tick: t)) } while r.has(","); try r.need("]") }
    try r.need("}")
  }
  func write(_ w: inout Writer) {
    w.raw("{")
    if let a = away { w.int("\"away\":{\"allowance\":", a.allowance); w.int(",\"used\":", a.used); w.raw("},") }
    if let b = boost { w.int("\"boost\":{\"cyclesFactor\":", b.cyclesFactor); w.int(",\"endTick\":", b.endTick); w.int(",\"opsFactor\":", b.opsFactor); w.text(",\"startId\":", b.startID); w.raw("},") }
    w.int("\"cooldownUntil\":", cooldownUntil); w.int(",\"cores\":", cores); w.text(",\"cycles\":", cycles); w.int(",\"cyclesRemainder\":", cyclesRemainder)
    if let j = job { w.int(",\"job\":{\"bonusBps\":", j.bonus); w.int(",\"dueTick\":", j.due); w.int(",\"level\":", j.level); w.text(",\"paid\":", j.paid); w.text(",\"startId\":", j.startID); w.raw("}") }
    w.int(",\"memory\":", memory); w.text(",\"operations\":", operations); w.int(",\"opsRemainder\":", opsRemainder)
    if let c = ceiling { w.text(",\"repeatCeiling\":", c) }
    w.int(",\"researchBonusBps\":", bonus); w.int(",\"researchLevel\":", level); w.int(",\"stateVersion\":", version); w.int(",\"tick\":", tick); w.raw(",\"unlocks\":[")
    for (i, u) in unlocks.enumerated() { if i > 0 { w.raw(",") }; w.text("{\"catalogId\":", u.catalogID); w.text(",\"feature\":", u.feature); w.text(",\"source\":", u.source); w.int(",\"tick\":", u.tick); w.raw("}") }
    w.raw("]}")
  }
}
struct Writer { var o = Text()
  mutating func raw(_ s: StaticString) { o.append(contentsOf: UnsafeBufferPointer(start: s.utf8Start, count: s.utf8CodeUnitCount)) }
  mutating func int(_ k: StaticString, _ v: UInt64) { raw(k); writeInteger(v, &o) }
  mutating func text(_ k: StaticString, _ v: Text) { raw(k); o.append(34); o.append(contentsOf: v); o.append(34) }
}
struct Catalog {
  let awaySeconds, cooldown, boostCycles, duration, boostOps, coreRate, maxLevel, memoryRate, minimumBuild, bonus, limit, seconds, ruleVersion, stateVersion: UInt64
  let id, coreBase, memoryBase, baseCost, feature, unlock, startCycles: Text
  var milestones: [(Text, Text)] = []
  init(_ r: inout Reader) throws(Fault) {
    awaySeconds = try r.int("{\"awaySeconds\":"); cooldown = try r.int(",\"boost\":{\"cooldown\":"); boostCycles = try r.int(",\"cyclesFactor\":"); duration = try r.int(",\"duration\":"); boostOps = try r.int(",\"opsFactor\":")
    id = try r.text("},\"catalogId\":"); coreBase = try r.text(",\"coreBase\":"); coreRate = try r.int(",\"coreRate\":"); maxLevel = try r.int(",\"maxLevel\":"); memoryBase = try r.text(",\"memoryBase\":"); memoryRate = try r.int(",\"memoryRate\":")
    try r.need(",\"milestones\":[")
    if !r.has("]") { repeat { let f = try r.text("{\"feature\":"), o = try r.text(",\"operations\":"); try r.need("}"); milestones.append((f, o)) } while r.has(","); try r.need("]") }
    minimumBuild = try r.int(",\"minimumBuild\":"); baseCost = try r.text(",\"research\":{\"baseCost\":"); bonus = try r.int(",\"bonusBps\":"); feature = try r.text(",\"feature\":"); limit = try r.int(",\"limit\":"); seconds = try r.int(",\"seconds\":"); unlock = try r.text(",\"unlock\":")
    ruleVersion = try r.int("},\"ruleVersion\":"); startCycles = try r.text(",\"startCycles\":"); stateVersion = try r.int(",\"stateVersion\":"); try r.need("}")
  }
}
struct Move { var ceiling: Text?, item: Text?, kind: Text, quoted: Text?
  init(_ r: inout Reader) throws(Fault) { try r.need("{")
    if r.has("\"ceiling\"") { ceiling = try r.text(":"); try r.need(",") }
    if r.has("\"item\"") { item = try r.text(":"); try r.need(",") }
    kind = try r.text("\"kind\":"); if r.has(",\"quotedCost\"") { quoted = try r.text(":") }; try r.need("}") }
}
enum Action { case wait, core(Big?), memory(Big?), overclock, research(Big?), repeatOn(Big, Text), repeatOff
  init(_ m: Move, _ c: Catalog, quoted: Bool) throws(Fault) {
    var cost: Big?; if let q = m.quoted { cost = try Big(amount: q) }
    if let item = m.item { guard m.ceiling == nil, (cost != nil) == quoted else { throw .malformed }
      if same(m.kind, "buy"), same(item, "core") { self = .core(cost) } else if same(m.kind, "buy"), same(item, "memory") { self = .memory(cost) }
      else if same(m.kind, "startResearch"), item == c.feature { self = .research(cost) } else { throw .malformed }
    } else { guard cost == nil else { throw .malformed }
      if let t = m.ceiling { guard quoted, same(m.kind, "repeatOn") else { throw .malformed }; self = .repeatOn(try Big(amount: t), t) }
      else if same(m.kind, "overclock") { self = .overclock } else if quoted, same(m.kind, "wait") { self = .wait } else if quoted, same(m.kind, "repeatOff") { self = .repeatOff } else { throw .malformed } }
  }
  var isWait: Bool { if case .wait = self { true } else { false } }
}
struct Event { let action: Action, active: Bool, delta: UInt64, id: Text }
