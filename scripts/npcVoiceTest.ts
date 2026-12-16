// Each NPC keeps one voice, chosen from their name and gender, never the narrator's.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { speakerVoice, splitNarrationAndDialogue } from '../server/tts.js'

test('same speaker, same voice; gender respected; narrator voice avoided', () => {
  const a = speakerVoice({ name: 'Wren Ashdown', gender: 'f' }, 'gemini', 'Kore')
  assert.equal(a, speakerVoice({ name: 'wren ashdown', gender: 'f' }, 'gemini', 'Kore'))
  assert.notEqual(a, 'Kore')
  assert.ok(['bm_george', 'bm_daniel', 'am_michael'].includes(speakerVoice({ name: 'Brother Aldous', gender: 'm' }, 'kokoro', 'bf_emma')))
  const names = ['Mara', 'Tobin', 'Hesk', 'Ysolde', 'Corvin', 'Ilsa', 'Garrick', 'Nell']
  assert.ok(new Set(names.map((n) => speakerVoice({ name: n }, 'gemini', 'Charon'))).size >= 4, 'NPCs get varied voices')
})

test('every quoted line from a known speaker uses that speaker voice', () => {
  const segs = splitNarrationAndDialogue('She looks up. "Who goes there?" A pause. "Answer me."', 'onyx', { name: 'Wren', gender: 'f' })
  const lines = segs.filter((s) => s.isDialogue)
  assert.equal(lines.length, 2)
  assert.equal(lines[0].kokoroVoice, lines[1].kokoroVoice)
  assert.ok(lines[0].kokoroVoice.startsWith('bf_') || lines[0].kokoroVoice.startsWith('af_'))
})
