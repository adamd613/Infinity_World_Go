// Light and darkness: dark places are lit by lamps and the party torch; darkness hides.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { annotateLight, baseLight, computeLightMap, hasDarkvision, lightAt, sceneLightAt, seenLight } from '../shared/light.js'
import { inVision } from '../shared/stealth.js'
import { checkAttackTerrain } from '../shared/rules.js'

function darkState(): any {
  const scene: any = {
    id: 's', name: 'Crypt', theme: 'crypt', width: 20, depth: 20, obstacles: [], interactables: [], surfaces: [],
    ambient: { timeOfDay: 'underground' }, exits: [],
  }
  const hero = { id: 'h', name: 'Rowan', faction: 'party', hp: 10, x: 2, z: 2, conditions: [] }
  return { scene, entities: { h: hero }, partyIds: ['h'], leaderId: 'h', combat: { active: false } }
}

test('crypts are dark, open fields bright, night dim', () => {
  const s = darkState()
  assert.equal(baseLight(s.scene), 0)
  assert.equal(baseLight({ ...s.scene, theme: 'forest', ambient: { timeOfDay: 'day' } }), 2)
  assert.equal(baseLight({ ...s.scene, theme: 'forest', ambient: { timeOfDay: 'night' } }), 1)
})

test('a brazier lights the cells around it, the torch lights the bearer, the far corner stays dark', () => {
  const s = darkState()
  s.scene.interactables.push({ id: 'b', type: 'brazier', x: 10, z: 10, state: 'lit' })
  const map = computeLightMap(s)
  assert.equal(lightAt(map, s.scene, 10, 11), 2)
  assert.equal(lightAt(map, s.scene, 10, 15), 1)
  assert.equal(lightAt(map, s.scene, 2, 3), 2, 'torch')
  assert.equal(lightAt(map, s.scene, 19, 0), 0)
  s.scene.interactables[0].state = 'unlit'
  assert.equal(lightAt(computeLightMap(s), s.scene, 10, 11), 0, 'an unlit brazier gives no light')
})

test('annotated state keeps the torch apart and combines it on lookup', () => {
  const s = darkState()
  annotateLight(s)
  assert.equal(typeof s.scene.lightMap, 'string')
  assert.equal(s.scene.lightMap[2 * 20 + 2], '0', 'the fixed map has no torch')
  assert.deepEqual(s.scene.torch, { x: 2, z: 2, bearerId: 'h' })
  assert.equal(sceneLightAt(s.scene, 3, 2), 2)
  assert.equal(sceneLightAt(s.scene, 15, 15), 0)
})

test('darkvision: elves and undead see in the dark, ordinary bandits do not', () => {
  assert.ok(hasDarkvision({ id: 'a', name: 'Skeletal Legionary' } as any))
  assert.ok(hasDarkvision({ id: 'b', name: 'Ilyra', race: 'elf' } as any))
  assert.equal(hasDarkvision({ id: 'c', name: 'Bandit Captain' } as any), false)
  assert.equal(seenLight({ id: 'c', name: 'Bandit' } as any, 0), 0)
  assert.equal(seenLight({ id: 'a', name: 'Skeleton' } as any, 0), 1)
})

test('an enemy without darkvision misses someone in the dark unless they are close', () => {
  const bandit: any = { id: 'g', name: 'Bandit', faction: 'enemy', hp: 5, x: 10, z: 10, facing: 0 }
  assert.equal(inVision(bandit, { x: 10, z: 4 }, false, 2), true)
  assert.equal(inVision(bandit, { x: 10, z: 4 }, false, 0), false)
  assert.equal(inVision(bandit, { x: 10, z: 8 }, false, 0), true, 'close enough to hear')
  assert.equal(inVision(bandit, { x: 10, z: 4 }, false, 1), false, 'dim light shortens the cone')
  assert.equal(inVision(bandit, { x: 10, z: 6 }, false, 1), true)
  const skel: any = { ...bandit, id: 'k', name: 'Skeleton' }
  assert.equal(inVision(skel, { x: 10, z: 4 }, false, 0), false, 'darkvision turns dark into dim')
  assert.equal(inVision(skel, { x: 10, z: 6 }, false, 0), true)
})

test('ranged attacks into darkness have disadvantage', () => {
  const s = darkState()
  annotateLight(s)
  const archer: any = { id: 'a', name: 'Archer', faction: 'party', x: 2, z: 2 }
  const lurker: any = { id: 'l', name: 'Cutthroat', faction: 'enemy', x: 2, z: 12 }
  const t = checkAttackTerrain(archer, lurker, s.scene, false)
  assert.equal(t.obscured, true)
  const near: any = { ...lurker, z: 4 }
  assert.equal(checkAttackTerrain(archer, near, s.scene, false).obscured, false, 'inside the torchlight')
})
