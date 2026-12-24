// Sends a new build to TestFlight without Xcode Cloud: copies the project to the Mac, builds it there and lets Apple sign and accept it.
// The key stays outside the project in ~/.config/silicon/builds-key.json. The Mac gets a copy through stdin only for the upload, and deletes it when the upload ends.
// Usage: node scripts/testflight.mjs [latest Xcode Cloud build number]   (the new build must be higher; node scripts/cloud.mjs shows it)
import { spawnSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { homedir } from 'node:os'

const cloud = process.argv[2]
if (cloud && !/^\d+$/.test(cloud)) throw new Error('The build number of Xcode Cloud has only digits')
const build = cloud ? `BUILD=${cloud}.${Math.floor(Date.now() / 60000)} ` : '' // The next cloud build is higher again.
const { keyId, issuerId, privateKey } = JSON.parse(readFileSync(`${homedir()}/.config/silicon/builds-key.json`, 'utf8'))
const run = (name, command, args, input) => {
  const r = spawnSync(command, args, { input, encoding: 'utf8', maxBuffer: 1 << 28 }), text = (r.stdout + r.stderr).replaceAll(keyId, '<key>').replaceAll(issuerId, '<issuer>')
  if (r.status) { console.error(text.slice(-4000)); throw new Error(`${name} failed`) }
  console.log(name, 'done'); return text
}
run('Copy', 'rsync', ['-a', '-c', '--exclude', '.build', '--exclude', '.swiftpm', '--exclude', 'target', '--exclude', '.engine-*', '--relative', 'ios', 'scripts', 'engine/rust', 'engine/catalogs', 'engine/corpus', 'mac:Developer/Silicon/'])
console.log(run('Build', 'ssh', ['mac', `${build}~/Developer/Silicon/scripts/testflight.sh archive`]).split('\n').filter(l => /^\d{8}\.\d+$|^https/.test(l)).join(' '))
const remote = 'umask 077; D=$(mktemp -d); trap \'rm -rf "$D"\' EXIT; IFS= read -r ASC_KEY_ID; IFS= read -r ASC_ISSUER_ID; cat > "$D/key.p8"; export ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_FILE="$D/key.p8"; ~/Developer/Silicon/scripts/testflight.sh upload </dev/null 2>&1'
run('Upload', 'ssh', ['mac', remote], `${keyId}\n${issuerId}\n${privateKey}`)
