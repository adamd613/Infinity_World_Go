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

function lockedChestState(withPicks: boolean): any {
  const s: any = createStarterGameState()
  s.inventory = s.inventory.filter((i: any) => !/lockpick|thieves/i.test(i.name))
  if (withPicks) s.inventory.push({ name: 'Lockpicks', quantity: 3, kind: 'misc' })
  for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
  const hero = s.entities[s.partyIds[0]]
  s.scene.interactables.push({ id: 'lc', type: 'chest', name: 'Iron Strongbox', x: hero.x + 1, z: hero.z, state: 'locked' })
  return s
}

test('a locked chest without lockpicks gets forced, never stuck', () => {
  let s = lockedChestState(false)
  const hero = s.partyIds[0]
  let opened = false
  for (let i = 0; i < 40 && !opened; i++) {
    const out = executeGameAction({ action: 'interact', state: s, actorId: hero, interactableId: 'lc' } as any)
    s = out.state
    opened = s.scene.interactables.find((x: any) => x.id === 'lc').state === 'open'
    if (i === 0) assert.ok(out.rolls.some((r: any) => /Force/.test(r.label)), 'first try forces it')
  }
  assert.ok(opened)
})

test('picking needs lockpicks, and a failed pick can snap one', () => {
  const s = lockedChestState(false)
  const out = executeGameAction({ action: 'interact', state: s, actorId: s.partyIds[0], interactableId: 'lc', interactMode: 'lockpick' } as any)
  assert.ok(out.systemMessages.some((m: string) => /Nobody has lockpicks/.test(m)))
  let t = lockedChestState(true)
  for (let i = 0; i < 30 && t.scene.interactables.find((x: any) => x.id === 'lc').state === 'locked'; i++) {
    t = executeGameAction({ action: 'interact', state: t, actorId: t.partyIds[0], interactableId: 'lc' } as any).state
  }
  assert.equal(t.scene.interactables.find((x: any) => x.id === 'lc').state, 'open')
})

test('the dead cannot be healed, only revived with a Scroll of Revivify', () => {
  const s: any = createStarterGameState()
  const [a, b] = s.partyIds
  const dead = s.entities[b]
  dead.hp = 0
  dead.deathSaves = { successes: 0, failures: 3, dead: true }
  s.inventory.push({ name: 'Healing Draught', quantity: 1, kind: 'potion' })
  const potion = useInventoryItem(s, 'Healing Draught', b, a)
  assert.equal(potion.success, false)
  assert.equal(dead.hp, 0)
  s.inventory.push({ name: 'Scroll of Revivify', quantity: 1, kind: 'scroll' })
  const r = useInventoryItem(s, 'Scroll of Revivify', undefined, a)
  assert.equal(r.success, true, r.message)
  assert.equal(dead.hp, 1)
  assert.equal(dead.deathSaves, undefined)
})

test('in a fight, a potion for an ally must be handed over adjacent and costs the action', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  const [a, b] = s.partyIds.map((id: string) => s.entities[id])
  a.x = 5; a.z = 5; b.x = 9; b.z = 5; b.hp = 3
  s.entities.foe = { id: 'foe', name: 'Ogre', faction: 'enemy', disposition: 'hostile', hp: 50, maxHp: 50, defense: 10, x: 20, z: 20, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.inventory.push({ name: 'Healing Draught', quantity: 2, kind: 'potion' })
  s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'foe'], combatantResources: {} }
  const far = executeGameAction({ action: 'use_item', state: s, itemName: 'Healing Draught', actorId: a.id, targetId: b.id } as any)
  assert.ok(far.systemMessages.some((m: string) => /next to/.test(m)), far.systemMessages.join(' | '))
  far.state.entities[b.id].x = 6
  const near = executeGameAction({ action: 'use_item', state: far.state, itemName: 'Healing Draught', actorId: a.id, targetId: b.id } as any)
  assert.ok(near.state.entities[b.id].hp > 3)
  assert.equal(near.state.combat.combatantResources[a.id].actionAvailable, false)
  assert.equal(near.state.combat.combatantResources[a.id].bonusAvailable, true)
})

test('elixirs last until a long rest, one at a time', async () => {
  const { createStarterGameState, useInventoryItem, performLongRest } = await import('../shared/state.js')
  const { adjustForAffinity, initiativeBonus } = await import('../shared/rules.js')
  const s: any = createStarterGameState()
  const h = s.entities[s.partyIds[0]]
  h.attributes.might = 12
  s.inventory.push({ name: 'Elixir of Hill Giant Strength', quantity: 1, kind: 'potion' }, { name: 'Elixir of Fire Resistance', quantity: 1, kind: 'potion' })
  assert.ok(useInventoryItem(s, 'Elixir of Hill Giant Strength', h.id, h.id).success)
  assert.equal(h.attributes.might, 21)
  assert.ok(useInventoryItem(s, 'Elixir of Fire Resistance', h.id, h.id).success)
  assert.equal(h.attributes.might, 12) // the first one ended
  assert.equal(adjustForAffinity(h, 10, 'fire').amount, 5)
  s.inventory.push({ name: 'Rations', quantity: 10, kind: 'misc' })
  performLongRest(s, { force: true })
  assert.equal(h.elixir, undefined)
  assert.equal(adjustForAffinity(h, 10, 'fire').amount, 10)
  s.inventory.push({ name: 'Elixir of Vigilance', quantity: 1, kind: 'potion' })
  const before = initiativeBonus(h)
  useInventoryItem(s, 'Elixir of Vigilance', h.id, h.id)
  assert.equal(initiativeBonus(h), before + 5)
})
