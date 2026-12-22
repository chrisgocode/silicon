import { defineConfig } from 'vitest/config'
export default defineConfig({ test: { projects: ['engine/vitest.config.ts', 'worker/vitest.config.ts', 'worker/vitest.development.config.ts'] } })
