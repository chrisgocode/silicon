import { abortAllDurableObjects, runInDurableObject } from 'cloudflare:test'
import { describe, expect, test } from 'vitest'
import { Device, active, alarm, api, away, buy, canonical, clock, event, eventually, expected, got, outside, overclock, pair, player, repeatOff, repeatOn, seconds, uid } from './support/world'

const waits = (n: number) => Array.from({ length: n }, () => active(1))
/** Manual decisions that are always legal. More than 128 of them cannot finish in one slice. */
const taps = (n: number) => Array.from({ length: n }, () => repeatOff(1))

describe('position and sync', () => {
  // @spec MCH-POS-002
  test('each confirmed upload advances the revision by one and has its own checkpoint', async () => {
    const d = await Device.guest(), start = d.head.position
    const one = (await d.play(active(5))).position, two = (await d.play(buy('core', '40', 5), active(1))).position
    expect([start.revision, one.revision, two.revision]).toEqual([0, 1, 2])
    expect(new Set([start, one, two].map(p => p.checkpointId)).size).toBe(3)
    expect([one.generation, two.generation]).toEqual([1, 1])
  })
  // @spec MCH-POS-004
  test('sync returns the confirmed save, stream position, benefits, open work and server time', async () => {
    const d = await Device.guest()
    await d.play(active(5), active(5))
    const upload = await d.chunk(waits(3), { final: false })
    got(await d.call('POST', '/v1/replays', upload), 202)
    const s = got(await d.call('GET', '/v1/sync'), 200)
    expect(s.head.state).toMatchObject({ tick: 10, operations: '80' })
    expect(s.head.nextSequence).toBe(3)
    expect(s).toMatchObject({ benefits: [], conflicts: [], uploads: [upload.uploadId], serverTime: clock.iso() })
  })
  // @spec MCH-POS-005, MCH-TIME-003
  test('reading or connecting never settles time', async () => {
    const d = await Device.guest()
    const before = await d.play(active(5))
    clock.advance(3600)
    for (const path of ['/v1/sync', '/v1/archives', '/v1/recovery', '/v1/benefits', '/v1/sessions']) got(await d.call('GET', path), 200)
    const { nextSequence: _a, ...after } = (await d.sync()).head, { nextSequence: _b, ...first } = before
    expect(after).toEqual(first)
  })
  // @spec MCH-POS-001
  test('two devices racing for the same position cannot both advance it', async () => {
    const { phone, ipad } = await pair()
    clock.advance(30)
    const outcomes = await Promise.all([phone.upload([buy('core', '40', 10)]), ipad.upload([buy('core', '40', 20)])])
    expect(outcomes.map(o => o.status).sort()).toEqual(['committed', 'review'])
    expect((await phone.sync()).head.position.revision).toBe(2)
    expect(phone.head.state.cores).toBe(2)
  })
  // @spec MCH-POS-006
  test('a new generation starts each stream at 1', async () => {
    const { phone, ipad } = await pair()
    clock.advance(20)
    await phone.upload([buy('core', '40', 10)])
    const held = await ipad.upload([buy('core', '40', 10)])
    const c = await ipad.conflict(held.conflictId)
    await ipad.finish(await ipad.resolve(c, 'cloud'))
    for (const d of [phone, ipad]) expect((await d.sync()).head).toMatchObject({ nextSequence: 1, position: { generation: 2, revision: 0 } })
  })
})

