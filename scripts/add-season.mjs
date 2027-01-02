// Puts a new season into the newest list and writes the result as the next one, ready for a release.
//   node scripts/add-season.mjs frost.json
// The file holds the season: { "item": "frost", "name": "Frost", "color": "9fe8ff", "light": "e4f9ff", "track": "standard" }
// `track` names one of the list, or is a whole one of its own: { "item": "short", "weeks": 2, "levels": [{ "goals": 2, "free": { "steps": 1 } }, …], "extra": … }
// `place` is its place in the order, counted from 1. Without it the season comes after all others.
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'

const sort = v => Array.isArray(v) ? v.map(sort) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sort(v[k])])) : v
/** The same list with one more season, under a new ID. The release service checks the result. */
// @spec CAT-PUB-109
export function withSeason(list, { place, track, ...season }, catalogId) {
  const c = structuredClone(list), own = typeof track === 'object'
  if (c.pass.seasons.some(s => s.item === season.item)) throw new Error(`The list already has the season ${season.item}.`)
  if (own ? c.pass.tracks.some(t => t.item === track.item) : !c.pass.tracks.some(t => t.item === track)) throw new Error(own ? `The list already has the track ${track.item}.` : `The list has no track ${track}.`)
  if (own) c.pass.tracks.push(track)
  c.pass.seasons.splice(place === undefined ? c.pass.seasons.length : place - 1, 0, { ...season, track: own ? track.item : track })
  return { ...c, catalogId }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  if (!process.argv[2]) { console.error('Name the file with the season: node scripts/add-season.mjs frost.json'); process.exit(1) }
  const folder = 'engine/catalogs', newest = Math.max(...readdirSync(folder).map(f => Number(f.match(/^season\.(\d+)\.json$/)?.[1] ?? 0))), id = `season.${newest + 1}`
  const list = withSeason(JSON.parse(readFileSync(`${folder}/season.${newest}.json`, 'utf8')), JSON.parse(readFileSync(process.argv[2], 'utf8')), id)
  writeFileSync(`${folder}/${id}.json`, JSON.stringify(sort(list)))
  console.log(`${folder}/${id}.json\n${list.pass.seasons.map((s, i) => `${i + 1}. ${s.name}, ${s.track}`).join('\n')}`)
}
