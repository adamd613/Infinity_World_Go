import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { setTimeout as delay } from 'node:timers/promises'
import { existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('.', import.meta.url)))
const win = process.platform === 'win32'
const release = existsSync('server/index.mjs')
const port = Number(process.env.IW_SERVER_PORT || 8791)
const game = release ? (win ? './InfinityWorld.exe' : './Infinity World.app/Contents/MacOS/Infinity World')
  : existsSync('/Applications/Godot.app/Contents/MacOS/Godot') ? '/Applications/Godot.app/Contents/MacOS/Godot' : 'godot'
async function healthy() {
  try {
    const response = await fetch('http://127.0.0.1:' + port + '/api/health', {signal: AbortSignal.timeout(1500)})
    return (await response.json()).client === 'infinity-godot'
  } catch { return false }
}
let server
try {
  if (!await healthy()) {
    server = spawn(process.execPath, release ? ['server/index.mjs'] : ['--import','tsx','server/index.ts'], {stdio:'inherit'})
    for (let i = 0; i < 60 && server.exitCode === null; i++) {
      await delay(250)
      if (await healthy()) break
    }
    if (!await healthy()) throw Error('Cannot reach Infinity World on port 8791. Check the server output above.')
  }
  const client = spawn(game, [...(release ? [] : ['--path','godot_project']), ...process.argv.slice(2)], {stdio:'inherit'})
  const [code] = await once(client, 'exit')
  process.exitCode = code ?? 1
} finally {
  server?.kill()
}