describe('sending history', () => {
  // @spec MCH-UP-001, MCH-UP-006, MCH-UP-008
  test('chunks are stored in order and nothing is confirmed before the last one', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), start = d.head.position
    clock.advance(10)
    const first = got(await d.send(waits(3), { uploadId, final: false, startedAt: clock.iso(-10) }), 202)
    expect(first).toMatchObject({ uploadId, nextChunk: 1, status: 'receiving' })
    expect((await d.sync()).head.position).toEqual(start)
    expect(got(await d.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ nextChunk: 1, status: 'receiving' })
    const done = await d.settle(await d.send(waits(4), { uploadId, chunkIndex: 1, sequence: 4, base: start }))
    expect(done).toMatchObject({ status: 'committed', head: { state: { tick: 7 }, nextSequence: 8 } })
    expect(got(await d.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ status: 'committed' })
  })
  // @spec MCH-UP-002
  test('129 events are refused without moving the upload, and 128 are accepted', async () => {
    const d = await Device.guest(), uploadId = uid('upload')
    clock.advance(200)
    const tooMany = await d.chunk(waits(129), { uploadId, final: false })
    got(await d.call('POST', '/v1/replays', undefined, { raw: JSON.stringify(tooMany) }), 400, 'badInput')
    got(await d.call('GET', `/v1/replays/${uploadId}`), 404)
    expect(await d.upload(waits(128), { uploadId })).toMatchObject({ status: 'committed' })
  })
  // @spec MCH-UP-003, MCH-RUN-011
  test('ten copies of one purchase charge once', async () => {
    const d = await Device.guest()
    clock.advance(5)
    const chunk = await d.chunk([buy('core', '40', 5)])
    const replies = await Promise.all(Array.from({ length: 10 }, (_, i) => d.call('POST', '/v1/replays', chunk, { key: i % 2 ? 'the-same-request-key' : uid('other-request-key') })))
    const outcomes = await Promise.all(replies.map(r => d.settle(r)))
    expect(new Set(outcomes.map(o => canonical(o.head.position))).size).toBe(1)
    expect((await d.sync()).head.state).toMatchObject({ cores: 2, cycles: '100', operations: '40' })
  })
  // @spec MCH-UP-004
  test('an upload, chunk or event ID cannot be reused for something else', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), tap = active(1)
    clock.advance(60)
    got(await d.send([tap, active(1)], { uploadId, final: false }), 202)
    got(await d.send([tap, active(2)], { uploadId, final: false }), 409, 'keyReuse')
    got(await d.send([{ ...tap, deltaSeconds: 9 }], { uploadId, chunkIndex: 1, sequence: 3, final: false }), 409, 'keyReuse')
    expect(got(await d.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ nextChunk: 1 })
  })
  // @spec MCH-UP-005
  test('a gap or overlap is refused with the expected position', async () => {
    const d = await Device.guest(), uploadId = uid('upload')
    clock.advance(60)
    got(await d.send(waits(2), { uploadId, final: false }), 202)
    expect(got(await d.send(waits(1), { uploadId, chunkIndex: 2, sequence: 3, final: false }), 409, 'gap')).toMatchObject({ nextChunk: 1, expectedSequence: 3 })
    expect(got(await d.send(waits(1), { uploadId, chunkIndex: 1, sequence: 4, final: false }), 409, 'gap')).toMatchObject({ nextChunk: 1, expectedSequence: 3 })
    expect(got(await d.send(waits(1), { uploadId, chunkIndex: 1, sequence: 2, final: false }), 409, 'gap')).toMatchObject({ nextChunk: 1, expectedSequence: 3 })
  })
  // @spec MCH-UP-007
  test('a second upload waits for the open one', async () => {
    const d = await Device.guest(), open = uid('upload')
    clock.advance(60)
    got(await d.send(waits(2), { uploadId: open, final: false }), 202)
    expect(got(await d.send(waits(2)), 409, 'busy')).toMatchObject({ uploadId: open })
  })
  // @spec MCH-UP-009, MCH-UP-010
  test('an upload idle for seven days expires, and its events can be sent again', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), events = [active(5), buy('core', '40', 1)]
    clock.advance(6)
    got(await d.send([events[0]!], { uploadId, final: false }), 202)
    clock.advance(7 * 86_400 - 60)
    await alarm(d.profileId)
    expect(got(await d.call('GET', `/v1/replays/${uploadId}`), 200).status).toBe('receiving')
    clock.advance(120)
    await eventually(async () => { await alarm(d.profileId); return got(await d.call('GET', `/v1/replays/${uploadId}`), 200) }, r => r.status === 'expired', 'the upload expiring')
    expect(await d.upload(events)).toMatchObject({ status: 'committed', head: { state: { cores: 2 } } })
  })
  // @spec MCH-UP-010, MCH-UP-018
  test('events from a refused upload can be sent again at a new place in the stream', async () => {
    const d = await Device.guest(), keep = buy('core', '40', 5)
    clock.advance(20)
    got(await d.send([active(1), buy('memory', '29'), keep]), 422, 'illegalAction')
    expect(await d.upload([keep])).toMatchObject({ status: 'committed', head: { state: { cores: 2 } } })
  })
  // @spec MCH-UP-011
  test('another device can read an upload but cannot add to it', async () => {
    const { phone, ipad } = await pair(), uploadId = uid('upload')
    clock.advance(30)
    got(await phone.send(waits(2), { uploadId, final: false }), 202)
    expect(got(await ipad.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ nextChunk: 1 })
    got(await ipad.send(waits(2), { uploadId, chunkIndex: 1, sequence: phone.next + 2 }), 409, 'ownershipMismatch')
    expect(got(await phone.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ nextChunk: 1, status: 'receiving' })
  })
  // @spec MCH-UP-012
  test('history from an older save is compared with the current one', async () => {
    const { phone, ipad } = await pair()
    clock.advance(20)
    await phone.upload([buy('core', '40', 5)])
    const outcome = await ipad.upload([buy('core', '40', 5)])
    expect(outcome).toMatchObject({ status: 'review' })
    const c = await ipad.conflict(outcome.conflictId)
    expect(c.common).toEqual(ipad.head.position)
    expect(c.expected).toEqual(phone.head.position)
  })
  // @spec MCH-UP-013
  test('history from an unknown save is held and changes nothing', async () => {
    const d = await Device.guest()
    const before = await d.play(active(5))
    clock.advance(20)
    const r = await d.settle(await d.send([active(5)], { base: { generation: 1, revision: 9, checkpointId: 'never-existed' } }))
    expect(r).toMatchObject({ status: 'held' })
    expect((await d.sync()).head.position).toEqual(before.position)
  })
  // @spec MCH-UP-014
  test('receipts are paged in order', async () => {
    const d = await Device.guest(), events = waits(60)
    clock.advance(60)
    const o = await d.upload(events), seen: string[] = []
    let cursor = ''
    for (let i = 0; i < 4; i++) {
      const page = got(await d.call('GET', `/v1/replays/${o.uploadId}/receipts?limit=20${cursor && `&cursor=${encodeURIComponent(cursor)}`}`), 200)
      seen.push(...page.items.map((r: any) => r.eventId))
      if (!(cursor = page.nextCursor ?? '')) break
    }
    expect(seen).toEqual(events.map(e => e.eventId))
  })
  // @spec MCH-UP-015
  test('a branch from an older save includes what that device already confirmed since', async () => {
    const { phone, ipad } = await pair()
    const base = phone.head.position
    clock.advance(40)
    await phone.upload([buy('memory', '30', 10)])
    // Named from the older save, this second purchase costs 120 only if the first one still counts once.
    const again = await phone.upload([buy('memory', '120', 20)], { base })
    expect(again).toMatchObject({ status: 'committed', head: { state: { memory: 3 } } })
    expect((await ipad.sync()).head.state.memory).toBe(3)
  })
  // @spec MCH-UP-016, MCH-UP-017, MCH-UP-019, MCH-CONF-010
  test('play after a save is held joins the held version', async () => {
    const { phone, ipad } = await pair(), base = ipad.head.position, from = ipad.next
    clock.advance(20)
    await phone.upload([buy('core', '40', 5)])
    const held = await ipad.upload([buy('core', '40', 5)])
    expect(held).toMatchObject({ status: 'review', conflictId: expect.any(String) })
    const before = await ipad.conflict(held.conflictId)
    expect((await ipad.sync()).head.nextSequence).toBe(from + 1)
    clock.advance(10)
    expect(await ipad.upload([buy('memory', '30', 10)], { base })).toMatchObject({ status: 'review', conflictId: held.conflictId })
    const after = await eventually(() => ipad.conflict(held.conflictId), c => c.comparisonId !== before.comparisonId, 'a new comparison')
    expect(after.proposed.state).toMatchObject({ cores: 2, memory: 2 })
    expect((await ipad.sync()).conflicts).toEqual([held.conflictId])
  })
})

