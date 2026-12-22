import { vi } from 'vitest'
import { answer, outside } from './signers'

export * from './signers'
/** Call before each test. Any request to an unknown host fails the test. */
export function installProviders() {
  outside.calls = []; outside.appleRevokeFails = 0
  vi.spyOn(globalThis, 'fetch').mockImplementation(answer as typeof fetch)
}
