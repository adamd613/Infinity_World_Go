// Game-level contract test. No provider keys, voice downloads or paid requests.
import { createServer } from 'node:http'
import { spawn } from 'node:child_process'
import { once } from 'node:events'
import assert from 'node:assert/strict'

const seen = []
function silence(seconds) {
  const size = 48000 * seconds
  const b = Buffer.alloc(44 + size)
  b.write('RIFF')
  b.writeUInt32LE(size + 36, 4)
  b.write('WAVEfmt ', 8)
  b.writeUInt32LE(16, 16)
  b.writeUInt16LE(1, 20)
  b.writeUInt16LE(1, 22)
  b.writeUInt32LE(24000, 24)
  b.writeUInt32LE(48000, 28)
  b.writeUInt16LE(2, 32)
  b.writeUInt16LE(16, 34)
  b.write('data', 36)
  b.writeUInt32LE(size, 40)
  return b
}
const server = createServer(async (req, res) => {
  if (req.url !== '/api/tts') return res.end('{"client":"infinity-godot"}')
  let body = ''
  for await (const chunk of req) body += chunk
  const {text} = JSON.parse(body)
  seen.push(text)
  const late = text.startsWith('Delayed')
  setTimeout(() => res.end(silence(late || text.startsWith('The old') ? 8 : 1)), late ? 700 : 5)
})
server.listen(0, '127.0.0.1')
await once(server, 'listening')
try {
  const game = spawn('godot', ['--path','godot_project','--','--iw-autotest','--iw-voice-test'],
    {env:{...process.env,IW_SERVER_PORT:String(server.address().port)},stdio:'inherit',timeout:30000})
  const [code] = await once(game, 'exit')
  assert.deepEqual(seen.slice(0,2), ['The old bell rings.', 'Delayed passage.'])
  assert.equal(seen.slice(2).join(''), 'The door opens. '.repeat(50).trim())
  assert.equal(code,0)
} finally {
  server.close()
}
