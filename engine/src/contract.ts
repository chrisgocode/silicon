/**
 * Simulation 1. The only surface a host may use, whatever language the engine is written in.
 * Every call takes and returns RFC 8785 canonical JSON as UTF-8 bytes.
 * See docs/intent/economy/economy-design.md.
 */
export interface Engine {
  describe(): Uint8Array
  evaluate(input: Uint8Array): Uint8Array
  quote(input: Uint8Array): Uint8Array
}

export type Amount = string
export interface Unlock { feature: string; source: string; catalogId: string; tick: number }
export interface State {
  stateVersion: number; tick: number; cycles: Amount; operations: Amount
  cyclesRemainder: number; opsRemainder: number; cores: number; memory: number
  away?: { used: number; allowance: number }
  cooldownUntil: number
  boost?: { startId: string; endTick: number; cyclesFactor: number; opsFactor: number }
  researchLevel: number; researchBonusBps: number
  job?: { startId: string; level: number; dueTick: number; paid: Amount; bonusBps: number }
  repeatCeiling?: Amount
  unlocks: Unlock[]
}
export interface Catalog {
  catalogId: string; ruleVersion: number; stateVersion: number; minimumBuild: number
  startCycles: Amount; coreRate: number; memoryRate: number; coreBase: Amount; memoryBase: Amount
  maxLevel: number; awaySeconds: number
  boost: { duration: number; cooldown: number; cyclesFactor: number; opsFactor: number }
  research: { feature: string; unlock: Amount; baseCost: Amount; seconds: number; limit: number; bonusBps: number }
  milestones: { feature: string; operations: Amount }[]
}
export type Action =
  | { kind: 'buy'; item: 'core' | 'memory'; quotedCost: Amount }
  | { kind: 'overclock' }
  | { kind: 'startResearch'; item: 'parallelism'; quotedCost: Amount }
  | { kind: 'repeatOn'; ceiling: Amount }
  | { kind: 'repeatOff' }
export interface Event {
  eventId: string; deltaSeconds: number; activity: 'active' | 'away'
  action: Action | { kind: 'wait' }
}
export interface EvaluateInput {
  context: { mode: 'solo' | 'season' | 'benchmark'; initialTick: number; targetTick: number; eventAllowance: number }
  catalog: Catalog
  /** Leave out to create a new machine from the catalog. */
  state?: State
  events: Event[]
  /** Opaque value from an earlier yield, returned unchanged. */
  continuation?: unknown
}
/** A quote asks for the price, so it carries none. */
export type Proposal = { kind: 'buy'; item: 'core' | 'memory' } | { kind: 'overclock' } | { kind: 'startResearch'; item: 'parallelism' }
export interface QuoteInput { catalog: Catalog; state: State; action: Proposal }
export interface Effect {
  sourceId: string
  kind: 'purchase' | 'jobStarted' | 'jobFinished' | 'boostStarted' | 'boostEnded' | 'unlock'
  targetId: string; tick: number
  /** Position among all effects of this evaluation, from 0. */
  ordinal: number
  cyclesDelta?: string; level?: number
}
export type Reason = 'locked' | 'maxLevel' | 'slotBusy' | 'cooling' | 'priceChanged' | 'insufficientCycles'
export type Cause = 'versionMismatch' | 'malformed' | 'numericLimit' | 'invalidState' | 'exhaustedMemory'
export type EvaluateResult =
  | { result: 'complete'; state: State; effects: Effect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: Effect[] }
  | { result: 'reject'; index: number; reason: Reason }
  | { result: 'fault'; cause: Cause }
export type QuoteResult =
  | { allowed: true; price: Amount; rates: { operationsMilli: Amount; cyclesMilli: Amount }; limiting: ('core' | 'memory')[] }
  | { allowed: false; reason: Reason }
  | { result: 'fault'; cause: Cause }
export interface Description {
  abiMajor: number; engineBuild: string; stateVersions: number[]; ruleVersions: number[]; features: string[]
  limits: { inputBytes: number; outputBytes: number }
}

