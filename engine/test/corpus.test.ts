import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { Event, State } from '../src/index'
import * as A from './awakening-support'
import * as Y from './daily-support'
import * as D from './designs-support'
import * as E from './expansion-support'
import * as I from './infinite-support'
import { gentle } from './gentle-support'
import * as M from './machines-support'
import * as K from './skills-support'
import * as F from './fixed-support'
import * as N from './networks-support'
import * as Z from './pass-support'
import * as P from './perks-support'
import * as T from './tree-support'
import * as X from './xp-support'
import { active, away, beyondOracle, buy, bytes, canonical, engine, foundation, inputFor, machine, overclock, repeatOff, repeatOn, research, researcher, text } from './support'
import { referenceEngine } from './reference'

/**
 * Pinned calls with the exact bytes every build must return. The iOS package and the Worker read the same file.
 * Rebuild one with `CORPUS=foundation-1 npx vitest run --project engine corpus`, and only when a rule changes on purpose.
 */
const file = (name: string) => fileURLToPath(new URL(`../corpus/${name}.json`, import.meta.url))
interface Case { name: string; call: 'evaluate' | 'quote'; input: string; output: string }

let n = 0
function collect(name: string, fill: (put: (name: string, call: Case['call'], value: unknown) => void) => void) {
  if (process.env.CORPUS !== name) return
  const cases: Case[] = []
  fill((name, call, value) => { const input = canonical(value); cases.push({ name, call, input, output: text(engine[call](bytes(input))) }) })
  mkdirSync(dirname(file(name)), { recursive: true })
  writeFileSync(file(name), JSON.stringify(cases, null, 1) + '\n')
}
collect('foundation-1', put => {
  const history = (name: string, events: Event[], state?: State, catalog = foundation) => put(name, 'evaluate', inputFor(events.map(e => ({ ...e, eventId: `c${++n}` })), { catalog, ...(state ? { state } : {}) }))
  history('new machine', [])
  history('worked example', [buy('core', '40', 5), overclock(), active(45), active(15)])
  history('two hours away then more', [away(7200), away(50_000)])
  history('absence ended by a tap', [away(9000), buy('memory', '30'), away(9000)])
  history('research and carried fractions', [research('200'), active(180), research('400'), active(777)], researcher())
  history('repeat up to a ceiling', [repeatOn('800'), away(20_000), repeatOff(), away(50)], researcher({ cycles: '0' }))
  history('everything on one second', [overclock(1)], researcher({ tick: 10, cycles: '392', operations: '9992', repeatCeiling: '1000', boost: { startId: 'b', endTick: 11, cyclesFactor: 1, opsFactor: 1 }, job: { startId: 'j', level: 1, dueTick: 11, paid: '200', bonusBps: 500 } }))
  history('very large amounts', [active(1)], machine({ cycles: '9'.repeat(255), operations: '9'.repeat(255) }))
  history('lower thresholds after a rules change', [active(3)], machine({ tick: 90, operations: '720' }), { ...foundation, catalogId: 'foundation.2', milestones: [{ feature: 'logicGate', operations: '500' }, { feature: 'register', operations: '10000' }] })
  for (const [name, e, s] of [['no money', buy('core', '40'), machine({ cycles: '0' })], ['old price', buy('core', '39'), machine()], ['cooling', overclock(), machine({ cooldownUntil: 9 })], ['locked', research('200'), machine()], ['level limit', buy('core', '40000000'), machine({ cores: 1000 })]] as [string, Event, State][]) history(`refused: ${name}`, [e], s)
  history('too large', [active(1)], machine({ cycles: '9'.repeat(256) }))
  put('quote a core', 'quote', { catalog: foundation, state: machine(), action: { kind: 'buy', item: 'core' } })
  put('quote research', 'quote', { catalog: foundation, state: researcher(), action: { kind: 'startResearch', item: 'parallelism' } })
  put('quote refused', 'quote', { catalog: foundation, state: machine(), action: { kind: 'startResearch', item: 'parallelism' } })
})
collect('machines-1', put => {
  const { act, at, begin, boost, gone, machines, planOff, planOn, take, wait } = M
  const history = (name: string, events: M.MachinesEvent[], state?: M.Options['state'], catalog = machines) => put(name, 'evaluate', M.inputOf(events.map((e, i) => ({ ...e, eventId: `m${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  /** Fills in the right prices, for histories whose prices are not the point. */
  const priced = (name: string, events: M.MachinesEvent[], state: ReturnType<typeof at>) => {
    const done: M.MachinesEvent[] = []
    for (const e of events) {
      const before = M.after([...done, { ...e, action: { kind: 'wait' } }], { state }), a = e.action
      done.push('quotedCost' in a ? { ...e, action: { ...a, quotedCost: M.offered(before, a.kind === 'buy' ? { kind: 'buy', item: a.item, levels: a.levels } : { kind: 'startResearch', item: a.item }).price } } : e)
    }
    history(name, done, state)
  }
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: machines, state, action })
  history('new machine', [])
  history('the first stages', [take('core', 1, '40', 5), wait(1300), wait(1000)])
  history('power arrives with adder', [wait(3)], at('register', { cores: 3, memory: 2, cycles: '500', cyclesRemainder: 250, operations: '999900' }))
  history('a large machine reaches adder', [wait(1)], at('register', { cores: 900, memory: 700, operations: '999999', cycles: '12' }))
  priced('every upgrade, several levels at once', [take('clock', 2, ''), take('vector', 1, '', 3), take('bandwidth', 3, '', 3), take('cache', 1, '', 3), take('regulator', 2, '', 3), take('capacitor', 10, '', 3), wait(3)], at('workstation', { cycles: '9'.repeat(18), cores: 9, memory: 9, supplies: 9 }))
  priced('coolers lengthen the next absence', [gone(8000), take('cooler', 2, '', 1), gone(9100)], at('processor', { cycles: '9'.repeat(12) }))
  priced('capacitors bought during overclock make it longer', [boost(), take('capacitor', 2, '', 5), wait(120), boost(), wait(140)], at('processor', { cycles: '9'.repeat(12) }))
  history('overclock again while it runs', [boost(), boost(120), wait(400)], at('processor', { upgrades: [{ item: 'capacitor', level: 5, bonus: 300 }] }))
  history('a plan with several projects', [planOn(['lowPower', 'parallelism'], '99999999999999'), wait(700), wait(500), planOff(), wait(10)], at('computer', { cores: 50, memory: 40, supplies: 50, cycles: '9'.repeat(16) }))
  priced('a project by hand', [begin('pipelining', ''), wait(1200)], at('workstation', { cycles: '9'.repeat(20) }))
  for (const [name, e, s] of [
    ['locked part', take('supply', 1, '40'), at('register')], ['old price', take('core', 2, '1599'), at('register', { cycles: '99999' })], ['too few cycles', take('core', 2, '1600'), at('register', { cycles: '1599' })],
    ['above the last level', take('cooler', 2, '1'), at('processor', { coolers: 23 })], ['cooling', boost(), at('register', { cooldownUntil: 9 })], ['busy', begin('parallelism', '320'), at('register', { job: { startId: 'j', feature: 'parallelism', level: 1, dueTick: 90, paid: '200', bonusBps: 500 } })],
    ['a plan too early', planOn(['parallelism', 'lowPower'], '9'), at('processor')]
  ] as [string, M.MachinesEvent, ReturnType<typeof at>][]) history(`refused: ${name}`, [e], s)
  history('no such item', [act({ kind: 'buy', item: 'wing', levels: 1, quotedCost: '1' })], at('register'))
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  ask('ten cores', at('adder', { cycles: '10000000', supplies: 1 }), { kind: 'buy', item: 'core', levels: 10 })
  ask('cache changes only Cycles', at('computer', { cycles: '9'.repeat(15) }), { kind: 'buy', item: 'cache', levels: 1 })
  ask('a cooler', at('processor', { cycles: '9'.repeat(12) }), { kind: 'buy', item: 'cooler', levels: 1 })
  ask('low-power design', at('computer', { cores: 9, memory: 9, supplies: 5, cycles: '9'.repeat(20) }), { kind: 'startResearch', item: 'lowPower' })
  ask('overclock', at('server'), { kind: 'overclock' })
  ask('refused', at('register'), { kind: 'buy', item: 'cooler', levels: 1 })
})

collect('machines-2', put => {
  const { at, begin, boost, built, designs, done, gone, own, planOn, rich, take, wait } = D
  const history = (name: string, events: D.MachinesEvent[], state?: D.Options['state'], catalog = designs) => put(name, 'evaluate', D.inputOf(events.map((e, i) => ({ ...e, eventId: `d${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  /** Fills in the right prices, for histories whose prices are not the point. */
  const priced = (name: string, events: D.MachinesEvent[], state: ReturnType<typeof at>) => {
    const sent: D.MachinesEvent[] = []
    for (const e of events) {
      const before = D.after([...sent, { ...e, action: { kind: 'wait' } }], { state }), a = e.action
      sent.push('quotedCost' in a ? { ...e, action: { ...a, quotedCost: D.offered(before, a.kind === 'buy' ? { kind: 'buy', item: a.item, levels: a.levels } : { kind: 'startResearch', item: a.item }).price } } : e)
    }
    history(name, sent, state)
  }
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: designs, state, action })
  const large = at('server', { cycles: rich, cores: 80_000_000, memory: 100_000_000, supplies: 100_000_000, designs: built('copper', 'bus', 'batch', 'process', 'knowledge', 'grid', 'contract'), upgrades: [own('clock', 40), own('branch', 30), own('cooler', 24), own('voltage', 20)], research: [done('parallelism', 10), done('lithography', 4), done('distributed', 30)] })
  history('new machine', [])
  history('the first stages', [take('core', 1, '40', 5), wait(1300), wait(1000)])
  history('power arrives with adder', [wait(3)], at('register', { cores: 30, memory: 2, cycles: '500', cyclesRemainder: 250, operations: '5999900' }))
  priced('the first designs', [take('core', 1, ''), take('copper', 1, '', 2), take('memory', 4, '', 2), take('refresh', 1, '', 2), wait(60)], at('logicGate', { cycles: '99999', cores: 3 }))
  priced('a million parts at once', [take('core', 1_000_000, ''), wait(1)], at('server', { cycles: rich, designs: built('batch'), research: [done('lithography', 3)] }))
  priced('one level of every upgrade', designs.upgrades.map((u, i) => take(u.item, 1 + i % 3, '', 2)), at('server', { cycles: rich, cores: 9, memory: 9, supplies: 9 }))
  priced('every design', designs.designs.map(d => take(d.item, 1, '', 1)), { ...large, designs: [], cycles: rich })
  priced('time away with coolers, sleep mode and overclock', [boost(), gone(9000), take('cooler', 2, '', 1), gone(12_000)], at('server', { cycles: rich, supplies: 700, designs: built('sleep'), upgrades: [own('capacitor', 6), own('standby', 4)] }))
  priced('overclock grows while it runs', [boost(), take('capacitor', 2, '', 5), take('trench', 1, '', 5), take('voltage', 3, '', 5), wait(120), boost(), wait(140)], at('computer', { cycles: rich, cores: 20 }))
  priced('a faster lab shortens the running project', [begin('lowPower', ''), take('scheduler', 1, '', 100), planOn(['lithography', 'parallelism'], '9'.repeat(40)), wait(900)], at('computer', { cycles: rich, cores: 1600 }))
  for (const [name, e, s] of [
    ['a closed design', take('bus', 1, '160000'), at('register', { cycles: rich, memory: 19 })], ['a design twice', take('copper', 1, '1200'), at('logicGate', { cycles: rich, cores: 5, designs: built('copper') })],
    ['old price', take('core', 2, '1599'), at('register', { cycles: '99999' })], ['too few cycles', take('core', 2, '1600'), at('register', { cycles: '1599' })], ['cooling', boost(), at('register', { cooldownUntil: 9 })]
  ] as [string, D.MachinesEvent, ReturnType<typeof at>][]) history(`refused: ${name}`, [e], s)
  history('no levels', [take('core', 0, '0')], at('register'))
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '5999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  history('entering from machines.1', [wait(1), gone(9000)], M.at('workstation', { tick: 50, cycles: '777', cores: 900, memory: 800, supplies: 950, coolers: 3, upgrades: [{ item: 'clock', level: 9, bonus: 4500 }, { item: 'capacitor', level: 4, bonus: 240 }], research: [{ feature: 'lowPower', level: 12, bonusBps: 6000 }], plan: { order: ['lowPower'], ceiling: '9' }, boost: { startId: 'b', endTick: 200, cyclesFactor: 2, opsFactor: 3 } }))
  history('stronger and weaker bonuses in a later list', [wait(1)], { ...large, cycles: '5' }, D.edited(c => { c.catalogId = 'machines.3'; c.upgrades[0]!.bonus = 1300; c.upgrades[1]!.bonus = 100; c.designs[0]!.bonus = 25_000; c.upgrades.reverse() }))
  ask('a core for a large machine', large, { kind: 'buy', item: 'core', levels: 1 })
  ask('up to the next doubling', at('adder', { cycles: rich, cores: 30, memory: 40, supplies: 30, designs: built('bus') }), { kind: 'buy', item: 'memory', levels: 60 })
  ask('a design that needs all three parts', large, { kind: 'buy', item: 'fabric', levels: 1 })
  ask('research', large, { kind: 'startResearch', item: 'distributed' })
  ask('overclock', large, { kind: 'overclock' })
  ask('refused', at('register'), { kind: 'buy', item: 'fabric', levels: 1 })
})

collect('machines-3', put => {
  const { act, at, begin, boost, built, done, edited, gone, knows, learn, list, own, planOn, rebuild, rich, setOrders, skills, take, wait } = K
  const history = (name: string, events: K.SkillsEvent[], state?: K.Options['state'], catalog = skills) => put(name, 'evaluate', K.inputOf(events.map((e, i) => ({ ...e, eventId: `s${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  /** Fills in the right prices, for histories whose prices are not the point. */
  const priced = (name: string, events: K.SkillsEvent[], state: ReturnType<typeof at>) => {
    const sent: K.SkillsEvent[] = []
    for (const e of events) {
      const before = K.after([...sent, { ...e, action: { kind: 'wait' } }], { state }), a = e.action
      sent.push('quotedCost' in a ? { ...e, action: { ...a, quotedCost: K.offered(before, a.kind === 'buy' ? { kind: 'buy', item: a.item, levels: a.levels } : { kind: 'startResearch', item: a.item }).price! } } : e)
    }
    history(name, sent, state)
  }
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown, catalog = skills) => put(`quote: ${name}`, 'quote', { catalog, state, action })
  const much = { insights: 1000 }, branch = (i: number, last = 0) => skills.tree[i]!.places.map(p => p[p.length > 1 ? last : 0]!.item)
  const large = at('server', { ...much, cycles: rich, cores: 80_000_000, memory: 100_000_000, supplies: 100_000_000, designs: built('copper', 'bus', 'batch', 'process', 'knowledge', 'grid', 'contract'), upgrades: [own('clock', 40), own('branch', 30), own('cooler', 24), own('voltage', 20)], research: [done('parallelism', 10), done('lithography', 4), done('distributed', 30)] })
  const automated = at('processor', { ...much, cycles: '9'.repeat(14), cores: 400, memory: 300, supplies: 250, upgrades: [own('cooler', 24)], designs: built('copper', 'refresh'), skills: knows('orders', 'autoclock', 'tuning', 'rhythm') })
  history('new machine', [])
  history('the first stages', [take('core', 1, '40', 5), wait(1300), wait(1000)])
  history('steps between stages', [wait(5000)], at('adder', { operations: '40000000', cores: 30, memory: 20, supplies: 30, steps: 3 }))
  history('one skill of every kind', list.filter(s => !['twin', 'deepSleep', 'quick', 'autopilot'].includes(s.item)).map(s => learn(s.item, 3)), { ...large, boost: { startId: 'b', endTick: 200, cyclesBps: 20_000, opsBps: 30_000 }, jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '1', bonusBps: 500 }] })
  history('a rebuild', [rebuild([...branch(0, 1), 'orders'], 10), wait(100)], { ...large, skills: knows(...branch(0), ...branch(1)) })
  priced('two labs', [planOn(['parallelism', 'cooling'], rich), wait(3000), act({ kind: 'planOff' }), begin('distributed', '', 5000), begin('distributed', ''), wait(9000)], at('server', { ...much, cycles: rich, skills: knows(...branch(2)) }))
  history('eight hours with everything automatic', [gone(40_000), wait(3)], automated)
  history('designs only, with a reserve', [setOrders({ parts: false, upgrades: false, reserveBps: 7500 }), gone(3600), boost(5)], { ...automated, tick: 77 })
  put('a season without automation', 'evaluate', K.inputOf([{ ...gone(9000), eventId: 's1' }], { state: automated, mode: 'season' }))
  history('a stage, a step and automation on one second', [gone(1), learn('dense')], at('adder', { ...much, cycles: '9'.repeat(20), operations: '5999999999', steps: 5, skills: knows('orders', 'autoclock'), away: { used: 3599, allowance: 7200 }, plan: { order: ['parallelism'], ceiling: rich }, boost: { startId: 'b', endTick: 1, cyclesBps: 20_000, opsBps: 30_000 }, jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: 1, paid: '1', bonusBps: 500 }] }))
  for (const [name, e, s] of [
    ['a skill without the one above', learn('wide'), large], ['a skill twice', learn('dense'), { ...large, skills: knows('dense') }], ['old cost', learn('dense', 0, 3), large], ['too few Insights', learn('wide'), at('processor', { skills: knows('dense') })],
    ['a rebuild that is not there', rebuild([]), { ...large, rebuild: false }], ['settings without the skill', setOrders({}), large], ['every slot busy', begin('parallelism', '1'), { ...large, research: [], jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '1', bonusBps: 500 }] }]
  ] as [string, K.SkillsEvent, ReturnType<typeof at>][]) history(`refused: ${name}`, [e], s)
  history('a reserve above 90%', [setOrders({ reserveBps: 9001 })], automated)
  history('no such skill', [act({ kind: 'learn', item: 'wing', quotedInsights: 1 })], large)
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '5999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  history('entering from machines.1', [wait(1), gone(9000)], M.at('workstation', { tick: 50, cycles: '777', cores: 900, memory: 800, supplies: 950, coolers: 3, upgrades: [{ item: 'clock', level: 9, bonus: 4500 }], plan: { order: ['lowPower'], ceiling: '9' }, boost: { startId: 'b', endTick: 200, cyclesFactor: 2, opsFactor: 3 } }))
  history('entering from machines.2', [wait(1), gone(9000)], D.at('computer', { tick: 50, cycles: '777', cyclesRemainder: 5, operations: `3${'0'.repeat(19)}`, cores: 9000, memory: 8000, supplies: 9500, upgrades: [own('clock', 9), own('cooler', 3)], designs: D.built('copper', 'sleep'), job: { startId: 'j', feature: 'parallelism', level: 1, dueTick: 90, paid: '1', bonusBps: 500 }, plan: { order: ['lowPower'], ceiling: '9' } }))
  history('a later list with further goals and better skills', [wait(1), gone(9000)], { ...automated, cycles: '5', plan: { order: ['parallelism'], ceiling: '7' }, skills: knows('dense', 'orders') }, edited(c => { c.catalogId = 'machines.4'; c.stages[4]!.operations = `15${'0'.repeat(17)}`; c.tree[0]!.places[0]![0]!.effects[0]!.bonus = 30_000; c.tree[3]!.places[0]![0]!.effects[0]!.bonus = 1800; c.tree[3]!.places[0]![0]!.cost = 1; c.stages[2]!.steps[0]!.insights = 1005; c.tree.reverse() }))
  ask('Dense layout', large, { kind: 'learn', item: 'dense' })
  ask('Working together', { ...large, skills: knows(...branch(3).slice(0, 4)) }, { kind: 'learn', item: 'teamwork' })
  ask('a rebuild', { ...large, skills: knows(...branch(0)) }, { kind: 'rebuild', skills: branch(2, 1) })
  ask('a core with every skill', { ...large, skills: knows(...[0, 1, 2, 3].flatMap(i => branch(i, 1))) }, { kind: 'buy', item: 'core', levels: 1 })
  ask('research with two labs', { ...large, skills: knows(...branch(2)), jobs: [{ startId: 'j', feature: 'distributed', level: 31, dueTick: 50_000, paid: '1', bonusBps: 500 }] }, { kind: 'startResearch', item: 'distributed' })
  ask('overclock', { ...large, skills: knows(...branch(1, 1)) }, { kind: 'overclock' })
  ask('a further goal', large, { kind: 'buy', item: 'clock', levels: 3 }, edited(c => { c.stages[7]!.operations = '9'.repeat(43) }))
  ask('refused', large, { kind: 'learn', item: 'twin' })
})

// Only what machines.4 does differently. Everything else of rule 4 is pinned above.
collect('machines-4', put => {
  const { at, gone, knows, own, rich, wait } = K, plenty = '9'.repeat(170)
  const history = (name: string, events: K.SkillsEvent[], state?: K.Options['state']) => put(name, 'evaluate', K.inputOf(events.map((e, i) => ({ ...e, eventId: `s${i + 1}` })), { catalog: gentle, ...(state ? { state } : {}) }))
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: gentle, state, action })
  const take = (state: ReturnType<typeof at>, item: string, levels: number, after = 0) => K.act({ kind: 'buy', item, levels, quotedCost: K.buying(state, item, levels, gentle).price }, after)
  const large = { ...at('server', { insights: 1000, cycles: plenty, cores: 80_000_000, memory: 100_000_000, supplies: 100_000_000, unlocks: gentle.stages.slice(0, 7).map(s => K.reached(s.feature, 0, 'machines.4')) }), goal: K.goalOf('supercomputer', gentle), operations: K.goalOf('server', gentle).operations }
  history('new machine', [])
  history('one level of everything that compounds', gentle.upgrades.filter(u => u.compounds).map((u, i) => take(large, u.item, 1 + i % 3, 2)), large)
  history('a thousand levels at once', [take(large, 'clock', 1000), take(large, 'cache', 999), wait(5)], large)
  history('levels that compound and levels that add up', [take(large, 'voltage', 7), take(large, 'correction', 70), wait(100)], { ...large, skills: knows('labs', 'notes', 'refinement') })
  history('eight hours with everything automatic', [gone(40_000), wait(3)], { ...large, cycles: '9'.repeat(40), upgrades: [own('cooler', 24)], skills: knows('orders', 'autoclock', 'tuning', 'rhythm') })
  history('one level too many', [K.act({ kind: 'buy', item: 'clock', levels: 1001, quotedCost: '1' })], large)
  history('entering from machines.1', [wait(1), gone(9000)], M.at('workstation', { tick: 50, cycles: '777', cores: 900, memory: 800, supplies: 950, coolers: 3, upgrades: [{ item: 'clock', level: 9, bonus: 4500 }], plan: { order: ['lowPower'], ceiling: '9' } }))
  history('entering from machines.2', [wait(1), gone(9000)], D.at('computer', { tick: 50, cycles: '777', operations: `3${'0'.repeat(19)}`, cores: 9000, memory: 8000, supplies: 9500, upgrades: [own('clock', 90), own('branch', 7), own('cooler', 3)], designs: D.built('copper', 'sleep') }))
  history('entering from machines.3', [wait(1), gone(9000)], { ...at('workstation', { insights: 40, cycles: rich, cores: 90_000, memory: 80_000, supplies: 95_000, upgrades: [own('clock', 60), own('branch', 45), own('cooler', 24), own('voltage', 20)], skills: knows('dense', 'wide') }), tick: 50 })
  const plan = { order: ['parallelism', 'lowPower'], ceiling: rich }
  history('a plan needs its skill', [K.learn('labs'), K.planOn(plan.order, rich), wait(30)], large)
  history('refused: a plan without its skill', [K.planOn(plan.order, rich)], { ...large, skills: knows('dense') })
  history('a plan from before its skill', [K.planOn(['cooling'], rich), wait(30), K.planOff()], { ...large, plan })
  history('a rebuild that drops the skill for plans', [wait(3), K.rebuild(['dense']), wait(9000)], { ...large, plan, skills: knows('labs', 'dense') })
  ask('one level', { ...large, upgrades: [{ item: 'clock', level: 80, bonus: 38_754 }] }, { kind: 'buy', item: 'clock', levels: 1 })
  ask('as many as the balance pays for', { ...large, cycles: rich }, { kind: 'buy', item: 'vector', levels: 10 })
  ask('beyond the last level', { ...large, upgrades: [{ item: 'clock', level: 1000, bonus: 3_900_000_000_000 }] }, { kind: 'buy', item: 'clock', levels: 1 })
})

collect('networks-1', put => {
  const { act, at, auto, boost, broke, built, choose, done, edited, finished, gone, idle, knows, learn, networks, own, rebuild, rich, start, take, wait } = N
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = networks) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `n${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown, catalog = networks) => put(`quote: ${name}`, 'quote', { catalog, state, action })
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), next = (stage: string) => String(BigInt(N.goalOf(stage).operations) - 1n)
  /** A machine as large as the design expects at a stage. */
  const large = (stage: string, zeros: number, changes: Partial<ReturnType<typeof at>> = {}) => at(stage, { insights: 1000, cycles: rich, cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), upgrades: [own('clock', 40), own('branch', 30), own('cooler', 24), own('voltage', 20), own('hypervisor', 9)], designs: built('copper', 'grid', 'contract', 'sleep', 'backbone', 'blades'), research: [done('parallelism', 10), done('networkTheory', 3)], ...changes })
  const buy = (state: ReturnType<typeof at>, item: string, levels: string, after = 0) => take(item, levels, N.buying(state, item, levels).price, after), way = (item: string) => knows(...N.path(item))
  const everything = networks.tree.flatMap(b => b.places.map(p => p[0]!.item)), quantum = large('quantumComputer', 16), grid = large('computeGrid', 14), edge = large('edgeNetwork', 12), wealthy = { cycles: '9'.repeat(230) }
  history('new machine', [])
  history('Data Center brings links', [wait(1), wait(100)], large('supercomputer', 11, { links: '0', operations: next('dataCenter'), designs: [], upgrades: [] }))
  history('parts by the hundred quintillion', [buy({ ...quantum, ...wealthy }, 'core', '123456789012345678901', 3), buy({ ...quantum, ...wealthy }, 'link', n('5', 20)), wait(50)], { ...quantum, ...wealthy })
  history('designs with two effects', [buy({ ...edge, ...wealthy, cores: n('9', 14), supplies: n('9', 16), links: n('9', 14) }, 'aisles', '1'), buy({ ...edge, ...wealthy, cores: n('9', 14), supplies: n('9', 16), links: n('9', 14) }, 'edgeNodes', '1', 5), wait(9)], { ...edge, ...wealthy, cores: n('9', 14), supplies: n('9', 16), links: n('9', 14) })
  history('one job of each length', [start('weather'), wait(3000), boost(), wait(700), start('proteins'), gone(20_000), start('primes'), wait(29_000)], { ...edge, cycles: '7', jobs: [{ startId: 'j', feature: 'cooling', level: 9, dueTick: 90_000, paid: '1', bonusBps: 500 }] })
  history('twelve hours with everything automatic', [gone(50_000), wait(3)], { ...grid, cycles: n('9', 40), skills: knows(...everything) })
  history('automatic jobs off', [auto(false), gone(4000), auto(true), gone(4000)], { ...grid, cycles: '5', skills: way('autoJobs') })
  history('both paths of a branch', [learn('lanes'), learn('autoJobs', 5), learn('secondJob', 5), learn('priority', 5), start('weather'), start('traffic', 5), wait(4000)], grid)
  history('a rebuild while two jobs run', [rebuild(['lanes', 'autoJobs', 'bundles'], 60), gone(9000)], { ...grid, cycles: '5', skills: knows('lanes', 'secondJob', 'reputation'), tasks: { ...idle, running: [{ item: 'crash', startId: 'a', seconds: 10_800, size: n('4', 60), done: n('1', 60), pay: '5555' }, { item: 'search', startId: 'b', seconds: 3600, size: n('4', 60), done: n('1', 59), pay: '2880000' }] } })
  history('the Grand Challenge from start to choice', [wait(1), wait(60), choose('errorFree', 5), start('weather'), wait(9)], { ...grid, operations: next('quantumComputer') }, edited(c => { c.challenges[0]!.operations = n('1', 51) }))
  history('lab time for two projects', [wait(1), wait(1), wait(1500)], { ...edge, cycles: '5', jobs: [{ startId: 'j', feature: 'cooling', level: 9, dueTick: 900, paid: '1', bonusBps: 500 }, { startId: 'k', feature: 'pipelining', level: 2, dueTick: 700, paid: '1', bonusBps: 600 }], tasks: { ...idle, labSeconds: 1000 } })
  history('a stage while a job, a Challenge and a plan run', [wait(1), wait(100)], { ...quantum, operations: next('neuralNetwork'), plan: { order: ['quantumAlgorithms'], ceiling: rich }, challenge: { item: 'firstThought', goal: n('9', 80), done: '7' }, tasks: { ...idle, running: [{ item: 'medicine', startId: 'a', seconds: 28_800, size: n('5', 70), done: '9', pay: '23040000' }, { item: 'weather', startId: 'b', seconds: 3600, size: n('5', 70), done: '9', pay: '77' }] } })
  for (const [name, e, s] of [
    ['a link before Data Center', take('link', '1', '1'), large('supercomputer', 9)], ['a job before Edge Network', start('weather'), large('dataCenter', 11)], ['a job that is not on offer', start('traffic'), edge], ['no free slot', start('traffic'), { ...edge, tasks: { ...idle, running: [{ item: 'weather', startId: 'a', seconds: 3600, size: n('4', 60), done: '0', pay: '5' }] } }],
    ['a skill on the closed path', learn('reputation'), { ...grid, skills: knows('lanes') }], ['a branch that is closed', learn('lanes'), large('dataCenter', 11)], ['a choice too early', choose('photonic'), quantum], ['a Breakthrough twice', choose('photonic'), { ...quantum, challengesDone: ['firstThought'], breakthroughs: broke('photonic') }], ['a switch without its skill', auto(false), grid]
  ] as [string, N.NetworksEvent, ReturnType<typeof at>][]) history(`refused: ${name}`, [e], s)
  history('a number of levels as an integer', [act({ kind: 'buy', item: 'core', levels: 1, quotedCost: '1' } as never)], edge)
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '5999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  history('entering from machines.2', [wait(1), gone(9000)], D.at('computer', { tick: 50, cycles: '777', operations: `3${'0'.repeat(19)}`, cores: 9000, memory: 8000, supplies: 9500, upgrades: [own('clock', 9), own('cooler', 3)], designs: D.built('copper', 'sleep') }))
  history('entering from machines.4 after a long wait', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks', 'twin', 'labs'), plan: { order: ['cooling', 'parallelism'], ceiling: '9' } }), operations: N.goalOf('quantumComputer').operations, goal: { feature: 'supercomputer', operations: gentle.stages[7]!.operations } })
  history('a later list with better and further values', [wait(1)], { ...quantum, cycles: '5', breakthroughs: broke('errorFree'), challengesDone: ['firstThought'], skills: knows('lanes') }, edited(c => { c.catalogId = 'networks.2'; c.stages[12]!.operations += '0'; c.breakthroughs[2]!.effects[1]!.bonus = 12_000; c.designs[0]!.effects.push({ raises: 'cycles', bonus: 500 }); c.tree[4]!.places[0]![0]!.effects[0]!.bonus = 22_000; c.tasks.kinds.reverse() }))
  ask('ten links', edge, { kind: 'buy', item: 'link', levels: '10' })
  ask('as many cores as the balance pays for', { ...quantum, ...wealthy }, { kind: 'buy', item: 'core', levels: '1' })
  ask('a job with bonuses', { ...quantum, skills: knows('lanes', 'secondJob', 'reputation', 'autoclock'), breakthroughs: broke('errorFree'), challengesDone: ['firstThought'], tasks: { ...idle, finished: finished('weather') } }, { kind: 'startTask', item: 'traffic' })
  ask('a job while no slot is free', { ...edge, tasks: { ...idle, running: [{ item: 'weather', startId: 'a', seconds: 3600, size: n('4', 60), done: '0', pay: '5' }] } }, { kind: 'startTask', item: 'traffic' })
  ask('a Breakthrough', { ...quantum, challengesDone: ['firstThought'] }, { kind: 'chooseBreakthrough', item: 'stacked' })
  ask('Second job', { ...grid, skills: knows('lanes') }, { kind: 'learn', item: 'secondJob' })
})

collect('networks-2', put => {
  const { begin, boost, built, choose, done, gone, idle, knows, own, rich, start, wait } = N, { at, edited, fixed } = F
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = fixed) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `f${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), next = (stage: string) => String(BigInt(F.goalOf(stage).operations) - 1n)
  const large = (stage: string, zeros: number, make: typeof at = at) => make(stage, { insights: 1000, cycles: n('5', 40), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: N.names.indexOf(stage) > 7 ? n('35', zeros) : '0', upgrades: [own('clock', 40), own('cooler', 24)], designs: built('copper', 'bus', 'grid'), research: [done('parallelism', 9)], challengesDone: ['firstThought'], steps: N.steps(fixed).findIndex(x => x.id === `${stage}.1`) + 1 })
  history('new machine', [])
  history('the first hour', [wait(900), boost(), wait(1500), wait(1200)])
  for (const [before, stage] of [['logicGate', 'register'], ['register', 'adder'], ['workstation', 'server'], ['supercomputer', 'dataCenter'], ['edgeNetwork', 'computeGrid']] as const) history(`${stage} changes no price`, [wait(1), wait(100)], { ...large(before, 9), plan: { order: ['parallelism'], ceiling: '5' }, operations: next(stage), cycles: '777' })
  history('a job through a stage', [start('weather'), wait(1), wait(4000)], { ...large('edgeNetwork', 24), operations: next('computeGrid') })
  history('the Grand Challenge and its choice', [wait(1), wait(60), choose('errorFree', 5)], { ...large('computeGrid', 26), challengesDone: [], operations: next('quantumComputer') }, edited(c => { c.challenges[0]!.operations = n('1', 51) }))
  history('a day away with orders', [gone(50_000), wait(3)], { ...large('quantumComputer', 26), skills: knows('dense', 'labs', 'orders') })
  for (const stage of ['register', 'processor', 'server', 'supercomputer', 'dataCenter', 'neuralNetwork']) history(`entering from networks.1 at ${stage}`, [wait(1), gone(9000)], { ...large(stage, 12, N.at), tick: 50, plan: { order: ['parallelism'], ceiling: '99' }, tasks: idle, cycles: '7' })
  history('entering in the middle of everything', [wait(100), begin('cooling', '1')], { ...large('computeGrid', 14, N.at), jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '5', bonusBps: 500 }], boost: { startId: 'b', endTick: 99, cyclesBps: 90_000, opsBps: 90_000 }, tasks: { ...idle, running: [{ item: 'weather', startId: 'a', seconds: 3600, size: n('4', 60), done: '5', pay: '777' }] }, challengesDone: [] })
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '5999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  history('entering from machines.2', [wait(1), gone(9000)], D.at('computer', { tick: 50, cycles: '777', cores: 9000, memory: 8000, supplies: 9500, designs: D.built('copper', 'sleep') }))
  history('entering from machines.4', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks') }) })
  history('a later list with a further goal', [wait(1)], { ...large('server', 12), cycles: '5' }, edited(c => { c.catalogId = 'networks.3'; c.stages[7]!.operations += '0' }))
  history('a stage that raises prices is refused', [wait(1)], undefined, edited(c => { c.stages[3]!.prices = 2 }))
  history('a price level is refused', [wait(1)], at('server', { priceLevel: '80' }))
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: fixed, state, action })
  ask('a level of Clock speed at the end', { ...large('neuralNetwork', 30), cycles: rich }, { kind: 'buy', item: 'clock', levels: '1' })
  ask('as many cores as the balance pays for', large('dataCenter', 12), { kind: 'buy', item: 'core', levels: '1' })
  ask('a project', { ...large('server', 12), cycles: rich }, { kind: 'startResearch', item: 'cooling' })
})

collect('awakening-1', put => {
  const { boost, done, gone, knows, own, wait } = N, { at, awake, edited, join, later, mates, rung, train } = A
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = awake) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `a${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), before = (step: string) => String(BigInt(rung(step).operations) - 1n)
  const large = (step: string, zeros: number, changes: Parameters<typeof at>[1] = {}) => at(step, { cycles: n('5', 90), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), upgrades: [own('clock', 40), own('cooler', 24)], research: [done('parallelism', 9)], skills: knows('lanes', 'secondJob', 'autoJobs'), ...changes })
  const everyone = mates(['dynamo', 70], ['frost', 20], ['pulse', 65], ['hunch', 19], ['chorus', 400], ['quirk', 6], ['atlas', 61], ['echo', 0], ['void', 199])
  history('new machine', [])
  for (const step of ['artificialIntelligence.1', 'artificialIntelligence.3', 'generalIntelligence.1', 'planetaryComputer.5']) {
    const all = A.rungs, i = all.findIndex(r => r.id === step), earlier = all[i - 1]!
    history(`${step} and who comes with it`, [wait(1), wait(100), gone(4000)], large(earlier.id, 33, { operations: before(step), cycles: '777' }))
  }
  history('a job for a companion and the next one', [train('weather', 'frost'), later('proteins', 'dynamo', 5), later('primes', undefined, 5), wait(4000), gone(30_000)], large('generalIntelligence.2', 38))
  history('days of automatic jobs', [train('primes', 'dynamo'), gone(200_000), wait(5)], large('superintelligence.2', 42, { companions: everyone.slice(0, 5) }))
  history('Overclock with Pulse, research running', [boost(), wait(30)], large('generalIntelligence.3', 38, { companions: everyone.slice(0, 5), jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 90_000, paid: '5', bonusBps: 500 }] }))
  history('results of pairs and an exchange', [join('coldRooms'), join('goodGuess', undefined, 5), join('hotStart', 0, 9), wait(20)], large('planetaryNetwork.2', 50, { companions: everyone, exchange: true }))
  history('a stage makes an exchange free', [wait(1), wait(5)], large('superintelligence.5', 42, { operations: before('autonomousFactory.1') }))
  history('orders with Atlas', [gone(50_000), wait(3)], large('planetaryComputer.2', 54, { companions: everyone, skills: knows('orders', 'lanes', 'secondJob', 'autoJobs'), orders: { parts: true, upgrades: true, designs: false, reserveBps: 1000 } }))
  for (const stage of ['register', 'supercomputer', 'computeGrid', 'neuralNetwork']) history(`entering from networks.2 at ${stage}`, [wait(1), gone(9000)], { ...F.at(stage), tick: 50, cycles: '7' })
  history('entering from foundation.1', [wait(1)], machine({ tick: 50, operations: '5999000', cycles: '5000', cores: 30, memory: 20, researchLevel: 1, researchBonusBps: 500, repeatCeiling: '900', unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')].map(u => ({ ...u, catalogId: 'foundation.1' })) }))
  history('entering from machines.4', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks') }) })
  history('a companion that is not there', [train('weather', 'void')], large('artificialIntelligence.2', 33))
  history('a next job that is not on offer', [later('harmony')], large('generalIntelligence.5', 38))
  history('a later list with other strengths', [wait(1)], large('artificialIntelligence.5', 33), edited(c => { c.catalogId = 'awakening.2'; c.companions!.kinds[0]!.effects[0]!.bonus = 900 }))
  history('a choice of pairs under networks.2 is refused', [join('coldRooms')], F.at('neuralNetwork'), F.fixed)
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: awake, state, action })
  ask('a level of Clock speed at the end', large('planetaryComputer.5', 57, { companions: everyone }), { kind: 'buy', item: 'clock', levels: '1' })
  ask('as many cores as the balance pays for', large('superintelligence.1', 42), { kind: 'buy', item: 'core', levels: '1' })
  ask('a job', large('generalIntelligence.2', 38), { kind: 'startTask', item: 'weather', companion: 'pulse' })
  ask('a result of a pair', large('generalIntelligence.2', 38), { kind: 'choosePair', item: 'coldRooms' })
})

collect('expansion-1', put => {
  const { boost, done, gone, knows, own, wait } = N, { at, edited, lead, open, post, rung, rungs, wide } = E
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = wide) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), before = (step: string) => String(BigInt(rung(step).operations) - 1n)
  const large = (step: string, zeros: number, changes: Parameters<typeof at>[1] = {}) => at(step, { cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), upgrades: [own('clock', 40), own('cooler', 24)], research: [done('parallelism', 9)], skills: knows('lanes', 'secondJob', 'autoJobs'), ...changes })
  const three = [post('orbit', 'dynamo', 18, 215_990), post('moon', 'echo', 9, 4), post('sun', 'pulse', 3)], five = [...three, post('jupiter', 'void'), post('proxima', 'hunch', 24, 9)], auto = { ...at('lunarGrid.1').tasks, auto: true }
  history('new machine', [])
  for (const step of ['orbitalComputer.1', 'lunarGrid.1', 'matrioshkaBrain.1', 'interstellarNetwork.5']) {
    const earlier = rungs[rungs.findIndex(r => r.id === step) - 1]!
    history(`${step} and what it opens`, [wait(1), wait(100), gone(4000)], large(earlier.id, 58, { operations: before(step), cycles: '777' }))
  }
  history('the first outpost and its race', [open('orbit', 'echo'), wait(200), gone(5000)], large('orbitalComputer.1', 57))
  history('two outposts, and their leaders trade places', [open('moon', 'void'), wait(30), lead('orbit', 'void', 5), wait(60)], large('lunarGrid.2', 61, { leaderChange: true, outposts: [post('orbit', 'frost', 8)] }))
  history('jobs push the one of their companion and the one behind', [A.train('weather', 'echo'), A.later('proteins', 'frost', 5), wait(4000), gone(30_000)], large('dysonSwarm.2', 66, { outposts: three }))
  history('a whole day alone', [gone(90_000), wait(5)], large('dysonSwarm.4', 68, { outposts: three, tasks: auto, spareSeconds: 77 }))
  history('Overclock counts for outposts', [boost(), wait(60)], large('dysonSwarm.1', 66, { outposts: three }))
  history('the first layer ends and what is left waits', [wait(20), wait(20)], large('dysonSwarm.1', 66, { outposts: three.slice(0, 1) }))
  history('later layers', [gone(50_000), wait(9)], large('interstellarNetwork.2', 77, { outposts: five, tasks: auto, breakthroughs: [{ item: 'lightBridges', bonuses: [2000] }], challengesDone: ['firstThought', 'firstChoice', 'longCall'] }))
  history('orders with Atlas as a leader', [gone(40_000), wait(3)], large('matrioshkaBrain.2', 72, { outposts: [post('orbit', 'atlas', 19)], skills: knows('orders', 'lanes', 'secondJob'), orders: { parts: true, upgrades: true, designs: false, reserveBps: 1000 } }))
  history('amounts of a thousand digits', [wait(40)], large('interstellarNetwork.5', 80, { cycles: '9'.repeat(1000), outposts: five }))
  for (const step of ['artificialIntelligence.1', 'planetaryComputer.5']) history(`entering from awakening.1 at ${step}`, [wait(1), gone(9000)], { ...A.at(step), tick: 50, cycles: '7' })
  history('entering from networks.2', [wait(1), gone(9000)], { ...F.at('neuralNetwork'), tick: 50, cycles: '7' })
  history('entering from machines.4', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks') }) })
  history('a place that is closed', [open('proxima', 'void')], large('lunarGrid.2', 61)); history('a leader who leads already', [open('moon', 'frost')], large('lunarGrid.2', 61, { outposts: [post('orbit', 'frost', 8)] })); history('no change is free', [lead('orbit', 'void')], large('lunarGrid.2', 61, { outposts: [post('orbit', 'frost', 8)] }))
  history('a later list with a larger share', [wait(1)], large('lunarGrid.2', 61, { outposts: [post('orbit', 'frost', 8)] }), edited(c => { c.catalogId = 'expansion.2'; c.outposts!.places[0]!.bonus = 1400 }))
  history('an outpost under awakening.1 is refused', [open('orbit', 'void')], A.at('planetaryComputer.5'), A.awake)
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: wide, state, action })
  ask('a level of Clock speed at the end', large('interstellarNetwork.5', 80, { outposts: five }), { kind: 'buy', item: 'clock', levels: '1' })
  ask('an outpost', large('lunarGrid.2', 61, { outposts: three.slice(0, 1) }), { kind: 'openOutpost', item: 'moon', companion: 'echo' })
  ask('another leader', large('lunarGrid.2', 61, { leaderChange: true, outposts: three.slice(0, 2) }), { kind: 'leadOutpost', item: 'moon', companion: 'dynamo' })
  ask('a job that pushes', large('lunarGrid.2', 61, { outposts: three.slice(0, 2) }), { kind: 'startTask', item: 'weather', companion: 'echo' })
})

collect('infinite-1', put => {
  const { boost, done, gone, knows, own, wait } = N, { at, edited, ending, heart, laws, lines, owned, pick, rung, rungs, sky, vast } = I
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = vast) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), before = (step: string) => String(BigInt(rung(step).operations) - 1n), [gravity, suns, moons, animals] = laws as [string, string, string, string]
  const five = [E.post('orbit', 'dynamo', 30, 90), E.post('moon', 'echo', 25, 4), E.post('sun', 'pulse', 22), E.post('jupiter', 'void', 14), E.post('proxima', 'hunch', 24, 9)]
  const large = (step: string, zeros: number, changes: Parameters<typeof at>[1] = {}) => at(step, { cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), upgrades: [own('clock', 40), own('cooler', 24)], research: [done('parallelism', 9)], skills: knows('lanes', 'secondJob', 'autoJobs'), outposts: five, ...changes })
  const after = (full: number, changes: Parameters<typeof sky>[1] = {}) => sky([], { begun: 15 * full, done: 15 * full, full, laws: owned(Object.fromEntries(laws.map((l, i) => [l, [10 * full, Math.floor((full + i) / 6)] as [number, number]]))), heart: suns, ...changes })
  history('new machine', [])
  for (const step of ['galacticIntelligence.1', 'realitySimulator.1', 'digitalSingularity.5']) history(`${step} and what it opens`, [wait(1), wait(100), gone(4000)], large(rungs[rungs.findIndex(r => r.id === step) - 1]!.id, 84, { operations: before(step), cycles: '777' }))
  history('the first universe', [pick([gravity, suns], 1), wait(60), gone(9000)], large('galacticIntelligence.1', 85))
  history('a universe ends, its line lights and the next one follows', [pick([gravity, moons], 3), wait(5), gone(3000)], large('blackHoleComputer.2', 90, { universes: sky([lines[0]!], { begun: 2, done: 1, laws: owned({ [gravity]: [1], [suns]: [1] }), stars: [{ star: 1, begun: 2, lit: [lines[0]!] }], running: [ending(2, [suns, moons])] }) }))
  history('a law and a star become full', [wait(3), heart(animals, 2), wait(30)], large('digitalSingularity.5', 125, { universes: { ...sky(lines.slice(0, 14)), begun: 15, laws: owned({ [gravity]: [10] }), stars: [{ star: 1, begun: 15, lit: lines.slice(0, 14) }], running: [ending(15, lines[14]!)] } }))
  history('lines repeat until a law opens', [wait(4), wait(4)], large('blackHoleComputer.1', 90, { universes: { ...sky(lines.slice(0, 3)), begun: 4, stars: [{ star: 1, begun: 4, lit: lines.slice(0, 3) }], running: [ending(4, [suns, moons])] } }))
  history('later stars, with two at once', [wait(20), gone(86_400), wait(9)], large('digitalSingularity.5', 140, { operations: n('4', 420), universes: after(5) }))
  history('a hundred stars, beyond the list', [wait(20), pick([suns, moons], 1503), wait(900)], large('digitalSingularity.5', 400, { operations: n('4', 1300), speed: n('7', 500), universes: after(100) }))
  history('a Breakthrough for a full star', [N.act({ kind: 'chooseBreakthrough', item: 'stacked' }), wait(9)], large('digitalSingularity.5', 125, { challengesDone: vast.challenges.map(c => c.item), breakthroughs: ['photonic', 'joinedMinds', 'lightBridges', 'perfectCopies'].map(item => ({ item, bonuses: vast.breakthroughs.find(b => b.item === item)!.effects.map(e => e.bonus) })), universes: after(1) }))
  history('Overclock with Two suns', [boost(), wait(60)], large('digitalSingularity.5', 125, { universes: after(2) }))
  history('days of automatic jobs and universes', [gone(90_000), wait(5)], large('universeEngine.2', 104, { tasks: { ...at('universeEngine.2').tasks, auto: true }, universes: sky(lines.slice(0, 6), { laws: owned({ [gravity]: [10], [suns]: [3] }) }) }))
  history('amounts of four thousand digits', [wait(40)], large('digitalSingularity.5', 1290, { cycles: '9'.repeat(4096), universes: after(300) }))
  for (const step of ['orbitalComputer.1', 'interstellarNetwork.5']) history(`entering from expansion.1 at ${step}`, [wait(1), gone(9000)], { ...E.at(step), tick: 50, cycles: '7' })
  history('entering from awakening.1', [wait(1), gone(9000)], { ...A.at('planetaryComputer.5'), tick: 50, cycles: '7' })
  history('entering from machines.4', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks') }) })
  history('a law that is closed', [pick([gravity, 'richGround'], 1)], large('galacticIntelligence.2', 85)); history('a line that is lit', [pick(lines[0]!, 2)], large('galacticIntelligence.2', 85, { universes: sky([lines[0]!]) })); history('no star is full', [heart(suns)], large('galacticIntelligence.2', 85))
  history('a later list with stronger hearts', [wait(1)], large('digitalSingularity.5', 125, { universes: after(8) }), edited(c => { c.catalogId = 'infinite.2'; for (const l of c.universes!.laws) l.heart += 1000 }))
  history('a universe under expansion.1 is refused', [pick([gravity, suns], 1)], E.at('interstellarNetwork.5'), E.wide)
  const ask = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: vast, state, action })
  ask('a level of Clock speed at the end', large('digitalSingularity.5', 125, { universes: after(3) }), { kind: 'buy', item: 'clock', levels: '1' })
  ask('a pair', large('galacticIntelligence.2', 85), { kind: 'chooseUniverse', laws: [gravity, suns], number: 1 })
  ask('a heart', large('digitalSingularity.5', 125, { universes: { ...after(6), laws: owned({ [suns]: [60, 5] }) } }), { kind: 'chooseHeart', item: suns })
})

