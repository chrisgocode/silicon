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
