import { beforeEach, describe, expect, test } from 'vitest'
import type { SkillsCatalog } from '../../engine/src/contract'
import { activate, better, checks, discounts, effects, free, gone, lattice, live, meanings, missing, needs, nothing, offer, optics, project, setBack, shapes, slower, stage, starts, stronger, turbine, twice, unreachable, weaker, without, withdrawn, worthless, type Edit } from './support/catalog-checks'
import { api, canonical, designs, edited, edited4, gentle, got, machines, skillOf, skills, staff } from './support/world'

type Edit4 = (c: SkillsCatalog) => void
type Pair4 = [string, Edit4, Edit4, number?]
type Skill = SkillsCatalog['tree'][number]['places'][number][number]
const next = (edit: Edit4 = () => {}, catalogId = 'machines.3') => edited4(c => { c.catalogId = catalogId; edit(c) })
/** The edits of rule 3 fit, because a rule 4 catalog has everything that they touch. */
const same = (edit: Edit) => edit as unknown as Edit4
const checkSame = checks((edit, id) => next(same(edit), id)), check4 = checks((edit, id) => next(edit as unknown as Edit4, id)) as unknown as (name: string, allowed: Edit4, refused: Edit4, code?: number) => Promise<void>
const branch = (c: SkillsCatalog, id: string) => c.tree.find(b => b.branch === id)!
const steps = (c: SkillsCatalog, feature: string) => c.stages.find(s => s.feature === feature)!.steps
const effect = (c: SkillsCatalog, item: string) => skillOf(item, c).effects[0]!
/** A skill and a branch that no released catalog has. */
const prism = (changes: Partial<Skill> = {}): Skill => ({ item: 'prism', name: 'Prism', cost: 1, effects: [{ raises: 'core', bonus: 20_000 }], ...changes })
const optical = (changes: object = {}): SkillsCatalog['tree'][number] => ({ branch: 'optical', name: 'Optical', places: [[prism()]], ...changes })
const deeper = (c: SkillsCatalog, changes: Partial<Skill> = {}) => { branch(c, 'architecture').places.push([prism(changes)]) }
const allInsights = skills.stages.reduce((n, s) => n + s.insights + s.steps.reduce((m, x) => m + x.insights, 0), 0)