collect('tree-1', put => {
  const { act, boost, done, gone, own, wait } = N, { at, crowns, edited, knows, learn, list, order, price, rung, rungs, skill, tall } = T, { ending, laws, lines, owned, sky } = I
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = tall) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), before = (step: string) => String(BigInt(rung(step).operations) - 1n), every = list.filter(s => !s.levelBps && !list.some(o => o !== s && tall.tree.some(b => b.places.some(p => p.indexOf(o) >= 0 && p.indexOf(s) > p.indexOf(o))))).map(s => s.item)
  const five = [E.post('orbit', 'dynamo', 30, 90), E.post('moon', 'echo', 25, 4), E.post('sun', 'pulse', 22), E.post('jupiter', 'void', 14), E.post('proxima', 'hunch', 24, 9)]
  const large = (step: string, zeros: number, changes: Parameters<typeof at>[1] = {}) => at(step, { cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), upgrades: [own('clock', 40), own('cooler', 24)], research: [done('parallelism', 9)], outposts: five, insights: 90_000, ...changes })
  const end = (changes: Parameters<typeof at>[1] = {}) => large('digitalSingularity.5', 125, { skills: knows(...every), ...changes }), orders = { parts: true, upgrades: true, designs: true, reserveBps: 1000 }
  history('new machine', [])
  for (const step of ['neuralNetwork.1', 'orbitalComputer.1', 'digitalSingularity.5']) { const i = rungs.findIndex(r => r.id === step); history(`${step}, its Insights and what it opens`, [wait(1), wait(100), gone(4000)], large(rungs[i - 1]!.id, i > 70 ? 84 : 40, { operations: before(step), cycles: '777', ...(i < 56 ? { outposts: [] } : {}) })) }
  for (const b of tall.tree) {
    const far = b.places.flat().filter(s => s.from && !s.levelBps).map(s => s.item), crown = b.places.at(-1)![0]!, first = new Set(far.flatMap(T.below).filter(x => !far.includes(x)))
    history(`${b.name}, skill by skill, and three levels of its crown`, [...far.flatMap(x => [learn(x), wait(7), gone(5000)]), ...[1, 2, 3].map(l => learn(crown.item, price(crown, l))), wait(60), gone(9000)], large('digitalSingularity.5', 125, { skills: knows(...first), tick: 1000, pairs: [A.result('hotStart')], universes: { ...sky(lines.slice(0, 3)), begun: 4, stars: [{ star: 1, begun: 4, lit: lines.slice(0, 3) }], running: [ending(4, lines[3]!)] } }))
  }
  history('everything at once', [boost(), wait(700), wait(1300), gone(4000), wait(5)], end({ orders, skills: knows(...every, 'orders'), tasks: { ...at('digitalSingularity.5').tasks, auto: true }, universes: sky(lines.slice(0, 6), { laws: owned({ [laws[0]!]: [10], [laws[1]!]: [3] }) }) }))
  history('an order by hand', [order(), order(), wait(5)], end({ orders, skills: knows(...every, 'orders') }))
  history('a universe ends and a star is full', [wait(3), wait(30)], end({ universes: { ...sky(lines.slice(0, 14)), begun: 15, laws: owned({ [laws[0]!]: [10] }), stars: [{ star: 1, begun: 15, lit: lines.slice(0, 14) }], running: [ending(15, lines[14]!)] } }))
  history('a rebuild turns a choice', [act({ kind: 'rebuild', skills: knows(...every).map(k => k.item === 'twin' ? 'scaling' : k.item), quotedInsights: knows(...every).reduce((sum, k) => sum + k.cost, 0) }), wait(1)], end({ rebuild: true, pairs: [A.result('hotStart')], universes: sky(lines.slice(0, 2)) }))
  history('too few Insights', [learn(crowns[0]!.item)], end({ insights: knows(...every).reduce((sum, k) => sum + k.cost, 30) })); history('less than what was paid', [wait(1)], end({ insights: 3, skills: [] })); history('a crown before the ending', [learn(crowns[0]!.item)], large('digitalSingularity.4', 120, { skills: knows(...every) })); history('an old price for a crown', [learn(crowns[0]!.item), learn(crowns[0]!.item)], end())
  for (const step of ['supercomputer.1', 'planetaryComputer.5', 'digitalSingularity.5']) history(`entering from infinite.3 at ${step}`, [wait(1), gone(9000)], { ...I.at(step), tick: 50, cycles: '7' })
  history('entering from machines.4', [wait(1), gone(9000)], { ...K.at('supercomputer', { tick: 50, cycles: '777', cores: 9_000_000, memory: 8_000_000, supplies: 9_500_000, designs: D.built('copper', 'sleep'), skills: K.knows('dense', 'masks') }) })
  history('a later list that pays more', [wait(1)], end(), edited(c => { c.catalogId = 'tree.2'; for (const s of c.stages) for (const x of s.steps) x.insights += 1; c.universes!.insights!.each += 5 }))
  const quote = (name: string, state: ReturnType<typeof at>, action: unknown) => put(`quote: ${name}`, 'quote', { catalog: tall, state, action })
  quote('ten cores with free ones', end(), { kind: 'buy', item: 'core', levels: '10' }); quote('an order', end({ orders, skills: knows(...every, 'orders') }), { kind: 'placeOrder' }); quote('the next level of a crown', end({ skills: knows(...every, [crowns[0]!.item, 4]) }), { kind: 'learn', item: crowns[0]!.item })
  quote('a skill that gives once', large('digitalSingularity.5', 125, { skills: knows(...T.below('openingParty').filter(x => x !== 'openingParty')) }), { kind: 'learn', item: 'openingParty' }); expect(skill('openingParty').cost).toBeGreaterThan(0)
})

