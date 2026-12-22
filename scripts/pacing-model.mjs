/**
 * How long each stage takes under the rules of today and under the proposed Machines era.
 *
 * A design aid. It uses floating point and an imagined player who buys whatever raises production most for its price.
 * It shares no code with the engine and decides nothing in the game. Run it with `node scripts/pacing-model.mjs`.
 */
const DAY = 86400
/** Each stage as [Operations needed, production multiplier on arrival, price and Cycles multiplier on arrival]. */
const stages = {
  logicGate: [1e3, 1, 1], register: [1e4, 10, 8], adder: [1e6, 100, 80], processor: [1e9, 100, 80],
  computer: [1e12, 100, 80], workstation: [1e15, 100, 80], server: [1e19, 250, 200], supercomputer: [1e23, 100, 80]
}
const plain = Object.fromEntries(Object.entries(stages).map(([f, [need]]) => [f, [need, 1, 1]]))
const parallelism = { raises: 'production', base: 200, power: 1, seconds: 180, bonus: 0.05, limit: 10, from: 'logicGate' }
/** Parts as [price base, Operations per second for each level]. Level n of an upgrade or project costs base × n^power. A project takes seconds × n. */
export const today = { parts: { core: [40, 8], memory: [30, 12] }, away: 7200, stages: plain, upgrades: {}, projects: { parallelism } }
const percent = (raises, from, base) => ({ raises, from, base, power: 3, bonus: 0.05, limit: 50 })
export const machines = {
  ...today, stages, parts: { ...today.parts, supply: [40, 8] }, supplyFrom: 'adder', planFrom: 'computer',
  cooler: { from: 'processor', base: 20_000, seconds: 900, limit: 24 },
  upgrades: {
    clock: percent('core', 'register', 800), bandwidth: percent('memory', 'register', 600), regulator: percent('supply', 'adder', 800),
    capacitor: { raises: 'overclock', from: 'processor', base: 2000, power: 2, bonus: 60, limit: 60 },
    cache: percent('cycles', 'computer', 4000), vector: percent('operations', 'workstation', 4000)
  },
  projects: {
    parallelism,
    lowPower: { raises: 'efficiency', base: 20_000, power: 2, seconds: 600, bonus: 0.1, limit: 20, from: 'computer' },
    pipelining: { raises: 'production', base: 500_000, power: 2, seconds: 1200, bonus: 0.05, limit: 20, from: 'workstation' }
  }
}
/** A first sitting, then short visits every day as [hour, seconds]. */
export const players = {
  light: { first: 600, visits: [8, 12.5, 18, 22].map(h => [h, 60]) },
  regular: { first: 1200, visits: [8, 10, 12.5, 15, 18, 20, 22].map(h => [h, 180]) },
  keen: { first: 3600, visits: [8, 9.5, 11, 12.5, 14, 15.5, 17, 18.5, 20, 21.5, 23].map(h => [h, 420]) }
}