describe('checking a rule 4 catalog', () => {
  // @spec CAT-PUB-031
  test('machines.3 is accepted and served byte for byte', async () => {
    await staff.stage(skills)
    expect(canonical(got(await api('GET', '/v1/catalogs/machines.3'), 200))).toBe(canonical(skills))
  })
  // @spec CAT-PUB-031
  test('machines.4 with levels that compound is accepted and served byte for byte', async () => {
    await staff.stage(gentle)
    expect(canonical(got(await api('GET', '/v1/catalogs/machines.4'), 200))).toBe(canonical(gentle))
  })
  const compounds = (item: string, more: object = {}): Edit4 => c => { Object.assign(c.upgrades.find(u => u.item === item)!, { compounds: true, ...more }) }
  // @spec CAT-PUB-046
  test.each<Pair4>([
    ['seconds away that compound', compounds('voltage'), compounds('cooler')], ['seconds of Overclock that compound', compounds('standby'), compounds('capacitor')],
    ['a discount that compounds', nothing, compounds('clock', { raises: 'partPrices', bonus: 5 })], ['shorter research that compounds', nothing, compounds('clock', { raises: 'researchTime', bonus: 5 })],
    ['an upgrade that says it does not compound', nothing, compounds('clock', { compounds: false }), 400]
  ])('%s is refused', check4)
  // @spec CAT-PUB-046
  test('a rule 3 catalog cannot have levels that compound', async () => {
    const rule3 = (more: object) => edited(c => { c.catalogId = 'machines.7'; Object.assign(c.upgrades[0]!, more) })
    got(await offer(rule3({ compounds: true })), 422, 'illegalAction')
    got(await offer(rule3({})), 201)
  })
  // 1.05^470 passes 9 × 10^9, a hundredth of the largest whole number in points.
  // @spec CAT-PUB-047
  test.each<Pair4>([['more points than a save can hold', compounds('clock', { bonus: 500, limit: 469 }), compounds('clock', { bonus: 500, limit: 470 })]])('%s is refused', check4)
  // @spec CAT-PUB-031
  test('a catalog with a branch, skills and steps that no earlier one had is accepted', async () => {
    got(await offer(next(c => { c.tree.push(optical()); deeper(c, { item: 'mirror' }); steps(c, 'supercomputer').push({ operations: `1${'0'.repeat(50)}`, insights: 5 }) })), 201)
  })

  // Pins: the checks of rule 3 hold for rule 4 as well (content, Catalog lifecycle).
  // @spec CAT-PUB-031, CAT-PUB-016, CAT-PUB-017, CAT-PUB-018, CAT-PUB-019, CAT-PUB-020, CAT-PUB-021, CAT-PUB-028
  test.each([...worthless, ...twice, ...shapes, ...needs, ...starts, ...discounts, ...unreachable.map(([part, ...edits]): typeof twice[number] => [`a milestone that ${part} can never reach`, ...edits])])('as under rule 3, %s is refused', checkSame)
  // @spec CAT-PUB-031
  test.each<Pair4>([
    ['a skill with a long name', c => { skillOf('dense', c).name = 'D'.repeat(40) }, c => { skillOf('dense', c).name = 'D'.repeat(41) }, 400],
    ['a branch with a long name', c => { branch(c, 'efficiency').name = 'E'.repeat(40) }, c => { branch(c, 'efficiency').name = 'E'.repeat(41) }, 400],
    ['a skill name with a hidden character', c => { skillOf('dense', c).name = 'Überbau (3×)' }, c => { skillOf('dense', c).name = 'Dense\u0000layout' }],
    ['the name of a choice on two lines', nothing, c => { skillOf('scaling', c).name = 'Perfect\nscaling' }],
    ['a branch name that turns the text around', nothing, c => { branch(c, 'efficiency').name = 'Effi\u202Eciency' }],
    ['a skill too small to see', c => { effect(c, 'dense').bonus = 2 }, c => { effect(c, 'dense').bonus = 1 }],
    ['a second effect too small to see', c => { skillOf('orders', c).effects[1]!.bonus = 1 }, c => { skillOf('orders', c).effects[1] = { raises: 'core', bonus: 1 } }],
    ['a longer Overclock without one more second', c => { effect(c, 'longBurst').bonus = 1000 }, c => { effect(c, 'longBurst').bonus = 999 }],
    ['a skill that takes nine tenths off prices', c => { effect(c, 'masks').bonus = 8999 }, c => { effect(c, 'masks').bonus = 9000 }],
    ['a skill that takes nine tenths off research time', c => { effect(c, 'labs').bonus = 8999 }, c => { effect(c, 'labs').bonus = 9000 }],
    ['a choice that takes nine tenths off research time', nothing, c => { effect(c, 'quick').bonus = 9000 }],
    ['a growing discount up to nine tenths', c => deeper(c, { effects: [{ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 8999 } }] }), c => deeper(c, { effects: [{ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 9000 } }] })],
    ['a growing discount without a highest value', nothing, c => deeper(c, { effects: [{ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1 } }] })]
  ])('%s is refused', check4)

  // @spec CAT-PUB-007
  test.each(meanings)('a known ID keeps its meaning: %s is refused', checkSame)
  // @spec CAT-PUB-007
  test.each<Pair4>([
    ['a skill called core', c => deeper(c), c => deeper(c, { item: 'core' })],
    ['a skill called overclock', nothing, c => deeper(c, { item: 'overclock' })],
    ['a skill called copper', c => { same(c => { c.designs = without(c.designs, 'copper') })(c); deeper(c) }, c => { same(c => { c.designs = without(c.designs, 'copper') })(c); deeper(c, { item: 'copper' }) }],
    ['a skill called supercomputer', c => { c.stages.pop(); c.earlierGoals.pop(); deeper(c) }, c => { c.stages.pop(); c.earlierGoals.pop(); deeper(c, { item: 'supercomputer' }) }],
    ['a branch called clock', c => { c.upgrades.shift(); c.tree.push(optical()) }, c => { c.upgrades.shift(); c.tree.push(optical({ branch: 'clock' })) }],
    ['a branch called twin', c => { branch(c, 'architecture').places.pop(); c.tree.push(optical()) }, c => { branch(c, 'architecture').places.pop(); c.tree.push(optical({ branch: 'twin' })) }],
    ['a skill called automation', c => { c.tree.pop(); deeper(c) }, c => { c.tree.pop(); deeper(c, { item: 'automation' }) }],
    ['a design called twin', c => { branch(c, 'architecture').places.pop(); same(c => c.designs.push(lattice()))(c) }, c => { branch(c, 'architecture').places.pop(); same(c => c.designs.push(lattice({ item: 'twin' })))(c) }],
    ['an upgrade called automation', c => { c.tree.pop(); same(c => c.upgrades.push(turbine()))(c) }, c => { c.tree.pop(); same(c => c.upgrades.push(turbine({ item: 'automation' })))(c) }],
    ['a stage called masks', nothing, c => { branch(c, 'architecture').places.splice(3, 2); c.stages.push({ feature: 'masks', operations: `1${'0'.repeat(50)}`, speed: 2, prices: 2, insights: 1, steps: [] }) }],
    ['orders without the bonus for time away', c => { skillOf('orders', c).effects[1]!.bonus = 2000 }, c => { skillOf('orders', c).effects.pop() }]
  ])('a known ID keeps its meaning: %s is refused', check4)
  // @spec CAT-PUB-007
  test('no known skill may change its effect', async () => {
    for (const { item } of skills.tree.flatMap(b => b.places.flat()))
      got(await offer(next(c => { const e = effect(c, item); e.raises = e.raises === 'core' ? 'memory' : 'core'; e.bonus = Math.max(e.bonus, 2) })), 422, 'illegalAction')
    got(await offer(next()), 201)
  })
  // @spec CAT-PUB-007
  test('the ID of a skill cannot return as something else under an earlier rule', async () => {
    const two = (item: string) => ({ ...machines, catalogId: 'machines.9', upgrades: [...machines.upgrades, { ...machines.upgrades[0]!, item }] }), three = (item: string) => edited(c => { c.catalogId = 'machines.9'; c.designs.push(lattice({ item })) })
    for (const item of ['dense', 'intelligence']) { got(await offer(two(item)), 422, 'illegalAction'); got(await offer(three(item)), 422, 'illegalAction') }
    got(await offer(three('lattice')), 201)
  })

  // @spec CAT-PUB-032
  test.each<Pair4>([
    ['two skills', c => deeper(c), c => { deeper(c); deeper(c) }],
    ['both skills of a choice', c => { branch(c, 'architecture').places.push([prism(), prism({ item: 'mirror' })]) }, c => { branch(c, 'architecture').places.push([prism(), prism()]) }],
    ['skills of two branches', c => { deeper(c); branch(c, 'automation').places.push([prism({ item: 'mirror' })]) }, c => { deeper(c); branch(c, 'automation').places.push([prism()]) }],
    ['two branches', c => c.tree.push(optical(), optical({ branch: 'lenses', places: [[prism({ item: 'mirror' })]] })), c => c.tree.push(optical(), optical({ places: [[prism({ item: 'mirror' })]] }))],
    ['a branch and its skill', c => c.tree.push(optical()), c => c.tree.push(optical({ branch: 'prism' }))],
    ['a skill and an upgrade', c => { deeper(c); same(c => c.upgrades.push(turbine()))(c) }, c => { deeper(c); same(c => c.upgrades.push(turbine({ item: 'prism' })))(c) }],
    ['a skill and a design', c => { deeper(c); same(c => c.designs.push(lattice()))(c) }, c => { deeper(c); same(c => c.designs.push(lattice({ item: 'prism' })))(c) }],
    ['a branch and a project', c => { c.tree.push(optical()); same(c => c.research.push(optics()))(c) }, c => { c.tree.push(optical()); same(c => c.research.push(optics({ feature: 'optical' })))(c) }],
    ['a skill and a stage', nothing, c => { deeper(c); c.stages.push({ feature: 'prism', operations: `1${'0'.repeat(50)}`, speed: 2, prices: 2, insights: 1, steps: [] }) }]
  ])('one ID for %s is refused', check4)
  // @spec CAT-PUB-033
  test.each<Pair4>([
    ['on the threshold of its stage', c => { steps(c, 'adder')[0]!.operations = '6000001' }, c => { steps(c, 'adder')[0]!.operations = '6000000' }],
    ['before its stage', nothing, c => { steps(c, 'adder')[0]!.operations = '5999999' }],
    ['on the next stage', c => { steps(c, 'adder')[1]!.operations = '5999999999' }, c => { steps(c, 'adder')[1]!.operations = '6000000000' }],
    ['beyond the next stage', nothing, c => { steps(c, 'adder')[1]!.operations = '6000000001' }],
    ['on another step', c => { steps(c, 'supercomputer')[1]!.operations = `16${'0'.repeat(41)}1` }, c => { steps(c, 'supercomputer')[1]!.operations = steps(c, 'supercomputer')[0]!.operations }],
    ['before another step', nothing, c => { steps(c, 'server').reverse() }]
  ])('a step %s is refused', check4)
  // @spec CAT-PUB-033
  test('stages in the wrong order are refused', () => check4('', c => { stage(c as never, 'register').operations = '1001'; stage(c as never, 'logicGate').operations = '1000' }, c => { stage(c as never, 'register').operations = '1000' }))
  // @spec CAT-PUB-034
  test.each<Pair4>([
    ['a branch without a place', c => c.tree.push(optical()), c => c.tree.push(optical({ places: [] })), 400],
    ['a place without a skill', c => { branch(c, 'automation').places.push([prism()]) }, c => { branch(c, 'automation').places.push([]) }, 400],
    ['a place with three skills', c => { branch(c, 'automation').places[4]!.pop(); branch(c, 'automation').places[4]!.push(prism()) }, c => { branch(c, 'automation').places[4]!.push(prism()) }, 400],
    ['a skill that costs nothing', c => deeper(c, { cost: 1 }), c => deeper(c, { cost: 0 }), 400],
    ['a skill without an effect', nothing, c => deeper(c, { effects: [] }), 400],
    ['a skill with three effects', c => deeper(c, { effects: [{ raises: 'core', bonus: 10_000 }, { raises: 'memory', bonus: 10_000 }] }), c => deeper(c, { effects: [{ raises: 'core', bonus: 10_000 }, { raises: 'memory', bonus: 10_000 }, { raises: 'supply', bonus: 10_000 }] }), 400]
  ])('%s is refused', check4)
  // Pins: the four branches cost 16 Insights each and the steps pay 58 (economy, The tree).
  // @spec CAT-PUB-035
  test.each<Pair4>([
    ['one dear skill', c => { skillOf('dense', c).cost = allInsights - 14 }, c => { skillOf('dense', c).cost = allInsights - 13 }],
    ['the first of a choice', c => { skillOf('twin', c).cost = allInsights - 12 }, c => { skillOf('twin', c).cost = allInsights - 11 }],
    ['the second of a choice', c => { skillOf('scaling', c).cost = allInsights - 12 }, c => { skillOf('scaling', c).cost = allInsights - 11 }],
    ['smaller payments', c => { for (const s of c.stages) { s.insights = Math.min(s.insights, 0); s.steps.forEach(x => { x.insights = 1 }) } }, c => { for (const s of c.stages) { s.insights = 0; s.steps.splice(1); s.steps.forEach(x => { x.insights = 1 }) } }]
  ])('a branch that costs more than all steps pay because of %s is refused', check4)
  // @spec CAT-PUB-036
  test.each<Pair4>([
    ['with an upgrade', nothing, c => { effect(c, 'tuning').grows = { with: 'clock' as never, every: 1 } }, 400],
    ['with the second core', c => deeper(c, { effects: [{ raises: 'production', bonus: 100, grows: { with: 'core', every: 1 } }] }), c => deeper(c, { effects: [{ raises: 'production', bonus: 100, grows: { with: 'core', every: 2 } }] })],
    ['with the second level of research', nothing, c => { effect(c, 'notes').grows!.every = 2 }],
    ['with the first design', nothing, c => { effect(c, 'tuning').grows!.every = 2 }],
    ['with the sixth skill, in the fifth place', c => { effect(c, 'teamwork').grows!.every = 5 }, c => { effect(c, 'teamwork').grows!.every = 6 }],
    ['with the second skill, in the first place', c => c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'production', bonus: 100, grows: { with: 'skills', every: 1 } }] })]] })), c => c.tree.push(optical({ places: [[prism({ effects: [{ raises: 'production', bonus: 100, grows: { with: 'skills', every: 2 } }] })]] }))]
  ])('a skill that first grows %s is refused', check4)
  // @spec CAT-PUB-037
  test.each<Pair4>([
    ['too often', c => { effect(c, 'orders').bonus = 1800 }, c => { effect(c, 'orders').bonus = 1799 }],
    ['later than any absence', c => { effect(c, 'orders').bonus = 7200 }, c => { effect(c, 'orders').bonus = 7201 }],
    ['later than a longer absence', c => { c.awaySeconds = 9000; effect(c, 'orders').bonus = 9000 }, c => { c.awaySeconds = 9000; effect(c, 'orders').bonus = 9001 }],
    ['too often by a second effect', c => deeper(c, { effects: [{ raises: 'core', bonus: 10_000 }, { raises: 'orders', bonus: 1800 }] }), c => deeper(c, { effects: [{ raises: 'core', bonus: 10_000 }, { raises: 'orders', bonus: 1799 }] })]
  ])('orders that come %s are refused', check4)
  // @spec CAT-PUB-038
  test.each<Pair4>([
    ['too often', c => { effect(c, 'rhythm').bonus = 1800 }, c => { effect(c, 'rhythm').bonus = 1799 }],
    ['while Overclock always cools', c => { c.boost.cooldown = 3599 }, c => { c.boost.cooldown = 3600 }],
    ['only after any absence', c => { effect(c, 'autoclock').bonus = 14_399 }, c => { effect(c, 'autoclock').bonus = 14_400 }]
  ])('Overclock that would start by itself %s is refused', check4)
  // @spec CAT-PUB-039, CAT-PUB-031
  test.each(['doublings', 'projects', 'labs', 'orders', 'autoOverclock', 'levels'] as const)('only a skill raises %s', async raises => {
    got(await offer(next(c => { deeper(c, { effects: [{ raises: 'levels', bonus: 500 }] }); same(c => c.designs.push(lattice({ raises: 'levels', bonus: 500 })))(c) }, 'machines.8')), 201) // A design may raise levels too.
    got(await offer(next(same(c => c.upgrades.push(turbine({ raises, bonus: 3600 }))))), 400, 'badInput')
    got(await offer(next(same(c => c.research.push(optics({ raises, bonusBps: 1 }))))), 400, 'badInput')
    if (raises !== 'levels') got(await offer(next(same(c => c.designs.push(lattice({ raises, bonus: 3600 }))))), 400, 'badInput')
  })
  // @spec CAT-PUB-040
  test.each<Pair4>([
    ['two slots in one skill', nothing, c => { effect(c, 'secondLab').bonus = 2 }],
    ['two slots in two skills', c => deeper(c), c => deeper(c, { effects: [{ raises: 'labs', bonus: 1 }] })],
    ['a slot without a long project', c => { project(c as never, 'distributed').limit = 1000 }, c => { project(c as never, 'distributed').limit = 999 }]
  ])('%s is refused', check4)
  // @spec CAT-PUB-048
  test.each<Pair4>([['a skill for plans that the tree does not have', c => { c.planSkill = 'notes' }, c => { c.planSkill = 'magic' }]])('%s is refused', check4)
  // @spec CAT-PUB-041
  test.each<Pair4>([
    ['before power', c => { c.stages[2]!.insights = 1 }, c => { c.stages[1]!.insights = 1 }],
    ['before power, by a step', nothing, c => { c.stages[1]!.steps.push({ operations: '20000', insights: 1 }) }],
    ['before the first project', c => { for (const p of c.research) if (['logicGate'].includes(p.from)) p.from = 'adder' }, c => { for (const p of c.research) if (['logicGate'].includes(p.from)) p.from = 'processor' }]
  ])('Insights %s are refused', check4)
})