collect('perks-1', put => {
  const { act, gone, wait } = N, { at, knows } = T, { edited, learn, owns, perked, perks, price } = P
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = perked) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), five = [E.post('orbit', 'dynamo', 30, 90), E.post('moon', 'echo', 25, 4)], skills = knows('dense', 'longBurst', 'labs')
  const large = (step: string, zeros: number, changes: Parameters<typeof at>[1] = {}) => at(step, { cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), research: [N.done('parallelism', 9)], insights: 90_000, skills, ...(zeros > 60 ? { outposts: five } : {}), ...changes })
  const end = (changes: Parameters<typeof at>[1] = {}) => large('digitalSingularity.5', 125, changes)
  history('new machine', [])
  for (const k of perks) history(`${k.name}, three levels and what they change`, [1, 2, 3].flatMap(l => [learn(k.item, price(k.item, l)), wait(60), gone(4000)]), end({ universes: I.sky(I.lines.slice(0, 2)) }))
  history('two levels with the first stage', [learn('perkCycles'), learn('perkCycles', price('perkCycles', 2)), learn('perkCycles', price('perkCycles', 3))], large('neuralNetwork.1', 24))
  history('two more with the next one', [learn('perkCycles', price('perkCycles', 3)), learn('perkCompanions'), wait(9)], large('artificialIntelligence.1', 30, { skills: [...skills, owns('perkCycles', 2)] }))
  history('before its step', [learn('perkCycles')], large('quantumComputer.5', 20)); history('the last level', [learn('perkJobs', price('perkJobs', 16))], end({ skills: [...skills, owns('perkJobs', 15)] }))
  history('an old price', [learn('perkCycles', 5)], end()); history('too few Insights', [learn('perkCycles')], end({ skills: knows('dense').map(k => ({ ...k, cost: 89_997 })) }))
  const all = [...knows('dense', 'longBurst', 'labs', 'twin'), owns('perkAway', 4)], rebuild = (...items: string[]) => act({ kind: 'rebuild', skills: items, quotedInsights: 0 })
  history('a rebuild without its perk', [rebuild('dense', 'longBurst', 'labs')], end({ rebuild: true, skills: all }))
  history('entering from tree.1 with skills', [wait(1), learn('perkOperations'), gone(9000)], { ...T.at('digitalSingularity.5', { cycles: n('5', 300), skills, insights: 9000 }), tick: 50 })
  history('a later list opens fewer levels', [wait(1), learn('perkAway', price('perkAway', 5))], large('artificialIntelligence.1', 30, { skills: [...skills, owns('perkAway', 4)] }), edited(c => { c.catalogId = 'perks.2'; c.perks!.each = 1 }))
  const quote = (name: string, state: ReturnType<typeof at>, item: string) => put(`quote: ${name}`, 'quote', { catalog: perked, state, action: { kind: 'learn', item } })
  for (const k of perks) quote(`the next level of ${k.name}`, end({ skills: [...skills, owns(k.item, 7)] }), k.item)
  quote('a perk that is not open', large('neuralNetwork.1', 24), 'perkUniverses')
})

