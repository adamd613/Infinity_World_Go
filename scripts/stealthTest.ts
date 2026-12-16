// Stealth: enemies see in a cone in front of them and notice anyone close all around.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { advanceSentries, bearing, facingOf, inVision } from '../shared/stealth.js'

const guard: any = { id: 'g1', name: 'Guard', faction: 'enemy', hp: 10, x: 10, z: 10, facing: 0 }

test('bearing follows the facing convention', () => {
  assert.equal(bearing(guard, { x: 10, z: 5 }), 0)
  assert.equal(bearing(guard, { x: 15, z: 10 }), 90)
  assert.equal(bearing(guard, { x: 10, z: 15 }), 180)
  assert.equal(bearing(guard, { x: 5, z: 10 }), 270)
})

test('a guard facing north sees ahead, not behind, and hears close steps', () => {
  assert.equal(inVision(guard, { x: 10, z: 4 }, false), true, '6 ahead')
  assert.equal(inVision(guard, { x: 10, z: 16 }, false), false, '6 behind')
  assert.equal(inVision(guard, { x: 13, z: 10 }, false), true, '3 to the side is close enough')
  assert.equal(inVision(guard, { x: 16, z: 10 }, false), false, '6 to the side is outside the cone')
})

test('hidden heroes are seen only up close', () => {
  assert.equal(inVision(guard, { x: 10, z: 4 }, true), false)
  assert.equal(inVision(guard, { x: 10, z: 6 }, true), true)
  assert.equal(inVision(guard, { x: 10, z: 12 }, true), false)
})

test('sentries turn outside combat and hold still in combat', () => {
  const state: any = { combat: { active: false }, entities: {} }
  for (let i = 0; i < 8; i++) state.entities['e' + i] = { id: 'e' + i, faction: 'enemy', hp: 5, x: 0, z: 0, facing: 0 }
  advanceSentries(state)
  const turned = Object.values(state.entities).filter((e: any) => e.facing === 90).length
  assert.ok(turned > 0 && turned < 8, `some but not all turn (${turned})`)
  state.combat.active = true
  const before = JSON.stringify(state.entities)
  advanceSentries(state)
  assert.equal(JSON.stringify(state.entities), before)
  assert.equal(facingOf({ id: 'x' } as any), facingOf({ id: 'x' } as any), 'default facing is stable')
})
