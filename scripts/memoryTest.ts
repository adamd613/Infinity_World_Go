// DM memory: facts ledger and per-NPC interaction memory reach the DM's context.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { addFact, applyStoryBeat, recordNpcInteraction } from '../shared/storyEngine.js'
import { buildStateContext } from '../shared/aiPrompts.js'

test('facts are recorded, deduplicated, capped and shown to the DM', () => {
  const state: any = createStarterGameState()
  addFact(state, 'The lock-keeper Wenna is the guildmaster\'s sister.')
  addFact(state, 'The lock-keeper Wenna is the guildmaster\'s sister!')
  assert.equal(state.facts.length, 1)
  applyStoryBeat(state, { type: 'story_beat', action: 'add_fact', summary: 'The vault key hangs behind the altar.' } as any)
  assert.equal(state.facts.length, 2)
  for (let i = 0; i < 40; i++) addFact(state, `Distinct fact number ${i} about tunnels ${i}`)
  assert.equal(state.facts.length, 30)
  assert.match(buildStateContext(state), /ESTABLISHED FACTS/)
})

test('an NPC remembers exchanges with the party and the DM sees it while they are present', () => {
  const state: any = createStarterGameState()
  const npc: any = Object.values(state.entities).find((e: any) => e.faction === 'npc')
  assert.ok(npc, 'starter scene has an NPC')
  recordNpcInteraction(state, { speakerId: npc.id, message: 'Where is your partner?', narration: 'He spits on the floor. "Dead, thanks to that rune." He looks away.', actorName: 'Rowan' })
  recordNpcInteraction(state, { message: `I hand ${npc.name.split(' ')[0]} a healing potion.`, narration: 'Grateful, he drinks it.' })
  const mem: any = Object.values(state.recurringNpcs).find((m: any) => m.name === npc.name)
  assert.equal(mem.interactions.length, 2)
  assert.match(mem.interactions[0], /Rowan said "Where is your partner\?"/)
  assert.match(mem.interactions[0], /Dead, thanks to that rune/)
  const ctx = buildStateContext(state)
  assert.match(ctx, /WHAT THE NPCS HERE REMEMBER/)
  assert.match(ctx, /healing potion/)
})
