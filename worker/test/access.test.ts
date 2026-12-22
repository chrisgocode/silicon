import { describe, expect, test } from 'vitest'
import { deletionBody, removeAccount, status } from './support/deletion'
import { operations, problems } from './support/contract'
import { Device, PLAYER, STAFF, active, api, appleProof, buy, clock, download, got, outage, outside, pair, repairScan, secret, staff, stored, uid, workUntil } from './support/world'

const guestBody = (registrationSecret = secret()) => ({ deviceName: 'Test iPhone', registrationSecret, catalogId: 'foundation.1' })
const signIn = async (subject: string, changes: object = {}) => ({ ...await appleProof(subject, 'signIn'), ...changes })

describe('the HTTP contract', () => {
  // @spec ACC-HTTP-001
  test('unknown paths, methods and bodies are refused', async () => {
    const d = await Device.guest()
    got(await d.call('GET', '/v1/balances'), 404, 'notFound')
    got(await api('GET', '/v1/guests'), 404, 'notFound')
    got(await d.call('POST', '/v1/replays', undefined, { raw: '{"uploadId":"u1"}' }), 400, 'badInput')
    got(await d.call('POST', '/v1/replays', undefined, { raw: '[]' }), 400, 'badInput')
  })
  // @spec ACC-HTTP-002
  test.each([
    ['a duplicate key', (s: string) => s.replace('{', '{"deviceName":"Other",')],
    ['an unknown field', (s: string) => s.replace('{', '{"cycles":"999",')],
    ['a broken number', (s: string) => s.replace('{', '{"n":01,')]
  ])('%s is refused before anything is created', async (_name, damage) => {
    const good = JSON.stringify(guestBody())
    got(await api('POST', '/v1/guests', { raw: damage(good), ip: uid('ip') }), 400, 'badInput')
    got(await api('POST', '/v1/guests', { raw: good, ip: uid('ip') }), 201)
  })
  // @spec ACC-HTTP-002
  test.each(['5.0', '5e0', '-1', '1e400'])('the number %s is refused in an event', async number => {
    const d = await Device.guest(), text = JSON.stringify(await d.chunk([active(5)]))
    expect(text).toContain('"deltaSeconds":5')
    got(await d.call('POST', '/v1/replays', undefined, { raw: text.replace('"deltaSeconds":5', `"deltaSeconds":${number}`) }), 400, 'badInput')
  })
  // @spec ACC-HTTP-003
  test.each([['/v1/replays', 256], ['/v1/migrations', 64], ['/v1/apple/sign-in', 16], ['/v1/store/notifications', 512]])('%s refuses more than %i KiB', async (path, kib) => {
    const d = await Device.guest(), size = (bytes: number) => { const shell = JSON.stringify({ pad: '' }); return JSON.stringify({ pad: 'x'.repeat(bytes - shell.length) }) }
    got(await d.call('POST', path, undefined, { raw: size(kib * 1024 + 1) }), 413, 'tooLarge')
    expect((await d.call('POST', path, undefined, { raw: size(kib * 1024) })).status).toBe(400)
  })
  // @spec ACC-HTTP-004
  test('compressed or non-JSON bodies are refused', async () => {
    const body = JSON.stringify(guestBody())
    got(await api('POST', '/v1/guests', { raw: body, headers: { 'Content-Type': 'text/plain' } }), 415, 'mediaType')
    got(await api('POST', '/v1/guests', { raw: await new Response(new Blob([body]).stream().pipeThrough(new CompressionStream('gzip'))).arrayBuffer(), headers: { 'Content-Encoding': 'gzip' } }), 415, 'mediaType')
  })
  // Pins: catalogs never change, so they alone may be cached (content, distribution).
  // @spec ACC-HTTP-005, ACC-HTTP-006, ACC-HTTP-016
  test('every response has a request ID and server time, and only catalogs may be cached', async () => {
    const d = await Device.guest(), ids = new Set<string>()
    const replies = [await d.call('GET', '/v1/sync'), await api('GET', '/v1/sync'), await api('GET', '/v1/nothing'), await api('GET', '/v1/bootstrap?build=1')]
    for (const r of replies) {
      ids.add(r.headers.get('X-Request-Id')!)
      expect(r.headers.get('X-Server-Time')).toBe(clock.iso())
      expect(r.headers.get('Cache-Control')).toBe('no-store')
    }
    expect([...ids].filter(Boolean)).toHaveLength(4)
    expect((await api('GET', '/v1/catalogs/foundation.1')).headers.get('Cache-Control')).toMatch(/immutable/)
  })
  // @spec ACC-HTTP-007, ACC-HTTP-014
  test('problems use one format and the status listed for their code', async () => {
    const d = await Device.guest()
    const cases = [
      [await api('GET', '/v1/sync'), 401, 'unauthorized'], [await d.call('GET', '/v1/conflicts/none'), 404, 'notFound'],
      [await d.call('POST', '/v1/migrations', { expected: { ...d.head.position, revision: 9 }, target: d.head.catalog }), 409, 'stalePosition'],
      [await d.call('GET', '/v1/sessions?limit=101'), 400, 'badInput']
    ] as const
    for (const [r, code, name] of cases) {
      expect(got(r, code, name)).toMatchObject({ status: code, code: name, requestId: r.headers.get('X-Request-Id'), title: expect.stringMatching(/\S/) })
      expect(r.headers.get('Content-Type')).toMatch(/^application\/problem\+json/)
      expect(problems('Problem', r.body)).toEqual([])
    }
  })
  // @spec ACC-HTTP-008
  test('a problem never repeats a credential or another player’s data', async () => {
    const a = await Device.guest({ name: 'Private device name' }), b = await Device.guest(), tap = buy('core', '40', 5)
    await a.play(tap)
    for (const r of [await b.call('GET', `/v1/decisions/${tap.eventId}`), await b.call('POST', `/v1/sessions/${a.session.sessionId}/revoke`), await api('GET', '/v1/sync', { token: `${a.session.accessToken}x` })]) {
      expect(r.status).toBeGreaterThanOrEqual(400)
      expect(r.status).toBeLessThan(500)
      for (const value of [a.session.accessToken, a.session.refreshToken, b.session.accessToken, 'Private device name', a.profileId]) expect(r.text).not.toContain(value)
    }
  })
  // @spec ACC-HTTP-009, ACC-HTTP-010, ACC-HTTP-011, ACC-HTTP-012
  test('pages have a default size, a maximum, a lifetime and an owner', async () => {
    const d = await Device.guest(), other = await Device.guest()
    clock.advance(60)
    const o = await d.upload(Array.from({ length: 60 }, () => active(1))), path = `/v1/replays/${o.uploadId}/receipts`
    const first = got(await d.call('GET', path), 200), next = encodeURIComponent(first.nextCursor)
    expect(first.items).toHaveLength(25)
    expect(got(await d.call('GET', `${path}?limit=100`), 200).items).toHaveLength(60)
    got(await d.call('GET', `${path}?limit=101`), 400, 'badInput')
    got(await d.call('GET', `/v1/sessions?cursor=${next}`), 400, 'badInput')
    got(await other.call('GET', `/v1/sessions?cursor=${next}`), 400, 'badInput')
    clock.advance(14 * 60)
    expect(got(await d.call('GET', `${path}?cursor=${next}`), 200).items).toHaveLength(25)
    clock.advance(61)
    d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200)
    got(await d.call('GET', `${path}?cursor=${next}`), 410, 'expired')
  })
  // @spec ACC-HTTP-013
  test('staff and player routes do not cross hosts', async () => {
    const token = (await Device.guest()).session.accessToken
    got(await staff.call('POST', '/ops/v1/investigations', { caseId: 'c1', reason: 'Checking hosts', playerRef: 'p1' }, { host: PLAYER }), 404, 'notFound')
    got(await api('GET', '/v1/sync', { token, host: STAFF }), 404, 'notFound')
    got(await api('GET', '/v1/sync', { token }), 200)
  })
  // @spec ACC-HTTP-015
  test('plain HTTP is refused, not redirected', async () => {
    const d = await Device.guest(), r = await d.call('GET', '/v1/sync', undefined, { host: 'http://api.silicon.example' })
    expect(r.status).toBe(400)
    expect(r.headers.get('Location')).toBeNull()
    got(await d.call('GET', '/v1/sync'), 200)
  })
})

