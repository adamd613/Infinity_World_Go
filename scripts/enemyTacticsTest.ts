// Smarter enemies: morale breaks (surrender or flight), the mindless fight on, and the pack focuses fire.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { chooseTacticalEnemyPlan } from '../shared/rules.js'
import { checkEnemyMorale } from '../server/gameEngine.js'

const sink = (): any => ({ systemMessages: [], combatLines: [], rolls: [], floatingTexts: [], actionAnims: [], walkedPaths: {}, sfxCues: [], xpGained: 0 })

function lastFoeStanding(name: string, template: string, hp = 2) {
  const state: any = createStarterGameState()
  for (const e of Object.values(state.entities) as any[]) if (e.faction === 'enemy') delete state.entities[e.id]
  const foe = { id: 'foe', name, template, faction: 'enemy', hp, maxHp: 20, x: 3, z: 3, ac: 12, attributes: { presence: 8 }, conditions: [], abilities: [] }
  state.entities.foe = foe
  state.combat.active = true
  state.combat.order = [...state.partyIds, 'foe']
  return { state, foe }
}

test('a beaten bandit surrenders on a failed morale check and leaves the fight', () => {
  const { state, foe } = lastFoeStanding('Bandit Cutthroat', 'gnarlkin_raider')
  const ev = sink()
  assert.equal(checkEnemyMorale(state, foe as any, ev, () => 0), true)
  assert.equal(foe.faction, 'npc')
  assert.ok(foe.conditions.some((c: any) => c.id === 'surrendered'))
  assert.ok(!state.combat.order.includes('foe'))
  assert.match(ev.combatLines.join(' ') + JSON.stringify(state.log.slice(-2)), /begs for mercy/)
})

test('a beast flees instead, and a strong roll keeps them fighting', () => {
  const wolf = lastFoeStanding('Shadow Direwolf', 'shadow_direwolf')
  assert.equal(checkEnemyMorale(wolf.state, wolf.foe as any, sink(), () => 0), true)
  assert.ok(wolf.foe.conditions.some((c: any) => c.id === 'fleeing'))
  const brave = lastFoeStanding('Bandit Captain', 'gnarlkin_raider')
  assert.equal(checkEnemyMorale(brave.state, brave.foe as any, sink(), () => 0.99), false)
  assert.equal(brave.foe.faction, 'enemy')
})

test('skeletons and bosses never break', () => {
  const sk = lastFoeStanding('Skeletal Legionary', 'skeleton_warrior')
  assert.equal(checkEnemyMorale(sk.state, sk.foe as any, sink(), () => 0), false)
  const boss = lastFoeStanding('Warlord Kesh', 'hobgoblin_warlord')
  ;(boss.foe as any).isBoss = true
  assert.equal(checkEnemyMorale(boss.state, boss.foe as any, sink(), () => 0), false)
})

test('enemies gang up on the hero the pack is already attacking', () => {
  const { state, foe } = lastFoeStanding('Bandit Cutthroat', 'gnarlkin_raider', 20)
  const [a, b] = state.partyIds.map((id: string) => state.entities[id])
  if (!b) return
  a.x = 5; a.z = 3; b.x = 3; b.z = 5
  a.hp = a.maxHp; b.hp = b.maxHp
  state.combat.focusTargetId = b.id
  assert.equal(chooseTacticalEnemyPlan(foe as any, state)!.targetEntityId, b.id)
  state.combat.focusTargetId = a.id
  assert.equal(chooseTacticalEnemyPlan(foe as any, state)!.targetEntityId, a.id)
})
