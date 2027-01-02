import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { shipped } from '../../engine/test/fixed-support'
import { FIRST } from '../../engine/test/xp-support'
import { frost } from '../../engine/test/pass-support'
import { withSeason } from '../../scripts/add-season.mjs'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, canonical, clock, get, got, migrate, pair, quick12, quick13, staff, story, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const passed = (edit: Edit = () => {}, catalogId = 'season.2') => { const c = { ...structuredClone(quick13), catalogId }; edit(c); return c }
const rules = (c: NetworksCatalog) => c.pass!, track = (c: NetworksCatalog) => rules(c).tracks[0]!, gain = (c: NetworksCatalog, item: string) => rules(c).gains!.find(g => g.item === item)!
const ready: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600]], DAY = 86_400
const begin = (number: number) => ({ kind: 'startDaily' as const, number }), collect = { kind: 'collectPass' as const }, boost = { kind: 'overclock' as const }

describe('checking a list with XP', () => {
  // @spec CAT-PUB-110, CAT-PUB-111
  test('season.2 follows season.1 and is served byte for byte', async () => {
    const lists = (['season.1', 'season.2'] as const).map(id => ({ ...shipped(id), minimumBuild: 1 })); for (const c of lists) await staff.publish(c)
    expect(await live()).toBe('season.2'); expect(canonical(got(await api('GET', '/v1/catalogs/season.2'), 200))).toBe(canonical(lists[1]))
  })
  const refused = async (edit: Edit, reason?: string) => {
    clock.advance(10_000); const wrong = passed(edit, 'season.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-110
  test('XP belongs to rule 13, and the last level is within reach', async () => {
    got(await offer(passed(() => {}, 'season.8')), 201); clock.advance(10_000); got(await offer({ ...structuredClone(quick12), catalogId: 'season.7', pass: quick13.pass! }), 422, 'illegalAction')
    await refused(c => { delete rules(c).from }, 'wrongShape'); await refused(c => { delete rules(c).gains }, 'wrongShape'); await refused(c => { delete track(c).levels[4]!.xp }, 'wrongShape'); await refused(c => { delete track(c).levels[4]!.goals }, 'wrongShape')
    await refused(c => { track(c).levels[4]!.xp = 701 }, 'longSeason'); await refused(c => { track(c).weeks = 4 }, 'longSeason'); await refused(c => { rules(c).from = 'workstation.1' }, 'lateSeason')
  })
  // @spec CAT-PUB-110
  test('everything that gives XP has a name, steps and amounts', async () => {
    await refused(c => { rules(c).gains!.push({ ...gain(c, 'steps'), name: 'Again' }) }, 'repeatedId'); await refused(c => { gain(c, 'steps').name = 'New stage' }, 'badName'); await refused(c => { gain(c, 'steps').amounts[0]!.from = 'abacus.1' }, 'unknownStep'); await refused(c => { rules(c).from = 'abacus.1' }, 'unknownStep')
    await refused(c => { gain(c, 'steps').amounts.push({ count: 2, from: 'logicGate.1' }) }, 'wrongGain'); await refused(c => { gain(c, 'steps').until = 'logicGate.1' }, 'wrongGain'); await refused(c => { gain(c, 'steps').amounts = [] }); await refused(c => { gain(c, 'steps').xp = 0 }); await refused(c => { gain(c, 'steps').amounts[0]!.count = 0 })
  })
  // @spec CAT-PUB-111
  test.each<[string, Edit]>([
    ['without something that gave XP', c => { rules(c).gains!.splice(3, 1) }], ['that gives less', c => { gain(c, 'steps').xp = 39 }], ['that asks for more', c => { gain(c, 'projects').amounts[0]!.count = 11 }], ['that counts later', c => { gain(c, 'overclocks').amounts[0]!.from = 'adder.1' }], ['that stops counting sooner', c => { gain(c, 'designs').until = 'server.1' }],
    ['whose levels open later', c => { rules(c).from = 'processor.2' }], ['with a level that takes more', c => { track(c).levels[7]!.xp = 210 }], ['with a level that takes less', c => { track(c).levels[7]!.xp = 190 }], ['with other rewards after the last level', c => { track(c).extra.xp = 250 }], ['with other goals of old', c => { track(c).levels[0]!.goals = 1 }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(passed()); got(await activate(passed(edit, 'season.3')), 409, 'conflict'); expect(await live()).toBe('season.2') })
  // @spec CAT-PUB-111, CAT-PUB-109
  test('XP may come sooner, grow and come from something new, and a new season needs no other app', async () => {
    const less = passed(c => { rules(c).gains = rules(c).gains!.filter(g => g.item !== 'doublings') }); await staff.publish(less); await staff.publish(passed(c => { gain(c, 'steps').xp = 50; gain(c, 'steps').name = 'Step'; gain(c, 'projects').amounts[0]!.count = 5; rules(c).from = 'adder.1'; rules(c).gains!.reverse() }, 'season.3')); expect(await live()).toBe('season.3')
    const next = withSeason(passed(undefined, 'season.3'), { ...frost(), place: 1 }, 'season.4'); expect(rules(next).gains).toEqual(rules(quick13).gains); got(await offer(next), 201)
  })
})

describe('XP in a save', () => {
  /** An Overclock completes a level here. */
  const quick = (edit: Edit = () => {}, catalogId = 'season.2') => passed(c => { gain(c, 'overclocks').xp = 200; rules(c).gains = rules(c).gains!.filter(g => ['overclocks', 'goals'].includes(g.item)); rules(c).from = 'logicGate.1'; edit(c) }, catalogId)
  const c = quick(), tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(c, base, ...steps)
  // @spec CAT-MIG-051
  test('a save enters a list with XP with its level and everything it has, and keeps its XP in the next one', async () => {
    await staff.publish(quick12); const d = await Device.guest({ catalogId: 'season.1' }), s = (await d.play(...story<NetworksState>(quick12, undefined, ...ready, [0, begin(3 * DAY)], [5, boost]).events)).state as NetworksState
    await staff.publish(c); const moved = (await migrate(d, 'season.2')).state as NetworksState, { goals, ...kept } = s.pass!; expect(moved).toEqual({ ...s, stateVersion: 13, pass: { ...kept, xp: 100 * goals!, counts: [] } })
    const own = (await d.play(...tell(moved, [200, boost], [5]).events)).state as NetworksState; expect(own.pass!.xp).toBeGreaterThanOrEqual(200); expect(own.pass!.rewards).toMatchObject([{ at: 1 }])
    await staff.publish(quick(x => { rules(x).seasons.unshift(frost()); gain(x, 'overclocks').xp = 300 }, 'season.3')); expect((await migrate(d, 'season.3')).state).toEqual(own)
  })
  // @spec CAT-MIG-051
  test('a save from before seasons begins its first one without XP', async () => {
    const before = { ...structuredClone(quick12), catalogId: 'daily.1', ruleVersion: 11, stateVersion: 11 }; delete before.pass; await staff.publish(before)
    const d = await Device.guest({ catalogId: 'daily.1' }), s = (await d.play(...story<NetworksState>(before, undefined, ...ready).events)).state; await staff.publish(c); expect((await migrate(d, 'season.2')).state).toEqual({ ...s, stateVersion: 13, pass: FIRST })
  })
  const both = async (shared: Step[], phone: Step[], ipad: Step[]) => {
    await staff.publish(c); const p = await pair({ catalogId: 'season.2', play: tell(undefined, ...ready, ...shared).events }), base: NetworksState = p.phone.head.state; clock.advance(20_000)
    expect((await p.phone.upload(tell(base, ...phone).events)).status).toBe('committed'); return await p.ipad.upload(tell(base, ...ipad).events) as any
  }
  // @spec MCH-MERGE-045, MCH-MERGE-046
  test('XP that both devices earned counts once for each deed, and rewards are paid once', async () => {
    const outcome = await both([[0, begin(3 * DAY)], [0, boost], [5]], [[5, collect], [15]], [[8, collect], [1, get('memory', 1)], [11]]); expect(outcome.status).toBe('committed')
    expect(outcome.head.state.pass).toMatchObject({ number: 1, xp: 200, rewards: [] }); expect((outcome.head.state as NetworksState).memory).toBe('7')
  })
  // @spec MCH-MERGE-045
  test('a level that only one device reached stays', async () => {
    const outcome = await both([[0, begin(3 * DAY)]], [[5, boost], [15]], [[8, get('memory', 1)], [12]]); expect(outcome.status).toBe('committed'); expect(outcome.head.state.pass).toMatchObject({ xp: 200, rewards: [{ at: 1 }] })
  })
})
