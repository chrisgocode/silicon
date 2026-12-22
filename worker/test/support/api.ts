import { SELF, env } from 'cloudflare:test'
import { expect } from 'vitest'
import { operation, problems, sample } from './contract'

export const PLAYER = 'https://api.silicon.example', STAFF = 'https://ops.silicon.example'
let n = 0
export const uid = (prefix: string) => `${prefix}-${++n}-${crypto.randomUUID().slice(0, 8)}`
export const secret = () => Array.from(crypto.getRandomValues(new Uint8Array(32)), b => b.toString(16).padStart(2, '0')).join('')

export interface Options {
  token?: string; body?: unknown; key?: string | null; ip?: string; host?: string; headers?: Record<string, string>
  /** Sends the body exactly as written and skips the contract check, for deliberately bad requests. */
  raw?: BodyInit
}
export interface Reply<T = any> { status: number; body: T; headers: Headers; text: string }

export async function api<T = any>(method: string, path: string, o: Options = {}): Promise<Reply<T>> {
  const op = operation(method, path), headers = new Headers({ 'CF-Connecting-IP': o.ip ?? '192.0.2.1' })
  if (o.token) headers.set('Authorization', `Bearer ${o.token}`)
  if (method !== 'GET' && o.key !== null) headers.set('Idempotency-Key', o.key ?? uid('request-key'))
  if (o.body !== undefined || o.raw !== undefined) headers.set('Content-Type', 'application/json')
  for (const [k, v] of Object.entries(o.headers ?? {})) headers.set(k, v)
  if (o.body !== undefined && o.raw === undefined && op?.body) {
    const wrong = problems(op.body, o.body)
    if (wrong.length) throw new Error(`This test sends an invalid ${op.body}: ${wrong.join('; ')}`)
  }
  if ((env as any).DRY && op && o.raw === undefined) {
    const [status, model] = Object.entries(op.status)[0]!
    const body = model ? sample(model) : undefined
    return { status: Number(status), body, headers: new Headers({ 'X-Request-Id': 'dry', 'X-Server-Time': new Date(Date.now()).toISOString(), 'Cache-Control': 'no-store', ETag: '"dry"' }), text: JSON.stringify(body ?? '') }
  }
  const host = o.host ?? (path.startsWith('/ops/') ? STAFF : PLAYER)
  const response = await SELF.fetch(host + path, { method, headers, redirect: 'manual', ...(method === 'GET' ? {} : { body: o.raw ?? (o.body === undefined ? null : JSON.stringify(o.body)) }) })
  const text = await response.text()
  let body: any
  try { body = text ? JSON.parse(text) : undefined } catch { body = undefined }
  if (op && response.status !== 501) {
    expect(Object.keys(op.status), `${method} ${path} returned a status the contract does not list`).toContain(String(response.status))
    const model = op.status[String(response.status)]
    if (model) expect(problems(model, body), `${method} ${path} ${response.status} does not match ${model}`).toEqual([])
  }
  return { status: response.status, body, headers: response.headers, text }
}
/** Checks the status first, so a failure says what the server answered. */
export function got<T>(r: Reply<T>, status: number, code?: string): T {
  const b = r.body as any
  expect(`${r.status}${code ? ` ${b?.code}` : ''}`, `answer was ${r.text.slice(0, 300)}`).toBe(`${status}${code ? ` ${code}` : ''}`)
  return r.body
}
export async function eventually<T>(read: () => Promise<T>, done: (value: T) => boolean, what: string, tries = 40): Promise<T> {
  let last: T | undefined
  for (let i = 0; i < tries; i++) { last = await read(); if (done(last)) return last; if ((env as any).DRY) return last; await new Promise(r => setTimeout(r, 25)) }
  throw new Error(`${what} did not happen. Last value: ${JSON.stringify(last)?.slice(0, 400)}`)
}
