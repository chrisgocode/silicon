import { cloudflareTest, readD1Migrations } from '@cloudflare/vitest-plugin'
import { existsSync, mkdtempSync, readFileSync, rmSync, statfsSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { unstable_readConfig } from 'wrangler'
import { parse } from 'yaml'
import certificates from './test/fixtures/test-certificates.json' with { type: 'json' }

// Every test empties and fills its databases. On a disk each write waits for the disk, so they live in memory where Linux offers it.
const memory = '/dev/shm'
if (!process.env.SILICON_TEST_STORAGE && existsSync(memory)) {
  const { bavail, bsize } = statfsSync(memory)
  if (bavail * bsize > 2 ** 29) {
    const folder = process.env.SILICON_TEST_STORAGE = process.env.TMPDIR = mkdtempSync(`${memory}/silicon-tests-`)
    process.once('exit', () => rmSync(folder, { recursive: true, force: true }))
  }
}
const configPath = fileURLToPath(new URL('./wrangler.jsonc', import.meta.url))
/** The queues of the Worker. Only the real second that they wait to fill a batch is shorter, because tests cannot fake that clock. */
const consumers = Object.fromEntries(unstable_readConfig({ config: configPath }).queues.consumers!.map(q => [q.queue, { maxBatchSize: q.max_batch_size, maxBatchTimeout: 0.02, maxRetries: q.max_retries, deadLetterQueue: q.dead_letter_queue }]))

/** The same Worker with test keys, once as production and once as development. */
export async function project(environment: 'production' | 'development', include: string) {
  return {
    plugins: [
      // Reading 150 kB of YAML takes the Workers runtime longer than most tests.
      { name: 'yaml', enforce: 'pre' as const, load: (id: string) => id.endsWith('.yaml') ? `export default JSON.parse(${JSON.stringify(JSON.stringify(parse(readFileSync(id, 'utf8'))))})` : undefined },
      // DRY=1 runs the tests without a server. Checks then report without stopping, so every line of a test is tried.
      ...(process.env.DRY ? [{ name: 'dry', enforce: 'pre' as const, transform: (code: string, id: string) => /worker\/test\/.*\.ts$/.test(id) ? code.replace(/\bexpect\(/g, 'expect.soft(') : undefined }] : []),
      cloudflareTest({
      wrangler: { configPath },
      miniflare: {
        queueConsumers: consumers,
        bindings: {
          ENVIRONMENT: environment, APPLE_APP_ID: '424242', APPLE_ROOT_CERTIFICATE: certificates.apple.x5c[2]!,
          ACCESS_TEAM: 'silicon-test.cloudflareaccess.com', ACCESS_AUDIENCE: 'staff-audience',
          // Test values only. Real secrets are set per environment and never written to a file.
          SIGNING_KEYS: JSON.stringify({ active: 'k1', keys: { k1: 'dGVzdC1zaWduaW5nLXNlZWQtbm90LWEtcmVhbC1rZXk=' }, retired: {} }),
          ENCRYPTION_KEY: 'dGVzdC1lbmNyeXB0aW9uLWtleS1ub3QtcmVhbC0wMDA=', APPLE_CLIENT_SECRET: 'test-client-secret',
          MIGRATIONS: await readD1Migrations(fileURLToPath(new URL('./migrations', import.meta.url))), DRY: process.env.DRY ?? '', GAMES: process.env.GAMES ?? '', SEED: process.env.SEED ?? ''
        }
      }
    })],
    test: { name: environment === 'production' ? 'worker' : 'worker-development', include: [include], deps: { optimizer: { ssr: { enabled: true, include: ['hono', '@cfworker/json-schema'] } } }, testTimeout: 30_000 }
  }
}
