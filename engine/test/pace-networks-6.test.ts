import { describe, expect, test } from 'vitest'
import { playNetworks } from '../balance/networks'
import type { Engine } from '../src/index'
import { fixed as networks } from './fixed-support'
import { calendars, DAY, EVE, HOUR, LAST, play, usual, usualSeconds, watch4 } from './pace-networks-support'
import { bytes, canonical, engine, text } from './support'

const names = networks.stages.map(s => s.feature)

describe('the scripted player under rule 6', () => {
  // @spec ECO-PACE-014
  test('keeps to a calendar that is moved as a whole, and sends the published bytes', () => {
    const catalog = bytes(canonical(networks))
    for (const shift of calendars) {
      const back: number[] = [], spy: Engine = { ...engine, evaluate: input => {
        const sent = text(input), { context, events } = JSON.parse(sent)
        expect(sent.startsWith(`{"catalog":${text(catalog)},`)).toBe(true)
        if (events[0].activity === 'away') back.push(context.targetTick / HOUR)
        return engine.evaluate(input)
      } }
      playNetworks({ engine: spy, catalog, shift, reaction: 60, until: LAST, days: 1 })
      expect(back.map(h => Number(h.toFixed(3)))).toEqual([8, 10, 12.5, 15, 18, 20, 22].map(h => Number((h + shift).toFixed(3))).concat(24))
    }
  })
})

describe('the pace of the Networks era', () => {
  // @spec ECO-PACE-014, ECO-PACE-015
  test('it lasts 8 to 12 days', () => {
    expect(usualSeconds() / DAY).toBeGreaterThanOrEqual(8)
    expect(usualSeconds() / DAY).toBeLessThanOrEqual(12)
  })
  // @spec ECO-PACE-016
  test.each(calendars.map((shift, k) => [shift, k]))('on the calendar moved by %d hours there are ten different things a day, and no long wait for something new', (_, k) => {
    const { from, seconds, bought, learned, breakthroughs, steps } = usual[k!]!(), end = from + seconds
    const shop = Object.entries(bought).filter(([item]) => !networks.research.some(p => p.feature === item)).map(([, at]) => at)
    expect(seconds / DAY).toBeGreaterThan(1)
    for (let day = from; day < end; day += DAY) expect(shop.filter(all => all.some(t => t >= day && t < day + DAY)).length, `after ${(day - from) / DAY} days`).toBeGreaterThanOrEqual(10)
    // What a machine already had when the era began is not new.
    const { state } = play({ shift: calendars[k!]!, until: EVE }), old = [...state.upgrades, ...state.designs].map(x => x.item).concat('core', 'memory', 'supply')
    const fresh = [...Object.entries(bought).filter(([item]) => !old.includes(item) && !state.research.some(r => r.feature === item)).map(([, at]) => Math.min(...at)), ...Object.values(learned), ...Object.values(breakthroughs)]
    const longest = (all: number[]) => { const sorted = [...all, end].filter(t => t > from && t <= end).sort((a, b) => a - b); return Math.max(...sorted.map((t, i) => t - (sorted[i - 1] ?? from))) / HOUR }
    expect(fresh.length).toBeGreaterThan(20)
    expect(longest(fresh)).toBeLessThanOrEqual(24)
    expect(longest([...fresh, ...Object.values(steps)])).toBeLessThanOrEqual(12)
  })
})

const ladder = networks.stages.flatMap(s => [`${s.feature}.1`, ...s.steps.map((_, i) => `${s.feature}.${i + 2}`)])
describe('moving from machines.4', () => {
  // @spec ECO-PACE-024
  test('at each of eight moments of the era the next stage comes no later', () => {
    const { steps } = watch4(16, []), moments = Array.from({ length: 8 }, (_, i) => steps[EVE]! * (i + 0.5) / 8), { states } = watch4(16, moments)
    expect(states).toHaveLength(8)
    for (const [i, state] of states.entries()) {
      // The move itself can bring the next stage. After its last stage a machine still has steps before it.
      const moved = play({ state, until: 'none', days: 0 }).state, has = (stage: string) => moved.unlocks.some(u => u.feature === stage)
      const next = names.filter(n => !has(n)).map(n => `${n}.1`).find(id => steps[id] === undefined || steps[id] > state.tick)!, goal = steps[next] === undefined ? EVE : next
      // The move can also bring the last step at once. Then it is already behind the machine.
      if (goal === EVE && moved.steps >= ladder.indexOf(EVE) + 1) continue
      expect(play({ state, until: goal }).steps[goal] ?? Infinity, `moment ${i + 1}, ${goal}`).toBeLessThanOrEqual(steps[goal]!)
    }
  })
  // @spec ECO-PACE-025
  test('a machine that waited longer enters later, with at least three days of the era before it', () => {
    const { steps } = watch4(16, []), waited = [14, 30, 60, 120], { states } = watch4(Math.ceil(steps[EVE]! / DAY) + 121, waited.map(days => steps[EVE]! + days * DAY))
    const entries = states.map(state => {
      const game = play({ state, days: Math.ceil(state.tick / DAY) + 40 }), came = play({ state, days: 0 }).state.steps
      return { came, days: ((game.steps[LAST] ?? Infinity) - state.tick) / DAY }
    })
    expect(entries).toHaveLength(4)
    for (const [i, { came, days }] of entries.entries()) {
      expect(came, `after ${waited[i]} days`).toBeGreaterThanOrEqual(entries[i - 1]?.came ?? 0)
      expect(days, `after ${waited[i]} days`).toBeGreaterThanOrEqual(3)
    }
  })
})
