/** What a catalog has to meet before saves can use it. The shape of each rule version is checked before, by the API contract. */
import type { DesignsCatalog, MachinesCatalog, NetworksCatalog, PassReward, PassRules, SkillsCatalog, Zeros } from '../../engine/src/index'
import { digest } from './crypto'
import type { Env } from './env'
import { Problem, canonical } from './http'

export interface FoundationCatalog { catalogId: string; ruleVersion: number; stateVersion: number; minimumBuild: number; maxLevel: number; boost: { duration: number; cooldown: number }; research: { feature: string; unlock: string }; milestones: { feature: string; operations: string }[]; [other: string]: unknown }
export type Catalog = FoundationCatalog | MachinesCatalog | DesignsCatalog | SkillsCatalog | NetworksCatalog
/** The shape decides, not the number, because a later rule version can use any of them. */
export const isMachines = (c: Catalog): c is MachinesCatalog => 'cooler' in c
export const isDesigns = (c: Catalog): c is Built => 'designs' in c
export const isSkills = (c: Catalog): c is Taught => 'tree' in c
export const isNetworks = (c: Catalog): c is NetworksCatalog => 'tasks' in c
type Built = DesignsCatalog | SkillsCatalog | NetworksCatalog
type Taught = SkillsCatalog | NetworksCatalog
interface Effect { raises: string; bonus: number; grows?: { with: string; every: number; most?: number } }
interface Learnable { item: string; name: string; cost: number; effects: Effect[]; from?: string; levelBps?: number; most?: number }
/** A design has one effect under rules 3 and 4, and a list from rule 5 on. */
const effectsOf = (d: Built['designs'][number]): Effect[] => 'effects' in d ? d.effects : [d]

/** What each known ID means, for ever. A stage is known by its place among the stages. */
const MEANING: Record<string, string> = {
  core: 'part', memory: 'part', supply: 'part', cooler: 'cooler', overclock: 'boost',
  clock: 'upgrade core', vector: 'upgrade operations', bandwidth: 'upgrade memory', cache: 'upgrade cycles', regulator: 'upgrade supply', capacitor: 'upgrade overclock',
  parallelism: 'project production', lowPower: 'project efficiency', pipelining: 'project production'
}
/** From rule 5 on. */
const NETWORKS_MEANING: Record<string, string> = {
  link: 'part', networking: 'branch', fiber: 'upgrade link', hypervisor: 'upgrade operations', routing: 'upgrade link', edgeCache: 'upgrade cycles', smartGrid: 'upgrade production', decoding: 'upgrade production', learningRate: 'upgrade production', networkTheory: 'project cycles', quantumAlgorithms: 'project production',
  backbone: 'design link', blades: 'design core memory', aisles: 'design core supply', cloud: 'design production', edgeNodes: 'design memory link', batteries: 'design memory supply', delivery: 'design cycles', leasing: 'design partPrices', accelerators: 'design core supply', federation: 'design production',
  volunteers: 'design away', storage: 'design cycles', qubitArray: 'design core memory', entangled: 'design supply link', cryostat: 'design overclock', surfaceCode: 'design production', layers: 'design production', synapses: 'design memory link', selfWiring: 'design production', rewards: 'design cycles',
  lanes: 'skill link production', secondJob: 'skill taskSlots cycles', reputation: 'skill taskPay', autoJobs: 'skill autoTasks away', bundles: 'skill link production', priority: 'skill taskWork production',
  weather: 'task short cycles', traffic: 'task short cycles', search: 'task short labTime', proteins: 'task medium labTime', crash: 'task medium cycles', speech: 'task medium cycles', primes: 'task long cycles', galaxies: 'task long cycles', medicine: 'task long labTime',
  firstThought: 'challenge', photonic: 'breakthrough link', stacked: 'breakthrough doublings', errorFree: 'breakthrough taskPay taskWork'
}
/** From rule 7 on. */
const AWAKENING_MEANING: Record<string, string> = {
  neurons: 'upgrade core', deepLearning: 'upgrade operations', context: 'upgrade memory', fusionPower: 'upgrade supply', robots: 'upgrade cycles', lasers: 'upgrade operations', planetaryClock: 'upgrade production', learningTheory: 'project production', reasoningTheory: 'project cycles', robotics: 'project production', geoengineering: 'project production',
  attention: 'design core supply', embeddings: 'design production', chainOfThought: 'design cycles', worldModel: 'design memory link', reasoning: 'design production', curiosity: 'design production', selfRepair: 'design supply', recursion: 'design production', robotArms: 'design partPrices', conveyor: 'design production', solarFarms: 'design cycles supply', satellites: 'design link', oceanCables: 'design link', mantle: 'design production', oneMind: 'design production',
  dynamo: 'companion production', frost: 'companion production', pulse: 'companion overclockLabs', hunch: 'companion cycles', chorus: 'companion ownTask', quirk: 'companion production', atlas: 'companion refunds', echo: 'companion taskPay', void: 'companion production',
  translation: 'task short cycles', robotWalk: 'task medium cycles', climate: 'task long cycles', harmony: 'task medium cycles chorus', firstChoice: 'challenge', joinedMinds: 'breakthrough companions production', pulseFrost: 'pair pulse frost', hotStart: 'result overclock', coldRooms: 'result production', hunchQuirk: 'pair hunch quirk', goodGuess: 'result researchTime', wildIdeas: 'result production', dynamoAtlas: 'pair dynamo atlas', massProduction: 'result partPrices', fullSpeed: 'result production', echoChorus: 'pair echo chorus', inTime: 'result taskWork', encore: 'result taskPay'
}
/** From rule 8 on. */
const EXPANSION_MEANING: Record<string, string> = {
  vacuumChips: 'upgrade production', moonGlass: 'upgrade memory', phasedArrays: 'upgrade link', sunTracking: 'upgrade supply', starlight: 'upgrade operations', wasteHeat: 'upgrade cycles', lightSails: 'upgrade production', orbitalMechanics: 'project production', solarPhysics: 'project cycles', starEngineering: 'project production', relativity: 'project production',
  solarWings: 'design supply', dockingRing: 'design production', orbitalForge: 'design cycles', iceMine: 'design memory', massDriver: 'design cycles', farSide: 'design link', collectors: 'design supply', heliograph: 'design link', starLift: 'design production', innerShell: 'design production', shellMirrors: 'design link', starMind: 'design production', pulsarClock: 'design production', laserSails: 'design production',
  starMap: 'task short cycles', asteroids: 'task medium cycles', exoplanets: 'task long cycles', longCall: 'challenge', lightBridges: 'breakthrough outposts', orbit: 'place', moon: 'place', sun: 'place', jupiter: 'place', proxima: 'place'
}
/** From rule 9 on. */
const INFINITE_MEANING: Record<string, string> = {
  starLanes: 'upgrade production', frozenTime: 'upgrade memory', bentLight: 'upgrade cycles', worldHeat: 'upgrade away', finerGrain: 'upgrade operations', ripples: 'upgrade cycles', worldSeeds: 'upgrade production', mirrors: 'upgrade production', galacticHistory: 'project production', timeStudies: 'project cycles', worldBuilding: 'project production', firstCauses: 'project production',
  darkMatter: 'design production', spiralArms: 'design production', starLedger: 'design cycles', horizonArchive: 'design memory', glowingRing: 'design production', shortcut: 'design cycles', thinkingSand: 'design operations', pocketSun: 'design away', glassGlobe: 'design production', worldBridges: 'design cycles', worldTree: 'design production', endlessShelf: 'design memory', oldLab: 'design production', firstSwitch: 'design production',
  singularity: 'branch', rewriting: 'skill production', foresight: 'skill cycles', manyEyes: 'skill operations', longPatience: 'skill away', oneThought: 'skill production', everyThought: 'skill cycles',
  starNames: 'task short cycles', oldLight: 'task medium cycles', smallWorlds: 'task long cycles', theEdge: 'challenge', perfectCopies: 'breakthrough levels', lowGravity: 'law partPrices', twoSuns: 'law boosted', manyMoons: 'law operations', giantAnimals: 'law production', longNights: 'law away', richGround: 'law cycles'
}
/** From rule 10 on. */
const TREE_MEANING: Record<string, string> = {
  companions: 'branch', outposts: 'branch', counterpoint: 'task medium cycles chorus',
  fullCrates: 'skill freeParts', headStart: 'skill freeLevels', tallStacks: 'skill production', openingParty: 'skill partyPay', roundNumbers: 'skill doublings', perfectChip: 'skill production', slowBurn: 'skill burn', brightSparks: 'skill overclock', tripleTime: 'skill overclockWork', firstHour: 'skill firstHour', coldAir: 'skill away', freeEnergy: 'skill boosted', greatAnswers: 'skill operations', newPhysics: 'skill operations', twoSteps: 'skill projectLevels',
  busyMinds: 'skill operations', thirdLab: 'skill labs researchTime', deepThought: 'skill operations', warmWelcome: 'skill welcome overclock', smartSpending: 'skill smartOrders', perpetualMotion: 'skill cycles', shoppingList: 'skill orderNow cycles', quickErrands: 'skill orders away', selfMade: 'skill away', stampCard: 'skill stampPay', thirdJob: 'skill taskSlots', handPicked: 'skill chosenPay', regulars: 'skill production', expressJobs: 'skill taskWork', everywhere: 'skill taskPay',
  earlyDawn: 'skill dawn', youngWorlds: 'skill youngLaws', threeWorlds: 'skill worldPlaces', fullSky: 'skill production', thirdLaw: 'skill weakLaw', allWorlds: 'skill laws', goodCompany: 'skill companions', sharedLunch: 'skill alsoTrains', duet: 'skill ownTasks', bothWays: 'skill bothResults', quickLearners: 'skill lessonStep', family: 'skill companions', yourPick: 'skill anyFace lessons', oldFriends: 'skill production', bestFriends: 'skill companions',
  betterRockets: 'skill headStart', tailwind: 'skill climbSpeed', sunnySide: 'skill outpostWork', carePackages: 'skill climbPay', homeTeam: 'skill homeLeaders', growthRings: 'skill production', starCharts: 'skill operations', freeTrade: 'skill cycles taskPay', newHome: 'skill cycles'
}
/** The perks beside the tree. */
const PERK_MEANING: Record<string, string> = {
  perkOperations: 'perk operations', perkCycles: 'perk cycles', perkParts: 'perk production', perkOverclock: 'perk overclock', perkAway: 'perk away', perkResearch: 'perk projects', perkJobs: 'perk taskPay', perkCompanions: 'perk companions', perkOutposts: 'perk climbSpeed', perkUniverses: 'perk laws'
}
/** The same from rule 3 on. The first three do what they always did, in the words of that rule. */
const DESIGNS_MEANING: Record<string, string> = {
  cooler: 'upgrade awaySeconds', capacitor: 'upgrade overclockSeconds', lowPower: 'project supply',
  branch: 'upgrade operations', balancing: 'upgrade core', prefetch: 'upgrade cycles', correction: 'upgrade memory', voltage: 'upgrade overclock', standby: 'upgrade away', hotswap: 'upgrade supply',
  copper: 'design core', refresh: 'design memory', bus: 'design core', trench: 'design overclockLength', carry: 'design core', ground: 'design memory', batch: 'design partPrices', heatsink: 'design overclock',
  dualRail: 'design supply', scheduler: 'design researchTime', sleep: 'design away', paging: 'design memory', dualSocket: 'design operations', process: 'design levels', knowledge: 'design production', grid: 'design supply',
  cluster: 'design core', racks: 'design supply', pool: 'design memory', contract: 'design partPrices', nightShift: 'design away', mesh: 'design production', fabric: 'design production',
  lithography: 'project partPrices', cooling: 'project away', distributed: 'project production'
}
/** From rule 4 on. A skill keeps the effects it has, in their order. */
const SKILLS_MEANING: Record<string, string> = {
  architecture: 'branch', efficiency: 'branch', intelligence: 'branch', automation: 'branch',
  dense: 'skill core', wide: 'skill memory', planes: 'skill supply', masks: 'skill partPrices', twin: 'skill production', scaling: 'skill doublings',
  longBurst: 'skill overclockLength', hotBurst: 'skill overclock', nightMode: 'skill away', recovery: 'skill cycles', deepSleep: 'skill away', redline: 'skill overclock',
  labs: 'skill researchTime', notes: 'skill operations', refinement: 'skill levels', secondLab: 'skill labs', quick: 'skill researchTime', thorough: 'skill projects',
  orders: 'skill orders away', autoclock: 'skill autoOverclock', tuning: 'skill production', rhythm: 'skill autoOverclock', autopilot: 'skill production', teamwork: 'skill production'
}
const STAGES = ['logicGate', 'register', 'adder', 'processor', 'computer', 'workstation', 'server', 'supercomputer', 'dataCenter', 'edgeNetwork', 'computeGrid', 'quantumComputer', 'neuralNetwork', 'artificialIntelligence', 'generalIntelligence', 'superintelligence', 'autonomousFactory', 'planetaryNetwork', 'planetaryComputer', 'orbitalComputer', 'lunarGrid', 'dysonSwarm', 'matrioshkaBrain', 'interstellarNetwork', 'galacticIntelligence', 'blackHoleComputer', 'realitySimulator', 'universeEngine', 'digitalSingularity']
const wrong = (reason: string) => new Problem('illegalAction', { reason })
const repeats = (ids: string[]) => new Set(ids).size !== ids.length
const rising = <T extends number | bigint>(list: T[]) => list.every((x, i) => i === 0 || x > list[i - 1]!)

