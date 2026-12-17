// Concentration: one spell at a time, damage can break it, and breaking it clears its effects.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, resolveAbility } from '../shared/rules.js'
import { applyEffect } from '../shared/state.js'

function setup(): any {
  const caster = { id: 'w', name: 'Morwen', faction: 'party', hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], abilities: ['hex', 'hunters_mark'], attributes: { resilience: 10, presence: 14, awareness: 14 } }
  const a = { id: 'a', name: 'Ghoul A', faction: 'enemy', hp: 20, maxHp: 20, x: 2, z: 0, conditions: [], attributes: {} }
  const b = { id: 'b', name: 'Ghoul B', faction: 'enemy', hp: 20, maxHp: 20, x: 3, z: 0, conditions: [], attributes: {} }
  return { entities: { w: caster, a, b }, partyIds: ['w'], log: [], combat: { active: true } }
}
const cast = (s: any, ab: string, target: string) => {
  for (const fx of resolveAbility(s.entities.w, ABILITIES[ab], [s.entities[target]], { rng: () => 0.5 }).effects) applyEffect(s, fx)
}
const has = (e: any, id: string) => e.conditions.some((c: any) => c.id === id)

test('hex puts the caster in concentration', () => {
  const s = setup()
  cast(s, 'hex', 'a')
  assert.ok(has(s.entities.a, 'hexed'))
  const held = s.entities.w.conditions.find((c: any) => c.id === 'concentrating')
  assert.match(held.name, /Hex/)
})

test("a second concentration spell ends the first", () => {
  const s = setup()
  cast(s, 'hex', 'a')
  cast(s, 'hunters_mark', 'b')
  assert.ok(!has(s.entities.a, 'hexed'), 'the hex is gone')
  assert.ok(has(s.entities.b, 'marked'))
  assert.match(s.entities.w.conditions.find((c: any) => c.id === 'concentrating').name, /Hunter/)
})

test('a big hit can break concentration, and it always breaks at 0 HP', () => {
  const s = setup()
  cast(s, 'hex', 'a')
  const lines = applyEffect(s, { type: 'damage', targetId: 'w', amount: 19 } as any)
  assert.ok(lines.some((l) => l.startsWith('🔮')), 'a save is rolled')
  cast(s, 'hex', 'a')
  applyEffect(s, { type: 'damage', targetId: 'w', amount: 50 } as any)
  assert.ok(!has(s.entities.w, 'concentrating'))
  assert.ok(!has(s.entities.a, 'hexed'))
})

test('plain buffs are not concentration', () => {
  assert.equal(ABILITIES['hide'].concentration, undefined)
  assert.equal(ABILITIES['hex'].concentration, true)
  assert.match(ABILITIES['hex'].description, /Concentration/)
})
