// Dodge: attacks against a dodging hero have disadvantage.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, resolveAttack } from '../shared/rules.js'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

test('Dodge puts the hero in a dodging stance for a turn', () => {
  const s: any = createStarterGameState()
  const [a] = s.partyIds
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 18, maxHp: 18, x: 20, z: 20, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
  assert.ok(ABILITIES.dodge)
  const out = executeGameAction({ action: 'ability', state: s, actorId: a, abilityId: 'dodge', targetId: a } as any)
  assert.ok(out.state.entities[a].conditions.some((c: any) => c.id === 'dodging'), out.systemMessages.join(' | '))
})

test('attacks against a dodger roll with disadvantage', () => {
  const foe: any = { id: 'f', name: 'Ghoul', faction: 'enemy', hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { might: 12 } }
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', hp: 10, maxHp: 10, defense: 12, x: 1, z: 0, conditions: [{ id: 'dodging', name: 'Dodging', turns: 1 }], attributes: {} }
  const out = resolveAttack(foe, hero, { attribute: 'might', dice: '1d6', label: 'Claw', melee: true })
  assert.match(out.rolls[0].label, /disadvantage/)
})

test('the Cast hotkey fires the hero\'s own ranged spell', () => {
  const s: any = createStarterGameState()
  const caster = Object.values(s.entities).find((e: any) => e.faction === 'party' && e.abilities.some((id: string) => ABILITIES[id]?.kind === 'attack' && ABILITIES[id].range >= 4 && ['intellect', 'awareness', 'presence'].includes(ABILITIES[id].attribute))) as any
  if (!caster) return
  const spell = caster.abilities.map((id: string) => ABILITIES[id]).find((a: any) => a?.kind === 'attack' && a.range >= 4 && ['intellect', 'awareness', 'presence'].includes(a.attribute))
  s.entities.foe = { id: 'foe', name: 'Ghoul', faction: 'enemy', disposition: 'hostile', hp: 30, maxHp: 30, defense: 5, x: caster.x + 3, z: caster.z, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [caster.id, ...s.partyIds.filter((i: string) => i !== caster.id), 'foe'], combatantResources: {} }
  const out = executeGameAction({ action: 'ability', state: s, actorId: caster.id, abilityId: 'arcane_bolt', targetId: 'foe' } as any)
  const text = [...out.combatLines, ...out.systemMessages].join(' | ')
  assert.ok(text.includes(spell.name), text)
})

test('shooting with an enemy beside you is at disadvantage', async () => {
  const { isThreatened } = await import('../shared/rules.js')
  const archer: any = { id: 'a', name: 'Archer', faction: 'party', level: 1, hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { agility: 14 } }
  const near: any = { id: 'n', name: 'Ghoul', faction: 'enemy', hp: 10, maxHp: 10, x: 1, z: 0, conditions: [], attributes: {} }
  const far: any = { id: 'f', name: 'Ghoul', faction: 'enemy', hp: 10, maxHp: 10, x: 6, z: 0, conditions: [], attributes: {} }
  assert.equal(isThreatened(archer, [archer, near, far]), true)
  assert.equal(isThreatened(archer, [archer, far]), false)
  assert.equal(isThreatened(archer, [archer, { ...near, hp: 0 }]), false)
  const shot = resolveAttack(archer, far, { attribute: 'agility', dice: '1d8', label: 'Shortbow', melee: false, others: [archer, near, far] })
  assert.match(shot.rolls[0].label, /disadvantage/)
  assert.match(shot.rolls[0].label, /Threatened/)
  const stab = resolveAttack(archer, near, { attribute: 'agility', dice: '1d4', label: 'Dagger', melee: true, others: [archer, near, far] })
  assert.doesNotMatch(stab.rolls[0].label, /Threatened/)
})

test('attacking up at higher ground costs 2', () => {
  const a: any = { id: 'a', name: 'A', faction: 'party', level: 1, hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { agility: 10 } }
  const t: any = { id: 't', name: 'T', faction: 'enemy', hp: 10, maxHp: 10, x: 5, z: 0, conditions: [], attributes: {} }
  const up = resolveAttack(a, t, { attribute: 'agility', dice: '1d6', label: 'Bow', melee: false, lowGround: true, rng: () => 0.5 })
  const flat = resolveAttack(a, t, { attribute: 'agility', dice: '1d6', label: 'Bow', melee: false, rng: () => 0.5 })
  assert.match(up.rolls[0].label, /Low Ground -2/)
  assert.equal(up.rolls[0].total, flat.rolls[0].total - 2)
})
