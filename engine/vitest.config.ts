import { defineConfig } from 'vitest/config'
// The engine and its tests keep no state between calls, so the files share loaded modules. Threads need less memory than processes.
export default defineConfig({ test: { name: 'engine', pool: 'threads', isolate: false, testTimeout: 900_000, include: ['test/**/*.test.ts', '../ios/Tests/*.test.ts'] } })
