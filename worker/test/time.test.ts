import { describe, expect, test } from 'vitest'
import { runInDurableObject } from 'cloudflare:test'
import { Device, START, active, away, buy, clock, eventually, expected, got, alarm, overclock, player, research, seconds, uid } from './support/world'

describe('the first upload', () => {
  // Pins: the app states a start in server time and sends each second once (client, lifecycle).
  // @spec MCH-TIME-007, MCH-TIME-009
  test('the anchor follows the stated start, so a late delivery loses and gains nothing', async () => {
    const d = await Device.guest()
    clock.advance(60)
    const chunk = await d.chunk([active(60)])
    clock.advance(86_400) // The request is delivered a day later.
    const first = await d.settle(await d.call('POST', '/v1/replays', chunk))
    expect(first).toMatchObject({ status: 'committed', trimmedSeconds: 0, head: { anchor: '2037-01-01T00:01:00.000Z' } })
    await d.sync()
    expect(await d.upload([active(86_400)])).toMatchObject({ status: 'committed', trimmedSeconds: 0 })
  })
  // Pins: Access returns only a verified download date (access, app download evidence).
  // @spec MCH-TIME-007
  test('no history reaches back before Apple delivered the app', async () => {
    const d = await Device.guest({ downloaded: '2036-12-31T23:00:00Z' })
    const o = await d.upload([active(5000)], { startedAt: '2036-01-01T00:00:00Z' })
    expect(o).toMatchObject({ status: 'committed', trimmedSeconds: 1400, head: { state: { tick: 3600 }, anchor: START } })
  })
  // @spec MCH-TIME-006
  test('a year of honest offline play is accepted without a question', async () => {
    const d = await Device.guest({ downloaded: '2036-01-01T00:00:00Z' }), events = [active(600), away(360 * 86_400), active(60)]
    expect(await d.upload(events)).toMatchObject({ status: 'committed', trimmedSeconds: 0, head: { state: { tick: seconds(events), operations: String(8 * 660 + 57_600) } } })
  })
  // @spec MCH-TIME-008
  test('without download evidence nothing is stored', async () => {
    const d = await Device.guest(), uploadId = uid('upload')
    clock.advance(10)
    expect(got(await d.send([active(10)], { uploadId, evidence: null }), 409, 'downloadProofRequired')).toMatchObject({ registeredAt: START })
    got(await d.call('GET', `/v1/replays/${uploadId}`), 404)
    expect(await d.upload([active(10)], { uploadId })).toMatchObject({ status: 'committed' })
  })
  // Pins: the app limits a first upload to the registration time only when the App Store gives no proof (client, lifecycle).
  // @spec MCH-TIME-014
  test('without evidence a player can ask to count from registration', async () => {
    const d = await Device.guest()
    clock.advance(3600)
    expect(await d.uploadLimited([active(3600)])).toMatchObject({ status: 'committed', trimmedSeconds: 0, head: { state: { tick: 3600 }, anchor: clock.iso() } })
    expect(await d.upload([active(60)])).toMatchObject({ trimmedSeconds: 60 })
  })
  // @spec MCH-TIME-014
  test('play from before registration is never credited that way', async () => {
    const d = await Device.guest()
    clock.advance(3600)
    expect(await d.uploadLimited([active(5000)])).toMatchObject({ status: 'committed', trimmedSeconds: 1400, head: { state: { tick: 3600 }, anchor: clock.iso() } })
  })
  // Pins: a purchase that needs the missing time is compared before anything is lost (client, lifecycle).
  // @spec MCH-TIME-014, MCH-TIME-005
  test('a purchase that needs the time before registration waits for a choice, or for enough time', async () => {
    const d = await Device.guest(), events = [active(300), buy('core', '40'), buy('core', '160')]
    clock.advance(1)
    const o = await d.uploadLimited(events)
    expect(o).toMatchObject({ status: 'review' })
    expect(await d.conflict(o.conflictId)).toMatchObject({ reason: 'clock', claimedSeconds: 300, availableSeconds: 1 })
    clock.advance(300)
    const s = await eventually(async () => { await alarm(d.profileId); return d.sync() }, s => s.head.position.revision === 1, 'the purchase being confirmed', 20)
    expect(s).toMatchObject({ conflicts: [], head: { state: { cores: 3, tick: 300 } } })
  })
  // @spec MCH-TIME-014
  test('valid evidence still counts when the limit is asked for as well', async () => {
    const d = await Device.guest({ downloaded: '2036-12-31T23:00:00Z' }), chunk = await d.chunk([active(3600)])
    expect(await d.settle(await d.call('POST', '/v1/replays', { ...chunk, limitToRegistration: true }))).toMatchObject({ status: 'committed', trimmedSeconds: 0 })
  })
  // @spec MCH-TIME-012
  test('a start in the future counts as now', async () => {
    const d = await Device.guest()
    clock.advance(10)
    expect(await d.upload([active(10)], { startedAt: clock.iso(3600) })).toMatchObject({ status: 'committed', trimmedSeconds: 10, head: { anchor: clock.iso() } })
  })
  // @spec MCH-TIME-013
  test('a missing start time is refused', async () => {
    const d = await Device.guest(), uploadId = uid('upload')
    clock.advance(10)
    got(await d.send([active(10)], { uploadId, startedAt: null }), 400, 'badInput')
    got(await d.call('GET', `/v1/replays/${uploadId}`), 404)
  })
})

