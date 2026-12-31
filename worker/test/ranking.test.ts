import { describe, expect, test } from 'vitest'
import { Device, START, active, api, away, bindings, clock, eventually, got, repairScan, secret, uid } from './support/world'
import { shipped } from '../../engine/test/fixed-support'
import { FIRST, SECOND, entry, page, scoreOf, stageOf } from '../src/ranking'

const look = async (d: Device) => got(await d.call('GET', '/v1/ranking'), 200)
const top = async (d: Device) => got(await d.call('GET', '/v1/ranking/top'), 200).entries as any[]
const change = (d: Device, body: object, o = {}) => d.call('POST', '/v1/ranking/entry', body, o)
/** The place is reported after the reply to the upload. */
const listed = (d: Device, status = 'shown') => eventually(() => look(d), r => r.own.status === status, `the entry being ${status}`)
const played = async (seconds: number) => { const d = await Device.guest(); await d.play(active(seconds)); await listed(d); return d }
/** Many entries at once. Number i has 10^(i / 10,000) or so, so the highest number is first. */
const crowd = (n: number) => bindings.DB.prepare(`with recursive c(i) as (select 1 union all select i + 1 from c where i < ?)
  insert into standing(player, score, stage, step, name, since) select printf('z-%07d', i), printf('%05d%014d', 5 + i / 10000, 10000000000000 + i % 10000), 'processor', 1, 'Quiet Relay ' || (i % 99 + 1), 0 from c`).bind(n).run()
const rows = async () => (await bindings.DB.prepare('select * from standing order by player').all<any>()).results
const names = (r: any) => r.entries.map((e: any) => e.place)

describe('an entry', () => {
  // @spec RANK-ENTRY-001, RANK-ENTRY-002, RANK-LOOK-003
  test('appears with the first confirmed upload, for guests as for linked players', async () => {
    const guest = await Device.guest(), linked = await Device.guest()
    await linked.link(uid('apple'))
    expect((await look(guest)).own).toEqual({ status: 'none' })
    await guest.play(active(20)); await linked.play(active(200))
    await listed(guest); const r = await listed(linked)
    expect(r).toMatchObject({ players: 2, own: { status: 'shown', place: 1, portrait: 0 } })
    expect(r.entries.map((e: any) => [e.place, e.digits, e.length, e.stage, e.own])).toEqual([[1, linked.head.state.operations, linked.head.state.operations.length, 'transistor', true], [2, guest.head.state.operations, guest.head.state.operations.length, 'transistor', false]])
    expect(JSON.stringify(r)).not.toContain(guest.profileId)
  })
  // @spec RANK-ENTRY-001
  test('has the stage and the step that the machine reached under its own rules', async () => {
    const catalog = shipped('infinite.3')
    expect(stageOf(catalog, { steps: 0, unlocks: [] })).toEqual({ stage: 'transistor', step: 1 })
    const all = catalog.stages.flatMap(s => [s, ...s.steps].map((_, i) => ({ stage: s.feature, step: i + 1 })))
    for (const [i, rung] of all.entries()) expect(stageOf(catalog, { steps: i + 1 })).toEqual(rung)
    expect(stageOf({ milestones: [{ feature: 'logicGate' }, { feature: 'register' }] }, { unlocks: ['logicGate'] })).toEqual({ stage: 'logicGate', step: 1 })
  })
  // @spec RANK-ENTRY-003
  test('keeps the newest position when an older report arrives late', async () => {
    const d = await played(20), before = (await rows())[0]
    await d.play(active(100))
    const now = await eventually(rows, r => r[0].score !== before.score, 'the new score')
    await repairScan()
    expect(await rows()).toEqual(now)
    expect(now[0].score).toBe(scoreOf(d.head.state.operations))
  })
  // @spec RANK-ENTRY-004, RANK-ENTRY-005
  test('that could not be written follows later, and the save is confirmed all the same', async () => {
    const d = await Device.guest()
    await bindings.DB.prepare('alter table standing rename to lost').run()
    await d.play(active(20))
    expect((await d.sync()).head.position.revision).toBe(1)
    await bindings.DB.prepare('alter table lost rename to standing').run()
    await repairScan()
    expect((await look(d)).own).toMatchObject({ status: 'shown', place: 1 })
    // An entry that went missing after its position was stored is made again too.
    await bindings.DB.prepare('delete from standing').run()
    clock.advance(60); await repairScan()
    expect((await look(d)).own).toMatchObject({ status: 'shown', place: 1 })
  })
  // @spec RANK-ENTRY-006
  test('time from before the first contact waits', async () => {
    const soon = await Device.guest({ downloaded: '2036-01-01T00:00:00Z' }), late = await Device.guest({ downloaded: '2036-01-01T00:00:00Z' })
    await soon.upload([active(60), away(2 * 86_400)]); await late.upload([active(60), away(10 * 86_400)])
    await listed(soon); const r = await listed(late, 'waiting')
    expect(r).toMatchObject({ players: 1, own: { from: clock.iso(10 * 86_400 + 60) } })
    clock.advance(9 * 86_400); await late.play(active(5)); await listed(late, 'waiting')
    clock.advance(86_400 + 60); await late.play(active(5))
    expect((await listed(late)).own.place).toBe(1)
  })
  // @spec RANK-ENTRY-007
  test('a save that continues in a new profile keeps its name and leaves no ghost', async () => {
    const old = await played(300)
    got(await change(old, { portrait: 2 }), 200)
    const { name } = (await look(old)).own, checkpoint = old.head
    clock.advance(40 * 86_400)
    const fresh = await Device.guest()
    got(await fresh.call('POST', '/v1/saves/import', { checkpoint }), 200)
    const r = await listed(fresh)
    expect(r).toMatchObject({ players: 1, own: { name, portrait: 2, place: 1 } })
    clock.advance(60); await repairScan()
    expect(await rows()).toHaveLength(2)
    expect((await look(fresh)).players).toBe(1)
    // The old profile is a player again once it plays.
    old.session = { ...old.session, accessExpiresAt: START }
    await bindings.DB.prepare('update session set accessExpires = ? where id = ?').bind(Date.now() + 60_000, old.session.sessionId).run()
    old.session.accessExpiresAt = clock.iso(60)
    await old.upload([away(40)])
    expect((await listed(old)).players).toBe(2)
  })
  // @spec RANK-ENTRY-008
  test('deleting the account removes the entry at once', async () => {
    const d = await played(20), other = await played(10)
    got(await d.call('POST', '/v1/account/deletion', { confirm: true, statusSecret: secret(), refreshToken: d.session.refreshToken }), 202)
    expect(await look(other)).toMatchObject({ players: 1, own: { place: 1 } })
    clock.advance(60); await repairScan()
    expect(await rows()).toHaveLength(1)
  })
})

