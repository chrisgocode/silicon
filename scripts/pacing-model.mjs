/**
 * How long each stage takes under the rules of today and under the proposed Machines era.
 *
 * A design aid. It uses floating point and an imagined player who always buys the part that holds the machine back.
 * It shares no code with the engine and decides nothing in the game. Run it with `node scripts/pacing-model.mjs`.
 */
const DAY = 86400
/** Each stage as [Operations needed, production multiplier on arrival, price and Cycles multiplier on arrival]. */
const stages = {
  logicGate: [1e3, 1, 1], register: [1e4, 10, 8], adder: [1e6, 100, 80], processor: [1e9, 100, 80],
  computer: [1e12, 100, 80], workstation: [1e15, 100, 80], server: [1e18, 250, 200], supercomputer: [1e21, 100, 80]
}
const plain = Object.fromEntries(Object.entries(stages).map(([f, [need]]) => [f, [need, 1, 1]]))
const parallelism = { raises: 'production', base: 200, power: 1, seconds: 180, bonus: 0.05, limit: 10, from: 'parallelism' }
/** Hardware as [price base, Operations per second for each level]. Research level n costs base × n^power and takes seconds × n. */
export const today = { core: [40, 8], memory: [30, 12], away: 7200, stages: plain, projects: { parallelism } }
export const machines = {
  ...today, stages, supply: [40, 8], supplyFrom: 'adder',
  cooler: { from: 'processor', base: 20_000, seconds: 900, limit: 24 },
  projects: {
    parallelism,
    lowPower: { raises: 'efficiency', base: 20_000, power: 2, seconds: 600, bonus: 0.05, limit: 20, from: 'computer' },
    pipelining: { raises: 'production', base: 500_000, power: 2, seconds: 1200, bonus: 0.05, limit: 20, from: 'workstation' }
  }
}
/** A first sitting, then short visits every day as [hour, seconds]. */
export const players = {
  light: { first: 600, visits: [8, 12.5, 18, 22].map(h => [h, 60]) },
  regular: { first: 1200, visits: [8, 10, 12.5, 15, 18, 20, 22].map(h => [h, 180]) },
  keen: { first: 3600, visits: [8, 9.5, 11, 12.5, 14, 15.5, 17, 18.5, 20, 21.5, 23].map(h => [h, 420]) }
}