// Rule version 2, the Machines era. Same calls, other shapes. See "Machines rules" in the economy design.
export type Part = 'core' | 'memory' | 'supply'
export interface MachinesCatalog {
  catalogId: string; ruleVersion: number; stateVersion: number; minimumBuild: number; startCycles: Amount; awaySeconds: number
  /** `duration` is the length without upgrades. */
  boost: { duration: number; cooldown: number; cyclesFactor: number; opsFactor: number }
  /** `from` names the stage that opens an entry. A part without one is there from the start. */
  parts: { item: Part; baseCost: Amount; rate: number; limit: number; from?: string }[]
  cooler: { baseCost: Amount; seconds: number; limit: number; from: string }
  upgrades: { item: string; raises: Part | 'operations' | 'cycles' | 'overclock'; from: string; baseCost: Amount; costPower: number; bonus: number; limit: number }[]
  research: { feature: string; raises: 'production' | 'efficiency'; from: string; baseCost: Amount; costPower: number; seconds: number; bonusBps: number; limit: number }[]
  planFrom: string
  stages: { feature: string; operations: Amount; speed: number; prices: number }[]
}
export interface MachinesState {
  stateVersion: number; tick: number; cycles: Amount; operations: Amount; cyclesRemainder: number; opsRemainder: number
  speed: Amount; priceLevel: Amount
  cores: number; memory: number; supplies: number; coolers: number
  upgrades: { item: string; level: number; bonus: number }[]
  away?: { used: number; allowance: number }
  cooldownUntil: number
  boost?: { startId: string; endTick: number; cyclesFactor: number; opsFactor: number }
  research: { feature: string; level: number; bonusBps: number }[]
  job?: { startId: string; feature: string; level: number; dueTick: number; paid: Amount; bonusBps: number }
  plan?: { order: string[]; ceiling: Amount }
  unlocks: Unlock[]
}
export type MachinesAction =
  | { kind: 'buy'; item: string; levels: number; quotedCost: Amount }
  | { kind: 'overclock' }
  | { kind: 'startResearch'; item: string; quotedCost: Amount }
  | { kind: 'planOn'; order: string[]; ceiling: Amount }
  | { kind: 'planOff' }
export interface MachinesEvent { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: MachinesAction | { kind: 'wait' } }
export type MachinesProposal = { kind: 'buy'; item: string; levels: number } | { kind: 'overclock' } | { kind: 'startResearch'; item: string }
export interface MachinesEffect extends Omit<Effect, 'kind'> { kind: Effect['kind'] | 'grant' | 'advance' }
export type MachinesResult =
  | { result: 'complete'; state: MachinesState; effects: MachinesEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: MachinesEffect[] }
  | { result: 'reject'; index: number; reason: Reason }
  | { result: 'fault'; cause: Cause }
/** `shares` says how much of production each part makes, in basis points rounded down. */
export interface Output { rates: { operationsMilli: Amount; cyclesMilli: Amount }; shares: { item: Part; bps: number }[] }
export type MachinesQuote =
  /** `present` is the machine before the action. `most` is the largest number of levels the balance pays for, given for a purchase only. */
  | ({ allowed: true; price: Amount; present: Output; most?: number } & Output)
  | { allowed: false; reason: Reason }
  | { result: 'fault'; cause: Cause }

