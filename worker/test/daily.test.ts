import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { shipped } from '../../engine/test/fixed-support'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, canonical, clock, get, got, know, migrate, pair, quick10, quick11, staff, story, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const dated = (edit: Edit = () => {}, catalogId = 'daily.1') => { const c = { ...structuredClone(quick11), catalogId }; edit(c); return c }
const rules = (c: NetworksCatalog) => c.daily!, kind = (c: NetworksCatalog, item: string) => rules(c).kinds.find(k => k.item === item)!, prize = (c: NetworksCatalog, at: number) => rules(c).prizes.find(p => p.at === at)!
const ready: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600]], DAY = 86_400
const begin = (number: number) => ({ kind: 'startDaily' as const, number }), swap = (item: 'parts' | 'overclocks' | 'projects' | 'steps' | 'spend') => ({ kind: 'swapGoal' as const, item }), open = (number: number) => ({ kind: 'openPrize' as const, number })

describe('checking a list with Daily', () => {
  // @spec CAT-PUB-104, CAT-PUB-105, CAT-PUB-106
  test('daily.1 follows perks.2 and is served byte for byte', async () => {
    const lists = (['perks.2', 'daily.1'] as const).map(id => ({ ...shipped(id), minimumBuild: 1 })); for (const c of lists) await staff.publish(c)
    expect(await live()).toBe('daily.1'); expect(canonical(got(await api('GET', '/v1/catalogs/daily.1'), 200))).toBe(canonical(lists[1]))
  })
  const refused = async (edit: Edit, reason?: string) => {
    clock.advance(10_000); const wrong = dated(edit, 'daily.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-104
  test('Daily belongs to rule 11 and always has a sixth kind to swap to', async () => {
    got(await offer(dated(() => {}, 'daily.8')), 201)
    await refused(c => { delete c.daily }, 'wrongShape'); clock.advance(10_000); got(await offer({ ...structuredClone(quick10), catalogId: 'perks.9', daily: quick11.daily! }), 422, 'illegalAction')
    await refused(c => { rules(c).goals = 4 }, 'fewGoals'); await refused(c => { rules(c).goals = 6 }, 'fewGoals'); await refused(c => { rules(c).kinds.splice(0, 2) }, 'fewGoals')
    await refused(c => { kind(c, 'parts').until = 'workstation.1'; kind(c, 'upgrades').until = 'workstation.1' }, 'fewGoals'); await refused(c => { rules(c).from = 'processor.1' }, 'fewGoals')
  })
  // @spec CAT-PUB-104
  test('every kind has its own name, its own count and steps in order', async () => {
    await refused(c => { rules(c).kinds.push({ ...structuredClone(kind(c, 'parts')), name: 'More' }) }, 'repeatedId'); await refused(c => { kind(c, 'parts').name = 'Spend' }, 'badName')
    await refused(c => { rules(c).from = 'nowhere.1' }, 'unknownStep'); await refused(c => { kind(c, 'parts').amounts[0]!.from = 'computer.9' }, 'unknownStep'); await refused(c => { kind(c, 'parts').until = 'computer.9' }, 'unknownStep')
    await refused(c => { kind(c, 'parts').amounts = [{ from: 'computer.1', seconds: 60 }] }, 'wrongGoal'); await refused(c => { kind(c, 'spend').amounts = [{ from: 'computer.1', count: 60 }] }, 'wrongGoal')
    await refused(c => { kind(c, 'parts').amounts.push({ from: 'computer.1', count: 200 }) }, 'wrongGoal'); await refused(c => { kind(c, 'parts').until = 'computer.1' }, 'wrongGoal')
    await refused(c => { kind(c, 'parts').amounts[0]!.count = 0 }); await refused(c => { Object.assign(kind(c, 'parts'), { item: 'luck' }) })
  })
  // @spec CAT-PUB-105
  test('a prize pays Cycles or Insights, comes within six days and is worth no less than the one before', async () => {
    await refused(c => { Object.assign(prize(c, 1), { operations: 5 }) }); await refused(c => { prize(c, 30).at = 31 }, 'wrongPrize'); await refused(c => { prize(c, 5).at = 1 }, 'wrongPrize')
    await refused(c => { prize(c, 5).steps = 1 }); await refused(c => { delete prize(c, 5).seconds })
    await refused(c => { prize(c, 5).seconds = 3599 }, 'wrongPrize'); await refused(c => { prize(c, 20).steps = 3 }, 'wrongPrize')
  })
})

describe('replacing a list with Daily', () => {
  // @spec CAT-PUB-106
  test.each<[string, Edit]>([
    ['without a kind', c => { rules(c).kinds.splice(1, 1) }], ['with a longer goal', c => { kind(c, 'parts').amounts[0]!.count!++ }], ['with a goal that gets longer at a step', c => { kind(c, 'parts').amounts.push({ from: 'workstation.1', count: 101 }) }], ['with a longer time', c => { kind(c, 'spend').amounts[0]!.seconds!++ }],
    ['that opens Daily later', c => { rules(c).from = 'workstation.1' }], ['with goals that pay less', c => { rules(c).pays-- }], ['without a prize', c => { rules(c).prizes.pop() }], ['with less time in a prize', c => { prize(c, 15).seconds!-- }], ['with fewer steps in a prize', c => { prize(c, 30).steps!-- }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(dated()); got(await activate(dated(edit, 'daily.2')), 409, 'conflict'); expect(await live()).toBe('daily.1') })
  // @spec CAT-PUB-106
  test('goals may get shorter and pay more, and prizes may grow', async () => {
    await staff.publish(dated()); await staff.publish(dated(c => { kind(c, 'parts').amounts = [{ from: 'computer.1', count: 50 }, { from: 'workstation.1', count: 100 }]; rules(c).pays++; prize(c, 30).steps!++; rules(c).prizes.splice(1, 0, { at: 3, seconds: 3600 }) }, 'daily.2'))
    expect(await live()).toBe('daily.2')
  })
})

describe('Daily in a save', () => {
  /** Ten parts finish a goal here. */
  const c = dated(x => { kind(x, 'parts').amounts[0]!.count = 10 }), tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(c, base, ...steps)
  // @spec CAT-MIG-049
  test('a save enters a list with Daily with everything it has and keeps its goals in the next one', async () => {
    await staff.publish(quick10)
    const d = await Device.guest({ catalogId: 'tree.1' }), s = (await d.play(...story<NetworksState>(quick10, undefined, ...ready, [1, know('labs')], [5]).events)).state as NetworksState
    await staff.publish(c); const moved = (await migrate(d, 'daily.1')).state; expect(moved).toEqual({ ...s, stateVersion: 11, daily: { done: 0, goals: [], next: 0, prizes: [] } })
    const own = (await d.play(...tell(moved, [0, begin(3 * DAY)], [5, get('core', 10)], [5]).events)).state as NetworksState
    expect(own.daily).toMatchObject({ done: 1, prizes: [{ at: 1 }] }); expect(own.daily!.goals).toHaveLength(5)
    await staff.publish(dated(x => { kind(x, 'parts').amounts[0]!.count = 5; rules(x).pays = 900 }, 'daily.2')); expect((await migrate(d, 'daily.2')).state).toEqual(own)
  })
  const both = async (shared: Step[], phone: Step[], ipad: Step[]) => {
    await staff.publish(c); const p = await pair({ catalogId: 'daily.1', play: tell(undefined, ...ready, ...shared).events }), base: NetworksState = p.phone.head.state; clock.advance(20_000)
    expect((await p.phone.upload(tell(base, ...phone).events)).status).toBe('committed'); return await p.ipad.upload(tell(base, ...ipad).events) as any
  }
  // @spec MCH-MERGE-044
  test('Daily that began on both devices keeps the start of the first', async () => {
    const outcome = await both([], [[0, begin(3 * DAY)], [20]], [[5, begin(4 * DAY)], [15]]); expect(outcome.status).toBe('committed')
    const { tick, daily } = outcome.head.state as NetworksState; expect(daily!.goals).toHaveLength(5); expect((tick - 20 + daily!.shift!) % (7 * DAY)).toBe(4 * DAY)
  })
  // @spec MCH-MERGE-043
  test('a goal that both devices worked on is finished once', async () => {
    const outcome = await both([[0, begin(3 * DAY)]], [[5, get('core', 6)], [15]], [[8, get('memory', 6)], [12]]); expect(outcome.status).toBe('committed')
    expect(outcome.head.state.daily).toMatchObject({ done: 1, prizes: [{ at: 1 }] })
  })
  // @spec MCH-MERGE-043, MCH-MERGE-044
  test('the same prize opened and the same goal swapped on both devices count once', async () => {
    const outcome = await both([[0, begin(3 * DAY)], [5, get('core', 10)], [5]], [[5, open(1)], [1, swap('steps')], [14]], [[8, open(1)], [1, swap('steps')], [11]]); expect(outcome.status).toBe('committed')
    const { daily } = outcome.head.state as NetworksState; expect(daily!.prizes).toEqual([]); expect(daily!.goals.map(g => g.item)).not.toContain('steps'); expect(daily!.goals).toHaveLength(5)
  })
})
