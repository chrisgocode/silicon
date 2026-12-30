/** The checks of a rule 3 catalog. A rule 4 catalog has to meet them too, so both test files use these lists. */
import { expect } from 'vitest'
import type { DesignsCatalog, NetworksCatalog, SkillsCatalog } from '../../../engine/src/contract'
import { api, designs, got, staff } from './world'

export type Edit = (c: DesignsCatalog) => void
/** A name, an edit that is still allowed, one just past the line, and the answer if it is not 422. */
export type Pair = [string, Edit, Edit, number?]
export const live = async () => got(await api('GET', '/v1/bootstrap?build=1'), 200).active.catalogId
export const offer = async (catalog: object) => staff.call('POST', '/ops/v1/catalogs', undefined, { raw: JSON.stringify({ catalog, digest: await staff.digest(catalog), reason: 'Published in a test' }) })
export const upgrade = (c: DesignsCatalog, item: string) => c.upgrades.find(u => u.item === item)!
export const design = (c: DesignsCatalog, item: string) => c.designs.find(d => d.item === item)!
export const project = (c: DesignsCatalog, feature: string) => c.research.find(p => p.feature === feature)!
export const stage = (c: DesignsCatalog, feature: string) => c.stages.find(s => s.feature === feature)!
export const part = (c: DesignsCatalog, item: string) => c.parts.find(p => p.item === item)!
export const without = <T extends { item?: string; feature?: string }>(list: T[], id: string) => list.filter(x => x.item !== id && x.feature !== id)
/** Entries that no released catalog has, so nothing is known about their meaning. */
export const turbine = (changes: object = {}) => ({ ...designs.upgrades[0]!, item: 'turbine', name: 'Turbine', ...changes })
export const lattice = (changes: object = {}) => ({ ...designs.designs[0]!, item: 'lattice', name: 'Lattice', ...changes })
export const optics = (changes: object = {}) => ({ ...designs.research[0]!, feature: 'optics', name: 'Optics', ...changes })
/** One more stage, with the first Insights that a stage needs from rule 4 on. */
const later = (c: DesignsCatalog, feature: string) => c.stages.push({ feature, operations: `1${'0'.repeat(Math.max(50, c.stages.at(-1)!.operations.length + 20))}`, speed: 100, prices: 80, ...('tree' in c ? { insights: 1, steps: [] } : {}) })
export const nothing: Edit = () => {}
/** Offers the allowed edit and then the refused one. */
export const checks = (next: (edit: Edit, catalogId: string) => object) => async (_name: string, allowed: Edit, refused: Edit, code = 422) => {
  got(await offer(next(allowed, 'machines.8')), 201)
  got(await offer(next(refused, 'machines.9')), code, code === 400 ? 'badInput' : 'illegalAction')
  got(await api('GET', '/v1/catalogs/machines.9'), 404)
}
/** Stages a catalog that is fine by itself and tries to activate it. */
export const activate = async (catalog: { catalogId: string }) => { await staff.stage(catalog); return staff.call('POST', '/ops/v1/policies', await staff.policy('activate', catalog.catalogId)) }
export async function setBack(before: string, catalog: { catalogId: string }) {
  const r = await activate(catalog)
  got(r, 409, 'conflict')
  expect(r.body.details?.reason ?? r.body.reason, JSON.stringify(r.body)).toBe('setsBack')
  expect(await live()).toBe(before)
}

