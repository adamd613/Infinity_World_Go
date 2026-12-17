// Using items from the pack does what the item says, not "eat it for HP".
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState, itemUse, useInventoryItem } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

const give = (s: any, name: string, kind = 'misc', description = '') => s.inventory.push({ name, quantity: 1, kind, description })

test('each item does its own thing', () => {
  assert.equal(itemUse({ name: 'Greater Healing Draught', kind: 'potion' } as any).kind, 'heal')
  assert.deepEqual(itemUse({ name: 'Greater Healing Draught', kind: 'potion' } as any), { kind: 'heal', dice: 4, plus: 4, cost: 'bonus' })
  assert.equal(itemUse({ name: "Alchemist's Fire", kind: 'potion' } as any).kind, 'throw')
  assert.equal(itemUse({ name: 'Antitoxin', kind: 'potion' } as any).kind, 'cure_poison')
  assert.equal(itemUse({ name: 'Lockpick Roll', kind: 'misc' } as any).kind, 'none')
  assert.equal(itemUse({ name: 'Polished Garnet', kind: 'treasure' } as any).kind, 'none')
  assert.equal(itemUse({ name: 'Rations', kind: 'misc' } as any).kind, 'food')
})

test('nobody eats the lockpicks, and refusing keeps the item', () => {
  const s: any = createStarterGameState()
  give(s, 'Lockpick Roll')
  const hero = s.entities[s.partyIds[0]]
  hero.hp = 1
  const r = useInventoryItem(s, 'Lockpick Roll', hero.id, hero.id)
  assert.equal(r.success, false)
  assert.equal(hero.hp, 1)
  assert.ok(s.inventory.some((i: any) => i.name === 'Lockpick Roll'))
})

test('antitoxin cures poison', () => {
  const s: any = createStarterGameState()
  give(s, 'Antitoxin', 'potion')
  const hero = s.entities[s.partyIds[0]]
  hero.conditions.push({ id: 'poisoned', name: 'Poisoned', turns: 3 })
  assert.equal(useInventoryItem(s, 'Antitoxin', hero.id, hero.id).success, true)
  assert.ok(!hero.conditions.some((c: any) => c.id === 'poisoned'))
})

test('a scroll of misty step moves the reader away from enemies', () => {
  const s: any = createStarterGameState()
  give(s, 'Scroll of Misty Step', 'scroll')
  const hero = s.entities[s.partyIds[0]]
  const before = { x: hero.x, z: hero.z }
  const r = useInventoryItem(s, 'Scroll of Misty Step', hero.id, hero.id)
  assert.equal(r.success, true, r.message)
  assert.notDeepEqual({ x: hero.x, z: hero.z }, before)
})

test('in a fight a potion takes the bonus action, and only on your turn', () => {
  const s: any = createStarterGameState()
  const [a, b] = s.partyIds
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 18, maxHp: 18, x: 15, z: 15, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [a, b, 'foe'], combatantResources: {} }
  s.inventory.push({ name: 'Healing Draught', quantity: 2, kind: 'potion' })
  s.entities[a].hp = 2
  const first = executeGameAction({ action: 'use_item', state: s, actorId: a, itemName: 'Healing Draught' } as any)
  assert.ok(first.state.entities[a].hp > 2)
  const second = executeGameAction({ action: 'use_item', state: first.state, actorId: a, itemName: 'Healing Draught' } as any)
  assert.ok(second.systemMessages.some((m: string) => /bonus action/.test(m)), second.systemMessages.join(' | '))
})
