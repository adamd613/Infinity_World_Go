// Sneak Attack: once a turn, with advantage or with an ally beside the target.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { sneakAttackDice } from '../shared/rules.js'

const rogue: any = { id: 'r', faction: 'party', archetype: 'shadowblade', level: 3, hp: 10, x: 0, z: 0 }
const foe: any = { id: 'f', faction: 'enemy', hp: 10, x: 1, z: 0 }
const ally: any = { id: 'a', faction: 'party', hp: 10, x: 2, z: 0 }
const opts = (extra: any = {}) => ({ attribute: 'agility', dice: '1d6', label: 'Twin Daggers', melee: true, others: [rogue, foe], ...extra }) as any

test('advantage or a flanking ally triggers it, scaled by level', () => {
  assert.equal(sneakAttackDice(rogue, foe, opts(), 'advantage'), '2d6')
  assert.equal(sneakAttackDice(rogue, foe, opts({ others: [rogue, foe, ally] }), 'none'), '2d6')
  assert.equal(sneakAttackDice(rogue, foe, opts(), 'none'), '', 'alone and no advantage')
})

test('never with disadvantage, a heavy weapon, twice a turn, or for a non-rogue', () => {
  assert.equal(sneakAttackDice(rogue, foe, opts({ others: [rogue, foe, ally] }), 'disadvantage'), '')
  assert.equal(sneakAttackDice(rogue, foe, opts({ attribute: 'might' }), 'advantage'), '')
  assert.equal(sneakAttackDice(rogue, foe, opts({ attackerResource: { sneakAttackUsed: true } }), 'advantage'), '')
  assert.equal(sneakAttackDice({ ...rogue, archetype: 'vanguard' }, foe, opts(), 'advantage'), '')
})
