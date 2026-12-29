// Runs the real Worker on this computer with test keys, for ios/Tests/SiliconGameTests/LiveServerTests.swift. Storage starts empty.
// Usage: [SYNC_SECONDS=30] node scripts/live-server.mjs [port]   Without it, decisions are sent one by one, which finds more.
import { spawn, execFileSync } from 'node:child_process'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const certificates = JSON.parse(readFileSync('worker/test/fixtures/test-certificates.json', 'utf8')), port = process.argv[2] ?? '8799'
const folder = mkdtempSync(join(tmpdir(), 'silicon-live-')), secrets = join(folder, 'test.env'), config = 'worker/wrangler.jsonc'
// Test values only, the same as in worker/vitest.shared.ts.
writeFileSync(secrets, Object.entries({
  ENVIRONMENT: 'production', RELEASED_BUILD: '99999999', SYNC_SECONDS: process.env.SYNC_SECONDS ?? '0', APPLE_APP_ID: '424242', APPLE_ROOT_CERTIFICATE: certificates.apple.x5c[2], ACCESS_TEAM: 'silicon-test.cloudflareaccess.com', ACCESS_AUDIENCE: 'staff-audience',
  SIGNING_KEYS: JSON.stringify({ active: 'k1', keys: { k1: 'dGVzdC1zaWduaW5nLXNlZWQtbm90LWEtcmVhbC1rZXk=' }, retired: {} }),
  ENCRYPTION_KEY: 'dGVzdC1lbmNyeXB0aW9uLWtleS1ub3QtcmVhbC0wMDA=', APPLE_CLIENT_SECRET: 'test-client-secret'
}).map(([k, v]) => `${k}='${v}'`).join('\n'))
execFileSync('npx', ['wrangler', 'd1', 'migrations', 'apply', 'silicon-development', '--local', '-c', config, '--persist-to', folder], { stdio: 'inherit', env: { ...process.env, CI: '1' } })
const server = spawn('npx', ['wrangler', 'dev', 'worker/test/live/entry.ts', '-c', config, '--ip', '127.0.0.1', '--port', port, '--inspector-port', String(Number(port) + 1000), '--persist-to', folder, '--env-file', secrets, '--log-level', 'warn'], { stdio: 'inherit', detached: true })
const stop = () => process.kill(-server.pid, 'SIGTERM') // The whole group, because npx starts wrangler as another process.
process.on('SIGINT', stop); process.on('SIGTERM', stop)
server.on('exit', code => { rmSync(folder, { recursive: true, force: true }); process.exit(code ?? 0) })
