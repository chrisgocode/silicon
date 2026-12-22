import { vi } from 'vitest'
import certificates from '../fixtures/test-certificates.json'

/** Stand-ins for Apple and Cloudflare Access. They sign with test keys, so the Worker's real checks run. */
const b64 = (v: ArrayBuffer | Uint8Array | string) => {
  const bytes = typeof v === 'string' ? new TextEncoder().encode(v) : new Uint8Array(v)
  return btoa(String.fromCharCode(...bytes)).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '')
}
const raw = (s: string) => Uint8Array.from(atob(s), c => c.charCodeAt(0))
const seconds = () => Math.floor(Date.now() / 1000)
const rsa = () => crypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']) as Promise<CryptoKeyPair>
const keys = { apple: rsa(), access: rsa(), stranger: rsa() }
async function jwt(who: keyof typeof keys, claims: object) {
  const head = b64(JSON.stringify({ alg: 'RS256', kid: who, typ: 'JWT' })), body = b64(JSON.stringify(claims))
  return `${head}.${body}.${b64(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', (await keys[who]).privateKey, new TextEncoder().encode(`${head}.${body}`)))}`
}
const jwk = async (who: keyof typeof keys) => ({ ...(await crypto.subtle.exportKey('jwk', (await keys[who]).publicKey) as JsonWebKey), kid: who, use: 'sig', alg: 'RS256' })

export const identityToken = (subject: string, nonce: string, changes: Record<string, unknown> = {}, signer: 'apple' | 'stranger' = 'apple') =>
  jwt(signer, { iss: 'https://appleid.apple.com', aud: 'example.silicon', sub: subject, nonce, email: `${subject}@privaterelay.example`, iat: seconds(), exp: seconds() + 600, ...changes })
export const staffToken = (changes: Record<string, unknown> = {}, signer: 'access' | 'stranger' = 'access') =>
  jwt(signer, { iss: 'https://silicon-test.cloudflareaccess.com', aud: ['staff-audience'], sub: 'operator-1', email: 'operator@silicon.example', iat: seconds(), exp: seconds() + 600, custom: { roles: ['release', 'season', 'support', 'recovery', 'audit'], amr: ['pwd', 'mfa'] }, ...changes })

export interface Download { downloaded: string; changes?: Record<string, unknown>; signer?: 'apple' | 'impostor'; sandbox?: boolean; wrongDevice?: boolean; tamper?: boolean }
/** An Apple-style signed app transaction with the values the app sends beside it. */
export async function download(o: Download) {
  const device = crypto.randomUUID(), nonce = crypto.randomUUID(), signer = certificates[o.signer ?? 'apple']
  const proof = await crypto.subtle.digest('SHA-384', new TextEncoder().encode(nonce + (o.wrongDevice ? crypto.randomUUID() : device)))
  const head = b64(JSON.stringify({ alg: 'ES256', x5c: signer.x5c }))
  const claims = {
    receiptType: o.sandbox ? 'Sandbox' : 'Production', bundleId: 'example.silicon', ...(o.sandbox ? {} : { appAppleId: 424242 }), applicationVersion: '1', originalApplicationVersion: '1',
    receiptCreationDate: Date.now(), originalPurchaseDate: Date.parse(o.sandbox ? '2013-08-01T07:00:00Z' : o.downloaded), deviceVerification: btoa(String.fromCharCode(...new Uint8Array(proof))), deviceVerificationNonce: nonce, ...o.changes
  }
  let body = b64(JSON.stringify(claims))
  const key = await crypto.subtle.importKey('pkcs8', raw(signer.key), { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign'])
  const signature = b64(await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(`${head}.${body}`)))
  if (o.tamper) body = b64(JSON.stringify({ ...claims, originalPurchaseDate: 0 }))
  return { appTransaction: `${head}.${body}.${signature}`, deviceVerificationId: device }
}

export const outside = { calls: [] as { url: string; body: string }[], codes: new Map<string, string>(), appleRevokeFails: 0 }
/** Call before each test. Any request to an unknown host fails the test. */
export function installProviders() {
  outside.calls = []; outside.appleRevokeFails = 0
  vi.spyOn(globalThis, 'fetch').mockImplementation(async (input, init) => {
    const r = new Request(input as RequestInfo, init as RequestInit), url = r.url, body = r.method === 'GET' ? '' : await r.text()
    outside.calls.push({ url, body })
    if (url === 'https://appleid.apple.com/auth/keys') return Response.json({ keys: [await jwk('apple')] })
    if (url === 'https://silicon-test.cloudflareaccess.com/cdn-cgi/access/certs') return Response.json({ keys: [await jwk('access')] })
    if (url === 'https://appleid.apple.com/auth/token') {
      const code = new URLSearchParams(body).get('code') ?? '', subject = outside.codes.get(code)
      return subject ? Response.json({ access_token: 'a', token_type: 'Bearer', expires_in: 3600, refresh_token: `apple-refresh-${subject}`, id_token: await jwt('apple', { iss: 'https://appleid.apple.com', aud: 'example.silicon', sub: subject, iat: seconds(), exp: seconds() + 600 }) }) : Response.json({ error: 'invalid_grant' }, { status: 400 })
    }
    if (url === 'https://appleid.apple.com/auth/revoke') return outside.appleRevokeFails-- > 0 ? new Response(null, { status: 503 }) : new Response(null, { status: 200 })
    throw new Error(`Unexpected request to ${url}`)
  })
}