collect('daily-1', put => {
  const { boost, gone, wait } = N, { DAY, at, begin, edited, fresh, goal, left, list, open, rules, swap } = Y
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = list) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), rich = (zeros: number, changes: Parameters<typeof at>[2] = {}) => ({ cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros), ...changes })
  const five = [E.post('orbit', 'dynamo', 30, 90), E.post('moon', 'echo', 25, 4)], mates = { companions: [{ item: 'dynamo', lessons: 0 }, { item: 'echo', lessons: 4000 }], outposts: five }, turning = (s: ReturnType<typeof at>, seconds: number, week = false) => ({ ...s, daily: { ...s.daily!, shift: left(s, seconds, week) } })
  history('new machine', [])
  for (const [step, zeros] of [['computer.1', 3], ['computeGrid.3', 15], ['neuralNetwork.1', 24], ['generalIntelligence.2', 40], ['lunarGrid.4', 70], ['digitalSingularity.5', 125]] as const) {
    const posts = zeros > 60 ? mates : {}
    history(`Daily starts at ${step} and a week begins`, [begin(4000), wait(60), boost(), gone(5000), gone(4000)], fresh(step, rich(zeros, posts)))
  }
  history('it cannot start before its step', [begin(5)], fresh('processor.1')); history('it cannot start twice', [begin(5), begin(6)], fresh('computer.1')); history('too far away', [begin(604_801)], fresh('computer.1'))
  const first = rules.kinds.slice(0, 5), few = rich(3, { cycles: n('5', 20), cores: '40' }), price = (item: string, levels: number) => N.buying(at('computer.1', {}, few), item, levels, list).price
  history('parts finish a goal', [N.take('core', 100, price('core', 100)), open(1), wait(5)], at('computer.1', { goals: first.map(k => goal(k.item, 100)) }, few))
  const close = String(BigInt(T.rung('digitalSingularity.5').operations) - 1n), busy = [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: T.still('digitalSingularity.4').tick + 500, paid: '5', bonusBps: 1 }]
  for (const k of rules.kinds) history(`${k.name} in a few hours`, [boost(), wait(200), gone(4000), boost(), gone(5000), wait(30)], at('digitalSingularity.4', { goals: [goal(k.item, k.item === 'spend' ? 10n ** 300n : k.item === 'operations' ? 10n ** 100n : k.item === 'overclocks' ? 2 : 1)], next: 3 }, rich(120, { operations: close, jobs: busy, ...mates, skills: T.knows('dense', 'orders'), orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 }, tasks: { ...T.at('digitalSingularity.4').tasks, auto: true } })))
  for (const p of rules.prizes.filter(p => [1, 15, 20, 30].includes(p.at))) history(`the prize of ${p.at} goals`, [boost(), wait(3), open(p.at), wait(5)], at('neuralNetwork.3', { done: p.at - 1, goals: [goal('overclocks', 5, 4)] }, rich(24)))
  const waiting = { done: 26, prizes: [{ at: 1, cycles: n('7', 20) }, { at: 20, insights: 12 }, { at: 25, insights: 24 }], goals: [goal('operations', 10n ** 60n), goal('parts', 100, 99)] }
  history('a day turns', [gone(900), wait(5)], turning(at('neuralNetwork.3', waiting, rich(24)), 500)); history('a week turns and pays what waits', [gone(900), wait(5)], turning(at('neuralNetwork.3', waiting, rich(24)), 500, true))
  history('two days away', [gone(2 * DAY)], turning(at('computer.1', { done: 3, prizes: [{ at: 1, cycles: '9000' }], goals: [goal('parts', 100, 99)] }, rich(3)), 500, true))
  history('swaps', [swap('parts'), swap('operations'), swap('overclocks')], at('computer.1', { goals: [goal('parts', 100, 30), goal('operations', 5000), goal('spend', 9)], next: 1 }, rich(3)))
  for (const [name, item] of [['a finished goal', 'steps'], ['a kind that is not there', 'climbs']] as const) history(`no swap of ${name}`, [swap(item)], at('computer.1', { done: 1, goals: [goal('steps', 1, 1), goal('parts', 9)] }, rich(3)))
  history('a prize that does not wait', [open(5)], at('computer.1', { done: 4 })); history('a prize too many', [wait(1)], at('computer.1', { done: 4, prizes: [{ at: 5, cycles: '5' }] }))
  history('entering from perks.2', [wait(1), begin(9), wait(20)], T.at('neuralNetwork.3', rich(24))); history('a later list asks for less', [wait(1), gone(DAY)], turning(at('computer.1', { goals: [goal('parts', 100, 60)] }, rich(3)), 600), edited(c => { c.catalogId = 'daily.2'; c.daily!.kinds[0]!.amounts[0]!.count = 50 }))
  const quote = (name: string, state: ReturnType<typeof at>, action: object) => put(`quote: ${name}`, 'quote', { catalog: list, state, action })
  quote('start', fresh('computer.1'), { kind: 'startDaily', number: 5 }); quote('start again', at('computer.1'), { kind: 'startDaily', number: 5 }); quote('swap', at('computer.1', { goals: [goal('parts', 9)] }), { kind: 'swapGoal', item: 'parts' }); quote('no swap', at('computer.1'), { kind: 'swapGoal', item: 'parts' })
  for (const at1 of [1, 20, 5]) quote(`the prize of ${at1}`, at('neuralNetwork.3', waiting), { kind: 'openPrize', number: at1 })
})