/** A known ID keeps its meaning. */
export const meanings: Pair[] = [
  ['a design called core', c => c.designs.push(lattice()), c => c.designs.push(lattice({ item: 'core' }))],
  ['a design called clock', c => { c.upgrades.push(turbine()); c.upgrades.shift(); c.designs.push(lattice()) }, c => { c.upgrades.push(turbine()); c.upgrades.shift(); c.designs.push(lattice({ item: 'clock' })) }],
  ['an upgrade called copper', c => { c.designs.shift(); c.upgrades.push(turbine()) }, c => { c.designs.shift(); c.upgrades.push(turbine({ item: 'copper' })) }],
  ['a design called parallelism', c => { c.research.shift(); c.research[0]!.from = 'adder'; c.designs.push(lattice()) }, c => { c.research.shift(); c.research[0]!.from = 'adder'; c.designs.push(lattice({ item: 'parallelism' })) }],
  ['a project called fabric', c => { c.designs.pop(); c.research.push(optics()) }, c => { c.designs.pop(); c.research.push(optics({ feature: 'fabric' })) }],
  ['a design called supercomputer', c => { c.stages.pop(); c.designs.push(lattice()) }, c => { c.stages.pop(); c.designs.push(lattice({ item: 'supercomputer' })) }],
  ['a design called overclock', c => c.designs.push(lattice()), c => c.designs.push(lattice({ item: 'overclock' }))],
  ['copper wiring that raises memory', c => { design(c, 'copper').bonus = 30_000 }, c => { design(c, 'copper').raises = 'memory' }],
  ['a clock that raises memory', c => { upgrade(c, 'clock').bonus = 2000 }, c => { upgrade(c, 'clock').raises = 'memory' }],
  ['coolers that strengthen Overclock', c => { upgrade(c, 'cooler').bonus = 1000 }, c => { upgrade(c, 'cooler').raises = 'overclock' }],
  ['capacitors that strengthen Overclock', c => { upgrade(c, 'capacitor').bonus = 60 }, c => { upgrade(c, 'capacitor').raises = 'overclock' }],
  ['a low-power design that raises production', c => { project(c, 'lowPower').bonusBps = 3000 }, c => { project(c, 'lowPower').raises = 'production' }]
]
/** Every rule that keeps a stage or a purchase from being worthless. */
export const worthless: Pair[] = [
  ['a part of an unknown stage', c => { part(c, 'supply').from = 'adder' }, c => { part(c, 'supply').from = 'atlantis' }],
  ['a core of an unknown stage', nothing, c => { part(c, 'core').from = 'atlantis' }],
  ['an upgrade of an unknown stage', c => { upgrade(c, 'clock').from = 'adder' }, c => { upgrade(c, 'clock').from = 'atlantis' }],
  ['a design of an unknown stage', c => { design(c, 'copper').from = 'adder' }, c => { design(c, 'copper').from = 'atlantis' }],
  ['a design behind a project', c => { design(c, 'copper').from = 'logicGate' }, c => { design(c, 'copper').from = 'parallelism' }],
  ['a project of an unknown stage', c => { project(c, 'cooling').from = 'adder' }, c => { project(c, 'cooling').from = 'atlantis' }],
  ['plans of an unknown stage', c => { c.planFrom = 'adder' }, c => { c.planFrom = 'atlantis' }],
  ['a stage that slows the player down', c => { stage(c, 'processor').prices = 100 }, c => { stage(c, 'processor').prices = 101 }],
  ['one part twice', nothing, c => { c.parts[1]!.item = 'core' }],
  ['a stage without speed', c => { stage(c, 'processor').speed = 80 }, c => { stage(c, 'processor').speed = 0 }, 400],
  ['a stage with half a price', c => { stage(c, 'processor').prices = 2 }, c => { stage(c, 'processor').prices = 1.5 }, 400],
  ['power from the start', nothing, c => { delete part(c, 'supply').from }],
  ['an upgrade for power before power', c => { upgrade(c, 'regulator').from = 'adder' }, c => { upgrade(c, 'regulator').from = 'register' }],
  ['a project for power before power', c => { project(c, 'lowPower').from = 'adder' }, c => { project(c, 'lowPower').from = 'register' }],
  ['a design for power before power', c => c.designs.push(lattice({ raises: 'supply', from: 'adder' })), c => c.designs.push(lattice({ raises: 'supply', from: 'register' }))],
  ['a design for power from the start', c => c.designs.push(lattice({ raises: 'supply', from: 'adder' })), c => c.designs.push(lattice({ raises: 'supply' }))],
  ['an upgrade too small to see', c => { upgrade(c, 'clock').bonus = 2 }, c => { upgrade(c, 'clock').bonus = 1 }],
  ['a design too small to see', c => { design(c, 'copper').bonus = 2 }, c => { design(c, 'copper').bonus = 1 }],
  ['a project too small to see', c => { project(c, 'lowPower').bonusBps = 2 }, c => { project(c, 'lowPower').bonusBps = 1 }],
  ['a longer Overclock without one more second', c => { design(c, 'trench').bonus = 1000 }, c => { design(c, 'trench').bonus = 999 }]
]
/** One ID for two things. */
export const twice: Pair[] = [
  ['two upgrades', c => c.upgrades.push(turbine()), c => c.upgrades.push(turbine(), turbine())],
  ['two designs', c => c.designs.push(lattice()), c => c.designs.push(lattice(), lattice())],
  ['two projects', c => c.research.push(optics()), c => c.research.push(optics(), optics())],
  ['an upgrade and a design', c => { c.upgrades.push(turbine()); c.designs.push(lattice()) }, c => { c.upgrades.push(turbine()); c.designs.push(lattice({ item: 'turbine' })) }],
  ['a design and a project', c => { c.designs.push(lattice()); c.research.push(optics()) }, c => { c.designs.push(lattice()); c.research.push(optics({ feature: 'lattice' })) }],
  ['an upgrade and a project', c => { c.upgrades.push(turbine()); c.research.push(optics()) }, c => { c.upgrades.push(turbine()); c.research.push(optics({ feature: 'turbine' })) }],
  ['a design and a stage', c => later(c, 'observatory'), c => { later(c, 'lattice'); c.designs.push(lattice()) }]
]
/** Names, growths and milestones. */
export const shapes: Pair[] = [
  ['a price that does not grow', c => { upgrade(c, 'clock').growth = 11 }, c => { upgrade(c, 'clock').growth = 10 }, 400],
  ['an upgrade with too many levels', c => { upgrade(c, 'clock').limit = 1000 }, c => { upgrade(c, 'clock').limit = 1001 }],
  ['an upgrade without a name', c => { upgrade(c, 'clock').name = 'C' }, c => { upgrade(c, 'clock').name = '' }, 400],
  ['a design with a long name', c => { design(c, 'copper').name = 'C'.repeat(40) }, c => { design(c, 'copper').name = 'C'.repeat(41) }, 400],
  ['a project with a long name', c => { project(c, 'cooling').name = 'C'.repeat(40) }, c => { project(c, 'cooling').name = 'C'.repeat(41) }, 400],
  ['an upgrade name on two lines', c => { upgrade(c, 'clock').name = 'Überspannung (3×), 50 %' }, c => { upgrade(c, 'clock').name = 'Clock\nspeed' }],
  ['a design name with a hidden character', c => { design(c, 'copper').name = 'Copper-wiring' }, c => { design(c, 'copper').name = 'Copper\u0000wiring' }],
  ['a project name that turns the text around', nothing, c => { project(c, 'cooling').name = 'Cooling \u202Etheory' }],
  ['the same milestone twice', c => c.milestones.splice(0, 1, 26), c => c.milestones.splice(1, 1, 25)],
  ['milestones out of order', c => c.milestones.splice(0, 1, 99), c => c.milestones.splice(0, 1, 101)]
]
export const unreachable = designs.parts.map(({ item }): Pair => [item, c => { part(c, item).limit = 10 ** 9; c.milestones.push(10 ** 9) }, c => { part(c, item).limit = 10 ** 9; c.milestones.push(10 ** 9 + 1) }])
/** What a design needs. */
export const needs: Pair[] = [
  ['power before there is power', c => { design(c, 'carry').needs = [{ item: 'supply', count: 5 }] }, c => { design(c, 'trench').needs = [{ item: 'supply', count: 5 }] }],
  ['power from the start', c => { design(c, 'copper').needs = [{ item: 'memory', count: 5 }] }, c => { design(c, 'copper').needs.push({ item: 'supply', count: 1 }) }],
  ['more than anyone can own', c => { design(c, 'copper').needs[0]!.count = 10 ** 12 }, c => { design(c, 'copper').needs[0]!.count = 10 ** 12 + 1 }],
  ['more of one part than its lower limit', c => { part(c, 'memory').limit = 100_000_000 }, c => { part(c, 'memory').limit = 99_999_999 }]
]
/** What a growing design starts with. */
export const starts: Pair[] = [
  ['fewer than one step', c => { design(c, 'grid').grows!.every = 100_000 }, c => { design(c, 'grid').grows!.every = 100_001 }],
  ['a part that it does not need', c => { design(c, 'bus').needs = [{ item: 'memory', count: 2 }]; design(c, 'bus').grows!.every = 2 }, c => { design(c, 'bus').needs = [{ item: 'core', count: 20 }]; design(c, 'bus').grows!.every = 2 }],
  ['two finished projects', nothing, c => { design(c, 'knowledge').grows!.every = 2 }]
]
/** Discounts that could take off nine tenths. */
export const discounts: Pair[] = [
  ['a project for prices', c => { project(c, 'lithography').bonusBps = 899 }, c => { project(c, 'lithography').bonusBps = 900 }],
  ['a project for research time', c => c.research.push(optics({ raises: 'researchTime', bonusBps: 899, limit: 10 })), c => c.research.push(optics({ raises: 'researchTime', bonusBps: 500, limit: 18 }))],
  ['an upgrade for prices', c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 60, limit: 149 })), c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 60, limit: 150 }))],
  ['an upgrade for research time', c => c.upgrades.push(turbine({ raises: 'researchTime', bonus: 8999, limit: 1 })), c => c.upgrades.push(turbine({ raises: 'researchTime', bonus: 9000, limit: 1 }))],
  ['a design for prices', c => { design(c, 'batch').bonus = 8999 }, c => { design(c, 'batch').bonus = 9000 }],
  ['a design for research time', c => { design(c, 'scheduler').bonus = 8999 }, c => { design(c, 'scheduler').bonus = 9000 }],
  ['a growing design for prices', c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 8999 } })), c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 9000 } }))],
  ['a growing design without a highest value', c => c.designs.push(lattice({ raises: 'production', bonus: 100, grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1 } }))]
]
/** What may raise levels. */
export const levels: Pair[] = [
  ['an upgrade', c => c.designs.push(lattice({ raises: 'levels', bonus: 500 })), c => c.upgrades.push(turbine({ raises: 'levels' })), 400],
  ['a project', nothing, c => c.research.push(optics({ raises: 'levels' })), 400]
]
/** What any catalog with parts and Overclock must keep. */
export const slower: [string, Edit][] = [
  ['a slower core', c => { part(c, 'core').rate = 4 }], ['slower memory', c => { part(c, 'memory').rate = 4 }], ['a weaker supply', c => { part(c, 'supply').rate = 4 }],
  ['less time away', c => { c.awaySeconds = 7199 }], ['a shorter Overclock', c => { c.boost.duration = 9 }], ['less from Overclock', c => { c.boost.opsFactor = 2 }], ['fewer Cycles from Overclock', c => { c.boost.cyclesFactor = 1 }]
]
export const missing: [string, Edit][] = [
  ['an upgrade', c => { c.upgrades = without(c.upgrades, 'clock') }], ['the coolers', c => { c.upgrades = without(c.upgrades, 'cooler') }],
  ['a project', c => { c.research = without(c.research, 'pipelining') }], ['a stage', c => { c.stages = without(c.stages, 'supercomputer') }]
]
export const weaker: [string, Edit][] = [
  ['one milestone fewer', c => { c.milestones.pop() }], ['the first milestone gone', c => { c.milestones.shift() }], ['a milestone at a higher number', c => { c.milestones[0] = 26 }], ['the last milestone at a higher number', c => { c.milestones[8] = 5_000_001 }],
  ['smaller steps', c => { design(c, 'bus').bonus = 99 }], ['a lower highest value', c => { design(c, 'bus').grows!.most = 19_999 }], ['steps further apart', c => { design(c, 'bus').grows!.every = 2 }],
  ['larger steps that come later', c => { Object.assign(design(c, 'grid'), { bonus: 300, grows: { with: 'core', every: 20_000, most: 20_000 } }) }],
  ['larger steps up to a lower value', c => { Object.assign(design(c, 'ground'), { bonus: 100, grows: { with: 'supply', every: 1, most: 15_000 } }) }],
  ['a first highest value', c => { design(c, 'knowledge').grows!.most = 1_000_000 }],
  ['a smaller discount for each level', c => { Object.assign(project(c, 'lithography'), { bonusBps: 499, limit: 18 }) }]
]
export const gone: [string, Edit][] = [['a design', c => { c.designs = without(c.designs, 'copper') }], ['a project of rule 3', c => { c.research = without(c.research, 'cooling') }], ['an upgrade of rule 3', c => { c.upgrades = without(c.upgrades, 'hotswap') }]]
/** A save keeps what it has, so these may go either way. */
export const free: [string, Edit][] = [
  ['weaker upgrades, designs and projects', c => { upgrade(c, 'clock').bonus = 500; design(c, 'copper').bonus = 15_000; design(c, 'batch').bonus = 5000; project(c, 'parallelism').bonusBps = 400 }],
  ['stronger ones', c => { upgrade(c, 'clock').bonus = 1500; design(c, 'copper').bonus = 30_000; design(c, 'batch').bonus = 7000; project(c, 'parallelism').bonusBps = 600; project(c, 'lithography').bonusBps = 600 }],
  ['other prices and growths', c => { part(c, 'core').baseCost = '50'; upgrade(c, 'clock').baseCost = '900'; upgrade(c, 'cache').growth = 25; upgrade(c, 'voltage').growth = 12; design(c, 'copper').baseCost = '1500'; Object.assign(project(c, 'cooling'), { baseCost: '400000', costPower: 1 }) }],
  ['lower and higher limits', c => { upgrade(c, 'clock').limit = 100; upgrade(c, 'cooler').limit = 30; project(c, 'lithography').limit = 5; part(c, 'core').limit = 10 ** 9 }],
  ['other goals', c => { stage(c, 'adder').operations = '7000000'; stage(c, 'server').operations = `7${'0'.repeat(26)}` }],
  ['other names and needs', c => { upgrade(c, 'clock').name = 'Clock rate'; design(c, 'copper').needs = [{ item: 'core', count: 6 }]; design(c, 'refresh').needs = [{ item: 'memory', count: 3 }] }],
  ['new entries', c => { c.upgrades.push(turbine()); c.designs.unshift(lattice()); c.research.push(optics()); later(c, 'observatory') }]
]
export const stronger: Edit = c => {
  part(c, 'core').rate = 6; c.awaySeconds = 7300; c.boost = { duration: 11, cooldown: 130, cyclesFactor: 3, opsFactor: 4 }
  c.milestones = [20, 100, 400, ...c.milestones.slice(3), 10 ** 7]
  design(c, 'bus').bonus = 101; delete design(c, 'ground').grows!.most; design(c, 'grid').grows!.every = 9999
}
/** The effect of an entry, at its place in a list of two catalogs. */
export const effects: [string, Edit, Edit][] = [
  ['an upgrade with a smaller discount for each level', c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 200, limit: 10 })), c => c.upgrades.push(turbine({ raises: 'partPrices', bonus: 199, limit: 10 }))],
  ['a project that shortens research less', c => c.research.push(optics({ raises: 'researchTime', bonusBps: 200, limit: 10 })), c => c.research.push(optics({ raises: 'researchTime', bonusBps: 199, limit: 10 }))],
  ['an upgrade with another effect', c => c.upgrades.push(turbine()), c => c.upgrades.push(turbine({ raises: 'memory' }))],
  ['a design with another effect', c => c.designs.push(lattice()), c => c.designs.push(lattice({ raises: 'memory' }))],
  ['a project with another effect', c => c.research.push(optics()), c => c.research.push(optics({ raises: 'cycles' }))],
  ['a design that grows with something else', c => c.designs.push(lattice({ grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ needs: [{ item: 'memory', count: 4 }], grows: { with: 'memory', every: 1 } }))],
  ['a design that starts to grow', c => c.designs.push(lattice()), c => c.designs.push(lattice({ grows: { with: 'core', every: 1 } }))],
  ['a design that stops growing', c => c.designs.push(lattice({ bonus: 100, grows: { with: 'core', every: 1 } })), c => c.designs.push(lattice({ bonus: 1_000_000 }))]
]
/** What a withdrawn catalog still forbids, when it is better than the active one in every way that matters here. */
export const better: Edit = c => { c.parts[0]!.rate = 6; c.awaySeconds = 8000; c.upgrades.push(turbine()) }
export const withdrawn: [string, Edit][] = [
  slower[0]!, slower[3]!, weaker[0]!, weaker[4]!, weaker.at(-1)!, gone[0]!, ['a turbine with another effect', c => { upgrade(c, 'turbine').raises = 'memory' }]
]