describe('replaying history', () => {
  // @spec MCH-RUN-002
  test('the server works out every price and effect itself', async () => {
    const d = await Device.guest(), events = [buy('core', '40', 5), overclock(), active(15), active(60)]
    const head = await d.play(...events)
    expect(head.state).toEqual(expected(events))
    clock.advance(500)
    got(await d.send([buy('core', '1', 500)]), 422, 'illegalAction')
  })
  // @spec MCH-RUN-003, MCH-RUN-004
  test('a long history finishes in slices and shows nothing until it is complete', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), start = d.head.position, events = taps(600)
    clock.advance(600)
    let last: any
    for (let i = 0; i < 5; i++) last = await d.send(events.slice(i * 128, (i + 1) * 128), { uploadId, chunkIndex: i, sequence: 1 + i * 128, base: start, final: i === 4, ...(i === 0 ? { startedAt: clock.iso(-600) } : {}) })
    expect(got(last, 202)).toMatchObject({ status: 'replaying' })
    expect(Number(last.headers.get('Retry-After'))).toBeGreaterThan(0)
    expect((await d.sync()).head.position).toEqual(start)
    let slices = 0
    await eventually(async () => { slices += Number(await alarm(d.profileId)); return got(await d.call('GET', `/v1/replays/${uploadId}`), 200) }, r => r.status === 'committed', 'the long history being confirmed', 200)
    expect(slices).toBeGreaterThanOrEqual(4)
    expect((await d.sync()).head).toMatchObject({ position: { revision: 1 }, state: { tick: 600, operations: expected(events).operations } })
  })
  // @spec MCH-RUN-006
  test('the save, receipts and stream position appear together', async () => {
    const d = await Device.guest(), tap = buy('core', '40', 5)
    clock.advance(5)
    const upload = d.upload([tap]), seen: [number, string][] = []
    for (let i = 0; i < 20; i++) {
      const s = got(await d.call('GET', '/v1/sync'), 200), r = await d.call('GET', `/v1/decisions/${tap.eventId}`)
      seen.push([s.head.position.revision, r.status === 200 ? r.body.status : 'unknown'])
      expect(s.head.nextSequence).toBe(s.head.position.revision === 1 ? 2 : 1)
    }
    await upload
    // Sync is read first, so a confirmed save must already have an accepted receipt.
    for (const [revision, status] of seen) if (revision === 1) expect(status).toBe('accepted')
    expect(got(await d.call('GET', `/v1/decisions/${tap.eventId}`), 200)).toMatchObject({ status: 'accepted' })
  })
  // Pins: a rejected evaluation has no usable effects (economy, engine contract).
  // @spec MCH-RUN-007, ECO-CON-011
  test('one illegal event refuses the whole upload and names it', async () => {
    const d = await Device.guest(), before = d.head.position
    clock.advance(20)
    expect(got(await d.send([active(5), buy('core', '40'), buy('core', '160'), active(1)]), 422, 'illegalAction')).toMatchObject({ eventIndex: 2, reason: 'insufficientCycles' })
    expect((await d.sync()).head.position).toEqual(before)
    expect(d.head.state.cores).toBe(1)
  })
  // @spec MCH-RUN-008
  test('a save that changes during a replay is compared, not overwritten', async () => {
    const { phone, ipad } = await pair(), base = ipad.head.position, uploadId = uid('upload'), slow = [buy('core', '40', 1), ...taps(255)]
    clock.advance(300)
    got(await ipad.send(slow.slice(0, 128), { uploadId, base, final: false }), 202)
    const pending = await ipad.send(slow.slice(128), { uploadId, base, chunkIndex: 1, sequence: ipad.next + 128 })
    await phone.upload([buy('core', '40', 2)])
    const outcome = await ipad.settle(pending)
    expect([outcome.status, (await phone.sync()).head.state.cores]).toEqual(['review', 2])
  })
  // @spec MCH-RUN-009
  test('repeating a confirmed upload returns its own result, not the latest save', async () => {
    const d = await Device.guest()
    clock.advance(5)
    const chunk = await d.chunk([buy('core', '40', 5)]), first = await d.settle(await d.call('POST', '/v1/replays', chunk))
    await d.sync()
    await d.play(active(50))
    const again = await d.settle(await d.call('POST', '/v1/replays', chunk))
    expect(again.head.position).toEqual(first.head.position)
    expect((await d.sync()).head.position.revision).toBe(2)
  })
  // @spec MCH-RUN-010
  test('a purchase can be looked up later with the price it paid', async () => {
    const d = await Device.guest(), tap = buy('core', '40', 5)
    const at = (await d.play(tap)).position
    await d.play(buy('core', '160', 60))
    expect(got(await d.call('GET', `/v1/decisions/${tap.eventId}`), 200)).toMatchObject({ eventId: tap.eventId, status: 'accepted', price: '40', catalogId: 'foundation.1', position: at })
    got(await d.call('GET', '/v1/decisions/unknown-event'), 404)
  })
  // @spec MCH-RUN-012
  test('asking about a stalled replay gets it moving', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), events = taps(256)
    clock.advance(256)
    got(await d.send(events.slice(0, 128), { uploadId, final: false, startedAt: clock.iso(-256) }), 202)
    got(await d.send(events.slice(128), { uploadId, chunkIndex: 1, sequence: 129, first: false }), 202)
    await runInDurableObject(player(d.profileId), (_o, s) => s.storage.deleteAlarm())
    got(await d.call('GET', `/v1/replays/${uploadId}`), 200)
    expect(await runInDurableObject(player(d.profileId), (_o, s) => s.storage.getAlarm())).not.toBeNull()
  })
  // @spec MCH-RUN-001
  test('waiting in the queue does not add credited time', async () => {
    const d = await Device.guest({ downloaded: '2027-01-01T00:00:00Z' }), uploadId = uid('upload'), events = [...taps(255), buy('memory', '30', 400)]
    clock.advance(300) // 655 seconds are claimed, 300 have passed.
    got(await d.send(events.slice(0, 128), { uploadId, final: false, startedAt: clock.iso(-300) }), 202)
    const pending = await d.send(events.slice(128), { uploadId, chunkIndex: 1, sequence: 129, first: false })
    clock.advance(200)
    expect(await d.settle(pending)).toMatchObject({ status: 'committed', trimmedSeconds: seconds(events) - 300 })
  })
  // @spec MCH-POS-007
  test('signing out during a replay stops it from being confirmed', async () => {
    const { phone, ipad } = await pair(), uploadId = uid('upload'), events = taps(256), base = ipad.head.position
    clock.advance(256)
    got(await ipad.send(events.slice(0, 128), { uploadId, base, final: false }), 202)
    got(await ipad.send(events.slice(128), { uploadId, base, chunkIndex: 1, sequence: ipad.next + 128 }), 202)
    const before = (await phone.sync()).head.position
    await phone.finish(await phone.call('POST', `/v1/sessions/${ipad.session.sessionId}/revoke`))
    for (let i = 0; i < 6; i++) await alarm(phone.profileId)
    expect((await phone.sync()).head.position).toEqual(before)
    got(await ipad.call('GET', '/v1/sync'), 401)
  })
  // @spec MCH-RUN-005
  test('a replay interrupted at every slice still finishes with the same result', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), events = taps(384)
    clock.advance(384)
    for (let i = 0; i < 3; i++) await d.send(events.slice(i * 128, (i + 1) * 128), { uploadId, chunkIndex: i, sequence: 1 + i * 128, final: i === 2, first: i === 0, ...(i === 0 ? { startedAt: clock.iso(-384) } : {}) })
    const outcome = await eventually(async () => {
      await abortAllDurableObjects()
      await alarm(d.profileId)
      return got(await d.call('GET', `/v1/replays/${uploadId}`), 200)
    }, r => r.status === 'committed', 'the interrupted replay finishing', 100)
    expect(outcome.head.state).toEqual(expected(events))
    expect(outcome.head.position.revision).toBe(1)
  })
  // @spec MCH-POS-008
  test('confirming a purchase calls no outside service', async () => {
    const d = await Device.guest(), before = outside.calls.length
    await d.play(buy('core', '40', 5))
    expect(outside.calls.length).toBe(before)
  })
  // @spec MCH-UP-015
  test('time away and research repeat survive upload boundaries', async () => {
    const d = await Device.guest(), events = [active(125), repeatOn('400'), away(9000), away(1000)]
    const head = await d.play(...events.slice(0, 3))
    expect(head.state).toEqual(expected(events.slice(0, 3)))
    expect((await d.play(events[3]!)).state).toEqual(expected(events))
  })
  // Pins: identity comes only from the session (access, identity lifecycle).
  // @spec MCH-UP-011, ACC-SESS-009
  test('a stream belongs to its session, so another player cannot see or extend the upload', async () => {
    const a = await Device.guest(), b = await Device.guest(), uploadId = uid('upload')
    clock.advance(5)
    got(await a.send([active(1)], { uploadId, final: false }), 202)
    got(await b.call('GET', `/v1/replays/${uploadId}`), 404)
    await b.send([active(1)], { uploadId, chunkIndex: 1, sequence: 2 })
    expect(got(await a.call('GET', `/v1/replays/${uploadId}`), 200)).toMatchObject({ status: 'receiving', nextChunk: 1 })
    got(await api('GET', `/v1/replays/${uploadId}`), 401)
  })
})

// @spec MCH-UP-001
test('an event of zero seconds is valid', async () => {
  const d = await Device.guest()
  expect((await d.play(event(0))).state.tick).toBe(0)
})