describe('repeated requests', () => {
  // @spec ACC-IDEM-001
  test('a repeat within 30 days returns the first answer', async () => {
    const d = await Device.guest(), key = uid('request-key')
    clock.advance(5)
    const chunk = await d.chunk([buy('core', '40', 5)]), first = await d.settle(await d.call('POST', '/v1/replays', chunk, { key }))
    clock.advance(29 * 86_400)
    d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200)
    expect((await d.settle(await d.call('POST', '/v1/replays', chunk, { key }))).head.position).toEqual(first.head.position)
    expect((await d.sync()).head.position.revision).toBe(1)
  })
  // @spec ACC-IDEM-002
  test('a key cannot be reused for another body', async () => {
    const d = await Device.guest(), key = uid('request-key')
    clock.advance(9)
    await d.settle(await d.send([active(5)], { key }))
    await d.sync()
    got(await d.send([active(4)], { key }), 409, 'keyReuse')
    expect((await d.sync()).head.state.tick).toBe(5)
  })
  // @spec ACC-IDEM-003
  test('a signed-out device cannot fetch an old answer', async () => {
    const { phone, ipad } = await pair(), key = uid('request-key')
    clock.advance(5)
    const chunk = await ipad.chunk([active(5)])
    await ipad.settle(await ipad.call('POST', '/v1/replays', chunk, { key }))
    await phone.finish(await phone.call('POST', `/v1/sessions/${ipad.session.sessionId}/revoke`))
    got(await ipad.call('POST', '/v1/replays', chunk, { key }), 401, 'unauthorized')
  })
  // @spec ACC-IDEM-004
  test('every change except Apple’s own messages needs a key', async () => {
    const d = await Device.guest()
    for (const op of operations.filter(o => o.keyed)) {
      const path = op.path.replace(/\{.*?\}/g, 'x1'), r = op.staff ? await staff.call(op.method, path, undefined, { key: null, raw: '{}' }) : await d.call(op.method, path, undefined, { key: null, raw: '{}' })
      expect(`${op.id} ${r.status}`).toBe(`${op.id} 400`)
    }
    expect(operations.filter(o => o.method === 'POST' && !o.keyed).map(o => o.id)).toEqual(['notification'])
  })
  // @spec ACC-IDEM-005
  test('a request that failed without changing anything runs again', async () => {
    const d = await Device.guest(), key = uid('request-key'), uploadId = uid('upload')
    clock.advance(10)
    got(await d.send([active(1)], { uploadId, final: false }), 202)
    const chunk = await d.chunk([active(2)], { first: false, sequence: 2 })
    got(await d.call('POST', '/v1/replays', chunk, { key }), 409, 'busy')
    await d.settle(await d.send([active(1)], { uploadId, chunkIndex: 1, sequence: 2 }))
    const r = await d.call('POST', '/v1/replays', chunk, { key })
    expect(r.body.code).not.toBe('busy')
  })
})