describe('the order', () => {
  // @spec RANK-PLACE-001
  test('follows numbers of any length', () => {
    const sorted = ['0', '7', '10', '99', '100', '123456789012345', '1' + '0'.repeat(300), '2' + '0'.repeat(300), '9'.repeat(1024), '1' + '0'.repeat(4095)]
    expect([...sorted].reverse().map(scoreOf).sort()).toEqual(sorted.map(scoreOf))
  })
  // @spec RANK-PLACE-001, RANK-PLACE-005
  test('gives every place once, also between equal scores and before the first pass', async () => {
    const all = [await played(20), await played(20), await played(20)], places = []
    for (const d of all) places.push((await look(d)).own.place)
    expect(places.sort()).toEqual([1, 2, 3])
    expect(names(await look(all[0]!))).toEqual([1, 2, 3])
  })
  // @spec RANK-PLACE-002, RANK-PLACE-003, RANK-LOOK-001
  test('is exact in a long list, wherever the player stands', async () => {
    await crowd(2500); const d = await played(20)
    await repairScan()
    const { players, marks } = (await bindings.DB.prepare('select players, marks from ladder').first<{ players: number; marks: string }>())!
    expect(players).toBe(2501); expect(JSON.parse(marks).length).toBeLessThanOrEqual(1000)
    for (const i of [1, 2, 3, 700, 1249, 2493, 2494, 2495, 2499, 2500]) {
      // Just ahead of number i, which has 2,500 − i others ahead of it.
      const s = (await bindings.DB.prepare('select score from standing where player = ?').bind(`z-${String(i).padStart(7, '0')}`).first<{ score: string }>())!.score
      await bindings.DB.prepare('update standing set score = ? where player = ?').bind(s + '5', d.profileId).run()
      const r = await look(d), place = 2500 - i + 1
      expect(r.own.place, `ahead of ${i}`).toBe(place)
      expect(names(r)).toEqual(place <= 6 ? [1, 2, 3, 4, 5, 6, 7] : [1, 2, 3, place - 2, place - 1, place, place + 1])
      expect(r.entries.filter((e: any) => e.own).map((e: any) => e.place)).toEqual([place])
    }
    await bindings.DB.prepare(`update standing set score = '000010' where player = ?`).bind(d.profileId).run()
    expect(names(await look(d))).toEqual([1, 2, 3, 2498, 2499, 2500, 2501])
  })
  // @spec RANK-PLACE-002
  test('is measured again after five minutes, not before', async () => {
    const at = async () => (await bindings.DB.prepare('select at from ladder').first<{ at: number }>())!.at
    await played(20); await repairScan(); const first = await at()
    clock.advance(240); await repairScan(); expect(await at()).toBe(first)
    clock.advance(60); await repairScan(); expect(await at()).toBe(first + 300_000)
  })
  // Cloudflare bills every written row, and each index counts as another one.
  // @spec RANK-ENTRY-001
  test('writes two rows for each confirmed position', async () => {
    const d = await played(20), confirmed = { checkpoint: '', operations: '987654321', stage: 'server', step: 1, began: START, from: undefined }
    const { checkpoint } = (await bindings.DB.prepare('select checkpoint from player where id = ?').bind(d.profileId).first<{ checkpoint: string }>())!
    const done = await bindings.DB.batch(entry(bindings as any, d.profileId, { ...confirmed, checkpoint }))
    expect(await bindings.DB.prepare('select score from standing where player = ?').bind(d.profileId).first('score')).toBe(scoreOf('987654321'))
    expect(done.reduce((n, r) => n + r.meta.rows_written, 0)).toBeLessThanOrEqual(2)
  })
  // @spec RANK-PLACE-004
  test('costs few rows in a list of 100,000', async () => {
    await crowd(100_000); const d = await played(20)
    await repairScan()
    await bindings.DB.prepare(`update standing set score = '00007100000000043215' where player = ?`).bind(d.profileId).run()
    let read = 0
    const count = (r: any) => { read += r.meta.rows_read; return r }, db = new Proxy(bindings.DB, { get: (t: any, k) => k === 'batch' ? async (list: any[]) => (await t.batch(list)).map(count) : typeof t[k] === 'function' ? t[k].bind(t) : t[k] })
    const r = await page({ ...bindings, DB: db }, d.profileId)
    expect(r.own).toMatchObject({ status: 'shown', place: expect.any(Number) }); expect(r.entries.find(e => e.own)!.place).toBeGreaterThan(70_000); expect(r.players).toBe(100_001)
    expect(read).toBeGreaterThan(0); expect(read).toBeLessThanOrEqual(300)
  })
})

