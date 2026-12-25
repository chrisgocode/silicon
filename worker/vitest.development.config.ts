import { defineConfig } from 'vitest/config'
import { project } from './vitest.shared.ts'
export default defineConfig(() => project('development', 'test/development/*.test.ts'))
