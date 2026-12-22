import { describe, expect, test } from 'vitest'
import { Device, active, alarm, away, bindings, buy, clock, eventually, expected, foundation, got, overclock, pair, repeatOff, repeatOn, research, type Checkpoint, type Position } from './support/world'
import type { Event, State } from '../../engine/src/contract'

/** Repeatable random numbers, so a failure can be run again from its seed. */
function dice(seed: number) {
  let s = seed >>> 0
  const next = () => { s = (s + 0x6d2b79f5) >>> 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
  return { upTo: (n: number) => Math.floor(next() * n), pick: <T>(all: readonly T[]) => all[Math.floor(next() * all.length)]!, chance: (p: number) => next() < p }
}
type Dice = ReturnType<typeof dice>
/** A phone that plays without waiting for the server, as the app does. */
class Phone {
  base!: Checkpoint; local: Event[] = []; sent = 0; held = ''; state!: State
  constructor(readonly d: Device) { this.adopt(d.head) }
  adopt(head: Checkpoint) { this.base = head; this.local = []; this.sent = 0; this.held = ''; this.state = head.state }
  play(r: Dice, time: number) {
    const price = (base: string, level: number) => String(BigInt(base) * BigInt(level) * BigInt(level)), s = this.state, wait = r.upTo(time + 1), options: Event[] = [
      active(wait), away(wait), buy('core', price(foundation.coreBase, s.cores), wait), buy('memory', price(foundation.memoryBase, s.memory), wait),
      overclock(wait), research(String(BigInt(foundation.research.baseCost) * BigInt(s.researchLevel + (s.job ? 2 : 1))), wait), repeatOn('600', wait), repeatOff(wait)
    ], e = r.pick(options)
    try { this.state = expected([e], this.state); this.local.push(e) } catch { this.state = expected([active(wait)], this.state); this.local.push(active(wait)) }
  }
  get unsent() { return this.local.slice(this.sent) }
}

/** `GAMES=500 SEED=1` plays more of them. */
const { GAMES, SEED } = bindings as any
describe('random play on two devices', () => {
  // The same purchase is never charged twice, time is never invented, and nothing ends in a server error.
  // @spec MCH-RUN-011, MCH-TIME-001, MCH-TIME-011, MCH-MERGE-002, MCH-MERGE-006, MCH-CONF-003
  test.each(Array.from({ length: Number(GAMES || 12) }, (_, i) => i + Number(SEED || 1)))('game %i', async seed => {
    const r = dice(seed), { phone, ipad } = await pair(), phones = [new Phone(phone), new Phone(ipad)], bought = new Map<string, string>()
    await phone.sync(); phones[0]!.adopt(phone.head)
    const origin = Date.parse(phone.head.anchor!) - phone.head.state.tick * 1000
    let chosen = false, last: Position = phone.head.position
    const check = async () => {
      const { head } = await phone.sync(), s = head.state as State
      expect(Date.parse(head.anchor) - s.tick * 1000, 'time is neither invented nor lost').toBe(origin)
      expect(Date.parse(head.anchor)).toBeLessThanOrEqual(Date.now())
      expect(head.position.generation - last.generation || head.position.revision - last.revision, 'the position never goes back').toBeGreaterThanOrEqual(0)
      last = head.position
      if (chosen) return
      let accepted = 0
      for (const id of bought.keys()) { const o = await phone.call('GET', `/v1/decisions/${id}`); if (o.status === 200 && o.body.status === 'accepted') { accepted++; expect(o.body.price).toBe(bought.get(id)) } }
      expect(s.cores + s.memory - 2, 'every accepted purchase counts once').toBe(accepted)
    }
    for (let turn = 0; turn < 14; turn++) {
      clock.advance(r.pick([0, 5, 60, 600]))
      const p = r.pick(phones), { d } = p
      for (let i = r.upTo(4); i >= 0; i--) p.play(r, r.pick([0, 3, 30, 300]))
      for (const e of p.local) if (e.action.kind === 'buy') bought.set(e.eventId, e.action.quotedCost)
      if (r.chance(0.25)) continue // Still offline.
      await d.sync()
      // The held version was replaced or shortened by a choice, so this phone continues from the chosen save.
      const held = p.held ? got(await d.call('GET', `/v1/replays/${p.held}`), 200) : undefined
      if (held?.status === 'archived' || held?.trimmedSeconds > 0) { p.adopt(d.head); continue }
      const events = p.unsent
      if (!events.length) continue
      const chunk = await d.chunk(events, { base: p.base.position }), first = await d.call('POST', '/v1/replays', chunk)
      if (r.chance(0.3)) await d.call('POST', '/v1/replays', chunk) // The reply was lost.
      const o = await d.settle(first)
      if (o.status === 'committed') p.adopt(o.head)
      else {
        expect(o.status).toBe('review')
        p.sent = p.local.length; p.held = o.uploadId
        if (r.chance(0.6)) {
          const c = await d.conflict(o.conflictId), choice = r.pick(c.choices as string[])
          const answer = await d.resolve(c, choice)
          expect([200, 202]).toContain(answer.status)
          if (choice === 'recheck') await d.finish(answer); else { chosen = true; await d.sync(); p.adopt(d.head) }
          for (const x of phones) if (r.chance(0.7) || x === p) { await x.d.sync(); if (!(await x.d.sync()).conflicts.length) x.adopt(x.d.head) }
        }
      }
      await check()
    }
    clock.advance(40_000)
    await eventually(async () => { await alarm(phone.profileId); return got(await phone.call('GET', '/v1/sync'), 200) }, s => s.uploads.length === 0, 'all work settling')
    await check()
  }, 60_000)
})
