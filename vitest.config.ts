import { defineConfig } from 'vitest/config'
import { BaseSequencer, type TestSpecification } from 'vitest/node'

/** The longest files start first, or one of them ends up running alone. Vitest would run all engine files before those of the Worker. */
const LONGEST = ['random-play', 'pace-before', 'pace-networks', 'pace-choices', 'pace-tree', 'designs', 'pace', 'random']
class LongestFirst extends BaseSequencer {
  override async sort(files: TestSpecification[]) {
    const rank = (f: TestSpecification) => { const i = LONGEST.findIndex(name => f.moduleId.split('/').at(-1)!.startsWith(name)); return i < 0 ? LONGEST.length : i }
    return (await super.sort(files)).sort((a, b) => rank(a) - rank(b))
  }
}
export default defineConfig({
  test: {
    projects: ['engine/vitest.config.ts', 'worker/vitest.config.ts', 'worker/vitest.development.config.ts'], sequence: { sequencer: LongestFirst },
    // Tests read these from disk, so Vitest cannot see who uses them. After a change here `test:changed` runs everything.
    forceRerunTriggers: ['**/package.json', '**/vitest*.ts', '**/engine/dist/**', '**/engine/catalogs/**', '**/engine/corpus/**', '**/worker/migrations/**', '**/worker/wrangler.jsonc', '**/docs/intent/access/openapi.yaml']
  }
})