// Rule version 3, designs. Same calls and actions as rule 2, other shapes. See "Designs rules" in the economy design.
/** What an entry raises. Its bonus is in seconds for awaySeconds and overclockSeconds, in points taken off for partPrices and researchTime, and in points for everything else. */
export type Raises = Part | 'production' | 'operations' | 'cycles' | 'away' | 'awaySeconds' | 'overclock' | 'overclockSeconds' | 'overclockLength' | 'partPrices' | 'researchTime' | 'levels'
export interface DesignsCatalog extends Omit<MachinesCatalog, 'cooler' | 'upgrades' | 'research'> {
  /** The numbers at which a part doubles. */
  milestones: number[]
  /** `growth` is in tenths: 20 doubles the price with every level. */
  upgrades: { item: string; name: string; raises: Raises; from: string; baseCost: Amount; growth: number; bonus: number; limit: number }[]
  /** A design that grows gives its bonus for every full `every`, up to `most` if there is one. */
  designs: { item: string; name: string; raises: Raises; from?: string; needs: { item: Part; count: number }[]; baseCost: Amount; bonus: number; grows?: { with: Part | 'research'; every: number; most?: number } }[]
  research: { feature: string; name: string; raises: Raises; from: string; baseCost: Amount; costPower: number; seconds: number; bonusBps: number; limit: number }[]
}
/** Coolers are an upgrade here. A running Overclock keeps its factors in basis points. */
export interface DesignsState extends Omit<MachinesState, 'coolers' | 'boost'> {
  designs: { item: string; bonus: number }[]
  boost?: { startId: string; endTick: number; cyclesBps: number; opsBps: number }
}
export type DesignsResult =
  | { result: 'complete'; state: DesignsState; effects: MachinesEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: MachinesEffect[] }
  | { result: 'reject'; index: number; reason: Reason }
  | { result: 'fault'; cause: Cause }
export interface DesignsOutput extends Output {
  /** The next paid time away, without Overclock. */
  away: { rates: Output['rates']; seconds: number }
  /** What a start would give. */
  overclock: { seconds: number; cyclesBps: number; opsBps: number }
  /** What is left of part prices and of research time, in millionths rounded down. */
  partPrices: number; researchTime: number
  /** The bonus of every design of the catalog that grows, owned or not. */
  growing: { item: string; bonus: number }[]
}
export type DesignsQuote =
  /** `most` is given for a purchase, `seconds` for a project. */
  | ({ allowed: true; price: Amount; present: DesignsOutput; most?: number; seconds?: number } & DesignsOutput)
  | { allowed: false; reason: Reason }
  | { result: 'fault'; cause: Cause }

// Rule version 4, skills. Same calls, three more actions, other shapes. See "Skills rules" in the economy design.
/** What a skill raises. Its bonus is in seconds for orders and autoOverclock and a number of slots for labs. */
export type SkillRaises = Raises | 'doublings' | 'projects' | 'labs' | 'orders' | 'autoOverclock'
export interface SkillEffect { raises: SkillRaises; bonus: number; grows?: { with: Part | 'research' | 'designs' | 'skills'; every: number; most?: number } }
export interface Skill { item: string; name: string; cost: number; effects: SkillEffect[] }
export interface SkillBranch {
  branch: string; name: string
  /** From top to bottom. A place with two skills is a choice between them. */
  places: Skill[][]
}
export interface SkillsCatalog extends Omit<DesignsCatalog, 'stages' | 'upgrades'> {
  /** The levels of an upgrade that `compounds` multiply each other. Those of the others add up, and the field is left out. */
  upgrades: (DesignsCatalog['upgrades'][number] & { compounds?: true })[]
  /** `insights` is what reaching the stage pays, which is its first step. `steps` are the further ones. */
  stages: { feature: string; operations: Amount; speed: number; prices: number; insights: number; steps: { operations: Amount; insights: number }[] }[]
  tree: SkillBranch[]
  /** The skill that opens research plans. Left out if every player has them. */
  planSkill?: string
  /** The thresholds of rule 3, for saves that enter from there. */
  earlierGoals: { feature: string; operations: Amount }[]
}
export interface OrderSettings { parts: boolean; upgrades: boolean; designs: boolean; reserveBps: number }
export interface SkillsState extends Omit<DesignsState, 'job'> {
  /** In the order in which they started. */
  jobs: NonNullable<DesignsState['job']>[]
  /** How many steps were reached, counted through all stages. */
  steps: number
  /** All Insights earned so far. What can be spent is this less the cost of every learned skill. */
  insights: number
  skills: { item: string; cost: number; bonuses: number[] }[]
  rebuild: boolean
  orders: OrderSettings
  /** The next stage and its threshold, or the last stage once every stage is reached. */
  goal: { feature: string; operations: Amount }
}
export type SkillsAction = MachinesAction
  | { kind: 'learn'; item: string; quotedInsights: number }
  | { kind: 'rebuild'; skills: string[]; quotedInsights: number }
  | { kind: 'setOrders'; orders: OrderSettings }