collect('season-1', put => {
  const { boost, gone, wait } = N, { ALL_GOALS, DAY, at, collect: take, edited, fresh, frost, list, medal, turning } = Z, { begin, goal, open } = Y
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = list) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), rich = (zeros: number) => ({ cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros) })
  history('new machine', []); history('Daily and the first season start', [begin(4000), wait(60), boost(), gone(5000)], fresh('computer.1', rich(3))); history('they start with a week', [begin(0), wait(5)], fresh('computer.1', rich(3)))
  for (const [step, zeros] of [['computer.1', 3], ['neuralNetwork.3', 24], ['lunarGrid.4', 70], ['digitalSingularity.5', 125]] as const) for (const [level, goals] of [['a level', 1], ['a level with Insights', 9], ['the last level', ALL_GOALS - 1], ['a reward after it', ALL_GOALS + 2]] as const)
    history(`${level} at ${step}`, [boost(), wait(3), ...(goals === ALL_GOALS - 1 ? [] : [take()]), wait(5)], at(step, { goals, item: 'gold', number: 4, played: ['copper', 'cobalt', 'jade'], medals: goals > ALL_GOALS ? [medal('cobalt', 2), medal('gold', 4)] : [medal('cobalt', 2)] }, {}, rich(zeros)))
  const waiting = { goals: 30, rewards: [{ at: 3, cycles: n('7', 20) }, { at: 5, insights: 20 }, { at: 11, cycles: n('11', 21) }] }, prizes = { done: 1, prizes: [{ at: 1, cycles: n('5', 20) }] }
  history('everything that waits', [take(), open(1), wait(9)], at('neuralNetwork.3', waiting, prizes, rich(24))); history('only once', [take(), take()], at('neuralNetwork.3', waiting, prizes, rich(24)))
  history('a week turns and pays what waits', [gone(900), wait(5)], turning(at('neuralNetwork.3', waiting, prizes, rich(24)), 500)); history('a season ends', [gone(900), boost(), wait(5)], turning(at('neuralNetwork.3', { ...waiting, item: 'titanium', number: 12, played: list.pass!.seasons.slice(0, 11).map(x => x.item), weeks: 1, medals: [medal('jade', 3)] }, prizes, rich(24)), 500))
  history('a day turns', [gone(2 * DAY)], turning(at('computer.1', { goals: 2 }, { goals: [goal('parts', 100, 99)] }, rich(3)), 3 * DAY)); history('nothing waits', [take()], at('computer.1')); history('a reward too many', [wait(1)], at('computer.1', { goals: 1, rewards: [{ at: 1, cycles: '5' }] }))
  history('entering from daily.1', [wait(1), boost(200), wait(9)], Y.at('neuralNetwork.3', { goals: [goal('overclocks', 5, 4)], done: 19 }, rich(24))); history('entering before Daily', [wait(1), begin(9), wait(20)], Y.fresh('computer.1', rich(3))); history('entering from perks.2', [wait(1), begin(9), wait(20)], T.at('neuralNetwork.3', rich(24)))
  history('a later list brings a season of its own', [wait(1), boost(), gone(DAY)], turning(at('computer.1', { goals: 9, weeks: 1 }, {}, rich(3)), 600), edited(c => { c.catalogId = 'season.2'; c.pass!.tracks.push({ item: 'short', weeks: 2, levels: [{ goals: 1, free: { steps: 2 } }, { goals: 2, free: { medal: true } }, { goals: 1, free: { seconds: 600 } }], extra: { goals: 1, free: { steps: 1 } } }); c.pass!.seasons.splice(1, 0, frost('short')) }))
  const quote = (name: string, state: ReturnType<typeof at>, action: object) => put(`quote: ${name}`, 'quote', { catalog: list, state, action })
  quote('everything that waits', at('neuralNetwork.3', waiting, {}, rich(24)), { kind: 'collectPass' }); quote('only Cycles', at('neuralNetwork.3', { goals: 2, rewards: [{ at: 1, cycles: '5000' }] }), { kind: 'collectPass' }); quote('nothing waits', at('computer.1'), { kind: 'collectPass' }); quote('before Daily', fresh('computer.1'), { kind: 'collectPass' })
  quote('start', fresh('computer.1'), { kind: 'startDaily', number: 5 }); quote('an order that finishes a goal', at('digitalSingularity.5', { goals: 1 }, { goals: [goal('parts', 1)] }, { ...rich(125), skills: T.knows('shoppingList'), orders: { parts: true, upgrades: true, designs: true, reserveBps: 2500 } }), { kind: 'placeOrder' })
})

