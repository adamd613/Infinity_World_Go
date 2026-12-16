// Destructible props: attacks aimed at barrels and crates break them.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'
import { isBreakableProp } from '../shared/puzzles.js'

function setup(propType: string) {
  const state: any = createStarterGameState()
  const heroId = state.partyIds[0]
  const hero = state.entities[heroId]
  for (const id of Object.keys(state.entities)) {
    if (!state.partyIds.includes(id)) delete state.entities[id]
  }
  state.scene.obstacles = state.scene.obstacles.filter((o: any) => Math.abs(o.x - 6) > 3 || Math.abs(o.z - 6) > 3)
  state.scene.interactables = []
  state.scene.surfaces = []
  for (const [i, pid] of state.partyIds.entries()) {
    state.entities[pid].x = 4 - i
    state.entities[pid].z = 6
  }
  state.scene.obstacles.push({ type: propType, x: 5, z: 6 })
  state.activeEntityId = heroId
  hero.abilities = ['cleaving_strike', ...(hero.abilities || []).filter((a: string) => a !== 'cleaving_strike')]
  const ab = { id: 'cleaving_strike' }
  return { state, heroId, ab }
}

test('breakable props are known', () => {
  assert.ok(isBreakableProp('explosive_barrel'))
  assert.ok(isBreakableProp('crate'))
  assert.equal(isBreakableProp('wall'), false)
})

test('a melee attack aimed at a crate smashes it and finds a little gold', () => {
  const { state, heroId, ab } = setup('crate')
  const gold = state.gold
  const out: any = executeGameAction({ action: 'ability', actorId: heroId, abilityId: ab.id, targetX: 5, targetZ: 6, state } as any)
  assert.ok(!out.state.scene.obstacles.some((o: any) => o.type === 'crate' && o.x === 5 && o.z === 6), 'crate is gone')
  assert.ok(out.state.gold > gold, 'gold found')
})

test('striking a powder barrel blows it up and hurts whoever stands next to it', () => {
  const { state, heroId, ab } = setup('explosive_barrel')
  const hpBefore = state.entities[heroId].hp
  const out: any = executeGameAction({ action: 'ability', actorId: heroId, abilityId: ab.id, targetX: 5, targetZ: 6, state } as any)
  assert.ok(!out.state.scene.obstacles.some((o: any) => o.type === 'explosive_barrel' && o.x === 5 && o.z === 6), 'barrel is gone')
  assert.ok(out.state.entities[heroId].hp < hpBefore, 'the blast hurts the striker standing beside it')
  assert.ok(out.state.scene.surfaces.some((s: any) => s.type === 'fire'), 'fire is left behind')
})

test('aiming a single-target attack at bare ground still asks for a character', () => {
  const { state, heroId, ab } = setup('crate')
  const out: any = executeGameAction({ action: 'ability', actorId: heroId, abilityId: ab.id, targetX: 9, targetZ: 9, state } as any)
  assert.ok(out.state.scene.obstacles.some((o: any) => o.type === 'crate'))
})