export interface SkillsEvent { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: SkillsAction | { kind: 'wait' } }
export type SkillsProposal = MachinesProposal | { kind: 'learn'; item: string } | { kind: 'rebuild'; skills: string[] }
/**
 * `step` names a step such as server.2 as its source, and `steps` stands for all steps that a save had passed when it entered rule 4.
 * `goal` says by which factor (`level`) a machine moved with its goal. Purchases of an automatic order carry `levels`, the number bought.
 */
export interface SkillsEffect extends Omit<MachinesEffect, 'kind'> {
  kind: MachinesEffect['kind'] | 'step' | 'steps' | 'goal' | 'learned' | 'rebuilt'
  /** Paid by steps. */
  insights?: number
  levels?: number
}
export type SkillsReason = Reason | 'insufficientInsights'
export type SkillsResult =
  | { result: 'complete'; state: SkillsState; effects: SkillsEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: SkillsEffect[] }
  | { result: 'reject'; index: number; reason: SkillsReason }
  | { result: 'fault'; cause: Cause }
export interface SkillsOutput extends DesignsOutput {
  /** How many projects can run at once. */
  labs: number
  /** Every skill of the catalog that grows, learned or not, with the bonus of each of its effects. */
  growingSkills: { item: string; bonuses: number[] }[]
}
export type SkillsQuote =
  /** Learning and rebuilding cost Insights and have no price in Cycles. */
  | ({ allowed: true; price?: Amount; insights?: number; present: SkillsOutput; most?: number; seconds?: number } & SkillsOutput)
  | { allowed: false; reason: SkillsReason }
  | { result: 'fault'; cause: Cause }

// Rule version 5, networks. Same calls, three more actions, other shapes. See "Networks rules" in the economy design. The API and the app's players say task and job.
export type NetworkPart = Part | 'link'
export type NetworkRaises = SkillRaises | 'link' | 'taskSlots' | 'taskPay' | 'taskWork' | 'autoTasks' | CompanionRaises
/** Only for companions, pairs and Breakthroughs of rule 7. */
export type CompanionRaises = 'overclockLabs' | 'ownTask' | 'refunds' | 'companions'
  /** Only for Breakthroughs of rule 8: the share that a stage of an outpost adds. */
  | 'outposts'
  /** Only for skills of rule 10. */
  | 'boosted' | 'freeParts' | 'freeLevels' | 'partyPay' | 'firstHour' | 'burn' | 'overclockWork' | 'projectLevels' | 'orderNow' | 'smartOrders' | 'welcome' | 'stampPay' | 'chosenPay' | 'alsoTrains'
  | 'ownTasks' | 'lessonStep' | 'lessons' | 'anyFace' | 'bothResults' | 'headStart' | 'climbSpeed' | 'outpostWork' | 'homeLeaders' | 'climbPay' | 'dawn' | 'youngLaws' | 'worldPlaces' | 'weakLaw' | 'laws'