collect('season-2', put => {
  const { boost, gone, wait } = N, { DAY } = Y, { LAST, LEVEL, at, below, collect: take, edited, fresh, list, turning } = X, { begin, goal, open } = Y, medal = (item: string, number: number) => ({ item, number })
  const history = (name: string, events: N.NetworksEvent[], state?: N.Options['state'], catalog = list) => put(name, 'evaluate', N.inputOf(events.map((e, i) => ({ ...e, eventId: `e${i + 1}` })), { catalog, ...(state ? { state } : {}) }))
  const n = (lead: string, zeros: number) => lead + '0'.repeat(zeros), rich = (zeros: number) => ({ cycles: n('5', zeros * 3), cores: n('31', zeros), memory: n('48', zeros), supplies: n('27', zeros), links: n('35', zeros) }), top = LEVEL * LAST
  history('new machine', []); history('the season opens with what was done before', [wait(3), boost(), take(), wait(9)], below('processor.1', { xp: 480 })); history('Daily brings the calendar', [begin(4000), wait(60), boost(), gone(5000)], fresh('computer.1', { xp: 730, rewards: [{ at: 2, cycles: '9000' }] }, rich(3)))
  for (const [step, zeros] of [['processor.1', 1], ['computer.1', 3], ['neuralNetwork.3', 24], ['lunarGrid.4', 70], ['digitalSingularity.5', 125]] as const) for (const [level, xp] of [['a level', LEVEL - 2], ['the last level', top - 1], ['a reward after it', top + 2 * LEVEL - 3]] as const)
    history(`${level} at ${step}`, [boost(), wait(3), ...(level === 'the last level' ? [] : [take()]), wait(5)], at(step, { xp, item: 'gold', number: 4, played: ['copper', 'cobalt', 'jade'], medals: xp > top ? [medal('cobalt', 2), medal('gold', 4)] : [medal('cobalt', 2)] }, {}, rich(zeros)))
  history('several levels at once', [wait(3), take()], below('workstation.1', { xp: 190 })); history('rewards after the last level add up', [boost(), wait(3), take()], at('neuralNetwork.3', { xp: top + 2 * LEVEL - 1, medals: [medal('copper', 1)], rewards: [{ at: 51, cycles: n('7', 20) }] }, {}, rich(24)))
  history('a goal and its deed', [boost()], at('neuralNetwork.3', {}, { goals: [goal('overclocks', 5, 4)] })); history('the tenth project', [wait(6)], { ...at('server.1', { counts: [{ item: 'projects', done: 9 }] }), jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: at('server.1').tick + 5, paid: '5', bonusBps: 1 }] })
  const waiting = { xp: 2500, rewards: [{ at: 3, cycles: n('7', 20) }, { at: 5, insights: 20 }, { at: 11, cycles: n('11', 21) }], counts: [{ item: 'projects' as const, done: 4 }, { item: 'doublings' as const, done: 0 }].filter(x => x.done) }, prizes = { done: 1, prizes: [{ at: 1, cycles: n('5', 20) }] }
  history('everything that waits', [take(), open(1), wait(9)], at('neuralNetwork.3', waiting, prizes, rich(24))); history('a season ends', [gone(900), boost(), wait(5)], turning(at('neuralNetwork.3', { ...waiting, item: 'titanium', number: 12, played: list.pass!.seasons.slice(0, 11).map(x => x.item), weeks: 1, medals: [medal('jade', 3)] }, prizes, rich(24)), 500)); history('nothing waits', [take()], at('computer.1'))
  for (const [name, xp, rewards] of [['a reward too many', 200, [{ at: 2, cycles: '5' }]], ['a medal too early', 200, []]] as const) history(name, [wait(1)], at('computer.1', { xp, rewards: [...rewards], medals: name === 'a medal too early' ? [medal('copper', 1)] : [] }))
  history('entering from season.1', [wait(1), boost(200), wait(9)], Z.at('neuralNetwork.3', { goals: 31, rewards: [{ at: 9, cycles: n('7', 20) }] }, { goals: [goal('overclocks', 5, 4)], done: 19 }, rich(24))); history('entering before Daily', [wait(1), begin(9), wait(20)], Z.fresh('computer.1', rich(3))); history('entering from daily.1', [wait(1), boost(200), wait(9)], Y.at('neuralNetwork.3', { done: 19 }, rich(24))); history('entering from perks.2', [wait(1), begin(9), wait(20)], T.at('neuralNetwork.3', rich(24)))
  history('a later list asks for more at once', [wait(1), boost(), gone(DAY)], at('computer.1', { xp: 190 }, {}, rich(3)), edited(c => { c.catalogId = 'season.3'; c.pass!.gains!.find(g => g.item === 'overclocks')!.amounts = [{ count: 2, from: 'processor.1' }] }))
  const quote = (name: string, state: ReturnType<typeof at>, action: object) => put(`quote: ${name}`, 'quote', { catalog: list, state, action })
  quote('everything that waits', at('neuralNetwork.3', waiting, {}, rich(24)), { kind: 'collectPass' }); quote('nothing waits', at('computer.1'), { kind: 'collectPass' }); quote('before Daily', fresh('workstation.1', { xp: 210, rewards: [{ at: 1, cycles: '5000' }] }), { kind: 'collectPass' }); quote('a level reached with an Overclock', at('computer.1', { xp: 199 }), { kind: 'overclock' })
})

describe.each(['foundation-1', 'machines-1', 'machines-2', 'machines-3', 'machines-4', 'networks-1', 'networks-2', 'awakening-1', 'expansion-1', 'infinite-1', 'tree-1', 'perks-1', 'daily-1', 'season-1', 'season-2'])('pinned corpus %s', name => {
  const cases = JSON.parse(readFileSync(file(name), 'utf8')) as Case[]
  // @spec ECO-CON-017, ECO-COMP-006
  test.skipIf(beyondOracle).each(cases.map(c => [c.name, c] as const))('%s', (_name, c) => {
    expect(text(engine[c.call](bytes(c.input)))).toBe(c.output)
  })
  // The calculator does not skip quiet time, so it cannot count income intervals. Everything else must match.
  // @spec ECO-CON-017
  test.each(cases.map(c => [c.name, c] as const))('the calculator agrees: %s', (_name, c) => {
    const plain = (s: string) => s.replace(/"incomeIntervals":\d+/, '"incomeIntervals":0')
    expect(plain(text(referenceEngine[c.call](bytes(c.input))))).toBe(plain(c.output))
  })
})
