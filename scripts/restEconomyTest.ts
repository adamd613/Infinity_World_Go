// Rest economy: two short rests per long rest, and a full long rest costs a Ration per hero.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState, performLongRest, performShortRest, rationsHeld } from '../shared/state.js'

function campState(rations: number): any {
  const s: any = createStarterGameState()
  s.scene.isCamp = true
  s.inventory = s.inventory.filter((i: any) => !/^rations?$/i.test(i.name))
  if (rations) s.inventory.push({ name: 'Rations', quantity: rations, kind: 'misc' })
  for (const id of s.partyIds) s.entities[id].hp = 1
  return s
}

test('two short rests, then the party must long rest', () => {
  const s: any = createStarterGameState()
  assert.equal(performShortRest(s).success, true)
  assert.equal(performShortRest(s).success, true)
  const third = performShortRest(s)
  assert.equal(third.success, false)
  assert.match(third.message, /Long Rest/)
  s.scene.isCamp = true
  performLongRest(s)
  assert.equal(s.shortRestsLeft, 2)
})

test('a full long rest eats one Ration per hero', () => {
  const s = campState(5)
  const res = performLongRest(s)
  assert.equal(res.partial, undefined)
  assert.equal(rationsHeld(s), 5 - s.partyIds.length)
  for (const id of s.partyIds) assert.equal(s.entities[id].hp, s.entities[id].maxHp)
})

test('without enough Rations it is a partial rest: half the lost HP, no food used', () => {
  const s = campState(1)
  const res = performLongRest(s)
  assert.equal(res.partial, true)
  assert.equal(rationsHeld(s), 1)
  for (const id of s.partyIds) {
    const e = s.entities[id]
    assert.equal(e.hp, 1 + Math.ceil((e.maxHp - 1) / 2))
  }
})

test('the starting pack has food for two nights for a party of two', () => {
  const s: any = createStarterGameState()
  assert.equal(rationsHeld(s), 4)
})

test('sleeping hungry adds a level of Exhaustion; a fed night takes one away', async () => {
  const { attackBonus, effectiveSpeed } = await import('../shared/rules.js')
  const s = campState(0)
  const h = s.entities[s.partyIds[0]]
  const atk = attackBonus(h, 'might')
  const spd = effectiveSpeed(h)
  performLongRest(s)
  performLongRest(s)
  assert.equal(h.exhaustion, 2)
  assert.ok(h.conditions.some((c: any) => c.id === 'exhausted' && c.name === 'Exhausted 2'))
  assert.equal(attackBonus(h, 'might'), atk - 4)
  assert.equal(effectiveSpeed(h), Math.max(2, spd - 2))
  s.inventory.push({ name: 'Rations', quantity: 10, kind: 'misc' })
  performLongRest(s)
  assert.equal(h.exhaustion, 1)
  performLongRest(s)
  assert.equal(h.exhaustion, undefined)
  assert.ok(!h.conditions.some((c: any) => c.id === 'exhausted'))
})