describe('replacing a catalog by one of rule 4', () => {
  /** Edits of rule 3 that would break a check of rule 4 by themselves are left out. */
  const fits = free.filter(([name]) => name !== 'other goals')
  // @spec CAT-PUB-031, CAT-MIG-019
  test('machines.3 can go live after every earlier catalog', async () => {
    for (const c of [machines, designs, skills]) await staff.publish(c)
    expect(await live()).toBe('machines.3')
    await staff.publish(gentle)
    expect(await live()).toBe('machines.4')
  })
  describe.each([['rule 3', 'machines.2'], ['rule 4', 'machines.3']] as const)('from %s', (_rule, before) => {
    const id = before === 'machines.2' ? 'machines.3' : 'machines.4', on = (edit: Edit) => next(same(edit), id)
    beforeEach(async () => { await staff.publish(before === 'machines.2' ? designs : skills) })
    // @spec CAT-PUB-031, CAT-PUB-023, CAT-PUB-024, CAT-PUB-025, CAT-PUB-026, CAT-PUB-030
    test.each([...slower, ...weaker, ...missing, ...gone])('%s would set machines back, so it cannot go live', async (_name, edit) => setBack(before, on(edit)))
    // @spec CAT-PUB-031, CAT-PUB-027
    test.each([...fits, ['faster parts, earlier milestones and stronger growth', stronger] as const])('%s can go live', async (_name, edit) => { await staff.publish(on(edit)); expect(await live()).toBe(id) })
  })
  // @spec CAT-PUB-031, CAT-PUB-029, CAT-PUB-030
  test.each(effects)('%s cannot go live', async (_name, before, after) => {
    await staff.publish(next(same(before)))
    await setBack('machines.3', next(same(after), 'machines.4'))
    got(await activate(next(same(before), 'machines.5')), 201)
  })
  // @spec CAT-PUB-031, CAT-PUB-023, CAT-PUB-024, CAT-PUB-025, CAT-PUB-026, CAT-PUB-029, CAT-PUB-030
  test.each(withdrawn)('a withdrawn catalog still counts: %s cannot go live', async (_name, edit) => {
    await staff.publish(designs)
    await staff.publish(next(same(better)))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.2'))
    await setBack('machines.2', next(same(c => { better(c); edit(c) }), 'machines.4'))
    got(await activate(next(same(better), 'machines.5')), 201)
  })

  // Pins: the goals of rule 3 decide the factor of a save that enters (economy, Goals that move).
  // @spec CAT-PUB-042
  test.each<[string, Edit4]>([
    ['a higher one', c => { c.earlierGoals[4]!.operations = `9${'0'.repeat(15)}` }], ['a lower one', c => { c.earlierGoals[7]!.operations = `1${'0'.repeat(37)}` }], ['one stage missing', c => { c.earlierGoals.pop() }],
    ['another stage', c => { c.earlierGoals[7]!.feature = 'dataCenter' }], ['two stages exchanged', c => { [c.earlierGoals[0], c.earlierGoals[1]] = [c.earlierGoals[1]!, c.earlierGoals[0]!] }]
  ])('goals of rule 3 that never were cannot go live: %s', async (_name, edit) => {
    await staff.publish(designs)
    await setBack('machines.2', next(edit))
    got(await activate(next(() => {}, 'machines.4')), 201)
  })
  // @spec CAT-PUB-042
  test('goals of rule 3 are compared with every catalog of rule 3, also one that was withdrawn', async () => {
    const other = edited(c => { c.stages[7]!.operations = `15${'0'.repeat(36)}` })
    await staff.publish({ ...machines })
    await staff.publish(other)
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.1'))
    await setBack('machines.1', next())
    got(await activate(next(c => { c.earlierGoals[7]!.operations = `15${'0'.repeat(36)}` }, 'machines.4')), 201)
  })
  // @spec CAT-PUB-042
  test('without a save of rule 3 its goals do not matter', async () => {
    await staff.publish(machines)
    await staff.publish(next(c => { c.earlierGoals[7]!.operations = `15${'0'.repeat(36)}` }))
    expect(await live()).toBe('machines.3')
  })

  /** What a save of rule 4 may hold or rely on. */
  const lost: [string, Edit4][] = [
    ['a branch', c => { c.tree.shift() }], ['a skill at the end', c => { branch(c, 'automation').places[4]!.pop() }], ['a whole place', c => { branch(c, 'automation').places.pop() }],
    ['a step', c => { steps(c, 'supercomputer').pop() }], ['a step in the middle', c => { steps(c, 'server').splice(1, 1) }],
    ['the order of two places', c => { const p = branch(c, 'architecture').places; [p[0], p[1]] = [p[1]!, p[0]!] }],
    ['the branch of a skill', c => { branch(c, 'efficiency').places.push([branch(c, 'architecture').places.pop()![0]!]); branch(c, 'architecture').places.push([prism()]) }],
    ['a choice that became two places', c => { const p = branch(c, 'architecture').places, [a, b] = p.pop()!; p.push([a!], [b!]) }],
    ['a place that a new one pushed down', c => { branch(c, 'architecture').places.unshift([prism()]) }],
    ['a step after a new one', c => { steps(c, 'server').unshift({ operations: `2${'0'.repeat(29)}`, insights: 1 }) }],
    ['a step after a new one of an earlier stage', c => { c.stages[3]!.steps.push({ operations: `1${'0'.repeat(14)}`, insights: 1 }) }],
    ['a step after a new stage', c => { c.stages.splice(3, 0, { feature: 'board', operations: '1000000000', speed: 1, prices: 1, insights: 1, steps: [] }) }]
  ]
  // @spec CAT-PUB-043
  test.each(lost)('%s cannot change under a save, so it cannot go live', async (_name, edit) => {
    await staff.publish(skills)
    await setBack('machines.3', next(edit, 'machines.4'))
  })
  const grows = (grows?: { with: 'core' | 'memory' | 'designs'; every: number; most?: number }, bonus = 100): Edit4 => c => deeper(c, { effects: [{ raises: 'production', bonus, ...(grows ? { grows } : {}) }] })
  // @spec CAT-PUB-044, CAT-PUB-031, CAT-PUB-025
  test.each<[string, Edit4, Edit4]>([
    ['a skill with another effect', c => deeper(c), c => deeper(c, { effects: [{ raises: 'memory', bonus: 20_000 }] })],
    ['a skill with one effect less', c => deeper(c, { effects: [{ raises: 'core', bonus: 100 }, { raises: 'memory', bonus: 100 }] }), c => deeper(c, { effects: [{ raises: 'core', bonus: 100 }] })],
    ['a skill with one effect more', c => deeper(c, { effects: [{ raises: 'core', bonus: 100 }] }), c => deeper(c, { effects: [{ raises: 'core', bonus: 100 }, { raises: 'memory', bonus: 100 }] })],
    ['a skill whose effects changed places', c => deeper(c, { effects: [{ raises: 'core', bonus: 100 }, { raises: 'memory', bonus: 100 }] }), c => deeper(c, { effects: [{ raises: 'memory', bonus: 100 }, { raises: 'core', bonus: 100 }] })],
    ['a skill that grows with something else', grows({ with: 'core', every: 1 }), grows({ with: 'memory', every: 1 })],
    ['a skill that starts to grow', grows(), grows({ with: 'core', every: 1 })],
    ['a skill that stops growing', grows({ with: 'core', every: 1 }), grows(undefined, 1_000_000)],
    ['a skill that grows in smaller steps', grows({ with: 'designs', every: 1 }), grows({ with: 'designs', every: 1 }, 99)],
    ['a skill whose steps are further apart', c => deeper(c, { effects: [{ raises: 'production', bonus: 100, grows: { with: 'skills', every: 2 } }] }), c => deeper(c, { effects: [{ raises: 'production', bonus: 100, grows: { with: 'skills', every: 3 } }] })],
    ['a skill that grows up to a first highest value', grows({ with: 'core', every: 1 }), grows({ with: 'core', every: 1, most: 10_000 })]
  ])('%s cannot go live', async (_name, before, after) => {
    await staff.publish(next(before))
    await setBack('machines.3', next(after, 'machines.4'))
    got(await activate(next(before, 'machines.5')), 201)
  })
  // @spec CAT-PUB-043, CAT-PUB-044
  test.each<[string, Edit4]>([['a skill', () => {}], ['an effect', c => deeper(c, { effects: [{ raises: 'memory', bonus: 20_000 }] })], ['a step', c => { deeper(c); steps(c, 'supercomputer').pop() }]])('%s of a withdrawn catalog counts as well', async (_name, edit) => {
    await staff.publish(skills)
    await staff.publish(next(c => deeper(c), 'machines.4'))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.3'))
    await setBack('machines.3', next(edit, 'machines.5'))
    got(await activate(next(c => deeper(c), 'machines.6')), 201)
  })
  // Pins: every save moves with its goal and keeps what it holds, so these may change (content, Catalog lifecycle).
  // @spec CAT-PUB-045
  test.each<[string, Edit4]>([
    ['further stages and steps', c => { for (const s of c.stages.slice(3)) { s.operations += '0'; for (const x of s.steps) x.operations += '0' } }],
    ['nearer ones', c => { for (const s of c.stages.slice(4)) { s.operations = s.operations.slice(0, -1); for (const x of s.steps) x.operations = x.operations.slice(0, -1) } }],
    ['other costs', c => { skillOf('dense', c).cost = 1; skillOf('wide', c).cost = 9 }],
    ['weaker and stronger skills', c => { effect(c, 'dense').bonus = 15_000; effect(c, 'wide').bonus = 30_000; effect(c, 'masks').bonus = 4000; effect(c, 'labs').bonus = 6000 }],
    ['other intervals', c => { effect(c, 'orders').bonus = 7200; effect(c, 'autoclock').bonus = 3600; effect(c, 'rhythm').bonus = 3000 }],
    ['more and fewer Insights', c => { c.stages[3]!.insights = 5; steps(c, 'server')[0]!.insights = 1 }],
    ['another name of a skill and a branch', c => { skillOf('dense', c).name = 'Tight layout'; branch(c, 'automation').name = 'Autonomy' }],
    ['a new branch, a deeper one and a second choice', c => { c.tree.push(optical()); deeper(c, { item: 'mirror' }); branch(c, 'efficiency').places[0]!.push(prism({ item: 'lens' })) }],
    ['a further step at the end and a new stage', c => { steps(c, 'supercomputer').push({ operations: `9${'0'.repeat(45)}`, insights: 3 }); c.stages.push({ feature: 'dataCenter', operations: `1${'0'.repeat(50)}`, speed: 100, prices: 80, insights: 4, steps: [{ operations: `2${'0'.repeat(50)}`, insights: 1 }] }) }]
  ])('%s can go live', async (_name, edit) => {
    await staff.publish(skills)
    await staff.publish(next(edit, 'machines.4'))
    expect(await live()).toBe('machines.4')
  })
})