/** Everything besides parts and stages that has an ID of its own, with what it does. */
function entries(c: Catalog): { id: string; meaning: string }[] {
  if (!isMachines(c) && !isDesigns(c)) return [{ id: c.research.feature, meaning: 'project production' }]
  const skills = isSkills(c) ? [...c.tree.map(b => ({ id: b.branch, meaning: 'branch' })), ...placed(c).map(({ skill: s }) => ({ id: s.item, meaning: ['skill', ...s.effects.map(e => e.raises)].join(' ') })), ...perksOf(c).map(s => ({ id: s.item, meaning: ['perk', ...s.effects.map(e => e.raises)].join(' ') }))] : []
  return [...c.upgrades.map(u => ({ id: u.item, meaning: `upgrade ${u.raises}` })), ...(isDesigns(c) ? c.designs.map(d => ({ id: d.item, meaning: ['design', ...effectsOf(d).map(e => e.raises)].join(' ') })) : []), ...c.research.map(p => ({ id: p.feature, meaning: `project ${p.raises}` })), ...skills, ...(isNetworks(c) ? [...c.tasks.kinds.map(k => ({ id: k.item, meaning: ['task', k.length, k.pays, ...(k.by ? [k.by] : [])].join(' ') })), ...c.challenges.map(x => ({ id: x.item, meaning: 'challenge' })), ...c.breakthroughs.map(b => ({ id: b.item, meaning: ['breakthrough', ...b.effects.map(e => e.raises)].join(' ') })), ...mates(c), ...(c.outposts?.places ?? []).map(p => ({ id: p.item, meaning: 'place' })), ...(c.universes?.laws ?? []).map(l => ({ id: l.item, meaning: `law ${l.raises}` }))] : [])]
}
/** The companions, their pairs and what comes of those. */
const mates = (c: NetworksCatalog) => c.companions ? [...c.companions.kinds.map(k => ({ id: k.item, meaning: ['companion', ...k.effects.map(e => e.raises)].join(' ') })), ...c.companions.pairs.flatMap(p => [{ id: p.item, meaning: ['pair', ...p.companions].join(' ') }, ...p.results.map(r => ({ id: r.item, meaning: ['result', ...r.effects.map(e => e.raises)].join(' ') }))])] : []
/** The skills beside the tree, without a place in it. */
const perksOf = (c: Taught): Learnable[] => isNetworks(c) ? c.perks?.kinds ?? [] : []
/** Every skill with its place in the tree. */
interface Placed { skill: Learnable; branch: string; depth: number; way: number[]; from?: string }
const placed = (c: Taught): Placed[] => c.tree.flatMap((b: Taught['tree'][number]) => b.places.flatMap((place, depth) => place.map(skill => ({ skill, branch: b.branch, depth, way: way(b as Openers, depth), ...('from' in b && b.from ? { from: b.from } : {}) }))))
/** The places on the way to one, counted from 0. Without openers each place opens the next. */
interface Openers { after?: number[]; needs?: number[][] }
function way(b: Openers, depth: number): number[] {
  const up = (i: number) => (b.needs ? b.needs[i] ?? [] : [b.after ? b.after[i] ?? 0 : i]).map(n => n - 1).filter(n => n >= 0 && n < i), out = new Set<number>(), visit = (i: number) => { for (const n of up(i)) if (!out.has(n)) { out.add(n); visit(n) } }
  visit(depth)
  return [...out]
}
/** From rule 5 on a design can get further effects after those it had. */
const means = (now: string, before: string, more: boolean) => now === before || more && before.startsWith('design ') && now.startsWith(`${before} `)
/** Refuses a catalog that breaks a rule the shape alone cannot express. */
// @spec CAT-PUB-002, CAT-PUB-003, CAT-PUB-004, CAT-PUB-007, CAT-PUB-001, CAT-PUB-017, CAT-PUB-031, CAT-PUB-032, CAT-PUB-049
export async function checkCatalog(env: Env, catalog: Catalog, claimed: string) {
  if (digest(canonical(catalog)) !== claimed) throw wrong('digestMismatch')
  const stages = isMachines(catalog) || isDesigns(catalog) ? catalog.stages : catalog.milestones, names = stages.map(s => s.feature), others = entries(catalog)
  const known: Record<string, string> = { ...PERK_MEANING, ...TREE_MEANING, ...INFINITE_MEANING, ...EXPANSION_MEANING, ...AWAKENING_MEANING, ...NETWORKS_MEANING, ...SKILLS_MEANING, ...(isDesigns(catalog) ? { ...MEANING, ...DESIGNS_MEANING } : { ...DESIGNS_MEANING, ...MEANING }) }
  if (others.some(o => STAGES.includes(o.id) || !means(o.meaning, known[o.id] ?? o.meaning, isNetworks(catalog))) || names.some(s => s in known)) throw wrong('reusedId')
  if (repeats([...names, ...others.map(o => o.id), ...(isNetworks(catalog) ? catalog.parts.map(p => p.item) : [])])) throw wrong('repeatedId')
  if (!rising(names.filter(s => STAGES.includes(s)).map(s => STAGES.indexOf(s)))) throw wrong('reusedId')
  if (!rising(stages.map(s => BigInt(s.operations)))) throw wrong('unorderedThresholds')
  if (catalog.boost.cooldown < catalog.boost.duration) throw wrong('shortCooldown')
  if (isMachines(catalog)) checkMachines(catalog, names)
  else if (isDesigns(catalog)) { checkDesigns(catalog, names); if (isSkills(catalog)) checkSkills(catalog, names); if (isNetworks(catalog)) { checkNetworks(catalog, names); checkCompanions(catalog); checkOutposts(catalog); checkUniverses(catalog); checkTree(catalog); checkPerks(catalog); checkDaily(catalog); checkPass(catalog) } }
  else if (catalog.research.feature !== 'parallelism') throw wrong('reusedId') // The only project that rule 1 knows.
  const stored = await env.DB.prepare('select digest from catalog where id = ?').bind(catalog.catalogId).first<{ digest: string }>()
  if (stored && stored.digest !== claimed) throw new Problem('conflict', { reason: 'catalogExists' })
}
// @spec CAT-PUB-008, CAT-PUB-009, CAT-PUB-010, CAT-PUB-011, CAT-PUB-014, CAT-PUB-015
function checkMachines(c: MachinesCatalog, stages: string[]) {
  if (new Set(c.parts.map(p => p.item)).size !== 3 || c.parts.length !== 3) throw wrong('wrongParts')
  const opening = [...c.parts, c.cooler, ...c.upgrades, ...c.research].map(x => x.from)
  if ([...opening, c.planFrom].some(f => f !== undefined && !stages.includes(f))) throw wrong('unknownStage')
  if (c.stages.some(s => s.prices > s.speed)) throw wrong('slowerStage')
  const power = c.parts.find(p => p.item === 'supply')!.from, early = (from: string) => stages.indexOf(from) < stages.indexOf(power!)
  if (!power || c.upgrades.some(u => u.raises === 'supply' && early(u.from)) || c.research.some(p => p.raises === 'efficiency' && early(p.from))) throw wrong('emptyPurchase')
  // The smallest gain is the bonus on one part of a new machine, in thousandths of an Operation. Below 1 it can disappear.
  const rate = (item: string) => c.parts.find(p => p.item === item)!.rate, all = rate('core') + rate('memory')
  const gains = [...c.upgrades.filter(u => u.raises !== 'overclock').map(u => [u.raises, u.bonus] as const), ...c.research.map(p => [p.raises === 'efficiency' ? 'supply' : 'all', p.bonusBps] as const)]
  if (gains.some(([raises, bonus]) => (['core', 'memory', 'supply'].includes(raises) ? rate(raises) : all) * bonus < 10)) throw wrong('emptyPurchase')
}

