import { createHash, createHmac, randomBytes, timingSafeEqual } from 'node:crypto'
import { Buffer } from 'node:buffer'
import type { Env } from './env'
import { Problem, canonical } from './http'

export const digest = (value: string | Uint8Array) => createHash('sha256').update(value).digest('hex')
export const newSecret = () => randomBytes(32).toString('base64url')
export const newId = (prefix: string) => `${prefix}-${crypto.randomUUID()}`
const same = (a: string, b: string) => a.length === b.length && timingSafeEqual(Buffer.from(a), Buffer.from(b))

const signingKeys = (env: Env) => JSON.parse(env.SIGNING_KEYS) as { active: string; keys: Record<string, string>; retired?: Record<string, string> }
/** Signs with the active key. The purpose keeps a signature made for one thing from passing as another. */
function sign(env: Env, purpose: string, text: string, key = signingKeys(env).active) {
  const all = signingKeys(env), value = all.keys[key] ?? all.retired?.[key]
  return value === undefined ? undefined : createHmac('sha256', Buffer.from(value, 'base64')).update(`${purpose}\n${text}`).digest('base64url')
}

export interface Position { generation: number; revision: number; checkpointId: string }
export interface Signed { position: Position; catalog: { catalogId: string; digest: string }; state: unknown; anchor?: string }
const claims = (env: Env, profile: string, c: Signed) =>
  canonical({ anchor: c.anchor ?? null, catalog: c.catalog.digest, environment: env.ENVIRONMENT, position: c.position, profile, state: digest(canonical(c.state)) })
/** Shows that this server confirmed exactly this state for this profile. Written as key.profile.signature. */
// @spec MCH-PROOF-001, OPS-PRIV-005, OPS-PRIV-004
export const prove = (env: Env, profile: string, c: Signed) => { const key = signingKeys(env).active; return `${key}.${profile}.${sign(env, 'checkpoint', claims(env, profile, c), key)}` }
/** Returns the profile a checkpoint was signed for, or undefined when anything about it was changed. */
// @spec MCH-PROOF-002, OPS-PRIV-007
export function provenProfile(env: Env, c: Signed & { proof: string }): string | undefined {
  const [key, profile, signature, ...rest] = c.proof.split('.')
  if (!key || !profile || !signature || rest.length) return undefined
  const expected = sign(env, 'checkpoint', claims(env, profile, c), key)
  return expected && same(expected, signature) ? profile : undefined
}

/** A page cursor that works only for the same player, path and filter, for 15 minutes. */
// @spec ACC-HTTP-011, ACC-HTTP-012
export const cursor = {
  make(env: Env, scope: string, after: string | number) { const text = Buffer.from(JSON.stringify([after, Date.now()])).toString('base64url'); return `${text}.${sign(env, `cursor ${scope}`, text)}` },
  read(env: Env, scope: string, value: string | undefined): string | number | undefined {
    if (value === undefined) return undefined
    const [text = '', signature = ''] = value.split('.')
    if (!Object.keys(signingKeys(env).keys).some(k => same(sign(env, `cursor ${scope}`, text, k)!, signature))) throw new Problem('badInput')
    const [after, at] = JSON.parse(Buffer.from(text, 'base64url').toString()) as [string | number, number]
    if (Date.now() - at > 15 * 60_000) throw new Problem('expired')
    return after
  }
}

const encryptionKeys = (env: Env) => env.ENCRYPTION_KEY.startsWith('{') ? JSON.parse(env.ENCRYPTION_KEY) as { active: string; keys: Record<string, string> } : { active: 'e1', keys: { e1: env.ENCRYPTION_KEY } }
const aes = (secret: string) => crypto.subtle.importKey('raw', createHash('sha256').update(Buffer.from(secret, 'base64')).digest(), 'AES-GCM', false, ['encrypt', 'decrypt'])
/** Encrypts text for storage. The key ID travels with it, so older data stays readable after a key change. */
// @spec OPS-BAK-001, OPS-PRIV-005
export async function seal(env: Env, text: string): Promise<string> {
  const { active, keys } = encryptionKeys(env), iv = crypto.getRandomValues(new Uint8Array(12))
  const sealed = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, await aes(keys[active]!), new TextEncoder().encode(text))
  return `${active}.${Buffer.from(iv).toString('base64url')}.${Buffer.from(sealed).toString('base64url')}`
}
export async function unseal(env: Env, sealed: string): Promise<string> {
  const [key = '', iv = '', data = ''] = sealed.split('.'), secret = encryptionKeys(env).keys[key]
  if (!secret) throw new Error('Unknown encryption key')
  return new TextDecoder().decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: Buffer.from(iv, 'base64url') }, await aes(secret), Buffer.from(data, 'base64url')))
}