/** `skip` leaves out choices. `from` continues an earlier result under other rules. */
export function play(rules, player, days, { skip = [], plan = true, from } = {}) {
  const owned = { core: 1, memory: 1, supply: 0, cooler: 0, ...from?.owned }, levels = { ...from?.levels }, reached = { ...from?.reached }
  const bonus = { core: 0, memory: 0, supply: 0, operations: 0, cycles: 0, overclock: 0, production: 0, efficiency: 0, ...from?.bonus }
  let now = from?.now ?? 0, operations = from?.operations ?? 0, cycles = from?.cycles ?? 100, used = 0, boostEnd = -1, ready = 0, job = null, bought = 0, taps = 0
  const goals = Object.entries(rules.stages), factor = { speed: 1, price: 1, ...from?.factor }, start = now, has = f => reached[f] !== undefined
  const one = k => rules.parts[k][1] * (1 + bonus[k]) * (k === 'supply' ? 1 + bonus.efficiency : 1), capacity = k => owned[k] * one(k)
  const limits = () => Object.keys(rules.parts).filter(k => k !== 'supply' || has(rules.supplyFrom)), least = () => Math.min(...limits().map(capacity))
  const rate = () => least() * (1 + bonus.production) * factor.speed, allowance = () => rules.away + owned.cooler * (rules.cooler?.seconds ?? 0)
  const open = (p, f) => has(p.from) && !skip.includes(f) && (levels[f] ?? 0) < p.limit
  const reach = () => { for (const [f, [need, speed, price]] of goals) if (!has(f) && operations >= need) {
    const before = least(); factor.speed *= speed; factor.price *= price; cycles *= price; reached[f] = now
    if (rules.supplyFrom === f) owned.supply = Math.max(owned.supply, Math.ceil(before / one('supply')))
  } }
  const next = () => { for (const [f, p] of Object.entries(rules.projects)) if (open(p, f)) { const level = (levels[f] ?? 0) + 1; return { f, level, cost: p.base * level ** p.power * factor.price, seconds: p.seconds * level } } }
  const research = () => { const x = !job && next(); if (x && cycles >= x.cost) { cycles -= x.cost; job = { ...x, due: now + x.seconds } } }
  const automatic = () => plan && rules.planFrom && has(rules.planFrom)
  function pass(seconds, active) {
    if (active) used = 0
    const end = now + seconds, most = allowance()
    while (now < end) {
      const boosted = now < boostEnd, paid = active || used < most, r = paid ? rate() : 0, perOps = r * (1 + bonus.operations) * (boosted ? 3 : 1), perCycles = r * (1 + bonus.cycles) * (boosted ? 2 : 1)
      let stop = Math.min(end, boosted ? boostEnd : end, job ? job.due : end, !active && paid ? now + most - used : end)
      if (perOps) for (const [f, [need]] of goals) if (!has(f)) stop = Math.min(stop, now + Math.ceil((need - operations) / perOps))
      const wanted = automatic() && !job && next(); if (wanted && perCycles) stop = Math.min(stop, now + Math.ceil((wanted.cost - cycles) / perCycles))
      const span = Math.max(1, Math.ceil(stop - now)); operations += perOps * span; cycles += perCycles * span; now += span; if (!active && paid) used += span
      if (job && job.due <= now) { const p = rules.projects[job.f]; bonus[p.raises] += p.bonus; levels[job.f] = job.level; job = null }
      reach(); if (automatic()) research()
    }
  }
  /** Everything that raises one kind of output, with its price and its relative gain. */
  const offers = k => Object.entries(rules.upgrades).filter(([f, u]) => u.raises === k && open(u, f)).map(([f, u]) => ({ f, cost: u.base * ((levels[f] ?? 0) + 1) ** u.power * factor.price, gain: Math.log((1 + bonus[k] + u.bonus) / (1 + bonus[k])) }))
  function choose() {
    const best = k => [{ part: k, cost: rules.parts[k][0] * owned[k] ** 2 * factor.price, gain: Math.log((owned[k] + 1) / owned[k]) }, ...offers(k)].reduce((a, x) => x.cost / x.gain < a.cost / a.gain ? x : a)
    const all = limits(), hardware = best(all.reduce((a, k) => capacity(k) < capacity(a) ? k : a)), everything = all.reduce((sum, k) => { const x = best(k); return sum + x.cost / x.gain }, 0)
    let pick = hardware, price = everything
    for (const x of [...offers('operations'), ...offers('cycles')]) if (x.cost / x.gain < price) { pick = x; price = x.cost / x.gain }
    for (const x of offers('overclock')) { const away = Math.min(9000, allowance()), u = rules.upgrades[x.f]; if (x.cost / Math.log((away + 1.5 * (bonus.overclock + u.bonus)) / (away + 1.5 * bonus.overclock)) < everything) pick = x }
    const c = rules.cooler; if (c && has(c.from) && !skip.includes('cooler') && owned.cooler < c.limit) { const cost = c.base * (owned.cooler + 1) ** 2 * factor.price; if (cost <= hardware.cost * 3) pick = { part: 'cooler', cost } }
    return pick
  }
  function shop() {
    const kinds = new Set()
    for (;;) {
      const x = choose(); if (cycles < x.cost) break
      cycles -= x.cost; bought++; kinds.add(x.part ?? x.f)
      if (x.part) owned[x.part]++; else { levels[x.f] = (levels[x.f] ?? 0) + 1; bonus[rules.upgrades[x.f].raises] += rules.upgrades[x.f].bonus }
    }
    taps += kinds.size
  }
  const overclock = () => { if (now >= ready) { boostEnd = now + 10 + bonus.overclock; ready = now + 120 } }
  function visit(seconds) {
    for (let left = seconds; left > 0; left -= 5) { research(); shop(); overclock(); pass(Math.min(5, left), true) }
    shop(); research()
    if (bonus.overclock && ready - now <= 60) { if (ready > now) pass(ready - now, true); overclock() } // Starts it once more before leaving.
  }
  reach(); if (!from) visit(player.first)
  for (let day = 0; day <= days; day++) for (const [hour, seconds] of player.visits) { const at = start + day * DAY + hour * 3600; if (at > now && at < start + days * DAY) { pass(at - now, false); visit(seconds) } }
  return { now, operations, cycles, factor, owned, bonus, levels, reached, rate: rate(), bought, taps }
}

if (import.meta.main) {
  const span = s => s === undefined ? '-' : s < 5400 ? `${Math.round(s / 60)} min` : s < 2 * DAY ? `${(s / 3600).toFixed(1)} h` : `${(s / DAY).toFixed(1)} d`
  const table = (title, rows) => { console.log(`\n${title}`); console.table(Object.fromEntries(rows)) }
  const names = Object.keys(stages), times = r => Object.fromEntries(names.map(f => [f, span(r.reached[f])])), days = 30
  table('Time to each stage', [...Object.entries(players).map(([n, p]) => [n, times(play(machines, p, days))]), ['regular, today\'s rules', times(play(today, players.regular, days))]])
  const best = play(machines, players.regular, days).reached.supercomputer, later = o => `${(100 * play(machines, players.regular, days, o).reached.supercomputer / best - 100).toFixed(0)}% later`
  table('Supercomputer without one choice (regular player)', [...[...Object.keys(machines.upgrades), 'cooler', 'lowPower', 'pipelining'].map(f => [f, { reached: later({ skip: [f] }) }]), ['the research plan', { reached: later({ plan: false }) }], ['every upgrade', { reached: (r => r === undefined ? `not within ${days} days` : span(r))(play(machines, players.regular, days, { skip: Object.keys(machines.upgrades) }).reached.supercomputer) }]])
  table('An existing save on the day it moves (regular player)', [0.25, 1, 3, 7, 14].map(d => {
    const old = play(today, players.regular, d), moved = play(machines, players.regular, 0, { from: { ...old, reached: { logicGate: old.reached.logicGate } } })
    return [`after ${d} days of play`, { operations: old.operations.toExponential(1), stage: Object.keys(moved.reached).at(-1), 'production before': old.rate.toFixed(0), 'production after': moved.rate.toFixed(0) }]
  }))
  const week = play(machines, players.regular, 7); console.log(`\nRegular player, 7 days: ${week.bought} levels bought, in ${week.taps} taps if several levels can be bought at once.`, week.owned, week.levels)
}