type Growing = Omit<Effect, 'raises'>
const SECONDS = ['awaySeconds', 'overclockSeconds']
const lowers = (raises: string) => raises === 'partPrices' || raises === 'researchTime'
/** What a design that grows gives at a number owned. */
function grown({ bonus, grows }: Growing, owned: number | bigint) {
  const all = BigInt(owned) / BigInt(grows!.every) * BigInt(bonus)
  return grows!.most !== undefined && all > BigInt(grows!.most) ? BigInt(grows!.most) : all
}
/** The smallest gain is the bonus on one part of a new machine, in thousandths of an Operation, or a second of Overclock. Below 1 it can disappear. */
function gain(c: Built, { raises, bonus }: Effect) {
  const rate = (item: string) => c.parts.find(p => p.item === item)!.rate
  if (raises === 'core' || raises === 'memory' || raises === 'supply' || raises === 'link') return rate(raises) * bonus / 10
  if (raises === 'overclockLength') return c.boost.duration * bonus / 10_000
  return ['production', 'operations', 'cycles', 'away'].includes(raises) ? (rate('core') + rate('memory')) * bonus / 10 : 1
}
// @spec CAT-PUB-016, CAT-PUB-018, CAT-PUB-019, CAT-PUB-020, CAT-PUB-021, CAT-PUB-022, CAT-PUB-028
function checkDesigns(c: Built, stages: string[]) {
  if (new Set<string>(c.parts.map(p => p.item)).size !== (isNetworks(c) ? 4 : 3)) throw wrong('wrongParts')
  const levelled = [...c.upgrades, ...c.research.map(p => ({ ...p, bonus: p.bonusBps }))].map(x => ({ name: x.name, from: x.from as string | undefined, raises: x.raises as string, bonus: x.bonus, limit: x.limit }))
  const designs = c.designs.map(d => ({ name: d.name, from: d.from, needs: d.needs, effects: effectsOf(d) })), all = [...levelled.map(x => ({ ...x, effects: [x] as Effect[] })), ...designs]
  const part = (item: string) => c.parts.find(p => p.item === item)!, opens = (from?: string) => from === undefined ? -1 : stages.indexOf(from)
  if ([...c.parts, ...all].some(x => x.from !== undefined && !stages.includes(x.from)) || !stages.includes(c.planFrom)) throw wrong('unknownStage')
  if (c.stages.some(s => s.prices > s.speed)) throw wrong('slowerStage')
  if (all.some(x => /\p{C}/u.test(x.name))) throw wrong('badName')
  if (c.upgrades.some(u => u.limit > 1000)) throw wrong('tooManyLevels')
  // @spec CAT-PUB-046, CAT-PUB-047
  // Seconds and points off cannot multiply each other.
  const compounding = (c.upgrades as { raises: string; bonus: number; limit: number; compounds?: true }[]).filter(u => u.compounds)
  if (compounding.some(u => !isSkills(c) || SECONDS.includes(u.raises) || lowers(u.raises))) throw wrong('oddLevels')
  // Leaves room for a save that brings a hundred times the bonus of a new machine.
  if (compounding.some(u => 10_000 * (1 + u.bonus / 10_000) ** u.limit > Number.MAX_SAFE_INTEGER / 100)) throw wrong('tooManyLevels')
  if (!rising(c.milestones.map(BigInt))) throw wrong('unorderedMilestones')
  if (c.parts.some(p => BigInt(c.milestones.at(-1)!) > BigInt(p.limit))) throw wrong('unreachableMilestone')

  // Nothing on sale may give nothing.
  const later = c.parts.filter(p => p.item === 'supply' || p.item === 'link').map(p => [p.item, opens(p.from)] as const)
  if (later.some(([, at]) => at < 0) || all.some(x => x.effects.some(e => gain(c, e) < 1) || later.some(([item, at]) => x.effects.every(e => e.raises === item) && opens(x.from) < at))) throw wrong('emptyPurchase')
  if (designs.some(d => repeats(d.effects.map(e => e.raises)))) throw wrong('repeatedEffect')
  for (const d of designs) {
    if (d.needs.some(n => opens(d.from) < opens(part(n.item).from) || BigInt(n.count) > BigInt(part(n.item).limit))) throw wrong('impossibleNeed')
    // The smallest number a player can own at that point. The first level of research counts as one before it is finished.
    for (const e of d.effects) if (e.grows && !grown(e, BigInt(d.needs.find(n => n.item === e.grows!.with)?.count ?? (e.grows.with === 'supply' || e.grows.with === 'link' ? 0 : 1)))) throw wrong('emptyPurchase')
  }
  // Skills of rule 10 can add a level to every upgrade and to every project that has an end.
  const extra = (raises: string) => isNetworks(c) ? placed(c).flatMap(s => s.skill.effects).filter(e => e.raises === raises).reduce((n, e) => n + e.bonus, 0) : 0, free = extra('freeLevels'), further = extra('projectLevels'), last = (x: { limit: number; raises: string }) => x.limit + (c.upgrades.some(u => u === x) ? free : x.limit < 1000 ? further : 0)
  const discounts = [...[...c.upgrades, ...c.research.map(p => ({ raises: p.raises as string, bonus: p.bonusBps, limit: p.limit }))].filter(x => lowers(x.raises)).map(x => x.bonus * last(x)), ...designs.flatMap(d => d.effects).filter(e => lowers(e.raises)).map(e => e.grows ? e.grows.most ?? Infinity : e.bonus)]
  if (discounts.some(points => points >= 9000)) throw wrong('largeDiscount')
}

