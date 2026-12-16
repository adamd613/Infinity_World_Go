// Regressions found by the automatic playthrough (scripts/playthrough.ts).
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { executeGameAction } from '../server/gameEngine.js'
import { createStarterGameState } from '../shared/state.js'
import { buildGrid, flood, idx, mainRegion, nearestFree, backOffAllies } from '../shared/grid.js'
import { generateScene, sanitizeSpec } from '../shared/sceneBuilder.js'

function corridor(): any {
  // A one-cell-wide corridor along z = 2, walls everywhere else.
  const obstacles: any[] = []
  for (let x = 0; x < 12; x++) for (let z = 0; z < 5; z++) if (z !== 2) obstacles.push({ type: 'wall', x, z })
  return { id: 'c', name: 'Corridor', theme: 'crypt', width: 12, depth: 5, obstacles, interactables: [], surfaces: [], exits: [], partySpawns: [{ x: 1, z: 2 }], npcs: [], enemies: [] }
}

test('a hero can walk past a companion in a narrow passage but not stop on them', () => {
  const sc = corridor()
  const a = { id: 'a', hp: 10, x: 1, z: 2 } as any
  const b = { id: 'b', hp: 10, x: 2, z: 2 } as any
  const blocked = buildGrid(sc, { entities: [a, b], ignore: ['a'] })
  assert.equal(flood(blocked, a).dist[idx(blocked, 5, 2)], Infinity, 'without pass-through the companion walls the hero in')
  const g = buildGrid(sc, { entities: [a, b], ignore: ['a'], passThrough: ['b'] })
  assert.ok(Number.isFinite(flood(g, a).dist[idx(g, 5, 2)]), 'with pass-through the corridor beyond is reachable')
  assert.deepEqual(backOffAllies(g, [{ x: 1, z: 2 }, { x: 2, z: 2 }]), [{ x: 1, z: 2 }], 'a walk that ends on the companion backs off')
  assert.notDeepEqual(nearestFree(g, 2, 2), { x: 2, z: 2 }, 'nobody gets placed on the companion')
})

test('the move action lets the leader squeeze past a companion', () => {
  const s: any = createStarterGameState()
  const sc = corridor()
  s.scene = sc
  const [h1, h2] = s.partyIds
  for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
  Object.assign(s.entities[h1], { x: 1, z: 2 })
  Object.assign(s.entities[h2], { x: 2, z: 2 })
  for (const id of s.partyIds.slice(2)) delete s.entities[id]
  s.partyIds = [h1, h2]
  s.combat = { ...s.combat, active: false }
  const out = executeGameAction({ action: 'move', state: s, actorId: h1, targetX: 8, targetZ: 2 } as any)
  assert.equal(out.state.entities[h1].x, 8)
  const xs = out.state.partyIds.map((id: string) => `${out.state.entities[id].x},${out.state.entities[id].z}`)
  assert.equal(new Set(xs).size, xs.length, 'nobody shares a cell')
})

test('a party that is all down loses the fight and can wake at camp', () => {
  const s: any = createStarterGameState()
  const foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 18, maxHp: 18, x: 5, z: 5, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.entities.foe = foe
  s.gold = 100
  for (const id of s.partyIds) Object.assign(s.entities[id], { hp: 0, deathSaves: { successes: 3, failures: 0, stable: true } })
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
  const out = executeGameAction({ action: 'end_turn', state: s, actorId: s.partyIds[0] } as any)
  assert.equal(out.state.combat.active, false, 'the fight is over')
  assert.equal(out.state.defeated, true, 'and it is a defeat')
  const woke = executeGameAction({ action: 'recover_from_defeat', state: out.state } as any)
  assert.equal(woke.state.defeated, false)
  assert.equal(woke.state.scene.isCamp, true, 'the party wakes at camp')
  assert.equal(woke.state.gold, 90, 'a tenth of the gold is gone')
  for (const id of woke.state.partyIds) assert.ok(woke.state.entities[id].hp >= 1)
})

test('a fight neither side can reach breaks off', () => {
  const s: any = createStarterGameState()
  const sc = corridor()
  // Wall the corridor off at x = 6: heroes on the left, a melee foe on the right.
  sc.obstacles.push({ type: 'wall', x: 6, z: 2 })
  s.scene = sc
  for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
  s.partyIds.forEach((id: string, i: number) => Object.assign(s.entities[id], { x: 1 + i, z: 2, abilities: ['basic_attack'] }))
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 18, maxHp: 18, x: 9, z: 2, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
  let st = s
  for (let i = 0; i < 6 && st.combat.active; i++) st = executeGameAction({ action: 'end_turn', state: st, actorId: st.combat.order[st.combat.turnIndex] } as any).state
  assert.equal(st.combat.active, false)
  assert.ok(st.log.some((l: any) => /fight breaks off/.test(l.text)))
})

test('generated areas never start the party on a ledge it cannot leave', () => {
  for (let i = 0; i < 30; i++) {
    const sc: any = generateScene(sanitizeSpec({ theme: 'cavern', layout: 'winding_canyon', difficulty: 'medium', partyLevel: 2, name: `canyon ${i}` }))
    const region = mainRegion(buildGrid(sc))
    const g = buildGrid(sc)
    for (const sp of sc.partySpawns) assert.equal(region[idx(g, sp.x, sp.z)], 1, `spawn ${sp.x},${sp.z} in canyon ${i}`)
  }
})
