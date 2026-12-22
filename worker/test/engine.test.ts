import { expect, test } from 'vitest'
import foundation from '../../engine/corpus/foundation-1.json'
import machines from '../../engine/corpus/machines-1.json'
import { createEngine } from '../../engine/src/index'

// The same pinned examples run in Node, in the app and here, inside Cloudflare's own runtime.
// @spec ECO-CON-017
test.each([['foundation-1', foundation], ['machines-1', machines]])('the engine gives the pinned answers of %s inside the Workers runtime', (_name, corpus) => {
  const engine = createEngine()
  for (const { name, call, input, output } of corpus) expect(new TextDecoder().decode(engine[call as 'evaluate' | 'quote'](new TextEncoder().encode(input))), name).toBe(output)
})
