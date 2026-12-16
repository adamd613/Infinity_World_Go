/**
 * Area transitions: every walked route gets a way back, exits don't always sit in the same
 * spot, and the transition style (door / path / stairs / portal) fits the environment.
 */
import { createStarterGameState, applyEffect } from '../shared/state.js'
import { defaultSpec, generateScene, sanitizeSpec } from '../shared/sceneBuilder.js'
import { inferExitKind } from '../shared/sceneTransitions.js'
import { executeGameAction } from '../server/gameEngine.js'
import { buildGrid, flood, idx, isWalkable } from '../shared/grid.js'
import type { GameState, SceneBlueprint } from '../shared/types.js'

let failures = 0
function check(cond: boolean, msg: string) {
  if (cond) console.log(`✅ ${msg}`)
  else {
    failures++
    console.error(`❌ ${msg}`)
  }
}

function standNextTo(state: GameState, x: number, z: number) {
  const hero = state.entities[state.leaderId]
  const grid = buildGrid(state.scene!)
  for (let dx = -1; dx <= 1; dx++)
    for (let dz = -1; dz <= 1; dz++) {
      if (isWalkable(grid, x + dx, z + dz)) {
        hero.x = x + dx
        hero.z = z + dz
        return
      }
    }
  hero.x = x
  hero.z = z
}

function reachable(scene: SceneBlueprint, from: { x: number; z: number }, to: { x: number; z: number }) {
  const grid = buildGrid(scene)
  const f = flood(grid, from)
  for (let dx = -1; dx <= 1; dx++)
    for (let dz = -1; dz <= 1; dz++) {
      const x = to.x + dx
      const z = to.z + dz
      if (x >= 0 && z >= 0 && x < grid.w && z < grid.d && Number.isFinite(f.dist[idx(grid, x, z)])) return true
    }
  return false
}

// 1. Kind inference fits the place.
check(inferExitKind('Cellar Stairs', 'the wine cellar', 'tavern') === 'stairs', 'Cellar stairs read as stairs')
check(inferExitKind('Iron Door', 'the guard room', 'castle') === 'door', 'Iron door reads as a door')
check(inferExitKind('Old Logging Trail', 'the sawmill', 'forest') === 'path', 'A trail in a forest is a path')
check(inferExitKind('Shimmering Rift', 'the astral sea', 'forest') === 'portal', 'A rift is a portal')
check(inferExitKind('Onward', 'the next hall', 'crypt') === 'door', 'Unnamed crypt exit defaults to a door')
check(inferExitKind('Onward', 'the hills', 'plains') === 'path', 'Unnamed plains exit defaults to a path')

// 2. Exit placement varies between areas instead of always sitting dead-centre north.
const spots = new Set<string>()
for (let i = 0; i < 12; i++) {
  const spec = sanitizeSpec({ name: `Test Glade ${i}`, theme: 'forest', exits: [{ label: 'Trail', leadsTo: 'the hills', side: 'north' }] }, 'forest')
  const sc = generateScene(spec, `vary_${i}`)
  const ex = sc.exits[0]
  spots.add(`${ex.side}:${ex.x},${ex.z}`)
  check(!!ex.kind && !!ex.side, `Area ${i}: exit has kind ${ex.kind} on ${ex.side} at (${ex.x},${ex.z})`)
}
check(spots.size >= 5, `Exit positions vary across 12 areas (${spots.size} distinct)`)

// 3. Walking through an exit into a new area adds a linked way back near the opposite edge.
const state = createStarterGameState({
  premisePreset: { id: 'starter_forest', title: 'The Green Road', theme: 'forest', text: 'A quiet forest road.' },
})
const start = state.scene!
const fwd = start.exits[0]
standNextTo(state, fwd.x, fwd.z)
let res = executeGameAction({ action: 'travel_exit', state, exitId: fwd.id, actorId: state.leaderId })
let s = res.state
check(!!s.pendingTravel && s.pendingTravel.exitId === fwd.id, 'Travelling records which exit was used')
check(res.needsDmFollowUp === true || (res as any).dmFollowUpPrompt !== undefined, 'Unknown destination asks the DM to build the next area')

// Simulate the DM building the next area.
const nextSpec = defaultSpec('cavern', 'Glowworm Grotto', 'A damp cave lit by glowworms.', 'easy', 1)
const next = generateScene(nextSpec, 'grotto_1')
applyEffect(s, { type: 'new_scene', scene: next } as any)
check(s.scene!.id === 'grotto_1', 'Party is in the new area')
const back = s.scene!.exits.find((e) => e.linkedSceneId === start.id)
check(!!back, 'New area has an exit linked back to the start')
check(!!back?.isReturn && /Glade|Road|Forest|to /.test(back!.label), `Way back is labelled: "${back?.label}" (${back?.kind})`)
const departSide = fwd.side
const opposite = { north: 'south', south: 'north', east: 'west', west: 'east' } as const
check(back?.side === opposite[departSide!], `Way back sits on the ${back?.side} edge (left via ${departSide})`)
const hero = s.entities[s.leaderId]
check(!!back && Math.max(Math.abs(hero.x - back.x), Math.abs(hero.z - back.z)) <= 2, 'Party arrives next to the way back')
check(!!back && reachable(s.scene!, { x: hero.x, z: hero.z }, back), 'Way back is reachable')
const fwdNow = s.scenes![start.id].exits.find((e) => e.id === fwd.id)!
check(fwdNow.linkedSceneId === 'grotto_1' && fwdNow.leadsTo === 'Glowworm Grotto', 'Original exit now leads to the new area')

// 4. Taking the way back returns to the retained start, arriving at the exit used.
standNextTo(s, back!.x, back!.z)
res = executeGameAction({ action: 'travel_exit', state: s, exitId: back!.id, actorId: s.leaderId })
s = res.state
check(s.scene!.id === start.id, 'Way back returns to the starting area without asking the DM')
const h2 = s.entities[s.leaderId]
check(Math.max(Math.abs(h2.x - fwd.x), Math.abs(h2.z - fwd.z)) <= 2, 'Party arrives beside the exit they originally took')
check(s.scene!.exits.filter((e) => e.linkedSceneId === 'grotto_1').length === 1, 'No duplicate exit added on return')

// 5. And forward again goes straight to the retained grotto.
const fwd2 = s.scene!.exits.find((e) => e.id === fwd.id)!
standNextTo(s, fwd2.x, fwd2.z)
res = executeGameAction({ action: 'travel_exit', state: s, exitId: fwd2.id, actorId: s.leaderId })
s = res.state
check(s.scene!.id === 'grotto_1', 'Linked exit goes straight back to the grotto')
check(s.scene!.exits.filter((e) => e.linkedSceneId === start.id).length === 1, 'Grotto still has exactly one way back')

if (failures) {
  console.error(`\n${failures} check(s) failed`)
  process.exit(1)
}
console.log('\nScene transitions test passed')
