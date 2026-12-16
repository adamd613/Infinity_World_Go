// The pack knows where gear goes and never offers to wear coins.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { annotateGear, isItemEquipable } from '../shared/equipment.js'

test('annotateGear marks wearables with slot and bonuses, and leaves valuables alone', () => {
  const state: any = { inventory: [
    { name: 'Gold Coins', quantity: 50, kind: 'treasure' },
    { name: 'Iron Longsword', quantity: 1, kind: 'weapon' },
    { name: 'Tower Shield', quantity: 1, kind: 'armor' },
    { name: 'Silver Amulet of Warding', quantity: 1, kind: 'treasure' },
    { name: 'Healing Potion', quantity: 2, kind: 'potion' },
  ], entities: {} }
  annotateGear(state)
  const [coins, sword, shield, amulet, potion] = state.inventory
  assert.equal(coins.slot, undefined)
  assert.equal(isItemEquipable(coins), false)
  assert.equal(sword.slot, 'mainHand')
  assert.equal(shield.slot, 'offHand')
  assert.ok(shield.bonuses?.defense >= 1)
  assert.equal(amulet.slot, 'accessory')
  assert.equal(potion.slot, undefined)
  assert.equal(amulet.rarity, 'uncommon', 'a named magic item is at least uncommon')
  annotateGear(state)
  assert.equal(sword.slot, 'mainHand', 'idempotent')
})
