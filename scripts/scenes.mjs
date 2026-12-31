// Draws the scenes around the machine as the PNG frames that the app ships: 192 by 154 whole pixels, eight frames, once at rest and once under Overclock.
// The drawings live in docs/ideas/networks-scenes.html, so the page and the app show the same. Usage: node scripts/scenes.mjs [--check]
import { readFileSync, writeFileSync } from 'node:fs'
import { deflateSync } from 'node:zlib'

const W = 192, H = 154, folder = new URL('../ios/Sources/SiliconGame/Resources/Arcade/', import.meta.url)
const names = { dataCenter: 'hall', edgeNetwork: 'road', computeGrid: 'orbit', quantumComputer: 'cold', neuralNetwork: 'mind',
  artificialIntelligence: 'books', generalIntelligence: 'garden', superintelligence: 'tower', autonomousFactory: 'works', planetaryNetwork: 'sea', planetaryComputer: 'globe',
  orbitalComputer: 'dock', lunarGrid: 'crater', dysonSwarm: 'star', matrioshkaBrain: 'shells', interstellarNetwork: 'gulf',
  galacticIntelligence: 'arms', blackHoleComputer: 'hole', realitySimulator: 'bench', universeEngine: 'worlds', digitalSingularity: 'edge', home: 'home' }
const page = readFileSync(new URL('../docs/ideas/networks-scenes.html', import.meta.url), 'utf8'), from = page.indexOf('const SCREEN='), start = page.indexOf('const SCENES=', from)
// The end of the object that holds the scenes, without the rest of the page.
let end = page.indexOf('{', start), depth = 0
do { depth += page[end] === '{' ? 1 : page[end] === '}' ? -1 : 0; end++ } while (depth > 0)
const SCENES = new Function(page.slice(from, end) + ';return SCENES')()

/** The part of a canvas that the scenes use: filled rectangles on whole pixels. */
class Canvas {
  pixels = new Uint32Array(W * H); fillStyle = '#000000'
  fillRect(x, y, w, h) {
    if (![x, y, w, h].every(Number.isInteger)) throw new Error(`not whole: ${[x, y, w, h]}`)
    const color = parseInt(this.fillStyle.slice(1), 16)
    if (!/^#[0-9a-f]{6}$/i.test(this.fillStyle)) throw new Error(`no plain color: ${this.fillStyle}`)
    for (let j = Math.max(0, y); j < Math.min(H, y + h); j++) for (let i = Math.max(0, x); i < Math.min(W, x + w); i++) this.pixels[j * W + i] = color
  }
}
const crc = bytes => { let c = -1; for (const b of bytes) { c ^= b; for (let k = 0; k < 8; k++) c = c & 1 ? (c >>> 1) ^ 0xedb88320 : c >>> 1 } return ~c >>> 0 }
const chunk = (type, data) => { const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8); out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc(body), body.length + 4); return out }
/** With a palette where the colors allow it, which is a third of the size. */
function png(pixels) {
  const colors = [...new Set(pixels)], small = colors.length <= 256, index = new Map(colors.map((c, i) => [c, i])), size = small ? 1 : 3, raw = Buffer.alloc(H * (W * size + 1))
  pixels.forEach((c, i) => { const at = Math.floor(i / W) * (W * size + 1) + 1 + i % W * size; if (small) raw[at] = index.get(c); else raw.writeUIntBE(c, at, 3) })
  const head = Buffer.alloc(13); head.writeUInt32BE(W); head.writeUInt32BE(H, 4); head.set([8, small ? 3 : 2, 0, 0, 0], 8)
  const table = Buffer.alloc(colors.length * 3); colors.forEach((c, i) => small && table.writeUIntBE(c, i * 3, 3))
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), ...(small ? [chunk('PLTE', table)] : []), chunk('IDAT', deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))])
}
let total = 0, old = 0
for (const [stage, name] of Object.entries(names)) {
  const rest = []
  for (const hot of [false, true]) for (let f = 0; f < 8; f++) {
    const c = new Canvas(); SCENES[stage](c, (f + 1) % 8, hot) // The largest change of some loops is from the last drawing to the first, so the frames start at the second (CLI-PIC-068).
    const data = png(c.pixels), file = new URL(`${name}${hot ? 'Hot' : ''}${f}.png`, folder); total += data.length
    if (process.argv.includes('--check')) { try { if (!readFileSync(file).equals(data)) old++ } catch { old++ } } else writeFileSync(file, data)
    if (!hot) rest.push(c.pixels); else { const part = from => { let n = 0, all = 0; for (let i = from; i < W * H; i++) { all++; if (c.pixels[i] !== rest[f][i]) n++ } return n / all }; if (part(0) < 0.02) { console.error(`${name} ${f}: Overclock changes only ${(part(0) * 100).toFixed(1)}%`); process.exitCode = 1 } }
  }
}
console.log(`${Object.keys(names).length * 16} frames, ${total} bytes`)
if (old) { console.error(`${old} frames are not those of the drawings. Run node scripts/scenes.mjs.`); process.exitCode = 1 }
