enum Mode { case solo, season, benchmark }
struct Rules { let c: Catalog, coreBase: Big, memoryBase: Big, researchBase: Big; var goals: [(Text, Big)] = []; let limit: Big, wide: Big
  init(_ c: Catalog) throws(Fault) {
    guard c.ruleVersion == 1, c.stateVersion == 1 else { throw .versionMismatch }
    for n in [c.awaySeconds, c.coreRate, c.memoryRate, c.maxLevel, c.minimumBuild, c.cooldown, c.duration, c.boostCycles, c.boostOps, c.bonus, c.limit, c.seconds] where n > maxInteger { throw .malformed }
    guard c.duration > 0, c.seconds > 0 else { throw .malformed }
    self.c = c; coreBase = try Big(amount: c.coreBase); memoryBase = try Big(amount: c.memoryBase); researchBase = try Big(amount: c.baseCost); _ = try Big(amount: c.startCycles)
    goals.append((c.feature, try Big(amount: c.unlock) * 1000)); for m in c.milestones { goals.append((m.0, try Big(amount: m.1) * 1000)) }
    var l = Big(); l.limbs = [UInt32](repeating: 0, count: 28) + [10_000_000]; limit = l   // 10^259
    wide = try Big(amount: bytes("340282366920938463463374607431768211455"))
  }
}
func until(_ need: Big, _ have: Big, _ rate: Big, within left: UInt64) -> UInt64? {
  if rate.limbs.isEmpty { return nil }
  var gap = need; gap -= have
  if rate * left < gap { return nil }
  let estimate = gap.double / rate.double
  var s = estimate > 9e15 ? left : min(UInt64(estimate), left)
  while rate * s < gap { s += 1 }
  while s > 0, !(rate * (s - 1) < gap) { s -= 1 }
  return s
}
struct Machine {
  let rules: Rules; var s: State, cycles: Big, operations: Big, ceiling: Big?, effects = Text(), count = 0, ordinal: UInt64, intervals: UInt64
  init(_ rules: Rules, _ s: State, _ ordinal: UInt64, _ intervals: UInt64) throws(Fault) {
    guard s.version == 1 else { throw .versionMismatch }
    cycles = try Big(amount: s.cycles) * 1000; operations = try Big(amount: s.operations) * 1000
    if let c = s.ceiling { ceiling = try Big(amount: c) }
    if let j = s.job { _ = try Big(amount: j.paid) }
    var ok = s.cyclesRemainder <= 999 && s.opsRemainder <= 999 && s.cores >= 1 && s.memory >= 1
    for n in [s.tick, s.cooldownUntil, s.cores, s.memory, s.level, s.bonus] where n > maxInteger { ok = false }
    if let j = s.job { ok = ok && j.level <= maxInteger && j.due <= maxInteger && j.bonus <= maxInteger }
    if let b = s.boost { ok = ok && b.endTick <= maxInteger && b.cyclesFactor <= maxInteger && b.opsFactor <= maxInteger }
    if let a = s.away { ok = ok && a.used <= a.allowance && a.allowance <= maxInteger }
    for u in s.unlocks where u.tick > maxInteger { ok = false }
    guard ok else { throw .invalidState }
    cycles += Big(s.cyclesRemainder); operations += Big(s.opsRemainder)
    self.rules = rules; self.s = s; self.ordinal = ordinal; self.intervals = intervals
  }
  mutating func finish() {
    let (c, cr) = cycles.divided(by: 1000), (o, or) = operations.divided(by: 1000)
    s.cycles = c.text; s.cyclesRemainder = cr; s.operations = o.text; s.opsRemainder = or
  }
  mutating func emit(_ source: Text, _ kind: StaticString, _ target: Text, _ cost: Big?, _ level: UInt64) {
    var w = Writer(); swap(&w.o, &effects)
    if count > 0 { w.raw(",") }; w.raw("{")
    if let c = cost { w.raw("\"cyclesDelta\":\"-"); c.write(&w.o); w.raw("\",") }
    w.raw("\"kind\":\""); w.raw(kind); w.int("\",\"level\":", level); w.int(",\"ordinal\":", ordinal); w.text(",\"sourceId\":", source); w.text(",\"targetId\":", target); w.int(",\"tick\":", s.tick); w.raw("}")
    swap(&w.o, &effects); count += 1; ordinal += 1
  }
  func unlocked(_ f: Text) -> Bool { for u in s.unlocks where u.feature == f { return true }; return false }
  func rates() throws(Fault) -> (Big, Big) {
    let c = rules.c, x = Big(s.cores) * c.coreRate, y = Big(s.memory) * c.memoryRate
    let base = (x < y ? x : y) * 1000 * (10_000 + s.bonus)
    if rules.wide < base { throw .numericLimit }
    var ops: UInt64 = 1, cyc: UInt64 = 1; if let b = s.boost, s.tick < b.endTick { ops = b.opsFactor; cyc = b.cyclesFactor }
    let o = base * ops, k = base * cyc; if rules.wide < o || rules.wide < k { throw .numericLimit }
    return (o.divided(by: 10_000).0, k.divided(by: 10_000).0)
  }
  var researchCost: Big { rules.researchBase * (s.level + 1) }
  func price(_ a: Action) -> Big { switch a { case .core: rules.coreBase * s.cores * s.cores; case .memory: rules.memoryBase * s.memory * s.memory; case .research: researchCost; default: Big() } }
  func refusal(_ a: Action) -> StaticString? {
    let c = rules.c; var full = false, quoted: Big?, buys = false
    switch a {
    case .research(let q): if !unlocked(c.feature) { return "locked" }; full = s.level + (s.job == nil ? 0 : 1) >= c.limit; quoted = q; buys = true
    case .repeatOn: if !unlocked(c.feature) { return "locked" }
    case .core(let q): full = s.cores >= c.maxLevel; quoted = q; buys = true
    case .memory(let q): full = s.memory >= c.maxLevel; quoted = q; buys = true
    case .overclock: if s.tick < s.cooldownUntil { return "cooling" }
    default: break }
    if full { return "maxLevel" }
    if case .research = a, s.job != nil { return "slotBusy" }
    guard buys else { return nil }
    let p = price(a); if let q = quoted, q != p { return "priceChanged" }
    return cycles < p * 1000 ? "insufficientCycles" : nil
  }
  mutating func startResearch(_ id: Text) throws(Fault) {
    let level = s.level + 1, cost = researchCost, (d, o) = rules.c.seconds.multipliedReportingOverflow(by: level)
    guard !o, d <= maxInteger, d + s.tick <= maxInteger else { throw .numericLimit }
    cycles -= cost * 1000; emit(id, "jobStarted", rules.c.feature, cost, level)
    s.job = Job(bonus: rules.c.bonus, due: d + s.tick, level: level, paid: cost.text, startID: id)
  }
  mutating func milestones() { for (f, need) in rules.goals where !(operations < need) && !unlocked(f) { s.unlocks.append(Unlock(catalogID: rules.c.id, feature: f, source: f, tick: s.tick)); emit(f, "unlock", f, nil, 1) } }
  var automatic: Big? { guard let c = ceiling, s.job == nil, s.level < rules.c.limit else { return nil }; let cost = researchCost; return c < cost ? nil : cost }
  mutating func advance(_ left: UInt64, _ active: Bool, _ mode: Mode) throws(Fault) -> UInt64 {
    var span = left; func stop(_ n: UInt64) { span = min(span, max(n, 1)) }
    var paid = true
    if active { s.away = nil } else if mode != .season { let a = s.away ?? Absence(allowance: rules.c.awaySeconds, used: 0); s.away = a; paid = a.used < a.allowance; if paid { stop(a.allowance - a.used) } }
    let (o, c) = paid ? try rates() : (Big(), Big())
    if let b = s.boost { stop(b.endTick > s.tick ? b.endTick - s.tick : 0) }
    if let j = s.job { stop(j.due > s.tick ? j.due - s.tick : 0) }
    for (f, need) in rules.goals where operations < need && !unlocked(f) { if let n = until(need, operations, o, within: span) { stop(n) } }
    if let cost = automatic { let need = cost * 1000; if !(cycles < need) { stop(1) } else if let n = until(need, cycles, c, within: span) { stop(n) } }
    intervals += 1
    if paid { operations += o * span; cycles += c * span
      if !(operations < rules.limit) || !(cycles < rules.limit) { throw .numericLimit }
      if mode != .season, s.away != nil { s.away!.used += span } }
    s.tick += span
    if let b = s.boost, b.endTick <= s.tick { s.boost = nil; emit(b.startID, "boostEnded", bytes("overclock"), nil, 0) }
    if let j = s.job, j.due <= s.tick { s.job = nil; s.level = j.level; s.bonus += j.bonus; emit(j.startID, "jobFinished", rules.c.feature, nil, j.level) }
    milestones()
    if let cost = automatic, !(cycles < cost * 1000) { var id = bytes("repeat."); id += rules.c.feature; id.append(46); writeInteger(s.level + 1, &id); try startResearch(id) }
    return span
  }
  mutating func decide(_ a: Action, _ id: Text) throws(Fault) {
    s.away = nil; let p = price(a)
    switch a {
    case .wait: break
    case .core: cycles -= p * 1000; s.cores += 1; emit(id, "purchase", bytes("core"), p, s.cores)
    case .memory: cycles -= p * 1000; s.memory += 1; emit(id, "purchase", bytes("memory"), p, s.memory)
    case .overclock: let c = rules.c; s.boost = Boost(cyclesFactor: c.boostCycles, endTick: s.tick + c.duration, opsFactor: c.boostOps, startID: id); s.cooldownUntil = s.tick + c.cooldown; emit(id, "boostStarted", bytes("overclock"), nil, 1)
    case .research: try startResearch(id)
    case .repeatOn(let c, let t): ceiling = c; s.ceiling = t
    case .repeatOff: ceiling = nil; s.ceiling = nil }
  }
}
func evaluate(_ b: UnsafeBufferPointer<UInt8>) throws(Fault) -> Text {
  var r = Reader(b); try r.need("{\"catalog\":")
  let catalog = try Catalog(&r); try r.need(",")
  var allowance = max(1, try r.int("\"context\":{\"eventAllowance\":")); let initial = try r.int(",\"initialTick\":"); try r.need(",\"mode\":")
  let mode: Mode; if r.has("\"solo\"") { mode = .solo } else if r.has("\"season\"") { mode = .season } else { try r.need("\"benchmark\""); mode = .benchmark }
  let target = try r.int(",\"targetTick\":"); try r.need("},")
  let cut = r.at; var resumed: (Text, UInt64, UInt64, UInt64, UInt64, State)?, after = cut
  if r.has("\"continuation\":{") { let d = try r.text("\"digest\":"), e = try r.int(",\"elapsed\":"), i = try r.int(",\"eventIndex\":"), n = try r.int(",\"incomeIntervals\":"), o = try r.int(",\"ordinal\":"); try r.need(",\"state\":"); let s = try State(&r); try r.need("},"); resumed = (d, e, i, n, o, s); after = r.at }
  var events: [Event] = [], bad: Fault?; try r.need("\"events\":[")
  if !r.has("]") { repeat {
    try r.need("{\"action\":"); let m = try Move(&r); let active: Bool; if r.has(",\"activity\":\"active\"") { active = true } else { try r.need(",\"activity\":\"away\""); active = false }
    let d = try r.int(",\"deltaSeconds\":"), id = try r.text(",\"eventId\":"); try r.need("}")
    var a = Action.wait; do { a = try Action(m, catalog, quoted: true) } catch { bad = bad ?? error }
    events.append(Event(action: a, active: active, delta: d, id: id)) } while r.has(","); try r.need("]") }
  var state: State?; if r.has(",\"state\":") { state = try State(&r) }
  try r.need("}"); guard r.at == b.count else { throw .malformed }
  let rules = try Rules(catalog); if let bad { throw bad }
  var end = initial; for e in events { let (t, o) = end.addingReportingOverflow(e.delta); if o { throw .malformed }; end = t }
  guard end == target, end <= maxInteger else { throw .malformed }
  var plain = Text(b[0..<cut]); plain.append(contentsOf: b[after...]); let digest = sha256(plain)
  var m: Machine, first = 0, elapsed: UInt64 = 0
  if let c = resumed { guard c.0 == digest else { throw .malformed }; m = try Machine(rules, c.5, c.4, c.3); first = Int(c.2); elapsed = c.1 }
  else { m = try Machine(rules, state ?? State(cycles: catalog.startCycles), 0, 0); guard initial == state?.tick ?? 0 else { throw .invalidState }; m.milestones() }
  func spend(_ m: Machine) -> Bool { if allowance > 0 { allowance -= 1 }; return allowance == 0 || m.count >= 3000 }
  func pause(_ m: inout Machine, _ index: Int, _ elapsed: UInt64) -> Text { m.finish(); var w = Writer()
    w.text("{\"continuation\":{\"digest\":", digest); w.int(",\"elapsed\":", elapsed); w.int(",\"eventIndex\":", UInt64(index)); w.int(",\"incomeIntervals\":", m.intervals); w.int(",\"ordinal\":", m.ordinal); w.raw(",\"state\":"); m.s.write(&w); w.raw("},\"effects\":["); w.o += m.effects; w.raw("],\"result\":\"yield\"}"); return w.o }
  var i = first
  while i < events.count { let e = events[i]
    while elapsed < e.delta { elapsed += try m.advance(e.delta - elapsed, e.active, mode); let over = i + 1 == events.count && elapsed == e.delta && e.action.isWait; if spend(m), !over { return pause(&m, i, elapsed) } }
    elapsed = 0
    if !e.action.isWait {
      if let why = m.refusal(e.action) { var w = Writer(); w.int("{\"index\":", UInt64(i)); w.raw(",\"reason\":\""); w.raw(why); w.raw("\",\"result\":\"reject\"}"); return w.o }
      try m.decide(e.action, e.id); if spend(m), i + 1 < events.count { return pause(&m, i + 1, 0) } }
    i += 1 }
  m.finish(); var w = Writer(); w.raw("{\"effects\":["); w.o += m.effects; w.int("],\"incomeIntervals\":", m.intervals); w.raw(",\"result\":\"complete\",\"state\":"); m.s.write(&w); w.raw("}"); return w.o
}
func quote(_ b: UnsafeBufferPointer<UInt8>) throws(Fault) -> Text {
  var r = Reader(b); try r.need("{\"action\":"); let move = try Move(&r); try r.need(",\"catalog\":"); let c = try Catalog(&r); try r.need(",\"state\":"); let s = try State(&r); try r.need("}"); guard r.at == b.count else { throw .malformed }
  let rules = try Rules(c); var m = try Machine(rules, s, 0, 0); let a = try Action(move, c, quoted: false); var w = Writer()
  if let why = m.refusal(a) { w.raw("{\"allowed\":false,\"reason\":\""); w.raw(why); w.raw("\"}"); return w.o }
  let p = m.price(a)
  switch a { case .core: m.s.cores += 1; case .memory: m.s.memory += 1; case .research: m.s.bonus += c.bonus; default: m.s.boost = Boost(cyclesFactor: c.boostCycles, endTick: s.tick + 1, opsFactor: c.boostOps, startID: []) }
  let x = Big(m.s.cores) * c.coreRate, y = Big(m.s.memory) * c.memoryRate, (o, k) = try m.rates()
  w.raw("{\"allowed\":true,\"limiting\":["); if !(y < x) { w.raw("\"core\"") }; if x == y { w.raw(",") }; if !(x < y) { w.raw("\"memory\"") }
  w.text("],\"price\":", p.text); w.text(",\"rates\":{\"cyclesMilli\":", k.text); w.text(",\"operationsMilli\":", o.text); w.raw("}}"); return w.o
}