describe('limits', () => {
  const over = (r: any) => { got(r, 429, 'throttled'); expect(Number(r.headers.get('Retry-After'))).toBeGreaterThan(0) }
  // @spec ACC-RATE-001
  test('one address gets ten registrations and challenges a minute, combined', async () => {
    const ip = uid('ip'), challenge = { purpose: 'signIn', installationId: 'i1' }
    for (let i = 0; i < 5; i++) { got(await api('POST', '/v1/guests', { ip, body: guestBody() }), 201); got(await api('POST', '/v1/apple/challenges', { ip, body: challenge }), 201) }
    over(await api('POST', '/v1/guests', { ip, body: guestBody() }))
    over(await api('POST', '/v1/apple/challenges', { ip, body: challenge }))
    got(await api('POST', '/v1/guests', { ip: uid('ip'), body: guestBody() }), 201)
    clock.advance(61)
    got(await api('POST', '/v1/guests', { ip, body: guestBody() }), 201)
  })
  // @spec ACC-RATE-002
  test('one player gets 120 requests a minute', async () => {
    const d = await Device.guest(), other = await Device.guest()
    clock.advance(61)
    for (let i = 0; i < 120; i++) got(await d.call('GET', '/v1/benefits'), 200)
    over(await d.call('GET', '/v1/benefits'))
    got(await other.call('GET', '/v1/benefits'), 200)
  })
  // @spec ACC-RATE-003
  test('one player gets 2,048 decisions a minute and keeps the upload', async () => {
    const d = await Device.guest(), uploadId = uid('upload')
    clock.advance(3000)
    const part = (i: number) => d.send(Array.from({ length: 128 }, () => active(1)), { uploadId, chunkIndex: i, sequence: 1 + i * 128, final: i === 16, first: i === 0, ...(i === 0 ? { startedAt: clock.iso(-3000) } : {}) })
    for (let i = 0; i < 16; i++) got(await part(i), 202)
    over(await part(16))
    expect(got(await d.call('GET', `/v1/replays/${uploadId}`), 200).nextChunk).toBe(16)
    clock.advance(61)
    expect(await d.settle(await part(16))).toMatchObject({ status: 'committed', head: { state: { tick: 17 * 128 } } })
  })
  // @spec ACC-RATE-004
  test('one account gets 20 sensitive requests an hour', async () => {
    const d = await Device.guest()
    for (let i = 0; i < 20; i++) got(await d.call('POST', `/v1/sessions/none-${i}/revoke`), 404)
    over(await d.call('POST', '/v1/sessions/none-21/revoke'))
    over(await d.call('POST', '/v1/archives/none/restore', { expected: d.head.position }))
    got(await d.call('GET', '/v1/sync'), 200)
    clock.advance(3601)
    d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200)
    got(await d.call('POST', '/v1/sessions/none-22/revoke'), 404)
  })
})