// @spec CAT-PUB-031, CAT-PUB-033, CAT-PUB-035, CAT-PUB-036, CAT-PUB-037, CAT-PUB-038, CAT-PUB-040, CAT-PUB-041, CAT-PUB-048
function checkSkills(c: Taught, stages: string[]) {
  const steps = c.stages.flatMap(s => [s, ...s.steps].map(({ operations, insights }) => ({ stage: s.feature, operations, insights })))
  if (!rising(steps.map(s => BigInt(s.operations)))) throw wrong('unorderedThresholds')
  const skills = placed(c)
  if ([...c.tree, ...skills.map(s => s.skill)].some(x => /\p{C}/u.test(x.name))) throw wrong('badName')
  const earned = steps.reduce((sum, s) => sum + s.insights, 0), dearest = (places: Learnable[][]) => places.reduce((sum, place) => sum + Math.max(...place.map(s => s.cost)), 0)
  if (c.tree.some(b => dearest(b.places) > earned)) throw wrong('unpayableBranch')
  // Whatever a skill can act on is there once the first Insights are paid.
  const opened = Math.max(stages.indexOf(c.parts.find(p => p.item === 'supply')!.from!), Math.min(...c.research.map(p => stages.indexOf(p.from))))
  if (steps.some(s => s.insights > 0 && stages.indexOf(s.stage) < opened)) throw wrong('earlyInsights')
  for (const { skill, way } of skills) for (const e of skill.effects) {
    // One core and one memory are always there. Research, designs and skills count one ahead, and a deeper skill has others above it.
    if (gain(c, e) < 1 || (e.grows && !TREE_GROWS.includes(e.grows.with) && !grown(e, e.grows.with === 'skills' ? way.length + 1 : 1))) throw wrong('emptyPurchase')
    if (lowers(e.raises) && (e.grows ? e.grows.most ?? Infinity : e.bonus) >= 9000) throw wrong('largeDiscount')
    if (e.raises === 'orders' && (e.bonus < SHORTEST || e.bonus > c.awaySeconds)) throw wrong('badInterval')
    if (e.raises === 'autoOverclock' && (e.bonus < SHORTEST || e.bonus <= c.boost.cooldown || e.bonus / 2 >= c.awaySeconds)) throw wrong('badInterval')
  }
  const slots = skills.flatMap(s => s.skill.effects).filter(e => e.raises === 'labs').reduce((sum, e) => sum + e.bonus, 0)
  if (c.planSkill !== undefined && !skills.some(s => s.skill.item === c.planSkill)) throw wrong('unknownSkill')
  if (slots > (c.ruleVersion < 10 ? 1 : 2) || (slots && !c.research.some(p => p.limit >= 1000))) throw wrong('idleLab')
}
// @spec CAT-PUB-068, CAT-PUB-069, CAT-PUB-051, CAT-PUB-052, CAT-PUB-053, CAT-PUB-054, CAT-PUB-055, CAT-PUB-056, CAT-PUB-057, CAT-PUB-058, CAT-PUB-059, CAT-PUB-060, CAT-PUB-061, CAT-PUB-062, CAT-PUB-050
function checkNetworks(c: NetworksCatalog, stages: string[]) {
  const parts: string[] = c.parts.map(p => p.item), skills = placed(c), { tasks } = c, factor = (all: Effect[], raises: string) => all.filter(e => e.raises === raises).reduce((n, e) => n * BigInt(10_000 + (e.grows?.most ?? e.bonus)), 1n), tens = (all: Effect[], raises: string) => 10_000n ** BigInt(all.filter(e => e.raises === raises).length)
  const steps = c.stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature}.${i + 1}`)), begins = (from?: string) => from === undefined ? -1 : stages.indexOf(from.slice(0, from.lastIndexOf('.')))
  // From rule 6 on a stage changes no price. The app shows the next designs in the order of the list, so the cheaper ones come first.
  if (c.ruleVersion >= 6 && c.stages.some(s => s.prices !== 1)) throw wrong('risingPrices')
  if (c.ruleVersion >= 6 && c.designs.some((d, i) => i > 0 && BigInt(d.baseCost) < BigInt(c.designs[i - 1]!.baseCost))) throw wrong('unorderedDesigns')
  if ([tasks.from, ...c.challenges.map(x => x.from)].some(s => !stages.includes(s)) || c.breakthroughs.some(b => !c.challenges.some(x => x.item === b.from))) throw wrong('unknownStage')
  if (c.breakthroughs.some(b => /\p{C}/u.test(b.name) || b.effects.some(e => e.bonus < 1)) || [...tasks.kinds, ...c.challenges].some(x => /\p{C}/u.test(x.name))) throw wrong('badName')
  if ([...c.designs, ...skills.map(s => s.skill), ...c.breakthroughs].flatMap(x => x.effects as Effect[]).some(e => e.grows && parts.includes(e.grows.with) && e.grows.most === undefined)) throw wrong('unboundedGrowth')
  const only = (all: { effects: readonly Effect[] }[], ...raises: string[]) => all.some(x => x.effects.some(e => raises.includes(e.raises)))
  if (only(c.designs, 'taskSlots', 'autoTasks', 'taskPay', 'taskWork') || only(c.breakthroughs, 'taskSlots', 'autoTasks')) throw wrong('wrongEffect')
  for (const b of c.tree) {
    if (b.from !== undefined && !steps.includes(b.from)) throw wrong('unknownStep')
    const { after } = b, up = after ?? b.places.map((_, i) => i)
    if (c.ruleVersion < 10 && up.length !== b.places.length || c.ruleVersion < 10 && up.some((n, i) => i ? n < 1 || n > i || b.places[n - 1]!.length > 1 : n !== 0)) throw wrong('wrongOpener')
    // Something to act on is there once its stage is.
    const opens = (raises: string) => raises.startsWith('task') || raises === 'autoTasks' ? stages.indexOf(tasks.from) : raises === 'link' ? stages.indexOf(c.parts.find(p => p.item === 'link')!.from!) : -1
    if (b.places[0]!.some(s => s.effects.every(e => opens(e.raises) > begins(b.from)))) throw wrong('emptyPurchase')
  }
  if (skills.some(s => s.skill.effects.every(e => e.raises === 'link') && begins(s.from) < stages.indexOf(c.parts.find(p => p.item === 'link')!.from!))) throw wrong('emptyPurchase')
  if (tasks.lengths.map(l => l.length).join() !== 'short,medium,long' || !rising(tasks.lengths.map(l => l.seconds))) throw wrong('wrongLengths')
  const taught = skills.flatMap(s => s.skill.effects), slots = 1 + taught.filter(e => e.raises === 'taskSlots').reduce((n, e) => n + e.bonus, 0), all = [...taught, ...c.breakthroughs.flatMap(b => b.effects as Effect[]), ...(c.companions?.pairs ?? []).flatMap(p => p.results.flatMap(r => r.effects as Effect[]))]
  if (tasks.lengths.some(l => tasks.kinds.filter(k => k.length === l.length && !k.by && !k.from).length < slots)) throw wrong('idleSlot')
  if (tasks.lengths.some(l => BigInt(l.seconds) * tens(all, 'taskWork') < (c.ruleVersion < 7 ? 300n : c.ruleVersion < 10 ? 200n : 100n) * BigInt(tasks.overclock + taught.filter(e => e.raises === 'overclockWork').reduce((n, e) => n + e.bonus, 0)) * factor(all, 'taskWork'))) throw wrong('shortTask')
  const speed = c.stages.slice(0, stages.indexOf(tasks.from) + 1).reduce((n, s) => n * BigInt(s.speed), 1n), rate = c.parts.filter(p => p.item === 'core' || p.item === 'memory').reduce((n, p) => n + BigInt(p.rate), 0n) * speed
  if (tasks.lengths.some(l => BigInt(l.seconds) * BigInt(l.labBps) < 10_000n || BigInt(l.seconds) * BigInt(l.cyclesBps) * rate < 10_000n)) throw wrong('emptyTask')
  if (tasks.kinds.some(k => k.pays === 'labTime') && !c.research.some(p => p.limit >= 1000)) throw wrong('idleLab')
  if (c.challenges.some((_, i) => c.breakthroughs.filter(b => c.challenges.findIndex(x => x.item === b.from) <= i).length - i < 3)) throw wrong('fewBreakthroughs')
}
const COMPANION_RAISES = ['overclockLabs', 'ownTask', 'refunds', 'companions'], COMPANION_GROWS = ['coolers', 'running', 'newDesigns', 'newSteps']
// @spec CAT-PUB-070, CAT-PUB-072, CAT-PUB-073, CAT-PUB-074, CAT-PUB-075
function checkCompanions(c: NetworksCatalog) {
  const { companions: m, tasks } = c, only = (all: { effects: readonly Effect[] }[], raises: string[], grows: string[]) => all.some(x => x.effects.some(e => raises.includes(e.raises) || grows.includes(e.grows?.with ?? '')))
  // The words of rule 7 mean nothing before it, and with it a list always has companions.
  if (tasks.kinds.some(k => k.from !== undefined && !c.stages.some(s => s.feature === k.from))) throw wrong('unknownStage')
  if (!m !== c.ruleVersion < 7 || tasks.lengths.some(l => !m !== (l.lessons === undefined)) || !m && (tasks.kinds.some(k => k.by || k.from) || only(c.breakthroughs, COMPANION_RAISES, COMPANION_GROWS))) throw wrong('wrongShape')
  if (!m) return
  const steps = c.stages.flatMap(s => [s, ...s.steps].map((x, i) => ({ id: `${s.feature}.${i + 1}`, insights: x.insights }))), at = (id: string) => steps.findIndex(s => s.id === id), arrive = m.kinds.map(k => at(k.from)), results = m.pairs.flatMap(p => p.results)
  if ([...m.kinds, ...results].some(x => /\p{C}/u.test(x.name))) throw wrong('badName')
  if (arrive.includes(-1)) throw wrong('unknownStep')
  if (arrive[0]! < at(`${tasks.from}.1`) || arrive.some((n, i) => i > 0 && n < arrive[i - 1]!)) throw wrong('unorderedCompanions')
  if (only(m.kinds, ['companions'], [])) throw wrong('wrongEffect')
  const effects = [...m.kinds, ...results, ...c.breakthroughs].flatMap(x => x.effects as Effect[])
  if ([...m.kinds, ...results].some(x => repeats(x.effects.map(e => e.raises)))) throw wrong('repeatedEffect')
  // Each of the new ways to grow counts one more, so nothing starts at zero.
  if (effects.some(e => !COMPANION_RAISES.includes(e.raises) && gain(c, e) < 1 || e.grows && COMPANION_GROWS.includes(e.grows.with) && e.grows.every !== 1)) throw wrong('emptyPurchase')
  if (effects.some(e => e.grows && e.grows.most === undefined && ['core', 'memory', 'supply', 'link'].includes(e.grows.with))) throw wrong('unboundedGrowth')
  if (effects.some(e => lowers(e.raises) && (e.grows ? e.grows.most ?? Infinity : e.bonus) >= 9000)) throw wrong('largeDiscount')
  const own = m.kinds.filter(k => k.effects.some(e => e.raises === 'ownTask')).map(k => k.item)
  // From rule 10 on a companion can have more than one job of its own.
  const owners = tasks.kinds.flatMap(k => k.by ?? [])
  if (canonical((c.ruleVersion < 10 ? owners : [...new Set(owners)]).sort()) !== canonical([...own].sort())) throw wrong('wrongOwner')
  const paired = m.pairs.flatMap(p => p.companions)
  if (repeats(paired) || paired.some(id => !m.kinds.some(k => k.item === id))) throw wrong('wrongPair')
  if (m.pairs.reduce((sum, p) => sum + Math.max(...p.results.map(r => r.cost)), 0) > steps.slice(arrive[0]).reduce((sum, s) => sum + s.insights, 0)) throw wrong('unpayablePair')
}
/** What a leader can raise. Its points grow with the stages of its outpost without an end, so nothing that shortens or takes off is among them. */
const LEADER_RAISES = ['core', 'memory', 'supply', 'link', 'production', 'operations', 'cycles', 'away', 'overclock', 'taskPay', 'overclockLabs', 'ownTask', 'refunds']
// @spec CAT-PUB-078, CAT-PUB-079, CAT-PUB-080, CAT-PUB-081, CAT-PUB-082
function checkOutposts(c: NetworksCatalog) {
  const { outposts: o, companions: m } = c, kinds = m?.kinds ?? [], old = c.ruleVersion < 8, raised = (all: { effects: readonly Effect[] }[]) => all.some(x => x.effects.some(e => e.raises === 'outposts'))
  if (!o !== old || kinds.some(k => !k.leads !== old) || old && raised(c.breakthroughs)) throw wrong('wrongShape')
  if (!o) return
  if (raised([...kinds, ...m!.pairs.flatMap(p => p.results)])) throw wrong('wrongEffect')
  const steps = c.stages.flatMap(s => [s, ...s.steps].map((x, i) => ({ id: `${s.feature}.${i + 1}`, insights: x.insights }))), at = (id: string) => steps.findIndex(s => s.id === id), opens = o.places.map(p => at(p.from))
  if (o.places.some(p => /\p{C}/u.test(p.name))) throw wrong('badName')
  if (opens.includes(-1)) throw wrong('unknownStep')
  if ([o.layersFrom, o.overclockFrom].some(f => !c.stages.some(s => s.feature === f))) throw wrong('unknownStage')
  if (opens[0]! < at(kinds[0]!.from) || opens.some((n, i) => i > 0 && n < opens[i - 1]!)) throw wrong('unorderedPlaces')
  if (o.places.some((p, i) => p.cost > steps[opens[i]!]!.insights)) throw wrong('unpayablePlace')
  if (o.places.length > kinds.length) throw wrong('fewLeaders')
  if (o.layer.length !== o.climbs.length + 1 || o.layer.reduce((sum, s) => sum + s, 0) < 86_400) throw wrong('shortLayer')
  if (kinds.some(k => (k.leads as Effect[]).some(e => e.grows || !LEADER_RAISES.includes(e.raises) || e.raises === 'ownTask' && !c.tasks.kinds.some(t => t.by === k.item)))) throw wrong('wrongEffect')
}
// @spec CAT-PUB-084, CAT-PUB-085, CAT-PUB-086, CAT-PUB-087, CAT-PUB-088
function checkUniverses(c: NetworksCatalog) {
  const { universes: u } = c, old = c.ruleVersion < 9
  if (!u !== old || !c.milestonesEvery !== old) throw wrong('wrongShape')
  if (!u) return
  const steps = c.stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature}.${i + 1}`)), opens = u.places.map(p => steps.indexOf(p)), laws = u.laws.map(l => l.from === undefined ? opens[0]! : steps.indexOf(l.from))
  if (u.laws.some(l => /\p{C}/u.test(l.name))) throw wrong('badName')
  if ([...opens, ...laws].includes(-1)) throw wrong('unknownStep')
  if (opens.some((n, i) => i > 0 && n < opens[i - 1]!)) throw wrong('unorderedPlaces')
  if (laws.filter(n => n <= opens[0]!).length < 2) throw wrong('noPair')
  if (![u.first, u.stars].every(l => rising(l.map(zeros))) || !rising(u.shares) || u.shares[0] !== 10_000 || zeros(u.after) < 2n) throw wrong('unorderedAmounts')
  if (Object.values(u.gains).some(g => g < 2) || u.laws.some(l => l.heart <= 10_000)) throw wrong('emptyReward')
}
/** What only a skill of rule 10 can raise, and what only it can grow with. The last three of the first list stand elsewhere too. */
const TREE_RAISES = ['freeParts', 'freeLevels', 'partyPay', 'firstHour', 'burn', 'overclockWork', 'projectLevels', 'orderNow', 'smartOrders', 'welcome', 'stampPay', 'chosenPay', 'alsoTrains', 'ownTasks', 'lessonStep', 'lessons', 'anyFace', 'bothResults', 'headStart', 'climbSpeed', 'outpostWork', 'homeLeaders', 'climbPay', 'dawn', 'youngLaws', 'worldPlaces', 'weakLaw', 'laws', 'boosted', 'companions']
const TREE_GROWS = ['challenges', 'tasks', 'mateLevels', 'posts', 'layers', 'universes'], REPEATED = ['laws', 'boosted', 'companions'], CROWNED = ['production', 'operations', 'cycles', 'away', 'boosted', 'taskPay', 'companions', 'laws'], PERKED = ['operations', 'cycles', 'production', 'overclock', 'away', 'projects', 'taskPay', 'companions', 'climbSpeed', 'laws']
/** The skills that stood in the tree before rule 10. */
const older = (id: string) => [SKILLS_MEANING, NETWORKS_MEANING, INFINITE_MEANING].some(m => m[id]?.startsWith('skill '))
const stepsOf = (c: Taught) => c.stages.flatMap(s => [s, ...s.steps].map((x, i) => ({ id: `${s.feature}.${i + 1}`, insights: x.insights })))
// @spec CAT-PUB-090, CAT-PUB-091, CAT-PUB-092, CAT-PUB-093, CAT-PUB-094, CAT-PUB-095, CAT-PUB-096, CAT-PUB-097, CAT-PUB-098, CAT-PUB-099
function checkTree(c: NetworksCatalog) {
  const all = placed(c), skills = all.map(s => s.skill), old = c.ruleVersion < 10, taught = skills.flatMap(s => s.effects), worded = (e: Effect) => TREE_RAISES.includes(e.raises) && !REPEATED.includes(e.raises) || !!e.grows && TREE_GROWS.includes(e.grows.with)
  const others = [...c.designs, ...c.breakthroughs, ...(c.companions?.kinds ?? []), ...(c.companions?.kinds ?? []).map(k => ({ effects: k.leads ?? [] })), ...(c.companions?.pairs ?? []).flatMap(p => p.results)].flatMap(x => x.effects as Effect[])
  if (others.some(worded) || [...c.upgrades, ...c.research].some(x => TREE_RAISES.includes(x.raises))) throw wrong('wrongEffect')
  const fields = [c.tree.some(b => b.needs), skills.some(s => s.from !== undefined || s.levelBps !== undefined), c.universes?.insights, c.earlierInsights]
  if (old) {
    if (fields.some(Boolean)) throw wrong('wrongShape')
    if (taught.some(e => TREE_RAISES.includes(e.raises) || e.grows && [...TREE_GROWS, 'coolers', 'running'].includes(e.grows.with))) throw wrong('wrongEffect')
    return
  }
  const before = c.earlierInsights
  if (c.tree.some(b => !b.needs || b.after) || !c.universes?.insights || !before) throw wrong('wrongShape')
  if (skills.length > 90) throw wrong('manySkills')
  const steps = stepsOf(c), at = (id: string) => steps.findIndex(s => s.id === id)
  if (before.length !== steps.length) throw wrong('wrongShape')
  for (const b of c.tree) {
    const needs = b.needs!, opens = b.places.map(p => p.map(s => s.from === undefined ? b.from === undefined ? 0 : at(b.from) : at(s.from)))
    if (needs.length !== b.places.length || needs.some((list, i) => i ? !list.length || repeats(list.map(String)) || list.some(n => n < 1 || n > i) : list.length > 0)) throw wrong('wrongOpener')
    if (opens.flat().includes(-1)) throw wrong('unknownStep')
    b.places.forEach((place, i) => place.forEach((skill, k) => {
      const below = needs[i]!.map(n => n - 1), dearest = Math.max(0, ...below.flatMap(n => b.places[n]!.map(s => s.cost)))
      if (opens[i]![k]! < Math.max(0, ...below.map(n => Math.min(...opens[n]!)))) throw wrong('earlySkill')
      if (skill.cost < dearest && !older(skill.item)) throw wrong('cheapSkill')
      const effects: Effect[] = skill.effects, grows = effects.some(e => e.grows)
      if (skill.levelBps !== undefined && (i !== b.places.length - 1 || place.length > 1 || skill.levelBps <= 10_000 || grows || effects.some(e => !CROWNED.includes(e.raises)))) throw wrong('wrongLevels')
      if (place.length > 1 && effects.some(e => worded(e) || REPEATED.includes(e.raises))) throw wrong('wrongEffect')
      // Orders by hand or smarter ones, and a shorter interval, need the skill that brings orders.
      const orders = new Set(way(b, i).flatMap(n => b.places[n]!.flatMap(s => s.effects.map(e => e.raises as string)))).has('orders')
      if (!orders && (effects.some(e => e.raises === 'smartOrders' || e.raises === 'orderNow') || effects.some(e => e.raises === 'orders') && skills.find(s => s.effects.some(e => e.raises === 'orders'))!.item !== skill.item)) throw wrong('wrongEffect')
      // What counts companions or places finds enough of them on the step of the skill.
      for (const { grows: g } of effects) {
        const there = g?.with === 'posts' ? c.outposts?.places : g?.with === 'mateLevels' ? c.companions?.kinds : undefined
        if (there && there.filter(x => at(x.from) <= opens[i]![k]!).length < g!.every) throw wrong('emptyPurchase')
      }
    }))
  }
  const words = taught.filter(e => TREE_RAISES.includes(e.raises) && !REPEATED.includes(e.raises)).map(e => e.raises), sum = (raises: string) => taught.filter(e => e.raises === raises).reduce((n, e) => n + e.bonus, 0)
  if (repeats(words)) throw wrong('repeatedEffect')
  const own = (c.companions?.kinds ?? []).filter(k => k.effects.some(e => e.raises === 'ownTask')).map(k => c.tasks.kinds.filter(t => t.by === k.item).length)
  if (sum('ownTasks') && (!own.length || own.some(n => n < 1 + sum('ownTasks'))) || sum('lessonStep') >= (c.companions?.every ?? 0) || sum('dawn') >= 10_000 || sum('freeParts') > 10_000 || words.includes('stampPay') && sum('stampPay') < 2) throw wrong('badBonus')
  if (taught.some(e => e.grows?.with === 'skills' && e.grows.most === undefined)) throw wrong('unboundedGrowth')
  const first = steps.findIndex(s => s.insights > 0), era = at('neuralNetwork.1')
  if (steps.some((s, i) => i >= first && s.insights < before[i]! || era >= 0 && i > era && s.insights < steps[i - 1]!.insights)) throw wrong('fewerInsights')
}
// @spec CAT-PUB-101, CAT-PUB-102
function checkPerks(c: NetworksCatalog) {
  const skills = placed(c).map(s => s.skill), steps = stepsOf(c).map(s => s.id), kinds = perksOf(c)
  if (skills.some(s => s.most !== undefined)) throw wrong('wrongLevels')
  if (!c.perks) return
  if (c.ruleVersion < 10) throw wrong('wrongShape')
  if (![c.perks.free, ...kinds.map(k => k.from ?? '')].every(id => steps.includes(id))) throw wrong('unknownStep')
  if (kinds.some(k => /\p{C}/u.test(k.name)) || repeats([...skills, ...kinds].map(k => k.name))) throw wrong('badName')
  // Each of the first levels costs more than the one before, in whole Insights.
  const price = (k: Learnable, below: number) => BigInt(k.cost) * BigInt(k.levelBps!) ** BigInt(below) / 10_000n ** BigInt(below)
  if (kinds.some(k => k.levelBps === undefined || k.levelBps <= 10_000 || !rising(Array.from({ length: 10 }, (_, i) => price(k, i))))) throw wrong('wrongLevels')
  if (kinds.some(k => k.effects.some(e => e.grows || e.bonus < 1 || !PERKED.includes(e.raises)))) throw wrong('wrongEffect')
}
/** The most XP that the levels of a season may take for each of its days. Even without Daily, and after the ending, every kind of player earns more. */
const DAILY_XP = 300
/** The levels of a season. Under rule 12 whoever finishes four of five goals reaches the last one. */
// @spec CAT-PUB-107, CAT-PUB-110
function checkPass(c: NetworksCatalog) {
  const p = c.pass
  if (!p !== c.ruleVersion < 12) throw wrong('wrongShape')
  if (!p) return
  if (repeats(p.seasons.map(x => x.item)) || repeats(p.tracks.map(t => t.item))) throw wrong('repeatedId')
  if (p.seasons.some(x => /\p{C}/u.test(x.name)) || repeats(p.seasons.map(x => x.name))) throw wrong('badName')
  if (p.seasons.some(x => !p.tracks.some(t => t.item === x.track))) throw wrong('unknownTrack')
  if (p.tracks.some(t => t.extra.free.medal || t.levels.filter(l => l.free.medal).length > 1)) throw wrong('wrongMedal')
  if (p.seasons.some(x => contrast(x.color, SHADE) < 4.5 || contrast(x.light, PANEL) < 7)) throw wrong('dimColor')
  const levels = p.tracks.flatMap(t => [...t.levels, t.extra]), earns = c.ruleVersion > 12
  if (earns !== (p.from !== undefined) || earns !== (p.gains !== undefined) || levels.some(l => earns !== (l.xp !== undefined) || !earns && l.goals === undefined) || p.tracks.some(t => t.levels.some(l => (l.goals === undefined) !== (t.extra.goals === undefined)))) throw wrong('wrongShape')
  const total = (of: 'goals' | 'xp', t: typeof p.tracks[number]) => t.levels.reduce((sum, l) => sum + l[of]!, 0)
  if (p.tracks.some(t => earns ? total('xp', t) > DAILY_XP * 7 * t.weeks : 5 * total('goals', t) > 4 * 7 * t.weeks * c.daily!.goals)) throw wrong('longSeason')
  if (!p.gains) return
  const steps = stepsOf(c).map(s => s.id), at = (id: string) => steps.indexOf(id), { gains } = p
  if (repeats(gains.map(g => g.item))) throw wrong('repeatedId')
  if (gains.some(g => /\p{C}/u.test(g.name)) || repeats(gains.map(g => g.name))) throw wrong('badName')
  if (![p.from!, ...gains.flatMap(g => [...g.amounts.map(a => a.from), g.until ?? p.from!])].every(id => steps.includes(id))) throw wrong('unknownStep')
  if (gains.some(g => !g.amounts.length || g.amounts.some((a, i) => i > 0 && at(a.from) <= at(g.amounts[i - 1]!.from)) || g.until !== undefined && at(g.until) <= at(g.amounts[0]!.from))) throw wrong('wrongGain')
  // The levels open before the calendar of the season does.
  if (at(p.from!) > at(c.daily!.from)) throw wrong('lateSeason')
}
/** The dark text on a season's color and the panel below its light text, as the app draws them. */
const SHADE = '090818', PANEL = '211d36'
/** How well two colors can be told apart, from 1 to 21, as WCAG measures it. */
function contrast(a: string, b: string) {
  const light = (hex: string) => [0.2126, 0.7152, 0.0722].reduce((sum, share, i) => { const v = parseInt(hex.slice(2 * i, 2 * i + 2), 16) / 255; return sum + share * (v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4) }, 0)
  const [x, y] = [light(a), light(b)]
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}
/** The goals of each day and the prizes of each week. */
// @spec CAT-PUB-104, CAT-PUB-105
function checkDaily(c: NetworksCatalog) {
  const d = c.daily
  if (!d !== c.ruleVersion < 11) throw wrong('wrongShape')
  if (!d) return
  const steps = stepsOf(c).map(s => s.id), at = (id: string) => steps.indexOf(id), climbs = (all: number[]) => all.every((n, i) => i === 0 || n > all[i - 1]!)
  if (repeats(d.kinds.map(k => k.item))) throw wrong('repeatedId')
  if (d.kinds.some(k => /\p{C}/u.test(k.name)) || repeats(d.kinds.map(k => k.name))) throw wrong('badName')
  if (![d.from, ...d.kinds.flatMap(k => [...k.amounts.map(a => a.from), k.until ?? d.from])].every(id => steps.includes(id))) throw wrong('unknownStep')
  if (d.kinds.some(k => { const timed = k.item === 'spend' || k.item === 'operations'; return k.amounts.some(a => (a.seconds !== undefined) !== timed) || !climbs(k.amounts.map(a => at(a.from))) || k.until !== undefined && at(k.until) <= at(k.amounts[0]!.from) })) throw wrong('wrongGoal')
  // A swap needs a sixth kind beside the five of the day, whatever the machine has reached.
  const offered = (step: number) => d.kinds.filter(k => at(k.amounts[0]!.from) <= step && (k.until === undefined || step < at(k.until))).length
  if (d.goals !== 5 || steps.some((_, i) => i >= at(d.from) && offered(i) <= d.goals)) throw wrong('fewGoals')
  const falls = (all: (number | undefined)[]) => { const worth = all.filter(n => n !== undefined); return worth.some((n, i) => i > 0 && n < worth[i - 1]!) }
  if (!climbs(d.prizes.map(p => p.at)) || d.prizes.some(p => p.at > 6 * d.goals || (p.seconds === undefined) === (p.steps === undefined)) || falls(d.prizes.map(p => p.seconds)) || falls(d.prizes.map(p => p.steps))) throw wrong('wrongPrize')
}
const zeros = ([n, z]: Zeros) => BigInt(n) * 10n ** BigInt(z)
/** Whether a line, a mark or a heart that a save holds would mean something else or be worth less, or a law, a place or a doubling come later. */
// @spec CAT-PUB-089
function darkens(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.universes : undefined, b = to.universes, steps = to.stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature}.${i + 1}`)), later = (was: string, now: string) => steps.indexOf(now) > steps.indexOf(was)
  if (!a) return false
  return !b || !to.milestonesEvery || to.milestonesEvery > (from as NetworksCatalog).milestonesEvery! || b.places.length < a.places.length || a.places.some((p, i) => later(p, b.places[i]!))
    || a.laws.some((l, i) => { const now = b.laws[i]!; return now.item !== l.item || now.raises !== l.raises || now.bonus < l.bonus || now.heart < l.heart || later(l.from ?? a.places[0]!, now.from ?? b.places[0]!) })
}
/** Whether an outpost or a leader would be worth less, or open or climb later. `lacks` finds what is gone. */
// @spec CAT-PUB-083
function abandons(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.outposts : undefined, b = to.outposts, at = (stage: string) => to.stages.findIndex(s => s.feature === stage), longer = (was: number[], now: number[]) => was.length !== now.length || was.some((s, i) => now[i]! > s)
  if (!a) return false
  return !b || a.places.some(p => b.places.find(x => x.item === p.item)!.from !== p.from) || longer(a.climbs, b.climbs) || longer(a.layer, b.layer) || b.pushBps < a.pushBps || at(b.layersFrom) > at(a.layersFrom) || at(b.overclockFrom) > at(a.overclockFrom)
    || (from as NetworksCatalog).companions!.kinds.some(k => { const now = to.companions!.kinds.find(x => x.item === k.item)!.leads!; return k.leads!.some((e, i) => now[i]?.raises !== e.raises || now[i]!.bonus < e.bonus) })
}
/** Whether the tree would give less than before: fewer Insights for what is reached, a skill later or behind another one, or a crown that is dearer or weaker. */
// @spec CAT-PUB-100
function prunes(from: Machines, to: NetworksCatalog) {
  if (!isNetworks(from)) return false
  const was = stepsOf(from), now = stepsOf(to), next = new Map(placed(to).map(p => [p.skill.item, p.skill])), at = (id?: string) => id === undefined ? -1 : now.findIndex(s => s.id === id)
  // A skill that somebody has cannot turn into one with levels.
  if (placed(from).some(({ skill: s }) => { const n = next.get(s.item)!; return (s.levelBps === undefined) !== (n.levelBps === undefined) })) return true
  // What a save got for its steps before rule 10 is known from this list alone.
  if (from.ruleVersion < 10) return to.ruleVersion >= 10 && was.some((s, i) => to.earlierInsights![i] !== s.insights)
  const a = from.universes!.insights!, b = to.universes!.insights!
  return canonical(to.earlierInsights!.slice(0, was.length)) !== canonical(from.earlierInsights!) || was.some((s, i) => now[i]!.insights < s.insights) || b.each < a.each || b.full < a.full
    || from.tree.some(branch => { const mine = to.tree.find(x => x.branch === branch.branch)!; return at(mine.from) > at(branch.from) || branch.needs!.some((list, i) => mine.needs![i]!.some(n => !list.includes(n))) })
    || placed(from).some(({ skill: s }) => { const n = next.get(s.item)!; return at(n.from) > at(s.from) || s.levelBps !== undefined && (n.levelBps! > s.levelBps || n.cost > s.cost || s.effects.some((e, i) => n.effects[i]!.bonus < e.bonus)) })
}
/** Whether perks would end sooner, open later, cost more or give less. `lacks` finds what is gone. */
// @spec CAT-PUB-103
function trims(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.perks : undefined, b = to.perks, steps = stepsOf(to).map(s => s.id), later = (now: string, was: string) => steps.indexOf(now) > steps.indexOf(was)
  if (!a) return false
  return !b || b.each < a.each || later(b.free, a.free) || a.kinds.some(k => {
    const n = b.kinds.find(x => x.item === k.item)!
    return n.cost > k.cost || n.levelBps! > k.levelBps! || (n.most ?? Infinity) < (k.most ?? Infinity) || later(n.from!, k.from!) || k.effects.some((e, i) => n.effects[i]!.bonus < e.bonus)
  })
}
/** Whether a season is gone or changed, or a reward of it is worth less. Somebody may be in the middle of any of them. New ones, their order, names and colors are free. */
// @spec CAT-PUB-108
function shortens(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.pass : undefined, b = to.pass
  if (!a) return false
  const less = (now: PassReward, was: PassReward) => now.medal !== was.medal || (now.seconds === undefined) !== (was.seconds === undefined) || (now.seconds ?? now.steps ?? 0) < (was.seconds ?? was.steps ?? 0)
  const trackOf = (p: PassRules, item: string) => p.tracks.find(t => t.item === p.seasons.find(x => x.item === item)?.track)
  // What gives XP may come sooner and give more. A kind may also be new. What a level takes stays, also the goals, which say how a save of rule 12 moves.
  const steps = stepsOf(to).map(s => s.id), later = (now: string, was: string) => steps.indexOf(now) > steps.indexOf(was)
  const slower = b?.from !== undefined && a.from !== undefined && (later(b.from, a.from) || a.gains!.some(g => {
    const now = b.gains!.find(x => x.item === g.item), asked = (x: typeof g, step: number) => x.amounts.filter(m => steps.indexOf(m.from) <= step).at(-1)?.count
    return !now || now.xp < g.xp || now.until !== undefined && (g.until === undefined || later(g.until, now.until)) || steps.some((_, i) => { const old = asked(g, i); return old !== undefined && !(asked(now, i)! <= old) })
  }))
  return !b || slower || a.seasons.some(({ item }) => {
    const was = trackOf(a, item)!, now = trackOf(b, item)
    return !now || now.weeks !== was.weeks || now.levels.length !== was.levels.length || was.levels.some((l, i) => now.levels[i]!.goals !== l.goals || less(now.levels[i]!.free, l.free)) || now.extra.goals !== was.extra.goals || [...was.levels, was.extra].some((l, i) => l.xp !== undefined && [...now.levels, now.extra][i]!.xp !== l.xp) || less(now.extra.free, was.extra.free)
  })
}
/** Whether goals would get longer, pay less or open later, or a prize of the week be gone or worth less. */
// @spec CAT-PUB-106
function stints(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.daily : undefined, b = to.daily, steps = stepsOf(to).map(s => s.id), at = (id: string) => steps.indexOf(id)
  if (!a) return false
  type Kind = typeof a.kinds[number]
  const asked = (k: Kind, step: number) => { const now = k.amounts.filter(x => at(x.from) <= step).at(-1); return now?.count ?? now?.seconds }
  return !b || at(b.from) > at(a.from) || b.pays < a.pays || a.prizes.some(p => { const now = b.prizes.find(x => x.at === p.at); return !now || (now.seconds ?? 0) < (p.seconds ?? 0) || (now.steps ?? 0) < (p.steps ?? 0) })
    || a.kinds.some(k => { const now = b.kinds.find(x => x.item === k.item); return !now || steps.some((_, i) => { const was = asked(k, i); return was !== undefined && (asked(now, i) ?? Infinity) > was }) })
}
/** The shortest time away, in seconds, after which a machine acts by itself again. It bounds the work for one absence. */
const SHORTEST = 1800

type Machines = MachinesCatalog | Built
/** Whether a save that moves between two catalogs could lose something it owns or become slower. Rule 1 saves have nothing of the kind. */
export function setsBack(from: Catalog, to: Machines): boolean {
  if (isDesigns(to)) return !(isMachines(from) || isDesigns(from)) ? false : slower(from, to) || lacks(from, to) || (isDesigns(from) && weaker(from, to)) || (isSkills(to) && misplaces(from, to)) || (isNetworks(to) && (shrinks(from, to) || estranges(from, to) || abandons(from, to) || darkens(from, to) || prunes(from, to) || trims(from, to) || stints(from, to) || shortens(from, to)))
  return isMachines(from) && (slower(from, to) || to.cooler.seconds < from.cooler.seconds || missing([...from.upgrades.map(u => u.item), ...from.research.map(p => p.feature), ...from.stages.map(s => s.feature)], to))
}
/** Parts, the allowance and Overclock are not banked, so their numbers may not fall. */
// @spec CAT-PUB-012, CAT-PUB-023
function slower(from: Machines, to: Machines) {
  const fell = (pick: (c: Machines) => number) => pick(to) < pick(from)
  return fell(c => c.awaySeconds) || (isDesigns(to) && fell(c => c.boost.duration)) || fell(c => c.boost.opsFactor) || fell(c => c.boost.cyclesFactor) || from.parts.some(p => fell(c => c.parts.find(q => q.item === p.item)!.rate))
}
// @spec CAT-PUB-013
const missing = (ids: string[], to: Machines) => { const kept = new Set([...entries(to).map(e => e.id), ...to.stages.map(s => s.feature)]); return ids.some(id => !kept.has(id)) }
/** What rule 2 called differently. */
const RENAMED: Record<string, string> = { 'upgrade overclock': 'upgrade overclockSeconds', 'project efficiency': 'project supply' }
/** Whether something is gone or means something else. A save keeps a bare number, whose meaning comes from the catalog. */
// @spec CAT-PUB-026, CAT-PUB-029
function lacks(from: Machines, to: Built) {
  const now = new Map(entries(to).map(e => [e.id, e.meaning])), before = isMachines(from) ? [...entries(from).map(e => ({ ...e, meaning: RENAMED[e.meaning] ?? e.meaning })), { id: 'cooler', meaning: DESIGNS_MEANING.cooler! }] : entries(from)
  return missing(from.stages.map(s => s.feature), to) || before.some(e => !means(now.get(e.id) ?? '', e.meaning, isNetworks(to)))
}
/** What depends on the number owned, or could together reach a whole price. Both catalogs have the same entries here. */
// @spec CAT-PUB-024, CAT-PUB-025, CAT-PUB-029, CAT-PUB-030, CAT-PUB-064, CAT-PUB-066
function weaker(from: Built, to: Built) {
  if (from.milestones.some((m, i) => isNetworks(to) ? !to.milestones.includes(String(m)) : !(BigInt(to.milestones[i] ?? 10 ** 15) <= BigInt(m)))) return true
  if ((from.upgrades as { item: string; raises: string; bonus: number }[]).some(u => lowers(u.raises) && to.upgrades.find(v => v.item === u.item)!.bonus < u.bonus)) return true
  if ((from.research as { feature: string; raises: string; bonusBps: number }[]).some(p => lowers(p.raises) && to.research.find(q => q.feature === p.feature)!.bonusBps < p.bonusBps)) return true
  return (from.designs as Built['designs'][number][]).some(old => { const next = effectsOf((to.designs as Built['designs'][number][]).find(d => d.item === old.item)!); return effectsOf(old).some((e, i) => growsLess(e, next[i]!)) })
}
/** Whether something that grows would do so differently, or give less at any number owned. */
function growsLess(old: Growing, next: Growing) {
  const a = old.grows, b = next.grows
  if (!a || !b) return a !== b
  if (a.with !== b.with || (b.most !== undefined && b.most < (a.most ?? Infinity))) return true
  // Only the steps of the old one can show a loss, up to its highest value or until both patterns repeat.
  const steps = Math.min(b.every, a.most === undefined ? Infinity : Math.ceil(a.most / old.bonus))
  if (steps > 100_000) return true // Too many to look at. No sensible catalog needs them.
  return Array.from({ length: steps }, (_, i) => (i + 1) * a.every).some(owned => grown(next, owned) < grown(old, owned))
}
/** Whether steps or skills would stand elsewhere, or the goals that rule 3 saves were heading for are not the true ones. `lacks` finds what is gone. */
// @spec CAT-PUB-042, CAT-PUB-043, CAT-PUB-044, CAT-PUB-045, CAT-PUB-065
function misplaces(from: Machines, to: Taught) {
  if (isMachines(from)) return false // It moves through rule 3, whose goals are compared below.
  if (!isSkills(from)) return canonical(from.stages.map(({ feature, operations }) => ({ feature, operations }))) !== canonical(to.earlierGoals)
  // A save holds only how many steps it has reached, so new ones may follow the old list and never come between.
  const ids = (c: Taught) => c.stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature} ${i}`)), later = ids(to)
  if (ids(from).some((id, i) => later[i] !== id)) return true
  // What grows with skills never counted more than one from each place.
  const now = new Map(placed(to).map(p => [p.skill.item, p])), places = from.tree.reduce((n, b) => n + b.places.length, 0), reached = (e: Effect): Effect => e.grows?.with === 'skills' && e.grows.most === undefined ? { ...e, grows: { ...e.grows, most: Math.floor(places / e.grows.every) * e.bonus } } : e
  return placed(from).some(({ skill, branch, depth, way }) => {
    const next = now.get(skill.item)!
    return next.branch !== branch || next.depth !== depth || next.way.some(i => !way.includes(i)) || skill.effects.some((e, i) => growsLess(reached(e), next.skill.effects[i]!))
  })
}
/** Whether a stage would give fewer seconds away than before. */
// @spec CAT-PUB-063
const shrinks = (from: Machines, to: NetworksCatalog) => isNetworks(from) && from.stages.some(s => (to.stages.find(x => x.feature === s.feature)?.awaySeconds ?? 0) < (s.awaySeconds ?? 0))
/** Whether a companion would come with another step, pairs or their results would do something else, or lessons would be worth less. `lacks` finds what is gone. */
// @spec CAT-PUB-076, CAT-PUB-077
function estranges(from: Machines, to: NetworksCatalog) {
  const a = isNetworks(from) ? from.companions : undefined, b = to.companions, opens = (c: NetworksCatalog, item: string) => { const kind = c.tasks.kinds.find(k => k.item === item)!; return to.stages.findIndex(s => s.feature === (kind.from ?? c.tasks.from)) }
  if (isNetworks(from) && from.tasks.kinds.some(k => opens(to, k.item) > opens(from, k.item))) return true
  if (!a) return false
  if (!b || b.every > a.every || b.levelBps < a.levelBps) return true
  const shape = (all: readonly Effect[]) => canonical(all.map(e => [e.raises, e.grows?.with ?? '']))
  return a.kinds.some(k => {
    const now = b.kinds.find(x => x.item === k.item)!
    return now.from !== k.from || shape(now.effects) !== shape(k.effects) || k.effects.some((e, i) => { const n = now.effects[i]!; return n.bonus < e.bonus || !!e.grows && growsLess(e, n) })
  }) || a.pairs.some(p => { const now = b.pairs.find(x => x.item === p.item)!; return p.results.some(r => { const n = now.results.find(x => x.item === r.item); return !n || shape(n.effects) !== shape(r.effects) }) })
}
/** Whether a research plan may go on under other rules without new consent: every project costs the same, or prices stop rising with the stages, after which none costs more of the balance than before. */
// @spec CAT-MIG-024, CAT-MIG-033
export function keepsPlan(from: Catalog, to: Catalog, order: string[]): boolean {
  if (isSkills(from) && from.ruleVersion < 6 && to.ruleVersion >= 6) return true
  const prices = (c: Catalog) => isSkills(c) ? JSON.stringify(c.research.filter(p => to.ruleVersion < 5 || order.includes(p.feature)).map(p => [p.feature, p.baseCost, p.costPower, p.limit]).sort()) : undefined
  return prices(from) !== undefined && prices(from) === prices(to)
}
