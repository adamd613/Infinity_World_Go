// Magic weapons add to attack and damage rolls made with them.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { weaponEnchant } from '../shared/equipment.js'
import { resolveAttack, weaponAttackEnchant } from '../shared/rules.js'

test('enchantment from name or rarity', () => {
  assert.equal(weaponEnchant({ name: 'Longsword +2', quantity: 1, kind: 'weapon', slot: 'mainHand' }), 2)
  assert.equal(weaponEnchant({ name: 'Moonblade', quantity: 1, kind: 'weapon', slot: 'mainHand', rarity: 'epic' }), 2)
  assert.equal(weaponEnchant({ name: 'Iron Broadsword', quantity: 1, kind: 'weapon', slot: 'mainHand', rarity: 'common' }), 0)
  assert.equal(weaponEnchant({ name: 'Ring +1', quantity: 1, kind: 'treasure', slot: 'accessory' }), 0)
})

test('applies to weapon attacks only', () => {
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 1, hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { might: 10 }, equipment: { mainHand: { name: 'Warhammer +3', quantity: 1, kind: 'weapon', slot: 'mainHand' } } }
  assert.equal(weaponAttackEnchant(hero, 'might', 'bludgeoning'), 3)
  assert.equal(weaponAttackEnchant(hero, 'intellect', 'fire'), 0)
  const foe: any = { id: 'f', name: 'Dummy', faction: 'enemy', hp: 99, maxHp: 99, defense: 1, x: 1, z: 0, conditions: [], attributes: {} }
  const out = resolveAttack(hero, foe, { attribute: 'might', dice: '1d1', damageType: 'bludgeoning', label: 'Smash', melee: true, rng: () => 0.5 })
  assert.match(out.rolls[0].label, /\+3 weapon/)
  const dmg = out.effects.find((e: any) => e.type === 'damage') as any
  assert.ok(dmg.amount >= 4, String(dmg.amount))
})
