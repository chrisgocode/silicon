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