describe('looking', () => {
  // @spec RANK-LOOK-002, RANK-LOOK-003
  test('shows the first hundred in order', async () => {
    await crowd(150); const d = await played(20), all = await top(d)
    expect(all.map(e => e.place)).toEqual(Array.from({ length: 100 }, (_, i) => i + 1))
    expect(all[0]).toEqual({ place: 1, name: 'Quiet Relay 52', portrait: 0, stage: 'processor', step: 1, digits: '10000000000150', length: 5, own: false })
  })
  // @spec RANK-LOOK-001, RANK-LOOK-004
  test('works before the first upload', async () => {
    await crowd(20); const d = await Device.guest(), r = await look(d)
    expect(r.own).toEqual({ status: 'none' }); expect(names(r)).toEqual([1, 2, 3, 4, 5, 6, 7])
    expect(got(await change(d, { hidden: true }), 200)).toEqual({ status: 'none' })
  })
  // @spec RANK-LOOK-003
  test('needs a signed-in player', async () => {
    got(await api('GET', '/v1/ranking'), 401)
  })
})

describe('a name', () => {
  // @spec RANK-NAME-001
  test('is made by the game and never taken from a request', async () => {
    const d = await played(20), { name } = (await look(d)).own
    expect(name).toMatch(/^[A-Z][a-z]+ [A-Z][a-z]+ [1-9]\d?$/)
    got(await d.call('POST', '/v1/ranking/entry', undefined, { raw: JSON.stringify({ name: 'Rude' }) }), 400)
    for (const list of [FIRST, SECOND]) { expect(new Set(list).size).toBe(40); for (const w of list) expect(w).toMatch(/^[A-Z][a-z]{2,8}$/) }
  })
  // @spec RANK-NAME-002, RANK-NAME-003
  test('is replaced once for each request that names the present one', async () => {
    const d = await played(20), { name } = (await look(d)).own
    const next = got(await change(d, { anotherThan: name }), 200)
    expect(next.name).not.toBe(name)
    expect(got(await change(d, { anotherThan: name }), 200).name).toBe(next.name)
    expect((await look(d)).own.name).toBe(next.name)
  })
  // @spec RANK-NAME-004
  test('stays while its player hides', async () => {
    const d = await played(20), other = await played(10), { name } = (await look(d)).own
    expect(got(await change(d, { hidden: true }), 200)).toEqual({ status: 'hidden', name, portrait: 0 })
    expect(await look(other)).toMatchObject({ players: 1, own: { place: 1 } })
    await d.play(active(500))
    expect((await look(d)).own.status).toBe('hidden')
    await eventually(rows, r => r.some(x => x.score === scoreOf(d.head.state.operations)), 'the new score')
    expect(got(await change(d, { hidden: false }), 200)).toEqual({ status: 'shown', name, portrait: 0, place: 1 })
  })
  // @spec RANK-NAME-005
  test('stands beside one of four portraits', async () => {
    const d = await played(20)
    expect(got(await change(d, { portrait: 3 }), 200).portrait).toBe(3)
    got(await d.call('POST', '/v1/ranking/entry', undefined, { raw: JSON.stringify({ portrait: 4 }) }), 400)
    expect((await look(d)).entries[0].portrait).toBe(3)
  })
  // @spec RANK-NAME-006
  test('can change thirty times an hour', async () => {
    const d = await played(20)
    for (let i = 0; i < 30; i++) got(await change(d, { portrait: i % 4 }), 200)
    expect((await change(d, { portrait: 1 })).headers.get('Retry-After')).toBeTruthy()
    clock.advance(3600); got(await change(d, { portrait: 1 }), 200)
  })
})
