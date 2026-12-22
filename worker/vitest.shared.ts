import { cloudflareTest, readD1Migrations } from '@cloudflare/vitest-plugin'
import { URL, fileURLToPath } from 'node:url'
import certificates from './test/fixtures/test-certificates.json' with { type: 'json' }

/** The same Worker with test keys, once as production and once as development. */
export async function project(environment: 'production' | 'development', include: string) {
  return {
    plugins: [
      // DRY=1 runs the tests without a server. Checks then report without stopping, so every line of a test is tried.
      ...(process.env.DRY ? [{ name: 'dry', enforce: 'pre' as const, transform: (code: string, id: string) => /worker\/test\/.*\.ts$/.test(id) ? code.replace(/\bexpect\(/g, 'expect.soft(') : undefined }] : []),
      cloudflareTest({
      wrangler: { configPath: fileURLToPath(new URL('./wrangler.jsonc', import.meta.url)) },
      miniflare: {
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
    test: { name: environment === 'production' ? 'worker' : 'worker-development', include: [include], testTimeout: 30_000 }
  }
}
