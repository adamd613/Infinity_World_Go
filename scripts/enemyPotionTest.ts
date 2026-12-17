// Some foes carry a Healing Draught: they drink it when badly hurt, and drop it if they never do.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createEnemy } from '../shared/rules.js'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

test('people carry potions, beasts do not', () => {
  assert.equal(createEnemy('gnarlkin_raider', 'g', undefined, 0, 0).potions, 1)
  assert.equal(createEnemy('owlbear', 'o', undefined, 0, 0).potions, undefined)
})

test('a badly hurt raider drinks on its turn', () => {
  const realRandom = Math.random
  Math.random = () => 0.42 // fixed dice: the rule under test, not the luck of the turn
  try {
  const s: any = createStarterGameState()
  const g = createEnemy('gnarlkin_raider', 'g', undefined, 25, 25)
  g.hp = 1
  s.entities.g = g
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'g'], combatantResources: {} }
  let st = s
  for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
  assert.ok(st.log.some((l: any) => /gulps down a Healing Draught/.test(l.text)), st.log.slice(-8).map((l: any) => l.text).join(' | '))
  assert.equal(st.entities.g.potions, 0)
    // It may be hurt again later in its turn (a hazard on its path), so check the healing itself.
    assert.ok(st.log.some((l: any) => /gulps down a Healing Draught and recovers [1-9]/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})