describe('later uploads', () => {
  /** Below every threshold, so extra time can change an unlock. */
  const fresh = async () => { const d = await Device.guest(); await d.play(active(10)); return d }
  /** Past every threshold, so extra time alone changes nothing. */
  const ready = async () => { const d = await Device.guest(); await d.play(active(1300)); return d }
  // @spec MCH-TIME-001
  test('the cloud never credits more time than has passed', async () => {
    const d = await ready()
    clock.advance(300)
    expect(await d.upload([active(3900)])).toMatchObject({ status: 'committed', trimmedSeconds: 3600, head: { state: { tick: 1600, operations: '12800' } } })
    expect(await d.upload([active(3900)])).toMatchObject({ trimmedSeconds: 3900, head: { state: { tick: 1600 } } })
  })
  // @spec MCH-TIME-002
  test('unclaimed time stays available once', async () => {
    const d = await ready()
    clock.advance(1000)
    expect((await d.upload([active(400)])).head.anchor).toBe(new Date(Date.parse(START) + 1_700_000).toISOString())
    expect(await d.upload([away(600)])).toMatchObject({ trimmedSeconds: 0, head: { state: { tick: 2300 } } })
    expect(await d.upload([away(600)])).toMatchObject({ trimmedSeconds: 600, head: { state: { tick: 2300 } } })
  })
  // @spec MCH-TIME-004
  test.each([1, 121, 90_000])('%i extra seconds that change nothing are removed and reported', async extra => {
    const d = await ready()
    clock.advance(50)
    const o = await d.upload([buy('core', '40', 5), active(45 + extra)])
    expect(o).toMatchObject({ status: 'committed', trimmedSeconds: extra, head: { state: { tick: 1350, cores: 2 } } })
  })
  // @spec MCH-TIME-005
  test.each([
    ['a purchase', [buy('core', '40', 5), buy('core', '160', 10)], 1],
    ['a finished job', [active(200), research('200'), active(180)], 210],
    ['a second Overclock', [overclock(), overclock(120)], 100],
    ['an unlock', [active(500)], 60]
  ] as const)('%s that needs the extra time holds the whole upload', async (_name, events, available) => {
    const d = await fresh(), before = d.head.position
    clock.advance(available)
    const o = await d.upload([...events])
    expect(o).toMatchObject({ status: 'review' })
    expect((await d.sync()).head.position).toEqual(before)
    const c = await d.conflict(o.conflictId)
    expect(c).toMatchObject({ reason: 'clock', claimedSeconds: seconds([...events]), availableSeconds: available })
  })
  // @spec MCH-CONF-015, MCH-CONF-016
  test('a save held only for time is confirmed once that time has passed, without asking', async () => {
    const d = await fresh()
    clock.advance(100)
    const o = await d.upload([active(500)])
    expect(o.status).toBe('review')
    const due = await runInDurableObject(player(d.profileId), (_o, s) => s.storage.getAlarm())
    expect(due).toBeLessThanOrEqual(Date.now() + 400_000)
    clock.advance(401)
    await eventually(async () => { await alarm(d.profileId); return d.sync() }, s => s.conflicts.length === 0, 'the held save being confirmed')
    expect(d.head.state).toEqual(expected([active(510)]))
    expect(got(await d.call('GET', `/v1/replays/${o.uploadId}`), 200).status).toBe('committed')
  })
  // @spec MCH-TIME-010
  test('a server clock that moves back credits nothing and raises an alert', async () => {
    const d = await fresh(), logged: string[] = []
    const { vi } = await import('vitest')
    vi.spyOn(console, 'error').mockImplementation((...a) => { logged.push(a.map(String).join(' ')) })
    clock.advance(-3600)
    expect(await d.upload([active(60)])).toMatchObject({ trimmedSeconds: 60, head: { state: { tick: 10 } } })
    expect(logged.join('\n')).toContain('"alert":"clockRollback"')
  })
})