describe('guests', () => {
  // @spec ACC-GUEST-001, ACC-SESS-001
  test('registering creates one profile and a session', async () => {
    const s = got(await api('POST', '/v1/guests', { body: guestBody() }), 201)
    expect(s).toMatchObject({ linked: false, accessExpiresAt: clock.iso(900), refreshExpiresAt: clock.iso(30 * 86_400) })
    const other = got(await api('POST', '/v1/guests', { body: guestBody() }), 201)
    expect(new Set([s.profileId, other.profileId, s.accessToken, other.accessToken, s.refreshToken, other.refreshToken]).size).toBe(6)
    got(await api('GET', '/v1/sync', { token: s.accessToken }), 200)
    clock.advance(901)
    got(await api('GET', '/v1/sync', { token: s.accessToken }), 401, 'unauthorized')
  })
  // @spec ACC-GUEST-002, ACC-GUEST-003
  test('repeating it returns the same session for ten minutes, then a new session for the same profile', async () => {
    const body = guestBody(), key = uid('register-key'), send = () => api('POST', '/v1/guests', { body, key, ip: uid('ip') })
    const first = got(await send(), 201)
    clock.advance(599)
    expect(got(await send(), 201)).toEqual(first)
    clock.advance(2)
    const later = got(await send(), 201)
    expect(later.profileId).toBe(first.profileId)
    expect(later.accessToken).not.toBe(first.accessToken)
  })
  // @spec ACC-GUEST-004
  test('the registration secret stops working once the session is used', async () => {
    const body = guestBody(), key = uid('register-key'), s = got(await api('POST', '/v1/guests', { body, key }), 201)
    got(await api('GET', '/v1/sync', { token: s.accessToken }), 200)
    clock.advance(601)
    got(await api('POST', '/v1/guests', { body, key }), 401, 'unauthorized')
    got(await api('POST', '/v1/guests', { body, key: uid('register-key') }), 401, 'unauthorized')
  })
  // @spec ACC-GUEST-005
  test('knowing a profile or device name proves nothing', async () => {
    const d = await Device.guest({ name: 'Known name' })
    for (const token of [d.profileId, d.session.deviceId, d.session.sessionId, 'Known name']) got(await api('GET', '/v1/sync', { token }), 401, 'unauthorized')
    expect((await Device.guest({ name: 'Known name' })).profileId).not.toBe(d.profileId)
  })
})

