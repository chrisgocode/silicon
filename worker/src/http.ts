/** Problems, replies and strict JSON. */

const STATUS = {
  badInput: 400, unauthorized: 401, forbidden: 403, disabled: 403, notFound: 404,
  stalePosition: 409, staleComparison: 409, keyReuse: 409, gap: 409, busy: 409, conflict: 409, accountExists: 409, ownershipMismatch: 409,
  seasonClosed: 409, unsupportedVersion: 409, retired: 409, recoveryHold: 409, downloadProofRequired: 409,
  expired: 410, tooLarge: 413, mediaType: 415, illegalAction: 422, throttled: 429, internalFault: 500, unavailable: 503
} as const
const TITLE: Record<Code, string> = {
  badInput: 'The request is not valid', unauthorized: 'Sign in again', forbidden: 'This is not allowed', disabled: 'This is not available yet', notFound: 'Not found',
  stalePosition: 'The save has moved on', staleComparison: 'This comparison is out of date', keyReuse: 'This ID was already used for something else', gap: 'History is missing or overlaps',
  busy: 'Another upload is still open', conflict: 'This cannot be done now', accountExists: 'This Apple Account already has a save', ownershipMismatch: 'This belongs to another device',
  seasonClosed: 'The season is closed', unsupportedVersion: 'These rules cannot be used here', retired: 'These rules are retired', recoveryHold: 'The cloud save is being repaired',
  downloadProofRequired: 'Proof of the app download is needed', expired: 'This has expired', tooLarge: 'The request is too large', mediaType: 'Send plain JSON', illegalAction: 'The rules do not allow this',
  throttled: 'Too many requests', internalFault: 'Something went wrong', unavailable: 'Try again later'
}
export type Code = keyof typeof STATUS
export type Extra = { detail?: string; position?: unknown; expectedSequence?: number; nextChunk?: number; eventIndex?: number; reason?: string; conflictId?: string; comparisonId?: string; uploadId?: string; requiredBuild?: number; catalogId?: string; registeredAt?: string }

/** A failure that the contract names. */
// @spec ACC-HTTP-007, ACC-HTTP-014
export class Problem extends Error {
  constructor(readonly code: Code, readonly extra: Extra = {}, readonly retryAfter?: number) { super(code) }
}
export const problemBody = (code: Code, requestId: string, extra: Extra = {}) =>
  ({ type: `https://api.silicon.example/problems/${code}`, title: TITLE[code], status: STATUS[code], code, requestId, ...extra })

/** What an operation answers. It crosses between the Worker and player objects, so it is plain data. */
export interface Reply { status: number; body?: unknown; headers?: Record<string, string>; problem?: { code: Code; extra: Extra } }
export const ok = (body: unknown, status = 200, headers?: Record<string, string>): Reply => ({ status, body, ...(headers ? { headers } : {}) })
export const accepted = (body: unknown, retryAfter = 1): Reply => ok(body, 202, { 'Retry-After': String(retryAfter) })
export function failure(error: unknown): Reply {
  const p = error instanceof Problem ? error : new Problem('internalFault')
  const wait = p.retryAfter ?? (p.code === 'throttled' || p.code === 'unavailable' ? 30 : undefined)
  return { status: STATUS[p.code], problem: { code: p.code, extra: p.extra }, ...(wait ? { headers: { 'Retry-After': String(wait) } } : {}) }
}

/** Parses JSON whose numbers are whole and written the shortest way. Duplicate keys are an error, unlike in JSON.parse. */
// @spec ACC-HTTP-002
export function parseStrict(text: string): unknown {
  let at = 0
  const fail = (): never => { throw new Problem('badInput') }
  const space = () => { while (at < text.length && ' \t\n\r'.includes(text[at]!)) at++ }
  const string = () => {
    const start = at++
    while (at < text.length && text[at] !== '"') at += text[at] === '\\' ? 2 : 1
    at++
    try { const s = JSON.parse(text.slice(start, at)) as string; return s.isWellFormed() ? s : fail() } catch { return fail() }
  }
  const value = (depth: number): unknown => {
    if (depth > 24) fail()
    space()
    const c = text[at]
    if (c === '"') return string()
    if (c === '{') {
      const o: Record<string, unknown> = Object.create(null)
      at++; space()
      if (text[at] === '}') { at++; return { ...o } }
      for (;;) {
        space()
        if (text[at] !== '"') fail()
        const key = string()
        if (key in o || key === '__proto__') fail()
        space()
        if (text[at++] !== ':') fail()
        o[key] = value(depth + 1)
        space()
        const next = text[at++]
        if (next === '}') return { ...o }
        if (next !== ',') fail()
      }
    }
    if (c === '[') {
      const a: unknown[] = []
      at++; space()
      if (text[at] === ']') { at++; return a }
      for (;;) {
        a.push(value(depth + 1)); space()
        const next = text[at++]
        if (next === ']') return a
        if (next !== ',') fail()
      }
    }
    for (const [word, v] of [['true', true], ['false', false], ['null', null]] as const) if (text.startsWith(word, at)) { at += word.length; return v }
    const number = /(0|[1-9]\d{0,15})(?![\d.eE])/y
    number.lastIndex = at
    const m = number.exec(text)
    if (!m || !Number.isSafeInteger(Number(m[1]))) return fail()
    at = number.lastIndex
    return Number(m[1])
  }
  const result = value(0)
  space()
  return at === text.length ? result : fail()
}
/** Reads a JSON body without holding more than the limit. */
// @spec ACC-HTTP-003, ACC-HTTP-004, ACC-HTTP-008
export async function readBody(request: Request, limit: number): Promise<unknown> {
  if (request.headers.has('Content-Encoding') || !/^application\/json\s*(;\s*charset=utf-8\s*)?$/i.test(request.headers.get('Content-Type') ?? '')) throw new Problem('mediaType')
  const parts: Uint8Array[] = []
  let size = 0
  const reader = request.body?.getReader()
  while (reader) {
    const { done, value } = await reader.read()
    if (done) break
    size += value.length
    if (size > limit) { await reader.cancel(); throw new Problem('tooLarge') }
    parts.push(value)
  }
  const all = new Uint8Array(size)
  let at = 0
  for (const p of parts) { all.set(p, at); at += p.length }
  let text: string
  try { text = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(all) } catch { throw new Problem('badInput') }
  return parseStrict(text)
}
/** RFC 8785 for the values SILICON uses: whole numbers, and keys in code unit order. */
export function canonical(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonical).join(',')}]`
  if (value && typeof value === 'object') return `{${Object.entries(value).filter(([, v]) => v !== undefined).sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, v]) => `${JSON.stringify(k)}:${canonical(v)}`).join(',')}}`
  return JSON.stringify(value)
}
/** One line for the operator. Never include credentials, history, Apple data or bodies. */
// @spec OPS-MON-001, OPS-PRIV-001
export const alert = (name: string, details: Record<string, string | number> = {}) => console.error(JSON.stringify({ alert: name, ...details }))