/** What the laws of rule 9 raise. */
export type LawRaises = 'production' | 'operations' | 'cycles' | 'away' | 'boosted' | 'partPrices'
/** A whole number and its zeros. */
export type Zeros = [number, number]
export interface NetworkEffect { raises: NetworkRaises; bonus: number; grows?: { with: NetworkPart | 'research' | 'designs' | 'skills' | 'coolers' | 'running' | 'newDesigns' | 'newSteps' | 'challenges' | 'tasks' | 'mateLevels' | 'posts' | 'layers' | 'universes'; every: number; most?: number } }
export interface NetworkSkill extends Omit<Skill, 'effects'> {
  effects: NetworkEffect[]
  /** Both from rule 10 on: the step that opens the skill, and the basis points of one level's price that the next one costs. Only a skill with `levelBps` has levels. */
  from?: string; levelBps?: number
  /** The last level. Only a perk can have one. */
  most?: number
}
/** Skills with levels beside the tree. Each stage opens `each` levels more, counted from the one that opens the perk, until the step `free` opens them all. */
export interface Perks { each: number; free: string; kinds: NetworkSkill[] }
export interface NetworkBranch {
  branch: string; name: string
  /** The step that opens the branch, such as dataCenter.2. */
  from?: string
  /** For each place the number of the place that opens it, counted from 1, and 0 for the first. Left out if each place opens the next. */
  after?: number[]
  /** From rule 10 on in place of `after`: for each place the numbers of all places that it needs. */
  needs?: number[][]
  places: NetworkSkill[][]
}
export type TaskLength = 'short' | 'medium' | 'long'
/** What a goal of a day counts. */
export type DailyKind = 'parts' | 'overclocks' | 'projects' | 'steps' | 'spend' | 'tasks' | 'upgrades' | 'operations' | 'companions' | 'climbs'
/** From rule 11 on: goals for each day and prizes for each week. Amounts in seconds are what the machine makes in them, and belong to spend and operations. */
export interface DailyRules {
  from: string; goals: number; pays: number
  kinds: { item: DailyKind; name: string; until?: string; amounts: { from: string; count?: number; seconds?: number }[] }[]
  prizes: { at: number; seconds?: number; steps?: number }[]
}
export interface DailyPrize { at: number; cycles?: Amount; insights?: number }
/** Amounts are in thousandths. `shift` is added to the tick so that weeks begin at whole multiples of seven days. */
export interface Daily { done: number; goals: { item: DailyKind; need: Amount; done: Amount }[]; next: number; prizes: DailyPrize[]; shift?: number }
/** What a level of a season pays: so many seconds of income, so many times the Insights of the last step, or the medal. */
export interface PassReward { seconds?: number; steps?: number; medal?: true }
/** What completes a level: under rule 12 so many goals, and from rule 13 on so much XP. The goals may stay beside the XP for saves that move. */
export interface PassLevel { goals?: number; xp?: number; free: PassReward }
/** The length and the levels that several seasons can share. `extra` comes again and again after the last level. */
export interface PassTrack { item: string; weeks: number; levels: PassLevel[]; extra: PassLevel }
/** One season: its name, its color for surfaces, a lighter one for text, and its track. */
export interface PassSeason { item: string; name: string; color: string; light: string; track: string }
/** What gives XP. */
export type PassKind = 'stages' | 'steps' | 'goals' | 'designs' | 'skills' | 'projects' | 'tasks' | 'doublings' | 'overclocks' | 'challenges' | 'companions' | 'outposts' | 'climbs' | 'universes' | 'stars'
/** A deed that gives XP each time it happened so often, by the last amount whose step is reached. From `until` on it cannot happen any more. */
export interface PassGain { item: PassKind; name: string; xp: number; amounts: { count: number; from: string }[]; until?: string }
/** From rule 12 on: the seasons in the order in which a player meets them. Rule 13 adds what gives XP, and the step from which on it fills levels. */
export interface PassRules { from?: string; gains?: PassGain[]; seasons: PassSeason[]; tracks: PassTrack[] }
/** `weeks` are the beginnings of a week until the season ends, and missing until Daily started. `played` holds the other seasons this player had, the one longest ago first. State 12 counts `goals`. State 13 counts `xp`, with what was done toward the next XP in `counts`. */
export interface Pass { item: string; number: number; goals?: number; xp?: number; counts?: { item: PassKind; done: number }[]; weeks?: number; rewards: DailyPrize[]; medals: { item: string; number: number }[]; played: string[] }
export interface NetworksCatalog extends Omit<SkillsCatalog, 'parts' | 'milestones' | 'upgrades' | 'designs' | 'stages' | 'tree'> {
  parts: { item: NetworkPart; baseCost: Amount; rate: number; limit: Amount; from?: string }[]
  milestones: Amount[]
  upgrades: (Omit<SkillsCatalog['upgrades'][number], 'raises'> & { raises: Raises | 'link' })[]
  designs: { item: string; name: string; from?: string; needs: { item: NetworkPart; count: Amount }[]; baseCost: Amount; effects: NetworkEffect[] }[]
  /** `awaySeconds` is added to the time away once the stage is reached. */
  stages: (SkillsCatalog['stages'][number] & { awaySeconds?: number })[]
  tree: NetworkBranch[]
  /** From rule 10 on, if the list has any. */
  perks?: Perks
  daily?: DailyRules
  pass?: PassRules
  tasks: {
    from: string; overclock: number
    lengths: { length: TaskLength; seconds: number; cyclesBps: number; labBps: number; lessons?: number }[]
    /** `by` names the companion whose own job this is. It is never on offer. `from` names the stage that opens a kind later than the others, from rule 7 on. */
    kinds: { item: string; name: string; length: TaskLength; pays: 'cycles' | 'labTime'; insights: number; by?: string; from?: string }[]
  }
  /** In the order in which they run, one at a time. */
  challenges: { item: string; name: string; from: string; operations: Amount; taskBps: number }[]
  /** `from` names the Challenge that first offers it. */
  breakthroughs: { item: string; name: string; from: string; effects: NetworkEffect[] }[]
  /** From rule 7 on. Level L is reached at `every` × L × (L − 1) ÷ 2 lessons and adds `levelBps` to the points for each level above the first. */
  companions?: {
    every: number; levelBps: number
    /** `from` names the step that brings a companion. `leads` is what it raises for each stage of the outpost that it leads, from rule 8 on. */
    kinds: { item: string; name: string; from: string; effects: NetworkEffect[]; leads?: NetworkEffect[] }[]
    pairs: { item: string; companions: string[]; results: NetworkSkill[] }[]
  }
  /** From rule 8 on. */
  outposts?: {
    /** The stage from which Overclock counts for outposts, and the one from which they grow later layers. */
    overclockFrom: string; layersFrom: string
    /** The seconds of every climb of the first layer, and of a later one, which begins with a climb to its own transistor. */
    climbs: number[]; layer: number[]
    /** The share of the time of a job that pushes an outpost ahead. */
    pushBps: number
    /** `from` names the step that opens a place. `bonus` is what each stage adds to production. */
    places: { item: string; name: string; from: string; cost: number; bonus: number }[]
  }
  /** The zeros between two further numbers that double a part, after the last one in `milestones`. From rule 9 on. */
  milestonesEvery?: number
  /** From rule 9 on. */
  universes?: {
    /** Exactly six. `from` names the step that opens a law. `bonus` is what a mark adds to its gift, `heart` the factor of a heart in basis points. */
    laws: { item: string; name: string; raises: LawRaises; bonus: number; heart: number; from?: string }[]
    /** The steps that open the places in which universes run. */
    places: string[]
    /** The factors for speed of a universe in the first star, of one in a later star, and of a full star. */
    gains: { first: number; later: number; full: number }
    /** The amounts of the first star in the order in which universes begin, longer than 15 because lines can repeat there. */
    first: Zeros[]
    /** The first amount of every later star, the factor from star to star after the last one, and the 15 shares of the first amount in basis points. */
    stars: Zeros[]; after: Zeros; shares: number[]
    /** The Insights of a finished universe and what a full star adds. From rule 10 on. */
    insights?: { each: number; full: number }
  }
  /** What each step paid under rule 9, in order. From rule 10 on. */
  earlierInsights?: number[]
}
/** From state 9 on. Amounts and progress are in thousandths, and two laws are always in the order of the catalog. */
export interface Universes {
  begun: number; done: number; full: number
  /** The law chosen last as a heart. */
  heart?: string
  laws: { item: string; marks: number; hearts: number }[]
  /** The pair that the player chose for the next universe. */
  next?: [string, string]
  running: UniverseAhead[]
  /** Every star that is not full, with its lit lines and how many universes began in it. */
  stars: { star: number; begun: number; lit: [string, string][] }[]
}
export interface UniverseAhead { number: number; star: number; laws: [string, string]; size: Amount; done: Amount }
export interface NetworksState extends Omit<SkillsState, 'cores' | 'memory' | 'supplies' | 'designs' | 'skills' | 'boost'> {
  /** From state 10 on a skill with levels holds its level, and its cost is everything paid for it. */
  skills: (SkillsState['skills'][number] & { level?: number })[]
  /** `since` is the tick from which it has run without a break, from state 10 on. */
  boost?: NonNullable<SkillsState['boost']> & { since?: number }
  /** What steps, and what universes and stars have paid so far. From state 10 on. */
  paidInsights?: { steps: number; universes: number }
  daily?: Daily
  pass?: Pass
  cores: Amount; memory: Amount; supplies: Amount; links: Amount
  designs: { item: string; bonuses: number[] }[]
  tasks: {
    /** In the order in which they started. Size, work done and pay are in thousandths. */
    running: { item: string; startId: string; seconds: number; size: Amount; done: Amount; pay: Amount; companion?: string; push?: number; /** The player started or queued it. From state 10 on. */ chosen?: true }[]
    finished: { item: string; count: number }[]
    labSeconds: number
    auto: boolean
    /** The job that starts in the next free slot, and the companion that the player chose last. */
    next?: { item: string; companion?: string; startId: string }; favorite?: string
  }
  /** Goal and work done are in thousandths of an Operation. */
  challenge?: { item: string; goal: Amount; done: Amount }
  challengesDone: string[]
  breakthroughs: { item: string; bonuses: number[] }[]
  /** All three are there from state 7 on and never before. */
  companions?: { item: string; lessons: number }[]
  pairs?: { item: string; cost: number; bonuses: number[] }[]
  exchange?: boolean
  /** These three are there from state 8 on and never before. An outpost has made `climbed` climbs and has grown for `worked` seconds since the last one. */
  outposts?: { item: string; companion: string; climbed: number; worked: number; cost: number; bonus: number }[]
  spareSeconds?: number; leaderChange?: boolean
  universes?: Universes
}
export type NetworksAction =
  | Exclude<SkillsAction, { kind: 'buy' }>
  | { kind: 'buy'; item: string; levels: Amount; quotedCost: Amount }
  | { kind: 'startTask'; item: string; companion?: string }
  | { kind: 'setAutoTasks'; on: boolean }
  | { kind: 'chooseBreakthrough'; item: string }
  /** From rule 7 on. */
  | { kind: 'nextTask'; item: string; companion?: string }
  | { kind: 'choosePair'; item: string; quotedInsights: number }
  /** From rule 8 on. */
  | { kind: 'openOutpost'; item: string; companion: string; quotedInsights: number }
  | { kind: 'leadOutpost'; item: string; companion: string }
  /** From rule 9 on. `number` is that of the universe which the pair is for. */
  | { kind: 'chooseUniverse'; laws: [string, string]; number: number }
  | { kind: 'chooseHeart'; item: string }
  /** From rule 10 on. */
  | { kind: 'placeOrder' }
  | { kind: 'startDaily'; number: number } | { kind: 'swapGoal'; item: DailyKind } | { kind: 'openPrize'; number: number } | { kind: 'collectPass' }
