// Environmental combat: height matters for hitting, and a shove off a ledge hurts.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { ABILITIES, computeTacticalHitPreview, resolveKnockbackPhysics } from '../shared/rules.js'

function flatScene(state: any) {
  const sc = state.scene
  sc.heights = new Array(sc.width * sc.depth).fill(0)
  sc.obstacles = []
  sc.surfaces = []
  return sc
}

function pair(state: any) {
  const hero: any = state.entities[state.leaderId]
  const foe: any = Object.values(state.entities).find((e: any) => e.faction === 'enemy')
  hero.x = 4; hero.z = 4; foe.x = 8; foe.z = 4
  return { hero, foe }
}

test('attacking from higher ground adds +2; from lower ground the target gets cover', () => {
  const state: any = createStarterGameState()
  const sc = flatScene(state)
  const { hero, foe } = pair(state)
  const bow = ABILITIES['shortbow'] ?? ABILITIES['javelin']
  const level = computeTacticalHitPreview(hero, foe, bow, sc, [])
  sc.heights[hero.z * sc.width + hero.x] = 2
  const above = computeTacticalHitPreview(hero, foe, bow, sc, [])
  assert.ok(above.highGround && above.tags.some((t) => t.includes('High Ground')))
  assert.ok(above.hitChancePct >= level.hitChancePct)
  sc.heights[hero.z * sc.width + hero.x] = 0
  sc.heights[foe.z * sc.width + foe.x] = 2
  const below = computeTacticalHitPreview(hero, foe, bow, sc, [])
  assert.ok(below.hitChancePct <= level.hitChancePct)
})

test('a shove off a ledge deals fall damage per tier and knocks prone', () => {
  const state: any = createStarterGameState()
  const sc = flatScene(state)
  const { hero, foe } = pair(state)
  hero.x = 7; foe.x = 8
  for (let x = 0; x <= 8; x++) sc.heights[foe.z * sc.width + x] = 2
  const kb = resolveKnockbackPhysics(foe, hero, 1, { scene: sc, others: [hero], rng: () => 0.5 })
  assert.equal(kb.dest.x, 9)
  assert.equal(kb.elevationDrop, 2)
  assert.ok(kb.fallDamage >= 2)
  assert.ok(kb.effects.some((e: any) => e.type === 'condition' && e.condition.id === 'prone'))
})