// Pins: a signed save continues in a new profile and the old one stays closed (machine, continuing from a signed save).
// @spec ACC-GUEST-005
test('a signed save brings progress to a new guest without opening the old profile', async () => {
  const old = await Device.guest(), head = await old.play(buy('core', '40', 5)), next = await Device.guest()
  expect(got(await next.call('POST', '/v1/saves/import', { checkpoint: head }), 200).state).toEqual(head.state)
  await next.sync()
  await next.play(active(5))
  expect(next.profileId).not.toBe(old.profileId)
  expect((await old.sync()).head.position).toEqual(head.position)
  got(await next.call('GET', `/v1/decisions/none`), 404)
})

describe('Sign in with Apple', () => {
  // @spec ACC-APPLE-001, ACC-APPLE-004
  test('a challenge works once, for five minutes, for one purpose and installation', async () => {
    const send = (body: unknown) => api('POST', '/v1/apple/sign-in', { body, ip: uid('ip') })
    const good = await signIn(uid('apple'))
    got(await send(good), 200)
    got(await send({ ...good, deviceName: 'Changed' }), 401, 'unauthorized')
    const late = await signIn(uid('apple'))
    clock.advance(301)
    got(await send(late), 401, 'unauthorized')
    got(await send(await signIn(uid('apple'), { installationId: 'another-installation' })), 401, 'unauthorized')
    const d = await Device.guest()
    got(await send(await appleProof(uid('apple'), 'link', d)), 401, 'unauthorized')
  })
  // @spec ACC-APPLE-002
  test('linking and deleting need a signed-in player before Apple is asked', async () => {
    for (const purpose of ['link', 'delete']) got(await api('POST', '/v1/apple/challenges', { body: { purpose, installationId: 'i1' }, ip: uid('ip') }), 401, 'unauthorized')
    got(await api('POST', '/v1/apple/challenges', { body: { purpose: 'signIn', installationId: 'i1' }, ip: uid('ip') }), 201)
  })
  // @spec ACC-APPLE-003
  test.each([
    ['a forged signature', {}, 'stranger'], ['another issuer', { iss: 'https://example.com' }, 'apple'], ['another app', { aud: 'other.app' }, 'apple'],
    ['an expired token', { exp: 1 }, 'apple'], ['another nonce', { nonce: 'n'.repeat(32) }, 'apple'], ['a different person', { sub: 'someone-else' }, 'apple']
  ] as const)('%s is refused', async (_name, token, signer) => {
    got(await api('POST', '/v1/apple/sign-in', { ip: uid('ip'), body: await appleProof(uid('apple'), 'signIn', { token, signer }) }), 401, 'unauthorized')
    got(await api('POST', '/v1/apple/sign-in', { ip: uid('ip'), body: await appleProof(uid('apple'), 'signIn') }), 200)
  })
  // @spec ACC-APPLE-005
  test('the first sign-in creates a profile and later ones return to it', async () => {
    const subject = uid('apple'), first = await Device.signIn(subject), again = await Device.signIn(subject)
    expect(first.session.linked).toBe(true)
    expect(again.profileId).toBe(first.profileId)
    expect(again.session.deviceId).not.toBe(first.session.deviceId)
  })
  // @spec ACC-APPLE-006
  test('linking keeps the guest’s profile and progress', async () => {
    const d = await Device.guest(), before = await d.play(buy('core', '40', 5)), profile = d.profileId
    await d.link(uid('apple'))
    expect([d.profileId, d.session.linked]).toEqual([profile, true])
    expect((await d.sync()).head.position).toEqual(before.position)
  })
  // @spec ACC-APPLE-007
  test('linking to an Apple ID that has a profile changes neither', async () => {
    const subject = uid('apple'), owner = await Device.signIn(subject), guest = await Device.guest()
    const mine = await guest.play(active(5))
    const r = await guest.call('POST', '/v1/apple/link', await appleProof(subject, 'link', guest))
    got(r, 409, 'accountExists')
    expect(r.text).not.toContain(owner.profileId)
    expect((await guest.sync()).head.position).toEqual(mine.position)
    expect((await owner.sync()).head.position.revision).toBe(0)
  })
  // @spec ACC-APPLE-008
  test('sharing an email address does not join two people', async () => {
    const send = async (subject: string) => got(await api('POST', '/v1/apple/sign-in', { ip: uid('ip'), body: await appleProof(subject, 'signIn', { token: { email: 'same@example.com', email_verified: true } }) }), 200)
    expect((await send(uid('apple'))).profileId).not.toBe((await send(uid('apple'))).profileId)
  })
  // @spec ACC-APPLE-009
  test('a lost sign-in reply can be repeated for ten minutes', async () => {
    const body = await signIn(uid('apple')), key = uid('sign-in-key'), send = () => api('POST', '/v1/apple/sign-in', { body, key, ip: uid('ip') })
    const first = got(await send(), 200)
    clock.advance(590)
    expect(got(await send(), 200)).toEqual(first)
    clock.advance(20)
    got(await send(), 401, 'unauthorized')
  })
  // @spec ACC-APPLE-010
  test('a linked profile cannot add a second Apple ID', async () => {
    const d = await Device.guest(), second = uid('apple')
    await d.link(uid('apple'))
    got(await d.call('POST', '/v1/apple/link', await appleProof(second, 'link', d)), 409, 'conflict')
    expect((await Device.signIn(second)).profileId).not.toBe(d.profileId)
  })
})