export interface NetworksEvent { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: NetworksAction | { kind: 'wait' } }
export type NetworksProposal =
  | Exclude<SkillsProposal, { kind: 'buy' }>
  | { kind: 'buy'; item: string; levels: Amount }
  | { kind: 'startTask'; item: string; companion?: string }
  | { kind: 'chooseBreakthrough'; item: string }
  | { kind: 'nextTask'; item: string; companion?: string }
  | { kind: 'choosePair'; item: string }
  | { kind: 'openOutpost' | 'leadOutpost'; item: string; companion: string }
  | { kind: 'chooseUniverse'; laws: [string, string]; number: number }
  | { kind: 'chooseHeart'; item: string }
  | { kind: 'placeOrder' }
  | { kind: 'startDaily'; number: number } | { kind: 'swapGoal'; item: DailyKind } | { kind: 'openPrize'; number: number } | { kind: 'collectPass' }
export interface NetworksEffect extends Omit<SkillsEffect, 'kind' | 'levels'> {
  kind: SkillsEffect['kind'] | 'taskStarted' | 'taskFinished' | 'insights' | 'challengeStarted' | 'challengeFinished' | 'breakthroughChosen' | 'fixedPrices' | 'companionArrived' | 'companionLevel' | 'pairChosen' | 'pairExchanged' | 'outpostOpened' | 'outpostStage' | 'leaderChanged'
    | 'universeStarted' | 'universeFinished' | 'lawFilled' | 'starFilled' | 'heartChosen' | 'gift' | 'lessons' | 'goalFinished' | 'prize' | 'passLevel' | 'passReward' | 'passEnded'
  /** A purchase or grant says how many the machine owns now, and a purchase by orders how many it bought. They replace `level` and `levels` there. */
  owned?: Amount; bought?: Amount
  /** What a job paid: thousandths of a Cycle, or whole seconds. */
  cyclesMilli?: Amount; labSeconds?: number
  /** Whom a job trained and what it learned. An arrival also says with how many lessons it starts, and a purchase what came back. */
  companion?: string; lessons?: number; cyclesBack?: Amount
  /** Which outpost a job pushed ahead, and by how many seconds. */
  outpost?: string; push?: number
  /** The two laws of a universe. */
  laws?: [string, string]
  /** The parts that came with a purchase without being paid for. */
  free?: Amount
}
export type NetworksResult =
  | { result: 'complete'; state: NetworksState; effects: NetworksEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: NetworksEffect[] }
  | { result: 'reject'; index: number; reason: SkillsReason }
  | { result: 'fault'; cause: Cause }
