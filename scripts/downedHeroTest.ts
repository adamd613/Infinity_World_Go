// Nobody stops on a downed hero's square, and a hero who gets back up never shares one.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { buildGrid, idx } from '../shared/grid.js'
import { applyEffect, createStarterGameState } from '../shared/state.js'

test('a downed hero is a square you can cross but not stop on', () => {
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  hero.hp = 0
  hero.deathSaves = { successes: 0, failures: 0 }
  const g = buildGrid(s.scene, { entities: Object.values(s.entities) })
  assert.ok(g.noStop?.has(idx(g, hero.x, hero.z)))
  hero.deathSaves.dead = true
  const g2 = buildGrid(s.scene, { entities: Object.values(s.entities) })
  assert.ok(!g2.noStop?.has(idx(g2, hero.x, hero.z)), 'the dead are no obstacle')
})

test('healed back up onto an occupied square, the hero rises beside it', () => {
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  hero.hp = 0
  s.entities.w = { id: 'w', name: 'Bog Wretch', faction: 'enemy', disposition: 'hostile', hp: 10, maxHp: 10, x: hero.x, z: hero.z, conditions: [], abilities: [], attributes: {} }
  applyEffect(s, { type: 'heal', targetId: hero.id, amount: 5 })
  assert.ok(hero.hp > 0)
  assert.ok(hero.x !== s.entities.w.x || hero.z !== s.entities.w.z)
})

test('damage to a downed hero is a failed death save, and a huge blow kills', () => {
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  hero.hp = 0
  hero.deathSaves = { successes: 2, failures: 0, stabilized: true, dead: false }
  applyEffect(s, { type: 'damage', targetId: hero.id, amount: 3 })
  assert.equal(hero.deathSaves.failures, 1)
  assert.equal(hero.deathSaves.stabilized, false)
  applyEffect(s, { type: 'damage', targetId: hero.id, amount: hero.maxHp })
  assert.equal(hero.deathSaves.dead, true)
})

test('a party knocked out outside combat is defeated', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  for (const id of s.partyIds) { s.entities[id].hp = 0; s.entities[id].deathSaves = { successes: 0, failures: 0 } }
  const out = executeGameAction({ action: 'end_turn', state: s, actorId: s.partyIds[0] } as any)
  assert.equal(out.state.defeated, true)
})
