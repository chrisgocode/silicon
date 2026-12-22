import { Buffer } from 'node:buffer'
import { Problem } from './http'

const json = (part: string) => JSON.parse(Buffer.from(part, 'base64url').toString())
export function decode(token: string) {
  const [head = '', body = '', signature = '', ...rest] = token.split('.')
  if (rest.length) throw new Error('Not a signed token')
  return { header: json(head), claims: json(body), signed: `${head}.${body}`, signature: Buffer.from(signature, 'base64url') }
}

const cache = new Map<string, { at: number; keys: (JsonWebKey & { kid?: string })[] }>()
async function keysFrom(url: string, fresh: boolean) {
  const known = cache.get(url)
  if (known && !fresh && Date.now() - known.at < 3_600_000 && Date.now() >= known.at) return known.keys
  const r = await fetch(url).catch(() => undefined)
  if (!r?.ok) throw new Problem('unavailable')
  const { keys } = await r.json<{ keys: (JsonWebKey & { kid?: string })[] }>()
  cache.set(url, { at: Date.now(), keys })
  return keys
}
/** Verifies an RS256 token from Apple or Cloudflare Access. Returns its claims, or undefined when anything is wrong. */
export async function verifyJwt(token: string, expected: { issuer: string; audience: string; keys: string }): Promise<Record<string, any> | undefined> {
  let t: ReturnType<typeof decode>
  try { t = decode(token) } catch { return undefined }
  if (t.header.alg !== 'RS256' || typeof t.header.kid !== 'string') return undefined
  let jwk = (await keysFrom(expected.keys, false)).find(k => k.kid === t.header.kid)
  jwk ??= (await keysFrom(expected.keys, true)).find(k => k.kid === t.header.kid)
  if (!jwk) return undefined
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify'])
  if (!await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, t.signature, new TextEncoder().encode(t.signed))) return undefined
  const c = t.claims, now = Date.now() / 1000
  return c.iss === expected.issuer && [c.aud].flat().includes(expected.audience) && typeof c.exp === 'number' && c.exp > now && !(typeof c.nbf === 'number' && c.nbf > now + 60) ? c : undefined
}