describe('app download evidence', () => {
  const upload = async (o: Partial<Parameters<typeof download>[0]>) => {
    const d = await Device.guest()
    clock.advance(10)
    return { d, r: await d.send([active(10)], { evidence: { downloaded: '2026-12-01T00:00:00Z', ...o } }) }
  }
  // @spec ACC-APP-001, ACC-APP-002
  test.each([
    ['another certificate chain', { signer: 'impostor' }], ['an altered payload', { tamper: true }], ['another app', { changes: { bundleId: 'other.app' } }],
    ['another App Store ID', { changes: { appAppleId: 1 } }], ['another device', { wrongDevice: true }], ['a debugging build', { changes: { receiptType: 'Xcode' } }]
  ] as const)('%s counts as missing evidence', async (_name, o) => {
    const { d, r } = await upload(o as any)
    got(r, 409, 'downloadProofRequired')
    expect((await d.sync()).head.position.revision).toBe(0)
  })
  // @spec ACC-APP-003
  test('only the resulting date is kept', async () => {
    const d = await Device.guest(), proof = await download({ downloaded: '2026-12-01T00:00:00Z' })
    clock.advance(10)
    const body = { ...await d.chunk([active(10)], { evidence: null }), ...proof }
    await d.settle(await d.call('POST', '/v1/replays', body))
    expect((await d.sync()).head.position.revision).toBe(1)
    const dump = await stored(d.profileId), signature = proof.appTransaction.split('.')[2]!
    expect(dump).not.toContain(signature)
    expect(dump).not.toContain(proof.deviceVerificationId)
  })
  // @spec ACC-APP-005
  test('an Apple review build can sync up to one day of play', async () => {
    const d = await Device.guest()
    const o = await d.upload([active(2 * 86_400)], { startedAt: '2020-01-01T00:00:00Z', evidence: { downloaded: '', sandbox: true } })
    expect(o).toMatchObject({ status: 'committed', trimmedSeconds: 86_400, head: { state: { tick: 86_400 } } })
  })
})