export interface NetworksOutput extends Omit<SkillsOutput, 'shares' | 'growing'> {
  /** What a goal would pay now, and each prize of the list. Only in `present` of a quote. */
  daily?: { pays: Amount; prizes: DailyPrize[] }
  /** What each kind of reward of the present season would pay now. Only in `present` of a quote. */
  pass?: { pays: { seconds?: number; steps?: number; cycles?: Amount; insights?: number }[] }
  shares: { item: NetworkPart; bps: number }[]
  /** Every design of the catalog that grows, owned or not, with the bonus of each of its effects. */
  growing: { item: string; bonuses: number[] }[]
  /** How many jobs can run at once, and the factors of their pay and their speed in millionths, rounded down. */
  tasks: { slots: number; pay: number; work: number }
  /** The points of every companion of the catalog, also of one that is not there yet. From rule 7 on. */
  companions?: { item: string; bonuses: number[] }[]
  /** Every open outpost: its factor for production in millionths, the points of its leader, and the longest time until it climbs. From rule 8 on. */
  outposts?: { item: string; climbed: number; factor: number; points: number[]; seconds?: number }[]
  /** From rule 9 on: the gift of every law in millionths, the places, every running universe with the seconds that it still takes without Overclock, and the next one. */
  universes?: { gifts: { item: string; factor: Amount }[]; places: number; running: (UniverseAhead & { seconds?: number })[]; next?: Omit<UniverseAhead, 'done'> }
  /** The points by which the running Overclock has grown, with the skill for it. From rule 10 on. */
  burn?: number
}
/** Size and pay are in thousandths, the pay with every bonus in force. */
export interface TaskOffer { size: Amount; pay: Amount; seconds: number; insights: number; companion?: string; lessons?: number; outpost?: string }
export type NetworksQuote =
  | ({ allowed: true; price?: Amount; insights?: number; present: NetworksOutput; most?: Amount; seconds?: number; back?: Amount
      /** From rule 10 on: the parts that come free, the gifts that a purchase or skill pays, and what an order would do. */
      free?: Amount; gift?: Amount; buys?: NetworksEffect[] } & NetworksOutput)
  | ({ allowed: true } & TaskOffer)
  | ({ allowed: false; reason: SkillsReason } & Partial<TaskOffer>)
  | { result: 'fault'; cause: Cause }
