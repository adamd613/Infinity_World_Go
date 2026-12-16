// Companion approval: capped swings, departure at Rival, and the DM sees what companions care about.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { applyCompanionApproval } from '../shared/storyEngine.js'
import { buildStateContext } from '../shared/aiPrompts.js'

function withCompanion() {
  const state: any = createStarterGameState()
  const leader = state.entities[state.leaderId]
  const comp = { ...leader, id: 'comp_ilyra', name: 'Ilyra Vey', isPlayer: false, bio: 'Devout healer who hates cruelty to the helpless.' }
  state.entities[comp.id] = comp
  state.partyIds.push(comp.id)
  return state
}

test('one choice moves approval at most 15 points', () => {
  const state = withCompanion()
  const r = applyCompanionApproval(state, 'Ilyra', -60, 'Kicked a beggar')!
  assert.equal(r.delta, -15)
  assert.equal(state.companionApproval.comp_ilyra.score, -5)
})

test('a companion pushed to Rival leaves the party but stays in the scene', () => {
  const state = withCompanion()
  let last: any
  for (let i = 0; i < 4; i++) last = applyCompanionApproval(state, 'Ilyra', -15, 'Cruelty')
  assert.equal(state.companionApproval.comp_ilyra.tier, 'Rival')
  assert.match(last.line, /leaves the party/)
  assert.ok(!state.partyIds.includes('comp_ilyra'))
  assert.equal(state.entities.comp_ilyra.faction, 'npc')
  assert.match(Object.values(state.recurringNpcs as Record<string, any>).find((m) => m.name === 'Ilyra Vey')!.summary, /Left the party/)
})

test('the DM sees what each companion cares about', () => {
  const state = withCompanion()
  applyCompanionApproval(state, 'Ilyra', 5, 'Shared bread')
  assert.match(buildStateContext(state, state.leaderId), /Cares about: Devout healer/)
})