describe('sessions and devices', () => {
  const refresh = (refreshToken: string, key = uid('refresh-key')) => api('POST', '/v1/sessions/refresh', { body: { refreshToken }, key, ip: uid('ip') })
  // @spec ACC-SESS-002
  test('tokens and secrets are stored only as digests', async () => {
    const registrationSecret = secret(), s = got(await api('POST', '/v1/guests', { body: guestBody(registrationSecret) }), 201)
    got(await api('GET', '/v1/sync', { token: s.accessToken }), 200)
    clock.advance(601)
    await repairScan()
    const dump = await stored(s.profileId)
    expect(dump).toContain(s.profileId)
    for (const value of [registrationSecret, s.accessToken, s.refreshToken]) expect(dump).not.toContain(value)
  })
  // @spec ACC-SESS-003, ACC-SESS-004
  test('refreshing replaces both tokens, and repeating it returns the same pair', async () => {
    const d = await Device.guest(), key = uid('refresh-key'), next = got(await refresh(d.session.refreshToken, key), 200)
    expect(next.accessToken).not.toBe(d.session.accessToken)
    expect(next.refreshToken).not.toBe(d.session.refreshToken)
    got(await d.call('GET', '/v1/sync'), 401, 'unauthorized')
    clock.advance(590)
    expect(got(await refresh(d.session.refreshToken, key), 200)).toEqual(next)
    got(await api('GET', '/v1/sync', { token: next.accessToken }), 200)
  })
  // @spec ACC-SESS-005
  test.each([['later', 601, true], ['with a different request', 0, false]])('reusing an old refresh token %s closes that sign-in', async (_name, wait, sameKey) => {
    const d = await Device.guest(), key = uid('refresh-key'), next = got(await refresh(d.session.refreshToken, key), 200)
    clock.advance(wait)
    got(await refresh(d.session.refreshToken, sameKey ? key : uid('refresh-key')), 401, 'unauthorized')
    got(await api('GET', '/v1/sync', { token: next.accessToken }), 401, 'unauthorized')
    got(await refresh(next.refreshToken), 401, 'unauthorized')
  })
  // @spec ACC-SESS-006, ACC-SESS-007
  test('a revoked device is shut out at once, and reported done only when its player object agrees', async () => {
    const { phone, ipad } = await pair(), restore = outage('PLAYER', 'get', 'getByName')
    const r = got(await phone.call('POST', `/v1/sessions/${ipad.session.sessionId}/revoke`), 202)
    got(await ipad.call('GET', '/v1/sync'), 401, 'unauthorized')
    expect(['queued', 'running']).toContain(got(await phone.call('GET', `/v1/jobs/${r.jobId}`), 200).status)
    restore()
    await workUntil(phone.profileId, async () => got(await phone.call('GET', `/v1/jobs/${r.jobId}`), 200), j => j.status === 'succeeded', 'the revocation finishing', 5)
    got(await phone.call('GET', '/v1/sync'), 200)
  })
  // @spec ACC-SESS-008
  test('an owner sees only their own devices', async () => {
    const { phone, ipad } = await pair()
    await Device.guest({ name: 'Stranger' })
    clock.advance(60)
    got(await ipad.call('GET', '/v1/sync'), 200)
    const items = got(await phone.call('GET', '/v1/sessions'), 200).items
    expect(items.map((s: any) => [s.deviceName, s.current]).sort()).toEqual([['Phone', true], ['iPad', false]])
    expect(items.find((s: any) => s.deviceName === 'iPad')).toMatchObject({ sessionId: ipad.session.sessionId, lastSeenAt: clock.iso() })
  })
  // @spec ACC-SESS-009
  test('naming another profile in a request changes nothing', async () => {
    const a = await Device.guest(), b = await Device.guest()
    await a.play(active(9))
    const r = await b.call('GET', '/v1/sync', undefined, { headers: { 'X-Profile-Id': a.profileId, 'X-Player-Id': a.profileId } })
    expect(got(r, 200).head.state.tick).toBe(0)
    got(await b.call('GET', `/v1/sync?profileId=${a.profileId}`), 400)
  })
})

