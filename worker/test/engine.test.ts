import { expect, test } from 'vitest'
import corpus from '../../engine/corpus/foundation-1.json'
import { createEngine } from '../../engine/src/index'

// The same pinned examples run in Node, in the app and here, inside Cloudflare's own runtime.
// @spec ECO-CON-017
test('the engine gives the pinned answers inside the Workers runtime', () => {
  const engine = createEngine()
  for (const { name, call, input, output } of corpus) expect(new TextDecoder().decode(engine[call as 'evaluate' | 'quote'](new TextEncoder().encode(input))), name).toBe(output)
})
