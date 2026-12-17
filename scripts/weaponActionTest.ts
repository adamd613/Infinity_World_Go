// The weapon in hand grants its weapon action; Lacerate makes foes bleed.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { syncWeaponAction, weaponFamily } from '../shared/rules.js'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

test('weapon families from names', () => {
  assert.equal(weaponFamily({ name: 'Oak War Mace' }), 'bludgeon')
  assert.equal(weaponFamily({ name: 'Iron Broadsword' }), 'blade')
  assert.equal(weaponFamily({ name: 'Twin Shadow Daggers' }), 'point')
  assert.equal(weaponFamily({ name: 'Yew Composite Longbow' }), 'bow')
  assert.equal(weaponFamily({ name: 'Carved Ley-Staff' }), 'staff')
  assert.equal(weaponFamily({ name: 'Wand of Ember Sparks' }), undefined)
  assert.equal(weaponFamily({ name: 'Rod of Dark Omens' }), undefined)
})

test('swapping weapons swaps the action', () => {
  const e: any = { faction: 'party', abilities: ['dash'], equipment: { mainHand: { name: 'Oak War Mace' } } }
  syncWeaponAction(e)
  assert.deepEqual(e.abilities, ['dash', 'concussive_smash'])
  e.equipment.mainHand = { name: 'Hunting Hatchet' }
  syncWeaponAction(e)
  assert.deepEqual(e.abilities, ['dash', 'lacerate'])
  delete e.equipment.mainHand
  syncWeaponAction(e)
  assert.deepEqual(e.abilities, ['dash'])
})

test('a bleeding foe loses HP at the start of its turn', () => {
  const s: any = createStarterGameState()
  const [a] = s.partyIds
  const hero = s.entities[a]
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 30, maxHp: 30, defense: 10, speed: 0, x: hero.x + 1, z: hero.z, conditions: [{ id: 'bleeding', name: 'Bleeding', turns: 3 }], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
  let st = s
  for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
  assert.ok(st.log.some((l: any) => /Ghoul bleeds for/.test(l.text)), st.log.slice(-6).map((l: any) => l.text).join(' | '))
  assert.ok(st.entities.foe.hp < 30)
})

test('heroes get the action for their starting weapon', () => {
  const s: any = createStarterGameState()
  const out = executeGameAction({ action: 'end_turn', state: s, actorId: s.partyIds[0] } as any)
  for (const id of out.state.partyIds) {
    const h = out.state.entities[id]
    if (weaponFamily(h.equipment?.mainHand)) assert.ok(h.abilities.some((x: string) => ['concussive_smash', 'lacerate', 'piercing_lunge', 'topple', 'hamstring_shot'].includes(x)), h.name)
  }
})