describe('deleting an account', () => {
  const remove = (d: Device, body: unknown, key = uid('delete-key')) => d.call('POST', '/v1/account/deletion', body, { key })
  // @spec ACC-DEL-001
  test('a linked account needs a fresh Apple check', async () => {
    const d = await Device.signIn(uid('apple')), body = await deletionBody(d)
    got(await remove(d, { ...body, deletionProof: secret() }), 403, 'forbidden')
    got(await remove(d, { confirm: true, refreshToken: d.session.refreshToken, statusSecret: secret() }), 403, 'forbidden')
    clock.advance(301)
    got(await remove(d, body), 403, 'forbidden')
    got(await d.call('GET', '/v1/sync'), 200)
    got(await remove(d, await deletionBody(d)), 202)
  })
  // @spec ACC-DEL-002
  test('a guest needs their current refresh token', async () => {
    const d = await Device.guest()
    got(await remove(d, { confirm: true, refreshToken: secret(), statusSecret: secret() }), 403, 'forbidden')
    got(await d.call('GET', '/v1/sync'), 200)
    got(await remove(d, await deletionBody(d)), 202)
  })
  // @spec ACC-DEL-003
  test('acceptance closes every session at once', async () => {
    const { phone, ipad, subject } = await pair()
    await removeAccount(phone, subject)
    for (const d of [phone, ipad]) {
      got(await d.call('GET', '/v1/sync'), 401, 'unauthorized')
      got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 401, 'unauthorized')
    }
  })
  // @spec ACC-DEL-004
  test('the status secret, key and body are not stored', async () => {
    const d = await Device.guest(), r = await removeAccount(d), dump = await stored()
    expect(dump).toContain(r.deletionId)
    for (const value of [r.body.statusSecret, r.key, (r.body as any).refreshToken]) expect(dump).not.toContain(value)
  })
  // @spec ACC-DEL-005, ACC-DEL-006
  test('a lost reply can be recovered only with the identical request', async () => {
    const d = await Device.guest(), r = await removeAccount(d), send = (body: unknown, key: string) => api('POST', '/v1/account/deletion', { body, key, ip: uid('ip') })
    clock.advance(86_400)
    expect(got(await send(r.body, r.key), 202)).toEqual({ deletionId: r.deletionId, acceptedAt: r.acceptedAt })
    const wrongBody = await send({ ...r.body, statusSecret: secret() }, r.key), wrongKey = await send(r.body, uid('delete-key')), nobody = await send({ confirm: true, refreshToken: secret(), statusSecret: secret() }, uid('delete-key'))
    for (const x of [wrongBody, wrongKey, nobody]) got(x, 401, 'unauthorized')
    const plain = (x: any) => ({ ...x.body, requestId: '' })
    expect(plain(wrongBody)).toEqual(plain(nobody))
    expect(plain(wrongKey)).toEqual(plain(nobody))
  })
  // @spec ACC-DEL-007, ACC-DEL-008
  test('the status is readable with its secret until 90 days after erasure', async () => {
    const d = await Device.guest(), r = await removeAccount(d)
    expect(['fencing', 'purging']).toContain(got(await status(r.deletionId, r.body.statusSecret), 200).status)
    got(await status(r.deletionId, secret()), 401, 'unauthorized')
    await r.finish()
    clock.advance(89 * 86_400)
    await repairScan()
    expect(got(await status(r.deletionId, r.body.statusSecret), 200).status).toBe('complete')
    clock.advance(2 * 86_400)
    await repairScan()
    got(await status(r.deletionId, r.body.statusSecret), 401, 'unauthorized')
    got(await api('POST', '/v1/account/deletion', { body: r.body, key: r.key, ip: uid('ip') }), 401, 'unauthorized')
  })
  // @spec ACC-DEL-009, ACC-DEL-010
  test('cleanup revokes Apple access, erases the player and is not called complete before that', async () => {
    const d = await Device.signIn(uid('apple'), 'Zebra device')
    await d.play(buy('core', '40', 5))
    const r = await removeAccount(d)
    outside.appleRevokeFails = 2
    for (let i = 0; i < 2; i++) { await repairScan(); expect(got(await status(r.deletionId, r.body.statusSecret), 200).status).not.toBe('complete'); clock.advance(1) }
    await r.finish()
    expect(outside.calls.filter(c => c.url.endsWith('/auth/revoke')).length).toBeGreaterThanOrEqual(3)
    const dump = await stored(d.profileId)
    expect(dump).not.toContain('Zebra device')
    expect(dump).not.toContain(d.head.position.checkpointId)
  })
  // @spec ACC-DEL-011
  test('nothing brings the account back', async () => {
    const subject = uid('apple'), d = await Device.signIn(subject)
    await d.play(buy('core', '40', 5))
    const chunk = await d.chunk([active(5)]), r = await removeAccount(d)
    got(await d.call('POST', '/v1/replays', chunk), 401, 'unauthorized')
    await r.finish()
    const again = await Device.signIn(subject)
    expect(again.profileId).not.toBe(d.profileId)
    expect(again.head.state.cores).toBe(1)
  })
})

// @spec COM-OFF-001
test('while the store is off, a purchase is refused and grants nothing', async () => {
  const d = await Device.guest()
  got(await d.call('POST', '/v1/store/transactions', { signedTransaction: 'signed.transaction.value' }), 403, 'disabled')
  expect(got(await d.call('GET', '/v1/benefits'), 200).items).toEqual([])
})
