import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { shipped } from '../../engine/test/fixed-support'
import { FIRST, frost } from '../../engine/test/pass-support'
import { withSeason } from '../../scripts/add-season.mjs'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, canonical, clock, get, got, know, migrate, pair, quick11, quick12, staff, story, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const passed = (edit: Edit = () => {}, catalogId = 'season.1') => { const c = { ...structuredClone(quick12), catalogId }; edit(c); return c }
const rules = (c: NetworksCatalog) => c.pass!, track = (c: NetworksCatalog) => rules(c).tracks[0]!
const ready: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600]], DAY = 86_400
const begin = (number: number) => ({ kind: 'startDaily' as const, number }), collect = { kind: 'collectPass' as const }

describe('checking a list with seasons', () => {
  // @spec CAT-PUB-107, CAT-PUB-108
  test('season.1 follows daily.1 and is served byte for byte', async () => {
    const lists = (['daily.1', 'season.1'] as const).map(id => ({ ...shipped(id), minimumBuild: 1 })); for (const c of lists) await staff.publish(c)
    expect(await live()).toBe('season.1'); expect(canonical(got(await api('GET', '/v1/catalogs/season.1'), 200))).toBe(canonical(lists[1]))
  })
  const refused = async (edit: Edit, reason?: string) => {
    clock.advance(10_000); const wrong = passed(edit, 'season.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-107
  test('seasons belong to rule 12, and the last level is within reach', async () => {
    got(await offer(passed(() => {}, 'season.8')), 201)
    await refused(c => { delete c.pass }, 'wrongShape'); clock.advance(10_000); got(await offer({ ...structuredClone(quick11), catalogId: 'daily.9', pass: quick12.pass! }), 422, 'illegalAction')
    await refused(c => { track(c).levels.unshift({ goals: 1, free: { steps: 1 } }) }, 'longSeason'); await refused(c => { track(c).weeks = 4 }, 'longSeason'); await refused(c => { track(c).levels[1]!.goals = 3 }, 'longSeason')
  })
  // @spec CAT-PUB-107
  test('every season has its own name, a track and colors that can be read, and nothing is empty', async () => {
    await refused(c => { rules(c).seasons[1]!.item = 'copper' }, 'repeatedId'); await refused(c => { rules(c).tracks.push(structuredClone(track(c))) }, 'repeatedId'); await refused(c => { rules(c).seasons[1]!.name = 'Copper' }, 'badName'); await refused(c => { rules(c).seasons[1]!.track = 'longer' }, 'unknownTrack'); await refused(c => { rules(c).seasons = [] })
    await refused(c => { rules(c).seasons[1]!.color = '3a3350' }, 'dimColor'); await refused(c => { rules(c).seasons[1]!.light = '5b94ff' }, 'dimColor'); await refused(c => { rules(c).seasons[1]!.color = '#5b94ff' }); await refused(c => { rules(c).seasons[1]!.name = 'A name that is too long' })
    await refused(c => { track(c).levels[0]!.free = { medal: true } }, 'wrongMedal'); await refused(c => { track(c).extra.free = { medal: true } }, 'wrongMedal'); await refused(c => { track(c).levels[0]!.free = {} }); await refused(c => { track(c).levels[0]!.free = { seconds: 5, steps: 1 } })
    await refused(c => { track(c).levels = [] }); await refused(c => { track(c).levels[0]!.goals = 0 }); await refused(c => { track(c).levels[0]!.goals = 7 }); await refused(c => { track(c).weeks = 0 }); await refused(c => { track(c).levels[0]!.free = { seconds: 0 } }); await refused(c => { track(c).levels[4]!.free = { steps: 0 } }); await refused(c => { track(c).extra.goals = 0 })
  })
})

describe('replacing a list with seasons', () => {
  const own = { item: 'short', weeks: 2, levels: [{ goals: 2, free: { steps: 2 } }, { goals: 3, free: { medal: true as const } }], extra: { goals: 5, free: { seconds: 900 } } }
  // @spec CAT-PUB-108
  test.each<[string, Edit]>([
    ['with longer seasons', c => { track(c).weeks = 6 }], ['without a level', c => { track(c).levels.splice(3, 1) }], ['with another level', c => { track(c).levels[20]!.goals = 2; track(c).levels.push({ goals: 1, free: { seconds: 5 } }) }], ['with a level that takes less', c => { track(c).levels[0]!.goals = 1 }],
    ['that pays less', c => { track(c).levels[7]!.free = { seconds: 3599 } }], ['with Cycles in place of Insights', c => { track(c).levels[4]!.free = { seconds: 604_800 } }], ['with the medal elsewhere', c => { const l = track(c).levels; [l[48]!.free, l[49]!.free] = [l[49]!.free, l[48]!.free] }], ['with fewer rewards after the last level', c => { track(c).extra.goals = 4 }], ['with smaller rewards after the last level', c => { track(c).extra.free = { seconds: 60 } }],
    ['without a season', c => { rules(c).seasons.pop() }], ['with a season on another track', c => { rules(c).tracks.push(own); rules(c).seasons[5]!.track = 'short' }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(passed()); got(await activate(passed(edit, 'season.2')), 409, 'conflict'); expect(await live()).toBe('season.1') })
  // @spec CAT-PUB-108
  test('a new season may stand anywhere with a track of its own, rewards may grow, and names, colors and the order may change', async () => {
    await staff.publish(passed()); await staff.publish(passed(c => { const p = rules(c); p.tracks.push(own); p.seasons.splice(1, 0, frost('short')) }, 'season.2')); expect(await live()).toBe('season.2')
    await staff.publish(passed(c => { const p = rules(c); p.tracks.unshift(own); p.seasons.reverse(); p.seasons.push(frost('short')); Object.assign(p.seasons[0]!, { name: 'White gold', color: 'd8cfa8' }); const t = p.tracks[1]!; t.levels[0]!.free = { seconds: 7200 }; t.levels[4]!.free = { steps: 2 }; t.extra.free = { seconds: 3601 } }, 'season.3')); expect(await live()).toBe('season.3')
  })
  // @spec CAT-PUB-109
  test('a season from a short file goes live without another minimum build', async () => {
    await staff.publish(passed()); const first = passed(), next = withSeason(first, { ...frost(), place: 1 }, 'season.2'), third = withSeason(next, { ...frost(), item: 'spring', name: 'Spring', track: own }, 'season.3')
    await staff.publish(next); await staff.publish(third); expect(await live()).toBe('season.3'); expect(third.minimumBuild).toBe(first.minimumBuild); expect([rules(third).seasons[0], rules(third).seasons.at(-1)]).toMatchObject([{ item: 'frost', track: 'standard' }, { item: 'spring', track: 'short' }])
    const { pass: _, catalogId: __, ...rest } = third, { pass: ___, catalogId: ____, ...was } = first; expect(rest).toEqual(was); expect(() => withSeason(next, frost(), 'season.3')).toThrow('already has'); expect(() => withSeason(first, frost('longer'), 'season.2')).toThrow('no track')
  })
})

describe('a season in a save', () => {
  /** Ten parts finish a goal here, and one goal a level. */
  const quick = (edit: Edit = () => {}, catalogId = 'season.1') => passed(c => { c.daily!.kinds.find(k => k.item === 'parts')!.amounts[0]!.count = 10; for (const l of track(c).levels) l.goals = 1; edit(c) }, catalogId)
  const c = quick(), tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(c, base, ...steps)
  // @spec CAT-MIG-050
  test('a save enters a list with seasons with everything it has and keeps its season in the next one', async () => {
    const before = { ...structuredClone(c), ruleVersion: 11, stateVersion: 11, catalogId: 'daily.1' }; delete before.pass; await staff.publish(before)
    const d = await Device.guest({ catalogId: 'daily.1' }), s = (await d.play(...story<NetworksState>(before, undefined, ...ready, [1, know('labs')], [0, begin(3 * DAY)], [5, get('core', 10)], [5]).events)).state as NetworksState
    await staff.publish(c); const moved = (await migrate(d, 'season.1')).state; expect(s.daily!.done).toBe(1); expect(moved).toEqual({ ...s, stateVersion: 12, pass: { ...FIRST, weeks: 6 } })
    expect((moved as NetworksState).daily!.goals.map(g => g.item)).toContain('overclocks')
    const own = (await d.play(...tell(moved as NetworksState, ...Array.from({ length: 6 }, (_, i): Step => [i ? 200 : 5, { kind: 'overclock' }]), [5]).events)).state as NetworksState
    expect(own.pass).toMatchObject({ number: 1, weeks: 6, medals: [] }); expect(own.pass!.goals).toBeGreaterThan(0); expect(own.pass!.rewards.map(x => x.at)).toEqual(Array.from({ length: own.pass!.goals! }, (_, i) => i + 1))
    await staff.publish(quick(x => { rules(x).seasons.unshift(frost()); track(x).levels[0]!.free = { seconds: 7200 } }, 'season.2')); expect((await migrate(d, 'season.2')).state).toEqual(own)
  })
  const both = async (shared: Step[], phone: Step[], ipad: Step[]) => {
    await staff.publish(c); const p = await pair({ catalogId: 'season.1', play: tell(undefined, ...ready, ...shared).events }), base: NetworksState = p.phone.head.state; clock.advance(20_000)
    expect((await p.phone.upload(tell(base, ...phone).events)).status).toBe('committed'); return await p.ipad.upload(tell(base, ...ipad).events) as any
  }
  // @spec MCH-MERGE-045
  test('a level that both devices reached is reached once', async () => {
    const outcome = await both([[0, begin(3 * DAY)]], [[5, get('core', 10)], [15]], [[8, get('memory', 10)], [12]]); expect(outcome.status).toBe('committed')
    expect(outcome.head.state.pass).toMatchObject({ number: 1, goals: 1, rewards: [{ at: 1 }] })
  })
  // @spec MCH-MERGE-045, MCH-MERGE-046
  test('rewards collected on both devices are paid once', async () => {
    const outcome = await both([[0, begin(3 * DAY)], [5, get('core', 10)], [5]], [[5, collect], [15]], [[8, collect], [1, get('memory', 1)], [11]]); expect(outcome.status).toBe('committed')
    const { pass, memory } = outcome.head.state as NetworksState; expect(pass).toMatchObject({ goals: 1, rewards: [] }); expect(memory).toBe('7')
  })
  // @spec MCH-MERGE-045
  test('a season that ends while both devices play ends once', async () => {
    const outcome = await both([[0, begin(12)], [0, get('core', 10)]], [[20]], [[5, get('memory', 1)], [15]]); expect(outcome.status).toBe('committed')
    expect(outcome.head.state.pass).toMatchObject({ number: 1, weeks: 5, goals: 1, rewards: [] })
  })
})
