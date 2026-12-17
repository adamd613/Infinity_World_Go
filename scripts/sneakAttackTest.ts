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

test('Colossus Slayer: a level 3 ranger adds 1d8 against a wounded foe, once a turn', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const ranger: any = { id: 'r', name: 'Ranger', faction: 'party', archetype: 'ranger', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { agility: 16 } }
  const foe: any = { id: 'f', name: 'Ogre', faction: 'enemy', hp: 30, maxHp: 50, defense: 5, x: 4, z: 0, conditions: [], attributes: {} }
  const res: any = {}
  const a = resolveAttack(ranger, foe, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, attackerResource: res, rng: () => 0.5 } as any)
  assert.ok(a.lines.some((l) => /Colossus Slayer/.test(l)))
  const b = resolveAttack(ranger, foe, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, attackerResource: res, rng: () => 0.5 } as any)
  assert.ok(!b.lines.some((l) => /Colossus Slayer/.test(l)))
  const fresh = resolveAttack(ranger, { ...foe, hp: 50 }, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, attackerResource: {}, rng: () => 0.5 } as any)
  assert.ok(!fresh.lines.some((l) => /Colossus Slayer/.test(l)))
})