/** A number as an amount, also one that prints with an exponent. */
const whole = (n: number) => { const [digits, zeros = '0'] = String(n).split('e+'), [front, rest = ''] = digits!.split('.'); return front + rest + '0'.repeat(Number(zeros) - rest.length) }
/** An edit of rule 3 or 4 on a rule 5 catalog, which keeps the same things in other shapes. A design shows its first effect. */
export const lifted = (edit: ((c: DesignsCatalog) => void) | ((c: SkillsCatalog) => void)) => (c: NetworksCatalog) => {
  const view = {
    ...c, parts: c.parts.map(p => ({ ...p, limit: Number(p.limit) })), milestones: c.milestones.map(Number),
    designs: c.designs.map(({ effects: [first, ...more], needs, ...d }) => ({ ...d, ...first!, needs: needs.map(n => ({ ...n, count: Number(n.count) })), more }))
  }
  edit(view as never)
  for (const key of Object.keys(c)) if (!(key in view)) delete (c as unknown as Record<string, unknown>)[key]
  Object.assign(c, view, {
    parts: view.parts.map(p => ({ ...p, limit: whole(p.limit) })), milestones: view.milestones.map(whole),
    designs: view.designs.map(({ raises, bonus, grows, more = [], needs, ...d }) => ({ ...d, needs: needs.map(n => ({ ...n, count: whole(n.count) })), effects: [{ raises, bonus, ...(grows ? { grows } : {}) }, ...more] }))
  })
}
