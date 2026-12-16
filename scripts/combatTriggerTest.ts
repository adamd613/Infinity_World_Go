// Attacking someone who is present starts combat even if the model forgot to call trigger_combat.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { reconcileCombatEffects } from '../shared/aiGeminiShared.js'

function run(message: string, mutate?: (s: any) => void) {
  const state: any = createStarterGameState()
  mutate?.(state)
  const effects: any[] = []
  reconcileCombatEffects(effects, { state, message, kind: 'action' } as any, 'Steel rings out.')
  return { effects, state }
}

test('attacking a hostile starts combat', () => {
  const st: any = createStarterGameState()
  const foe: any = Object.values(st.entities).find((e: any) => e.faction === 'enemy')
  assert.ok(foe, 'starter scene has an enemy')
  assert.ok(run(`I draw my weapon and attack ${foe.name}.`).effects.some((e) => e.type === 'start_combat'))
})

test('attacking a neutral NPC turns them hostile and starts combat', () => {
  const st: any = createStarterGameState()
  const npc: any = Object.values(st.entities).find((e: any) => e.faction === 'npc')
  const a = run(`I punch ${npc.name} in the face.`)
  assert.ok(a.effects.some((e) => e.type === 'set_disposition' && e.disposition === 'hostile'))
  assert.ok(a.effects.some((e) => e.type === 'start_combat'))
})

test('figurative strikes and attacks on objects do not start combat', () => {
  const st: any = createStarterGameState()
  const npc: any = Object.values(st.entities).find((e: any) => e.faction === 'npc')
  assert.equal(run(`I strike a deal with ${npc.name}.`).effects.length, 0)
  assert.equal(run('I attack the door with my axe.').effects.length, 0)
  assert.equal(run('I look around the chamber.').effects.length, 0)
})