/** `skip` leaves out one choice. `from` continues an earlier result under other rules. */
export function play(rules, player, days, { skip = [], plan = true, from } = {}) {
  const owned = { core: 1, memory: 1, supply: 0, cooler: 0, ...from?.owned }, bonus = { production: 0, efficiency: 0, ...from?.bonus }, levels = { ...from?.levels }, reached = { ...from?.reached }
  let now = from?.now ?? 0, operations = from?.operations ?? 0, cycles = from?.cycles ?? 100, used = 0, boostEnd = -1, ready = 0, job = null, taps = 0, bulkTaps = 0
  const goals = [['parallelism', [1e3, 1, 1]], ...Object.entries(rules.stages)], factor = { speed: 1, price: 1, ...from?.factor }, start = now, has = f => reached[f] !== undefined
  const capacity = () => [['core', owned.core * rules.core[1]], ['memory', owned.memory * rules.memory[1]], ...(rules.supply && has(rules.supplyFrom) ? [['supply', owned.supply * rules.supply[1] * (1 + bonus.efficiency)]] : [])]
  const rate = () => Math.min(...capacity().map(c => c[1])) * (1 + bonus.production) * factor.speed
  const reach = () => { for (const [f, [need, speed, price]] of goals) if (!has(f) && operations >= need) {
    factor.speed *= speed; factor.price *= price; cycles *= price
    const before = Math.min(...capacity().map(c => c[1])); reached[f] = now
    if (rules.supplyFrom === f) owned.supply = Math.ceil(before / rules.supply[1])
  } }
  const next = () => { for (const [f, p] of Object.entries(rules.projects)) { const level = (levels[f] ?? 0) + 1; if (!skip.includes(f) && has(p.from) && level <= p.limit) return { f, level, cost: p.base * level ** p.power * factor.price, seconds: p.seconds * level } } }
  const research = () => { const x = !job && next(); if (x && cycles >= x.cost) { cycles -= x.cost; job = { ...x, due: now + x.seconds } } }
  const automatic = () => plan && rules.supply && has('computer')
  function pass(seconds, active) {
    if (active) used = 0
    const end = now + seconds, allowance = rules.away + owned.cooler * (rules.cooler?.seconds ?? 0)
    while (now < end) {
      const boosted = now < boostEnd, paid = active || used < allowance, r = paid ? rate() : 0, perOps = r * (boosted ? 3 : 1), perCycles = r * (boosted ? 2 : 1)
      let stop = Math.min(end, boosted ? boostEnd : end, job ? job.due : end, !active && paid ? now + allowance - used : end)
      if (perOps) for (const [f, [need]] of goals) if (!has(f)) stop = Math.min(stop, now + Math.ceil((need - operations) / perOps))
      const wanted = automatic() && !job && next(); if (wanted && perCycles) stop = Math.min(stop, now + Math.ceil((wanted.cost - cycles) / perCycles))
      const span = Math.max(1, Math.ceil(stop - now)); operations += perOps * span; cycles += perCycles * span; now += span; if (!active && paid) used += span
      if (job && job.due <= now) { const p = rules.projects[job.f]; bonus[p.raises] += p.bonus; levels[job.f] = job.level; job = null }
      reach(); if (automatic()) research()
    }
  }
  function shop() {
    const kinds = new Set()
    for (;;) {
      const [part] = capacity().reduce((a, c) => c[1] < a[1] ? c : a), cost = rules[part][0] * owned[part] ** 2 * factor.price, c = rules.cooler
      const cooler = c && has(c.from) && !skip.includes('cooler') && owned.cooler < c.limit ? c.base * (owned.cooler + 1) ** 2 * factor.price : Infinity
      const [item, price] = cooler <= cost * 3 ? ['cooler', cooler] : [part, cost]
      if (cycles < price) break
      cycles -= price; owned[item]++; taps++; kinds.add(item)
    }
    bulkTaps += kinds.size
  }
  function visit(seconds) { for (let left = seconds; left > 0; left -= 5) { research(); shop(); if (now >= ready) { boostEnd = now + 10; ready = now + 120 } pass(Math.min(5, left), true) } shop(); research() }
  reach(); if (!from) visit(player.first)
  for (let day = 0; day <= days; day++) for (const [hour, seconds] of player.visits) { const at = start + day * DAY + hour * 3600; if (at > now && at < start + days * DAY) { pass(at - now, false); visit(seconds) } }
  return { now, operations, cycles, factor, owned, bonus, levels, reached, rate: rate(), taps, bulkTaps }
}

if (import.meta.main) {
  const span = s => s === undefined ? '-' : s < 5400 ? `${Math.round(s / 60)} min` : s < 2 * DAY ? `${(s / 3600).toFixed(1)} h` : `${(s / DAY).toFixed(1)} d`
  const table = (title, rows) => { console.log(`\n${title}`); console.table(Object.fromEntries(rows)) }
  const names = Object.keys(stages), times = r => Object.fromEntries(names.map(f => [f, span(r.reached[f])]))
  table('Time to each stage', [...Object.entries(players).map(([n, p]) => [n, times(play(machines, p, 16))]), ['regular, today\'s rules', times(play(today, players.regular, 16))]])
  const best = play(machines, players.regular, 16).reached.supercomputer, later = o => `${(100 * play(machines, players.regular, 16, o).reached.supercomputer / best - 100).toFixed(0)}% later`
  table('Supercomputer without one choice (regular player)', [...['cooler', 'lowPower', 'pipelining'].map(f => [f, { reached: later({ skip: [f] }) }]), ['the research plan', { reached: later({ plan: false }) }]])
  table('An existing save on the day it moves (regular player)', [0.25, 1, 3, 7, 14].map(d => {
    const old = play(today, players.regular, d), reached = Object.fromEntries(['parallelism', 'logicGate'].map(f => [f, old.reached[f]])), moved = play(machines, players.regular, 0, { from: { ...old, reached } })
    return [`after ${d} days of play`, { operations: old.operations.toExponential(1), stage: Object.keys(moved.reached).at(-1), 'production before': old.rate.toFixed(0), 'production after': moved.rate.toFixed(0) }]
  }))
  const week = play(machines, players.regular, 7); console.log(`\nRegular player, 7 days: ${week.taps} levels bought, in ${week.bulkTaps} taps if several levels can be bought at once. Cores: ${week.owned.core}`)
}
