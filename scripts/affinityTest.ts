// Monsters resist, dread or ignore some kinds of damage.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, adjustForAffinity, resolveAbility } from '../shared/rules.js'

const skel: any = { id: 's', name: 'Skeletal Legionary', template: 'skeleton_warrior', faction: 'enemy', hp: 40, maxHp: 40, defense: 1, x: 1, z: 0, conditions: [], attributes: {} }

test('half, double or nothing', () => {
  assert.deepEqual(adjustForAffinity(skel, 9, 'piercing'), { amount: 4, tag: 'resisted' })
  assert.deepEqual(adjustForAffinity(skel, 9, 'bludgeoning'), { amount: 18, tag: 'vulnerable' })
  assert.deepEqual(adjustForAffinity(skel, 9, 'poison'), { amount: 0, tag: 'immune' })
  assert.deepEqual(adjustForAffinity(skel, 9, 'fire'), { amount: 9, tag: '' })
  assert.deepEqual(adjustForAffinity({ ...skel, template: undefined }, 9, 'piercing'), { amount: 9, tag: '' })
})

test('an attack outcome reports the adjusted damage', () => {
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 16, agility: 16 } }
  const ab = Object.values(ABILITIES).find((a: any) => a.kind === 'attack' && a.damageType === 'bludgeoning' && a.target === 'enemy' && a.range <= 1 && !a.radius)!
  let seen = false
  for (let i = 0; i < 30 && !seen; i++) {
    const out = resolveAbility(hero, ab, [{ ...skel }], { others: [hero] })
    const dmg = out.effects.find((f: any) => f.type === 'damage' && f.targetId === 's') as any
    if (dmg) {
      seen = true
      assert.ok(out.lines.some((l) => /vulnerable to bludgeoning/.test(l)), out.lines.join(' | '))
      assert.ok(out.lines.some((l) => l.includes(`for ${dmg.amount}`)), out.lines.join(' | '))
    }
  }
  assert.ok(seen)
})

test('fire, bleeding and other typed damage outside attacks respects immunity too, without doubling', async () => {
  const { applyEffect, createStarterGameState } = await import('../shared/state.js')
  const s: any = createStarterGameState()
  s.entities.d = { id: 'd', name: 'Infernal Fire Drake', template: 'fire_drake', faction: 'enemy', hp: 30, maxHp: 30, x: 0, z: 0, conditions: [], attributes: {} }
  applyEffect(s, { type: 'damage', targetId: 'd', amount: 8, damageType: 'fire' })
  assert.equal(s.entities.d.hp, 30)
  applyEffect(s, { type: 'damage', targetId: 'd', amount: 5, damageType: 'cold' })
  assert.equal(s.entities.d.hp, 20)
  applyEffect(s, { type: 'damage', targetId: 'd', amount: 5, damageType: 'cold', affinityDone: true })
  assert.equal(s.entities.d.hp, 15)
})
