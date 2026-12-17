// Dodge: attacks against a dodging hero have disadvantage.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, resolveAttack } from '../shared/rules.js'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

test('Dodge puts the hero in a dodging stance for a turn', () => {
  const s: any = createStarterGameState()
  const [a] = s.partyIds
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 18, maxHp: 18, x: 20, z: 20, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
  assert.ok(ABILITIES.dodge)
  const out = executeGameAction({ action: 'ability', state: s, actorId: a, abilityId: 'dodge', targetId: a } as any)
  assert.ok(out.state.entities[a].conditions.some((c: any) => c.id === 'dodging'), out.systemMessages.join(' | '))
})

test('attacks against a dodger roll with disadvantage', () => {
  const foe: any = { id: 'f', name: 'Ghoul', faction: 'enemy', hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { might: 12 } }
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', hp: 10, maxHp: 10, defense: 12, x: 1, z: 0, conditions: [{ id: 'dodging', name: 'Dodging', turns: 1 }], attributes: {} }
  const out = resolveAttack(foe, hero, { attribute: 'might', dice: '1d6', label: 'Claw', melee: true })
  assert.match(out.rolls[0].label, /disadvantage/)
})
