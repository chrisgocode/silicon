import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'
import { expect, test } from 'vitest'

// The drawings themselves, which the app's logic tests on Linux cannot read.
const WIDTH = 192, HEIGHT = 154, FRAMES = 8
/** Loops of a scene: at rest and under Overclock. The room keeps its names. */
const SCENES: Record<string, [string, string]> = { room: ['room', 'hot'], hall: ['hall', 'hallHot'], road: ['road', 'roadHot'], orbit: ['orbit', 'orbitHot'], cold: ['cold', 'coldHot'], mind: ['mind', 'mindHot'] }

/** Pixels of an 8 bit PNG with or without a palette, as 0xRRGGBB. */
function pixels(name: string): Uint32Array {
  const file = readFileSync(new URL(`../Sources/SiliconGame/Resources/Arcade/${name}.png`, import.meta.url)), data: Buffer[] = []
  let palette = Buffer.alloc(0), width = 0, height = 0, kind = 0
  for (let at = 8; at < file.length;) {
    const size = file.readUInt32BE(at), type = file.toString('latin1', at + 4, at + 8), body = file.subarray(at + 8, at + 8 + size)
    if (type === 'IHDR') { width = body.readUInt32BE(0); height = body.readUInt32BE(4); kind = body[9]!; expect([body[8], body[12]], `${name} has 8 bits and no interlacing`).toEqual([8, 0]) }
    if (type === 'PLTE') palette = body
    if (type === 'IDAT') data.push(body)
    at += size + 12
  }
  expect([width, height], name).toEqual([WIDTH, HEIGHT])
  const step = ({ 2: 3, 3: 1, 6: 4 } as Record<number, number>)[kind]!, raw = inflateSync(Buffer.concat(data)), row = width * step, out = Buffer.alloc(row * height)
  for (let y = 0; y < height; y++) for (let x = 0; x < row; x++) {
    const a = x < step ? 0 : out[y * row + x - step]!, b = y ? out[(y - 1) * row + x]! : 0, c = y && x >= step ? out[(y - 1) * row + x - step]! : 0, p = a + b - c, [pa, pb, pc] = [Math.abs(p - a), Math.abs(p - b), Math.abs(p - c)]
    out[y * row + x] = raw[y * (row + 1) + 1 + x]! + [0, a, b, (a + b) >> 1, pa <= pb && pa <= pc ? a : pb <= pc ? b : c][raw[y * (row + 1)]!]!
  }
  return Uint32Array.from({ length: width * height }, (_, i) => kind === 3 ? palette.readUIntBE(out[i]! * 3, 3) : out.readUIntBE(i * step, 3))
}
/** The share of pixels that differ, in the first rows. */
const differ = (a: Uint32Array, b: Uint32Array, rows = HEIGHT) => { let n = 0; for (let i = 0; i < rows * WIDTH; i++) if (a[i] !== b[i]) n++; return n / (rows * WIDTH) }

// Pins: Build shows the upper half of a scene (client, Scenes).
// @spec CLI-PIC-068
test.each(Object.entries(SCENES))('the loops of %s close and Overclock can be seen', (_, names) => {
  const [calm, hot] = names.map(n => Array.from({ length: FRAMES }, (_, i) => pixels(n + i))) as [Uint32Array[], Uint32Array[]]
  for (const loop of [calm, hot]) {
    const steps = loop.map((f, i) => differ(f, loop[(i + 1) % FRAMES]!))
    expect(Math.min(...steps), 'every frame moves something').toBeGreaterThan(0)
    expect(steps.at(-1)!, 'the last frame leads into the first').toBeLessThanOrEqual(Math.max(...steps.slice(0, -1)))
  }
  for (let i = 0; i < FRAMES; i++) for (const rows of [HEIGHT, HEIGHT / 2]) expect(differ(calm[i]!, hot[i]!, rows), `frame ${i}, ${rows} rows`).toBeGreaterThanOrEqual(0.02)
})
