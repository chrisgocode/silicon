import type { Engine } from './contract'
export * from './contract'

export class NotBuilt extends Error {
  constructor(what: string) { super(`${what} is not built yet`) }
}

/** Phase 5 placeholder. Phase 6 returns the engine that passes the selection gates. */
export function createEngine(): Engine {
  const missing = (): never => { throw new NotBuilt('The simulation engine') }
  return { describe: missing, evaluate: missing, quote: missing }
}

/** Runs one evaluation at a time on each engine instance and discards an instance that traps. */
export class EngineHost {
  constructor(readonly create: () => Engine = createEngine) {}
  use<T>(_work: (engine: Engine) => T | Promise<T>): Promise<T> {
    return Promise.reject(new NotBuilt('The engine host'))
  }
}
