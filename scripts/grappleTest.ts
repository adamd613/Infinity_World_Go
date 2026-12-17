import { test } from 'node:test'
import assert from 'node:assert/strict'
import { createStarterGameState } from '../shared/state.js'
import { createEnemy, effectiveSpeed, ABILITIES, resolveAbility, resolveAttack } from '../shared/rules.js'
import { executeGameAction } from '../server/gameEngine.js'

function setup() {
  const s: any = createStarterGameState()
  const h = s.entities[s.partyIds[0]]
  const foe: any = createEnemy('gnarlkin_raider' as any, 'foe', undefined, h.x + 1, h.z, 1)
  foe.disposition = 'hostile'
  s.entities.foe = foe
  s.combat = { active: true, round: 1, turnIndex: 0, order: [h.id, ...s.partyIds.slice(1), 'foe'], combatantResources: {} }
  return { s, h }
}

test('Grapple: every hero can grapple; a held foe has no movement', () => {
  const { s, h } = setup()
  assert.ok(h.abilities.includes('grapple'))
  const realRandom = Math.random
  Math.random = () => 0.01 // the foe fails its save
  try {
    const st = executeGameAction({ action: 'ability', state: s, actorId: h.id, abilityId: 'grapple', targetId: 'foe' } as any).state
    const foe = st.entities.foe
    const hold = foe.conditions.find((c: any) => c.id === 'grappled')
    assert.ok(hold, st.log.slice(-4).map((l: any) => l.text).join(' | '))
    assert.equal(hold.sourceId, h.id)
    assert.equal(effectiveSpeed(foe), 0)
  } finally {
    Math.random = realRandom
  }
})

test('Grapple ends when the grappler is no longer beside the victim', () => {
  const { s, h } = setup()
  s.entities.foe.conditions.push({ id: 'grappled', name: 'Grappled', turns: -1, sourceId: h.id })
  s.entities.foe.x += 3
  const st = executeGameAction({ action: 'end_turn', state: s, actorId: h.id } as any).state
  assert.ok(!st.entities.foe.conditions.some((c: any) => c.id === 'grappled'))
})

test('A grappled hero gets Escape Grapple, and a good roll frees them', () => {
  const { s, h } = setup()
  h.conditions.push({ id: 'grappled', name: 'Stuck', turns: -1, sourceId: 'foe' })
  const st = executeGameAction({ action: 'end_turn', state: s, actorId: 'nobody' } as any).state
  const hero = st.entities[h.id]
  assert.ok(hero.abilities.includes('escape_grapple'))
  const out = resolveAbility(hero, ABILITIES.escape_grapple, [hero], { others: Object.values(st.entities) as any, rng: () => 0.99 } as any)
  assert.ok(out.effects.some((fx: any) => fx.type === 'remove_condition' && fx.conditionId === 'grappled'))
})

test('Help gives a conscious ally advantage on their next attack, used up by that attack', () => {
  const { s, h } = setup()
  const ally = s.entities[s.partyIds[1]]
  ally.x = h.x; ally.z = h.z + 1
  const help = resolveAbility(h, ABILITIES.help_ally, [ally], { others: Object.values(s.entities) as any, rng: () => 0.5 } as any)
  assert.ok(help.effects.some((fx: any) => fx.type === 'condition' && fx.condition.id === 'helped'))
  ally.conditions.push({ id: 'helped', name: 'Helped', turns: 2 })
  const atk = resolveAttack(ally, s.entities.foe, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
  assert.ok(atk.rolls.some((r: any) => /Helped/.test(r.label)), atk.rolls.map((r: any) => r.label).join(' / '))
  assert.equal(atk.rolls[0].dice.length, 2)
  assert.ok(atk.effects.some((fx: any) => fx.type === 'remove_condition' && fx.conditionId === 'helped'))
})

test('Lay on Hands: a warden heals from a 5 x level pool and cures poison', async () => {
  const { createPartyMember, ensureCommonTactics, layOnHandsLeft } = await import('../shared/rules.js')
  const w: any = createPartyMember('warden' as any, 'Wren', 'w')
  w.level = 2
  ensureCommonTactics(w)
  assert.ok(w.abilities.includes('lay_on_hands'))
  const ally: any = { id: 'a', name: 'Ally', faction: 'party', level: 1, hp: 1, maxHp: 20, x: 1, z: 0, conditions: [{ id: 'poisoned', name: 'Poisoned', turns: 3 }], attributes: {} }
  const out = resolveAbility(w, ABILITIES.lay_on_hands, [ally], { others: [w, ally] } as any)
  assert.ok(out.effects.some((fx: any) => fx.type === 'remove_condition' && fx.conditionId === 'poisoned'))
  const healed = out.effects.find((fx: any) => fx.type === 'heal') as any
  assert.equal(healed.amount, 5) // pool 10: 5 for the cure, 5 left to heal
  assert.equal(layOnHandsLeft(w), 0)
  const again = resolveAbility(w, ABILITIES.lay_on_hands, [ally], { others: [w, ally] } as any)
  assert.ok(!again.effects.some((fx: any) => fx.type === 'heal'))
})

test('Patient Defense: a level 2 monk dodges as a bonus action', async () => {
  const { createPartyMember, ensureCommonTactics } = await import('../shared/rules.js')
  const m: any = createPartyMember('monk' as any, 'Mo', 'm')
  m.level = 2
  ensureCommonTactics(m)
  assert.ok(m.abilities.includes('patient_defense'))
  assert.equal(ABILITIES.patient_defense.cost, 'bonus')
  const out = resolveAbility(m, ABILITIES.patient_defense, [m], { others: [m] } as any)
  assert.ok(out.effects.some((fx: any) => fx.type === 'condition' && fx.condition.id === 'dodging'))
})

test('Indomitable: a level 9 vanguard rerolls one failed save per long rest', async () => {
  const { createPartyMember, resolveSaveAbility } = await import('../shared/rules.js')
  const v: any = createPartyMember('vanguard' as any, 'Val', 'v')
  v.level = 9
  const foe: any = { id: 'f', name: 'Foe', faction: 'enemy', level: 9, hp: 50, maxHp: 50, x: 1, z: 0, conditions: [], attributes: { might: 20 } }
  let n = 0
  const rolls = [0.05, 0.9] // first save a 2 (fail), the reroll a 19 + 9
  const r = resolveSaveAbility(foe, v, ABILITIES.shove, () => rolls[Math.min(n++, 1)])
  assert.ok(/Indomitable/.test(r.rolls[0].label))
  assert.equal(r.rolls[0].success, true)
  assert.equal(v.indomitableUsed, true)
  n = 0
  const again = resolveSaveAbility(foe, v, ABILITIES.shove, () => rolls[Math.min(n++, 1)])
  assert.ok(!/Indomitable/.test(again.rolls[0].label))
})

test('Shield is cast at most twice per short rest', async () => {
  const { createPartyMember, ensureCommonTactics } = await import('../shared/rules.js')
  const w: any = createPartyMember('warlock' as any, 'Wy', 'wy')
  ensureCommonTactics(w)
  assert.ok(w.abilities.includes('shield_reaction'))
  w.defense = 12
  const foe: any = { id: 'f', name: 'Foe', faction: 'enemy', level: 1, hp: 20, maxHp: 20, x: 1, z: 0, conditions: [], attributes: { might: 10 } }
  const shields = [0, 1, 2].map(() => {
    const res: any = { actionAvailable: true, bonusAvailable: true, reactionAvailable: true, movementLeft: 6 }
    return resolveAttack(foe, w, { label: 'Swing', attribute: 'might', dice: '1d6', melee: true, rng: () => 0.6, defenderResource: res } as any)
  }).map((o: any) => /Shield/.test(o.rolls[0].label))
  assert.deepEqual(shields, [true, true, false])
})

test('Out of combat, a bear trap pin wears off after a walk order', () => {
  const s: any = createStarterGameState()
  s.combat = { active: false, round: 0, turnIndex: 0, order: [], combatantResources: {} }
  const h = s.entities[s.partyIds[0]]
  h.conditions.push({ id: 'rooted', name: 'Pinned', turns: 1 })
  let st = executeGameAction({ action: 'move', state: s, actorId: h.id, targetX: h.x + 1, targetZ: h.z } as any).state
  assert.ok(!st.entities[h.id].conditions.some((c: any) => c.id === 'rooted'))
  st = executeGameAction({ action: 'move', state: st, actorId: h.id, targetX: h.x + 1, targetZ: h.z } as any).state
  assert.equal(st.entities[h.id].x, h.x + 1)
})

test('Creatures give half cover: a shot past someone in the way meets +2 Defense', () => {
  const archer: any = { id: 'a', name: 'Archer', faction: 'party', level: 1, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { agility: 14 } }
  const tank: any = { id: 't', name: 'Tank', faction: 'enemy', level: 1, hp: 20, maxHp: 20, x: 2, z: 0, conditions: [], attributes: {} }
  const mage: any = { id: 'm', name: 'Mage', faction: 'enemy', level: 1, hp: 20, maxHp: 20, defense: 12, x: 4, z: 0, conditions: [], attributes: {} }
  const shot = resolveAttack(archer, mage, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, others: [archer, tank, mage], rng: () => 0.5 } as any)
  assert.ok(/Half Cover: Tank/.test(shot.rolls[0].label))
  assert.equal(shot.rolls[0].dc, 14)
  tank.z = 3
  const clear = resolveAttack(archer, mage, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, others: [archer, tank, mage], rng: () => 0.5 } as any)
  assert.ok(!/Half Cover/.test(clear.rolls[0].label))
})

test("Hexblade's Curse: a Void Blade warlock's weapon attacks crit on 19", () => {
  const w: any = { id: 'w', name: 'Hex', faction: 'party', subclass: 'void_blade', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 14, presence: 16 } }
  const foe: any = { id: 'f', name: 'Foe', faction: 'enemy', level: 1, hp: 50, maxHp: 50, defense: 12, x: 1, z: 0, conditions: [], attributes: {} }
  const nineteen = () => 0.92 // d20 = 19
  assert.equal(resolveAttack(w, foe, { label: 'Blade', attribute: 'might', dice: '1d8', melee: true, rng: nineteen } as any).rolls[0].critical, true)
  assert.equal(resolveAttack(w, foe, { label: 'Blast', attribute: 'presence', dice: '1d10', melee: false, rng: nineteen } as any).rolls[0].critical, false)
})

test('Feats: War Caster adds +2 to spell attacks; Heavy Armor Master soaks 2 physical damage', async () => {
  const { attackBonus } = await import('../shared/rules.js')
  const { applyEffect } = await import('../shared/state.js')
  const m: any = { id: 'm', name: 'Mage', faction: 'party', level: 1, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { intellect: 16, might: 10 } }
  const base = attackBonus(m, 'intellect')
  m.feats = ['war_caster']
  assert.equal(attackBonus(m, 'intellect'), base + 2)
  assert.equal(attackBonus(m, 'might'), attackBonus({ ...m, feats: [] }, 'might'))
  const s: any = createStarterGameState()
  const h = s.entities[s.partyIds[0]]
  h.feats = ['heavy_armor_master']
  const hp = h.hp
  applyEffect(s, { type: 'damage', targetId: h.id, amount: 5, damageType: 'slashing' } as any)
  assert.equal(h.hp, hp - 3)
  applyEffect(s, { type: 'damage', targetId: h.id, amount: 5, damageType: 'fire' } as any)
  assert.equal(h.hp, hp - 8)
})

test('Monster signatures: owlbear hug and cube engulf grapple; luring song pulls on a failed save', async () => {
  const { ABILITIES, resolveSaveAbility } = await import('../shared/rules.js')
  assert.equal(ABILITIES.owlbear_hug.applies?.id, 'grappled')
  assert.equal(ABILITIES.acidic_engulf.applies?.id, 'grappled')
  assert.equal(ABILITIES.acidic_engulf.damageType, 'acid')
  const harpy: any = { id: 'h', name: 'Harpy', faction: 'enemy', level: 2, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { presence: 14 } }
  const hero: any = { id: 'p', name: 'Hero', faction: 'party', level: 1, hp: 20, maxHp: 20, x: 6, z: 0, conditions: [], attributes: { awareness: 8 } }
  const out = resolveSaveAbility(harpy, hero, ABILITIES.luring_song, () => 0.01, { others: [harpy, hero] })
  const mv: any = out.effects.find((e: any) => e.type === 'move')
  assert.ok(mv && mv.x === 3 && mv.z === 0)
})

test('Friendly fire: a Fireball catches allies in the blast unless the caster is an Evoker', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.3
  try {
    for (const evoker of [false, true]) {
      const s: any = createStarterGameState()
      const [caster, ally] = s.partyIds.map((id: string) => s.entities[id])
      caster.abilities = [...(caster.abilities || []), 'fireball']
      caster.abilityUses = { ...(caster.abilityUses || {}), fireball: 3 }
      caster.subclass = evoker ? 'evoker' : undefined
      caster.passives = (caster.passives || []).filter((p: string) => p !== 'Sculpt Spells')
      // A clear, flat field so line of sight never depends on the random starter map.
      for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
      if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
      caster.x = 2; caster.z = 2
      const foe = createEnemy('skeleton_warrior' as any, 'f', undefined, 7, 2, 1)
      foe.disposition = 'hostile'
      foe.hp = foe.maxHp = 200
      s.entities.f = foe
      ally.x = foe.x; ally.z = foe.z + 1
      ally.hp = ally.maxHp = 100
      const r = executeGameAction({ action: 'ability', state: s, actorId: caster.id, abilityId: 'fireball', targetId: 'f' } as any)
      const allyAfter = r.state.entities[ally.id]
      assert.ok(r.state.entities.f.hp < 200, 'foe is hit')
      if (evoker) assert.equal(allyAfter.hp, 100, 'Sculpt Spells spares the ally')
      else assert.ok(allyAfter.hp < 100, 'the ally is caught in the blast')
    }
  } finally {
    Math.random = realRandom
  }
})

test('Basilisk gaze: a failed save starts turning a hero to stone; failing again petrifies', async () => {
  const { ABILITIES, resolveSaveAbility } = await import('../shared/rules.js')
  const b: any = { id: 'b', name: 'Basilisk', faction: 'enemy', level: 3, hp: 40, maxHp: 40, x: 0, z: 0, conditions: [], attributes: { resilience: 15 } }
  const h: any = { id: 'p', name: 'Hero', faction: 'party', level: 1, hp: 30, maxHp: 30, x: 3, z: 0, conditions: [], attributes: { resilience: 8 } }
  const first = resolveSaveAbility(b, h, ABILITIES.petrifying_gaze, () => 0.01, { others: [b, h] })
  const c1: any = first.effects.find((e: any) => e.type === 'condition')
  assert.equal(c1.condition.name, 'Turning to Stone')
  h.conditions = [c1.condition]
  const second = resolveSaveAbility(b, h, ABILITIES.petrifying_gaze, () => 0.01, { others: [b, h] })
  assert.ok(second.effects.some((e: any) => e.type === 'condition' && e.condition.name === 'Petrified'))
})

test('Sunlight Sensitivity: a vampire spawn attacks at disadvantage in bright light, not in the dark', async () => {
  const { createEnemy } = await import('../shared/rules.js')
  const v: any = createEnemy('vampire_spawn' as any, 'v', undefined, 1, 1, 3)
  const h: any = { id: 'p', name: 'Hero', faction: 'party', level: 3, hp: 30, maxHp: 30, defense: 12, x: 2, z: 1, conditions: [], attributes: {} }
  const scene: any = { width: 4, depth: 4, theme: 'meadow', obstacles: [], surfaces: [], interactables: [] }
  const lit = resolveAttack(v, h, { label: 'Bite', attribute: 'might', dice: '1d6', melee: true, scene, others: [v, h], rng: () => 0.5 } as any)
  assert.ok(/Sunlight/.test(lit.rolls[0].label), lit.rolls[0].label)
  const dark = resolveAttack(v, h, { label: 'Bite', attribute: 'might', dice: '1d6', melee: true, scene: { ...scene, lightMap: '0000000000000000' }, others: [v, h], rng: () => 0.5 } as any)
  assert.ok(!/Sunlight/.test(dark.rolls[0].label))
})

test('Death Burst: a Frost Wight shatters as it falls and hurts heroes beside it', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.95
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.x = 2; a.z = 2; b.x = 3; b.z = 3
    a.hp = a.maxHp = b.hp = b.maxHp = 100
    const w = createEnemy('frost_wight' as any, 'w', undefined, 3, 2, 3)
    w.disposition = 'hostile'
    w.hp = 1
    s.entities.w = w
    const r = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'basic_attack', targetId: 'w' } as any)
    const text = r.state.log.map((l: any) => l.text).join(' | ')
    assert.ok(r.state.entities.w.hp <= 0, text.slice(-400))
    assert.ok(/Shattering Rime/.test(text), text.slice(-600))
    assert.ok(r.state.entities[b.id].hp < 100)
  } finally {
    Math.random = realRandom
  }
})

test('Pounce: an owlbear that charges in and hits knocks a weak hero prone', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.7
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.x = 2; a.z = 2; b.x = 2; b.z = 9
    a.hp = a.maxHp = b.hp = b.maxHp = 200
    a.defense = 5
    a.attributes = { ...a.attributes, might: 1 }
    const o = createEnemy('owlbear' as any, 'o', undefined, 8, 2, 3)
    o.disposition = 'hostile'
    s.entities.o = o
    s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'o'], combatantResources: {}, focusTargetId: a.id }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/Pounce/.test(text), text.slice(-700))
  } finally {
    Math.random = realRandom
  }
})

test('Stench: a hero beside a bog wretch may retch (Poisoned); one who saves grows used to it', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  try {
    for (const [roll, poisoned] of [[0.05, true], [0.99, false]] as const) {
      Math.random = () => roll
      const s: any = createStarterGameState()
      for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
      if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
      const [a, b] = s.partyIds.map((id: string) => s.entities[id])
      a.x = 2; a.z = 2; b.x = 2; b.z = 9
      a.hp = a.maxHp = b.hp = b.maxHp = 200
      a.attributes = { ...a.attributes, resilience: 10 }
      const w = createEnemy('bog_wretch' as any, 'w', undefined, 3, 2, 1)
      w.disposition = 'hostile'
      s.entities.w = w
      s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'w'], combatantResources: {}, focusTargetId: a.id }
      let st = s
      for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
      const text = st.log.map((l: any) => l.text).join(' | ')
      assert.equal(/retches/.test(text), poisoned, text.slice(-500))
      if (!poisoned) assert.deepEqual(st.entities[a.id].stenchImmune, ['w'])
    }
  } finally {
    Math.random = realRandom
  }
})

test('Aura of Protection: a level 6 Warden adds Presence to the saves of allies within 2 cells', async () => {
  const { getSavingThrowModifier } = await import('../shared/rules.js')
  const w: any = { id: 'w', name: 'Warden', faction: 'party', archetype: 'warden', level: 6, hp: 40, maxHp: 40, x: 0, z: 0, conditions: [], attributes: { presence: 16 } }
  const ally: any = { id: 'a', name: 'Ally', faction: 'party', archetype: 'ranger', level: 6, hp: 40, maxHp: 40, x: 2, z: 0, conditions: [], attributes: { agility: 10 } }
  const base = getSavingThrowModifier(ally, 'agility')
  assert.equal(getSavingThrowModifier(ally, 'agility', [w, ally]), base + 3)
  ally.x = 3
  assert.equal(getSavingThrowModifier(ally, 'agility', [w, ally]), base)
  w.level = 5; ally.x = 1
  assert.equal(getSavingThrowModifier(ally, 'agility', [w, ally]), base)
})

test('Expertise and Reliable Talent: Shadowblades excel at Agility checks, Bards at Presence', async () => {
  const { rollCheck } = await import('../shared/rules.js')
  const mk = (archetype: string, level: number): any => ({ id: archetype, name: archetype, faction: 'party', archetype, level, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { agility: 10, presence: 10 } })
  const low = () => 0.0 // d20 = 1
  const rogue = rollCheck(mk('shadowblade', 3), 'agility', 10, 'Stealth', 'none', () => 0.5)
  const fighter = rollCheck(mk('vanguard', 3), 'agility', 10, 'Stealth', 'none', () => 0.5)
  assert.equal(rogue.modifier, fighter.modifier + 2)
  assert.ok(/Expertise/.test(rogue.label))
  const bard = rollCheck(mk('bard', 3), 'presence', 10, 'Persuasion', 'none', () => 0.5)
  assert.equal(bard.modifier, fighter.modifier + 2)
  const veteran = rollCheck(mk('shadowblade', 7), 'intellect', 30, 'Lockpicking', 'none', low)
  assert.ok(/Reliable Talent/.test(veteran.label))
  assert.equal(veteran.total, 10 + veteran.modifier)
})

test('Vanguard: Danger Sense gives advantage on Agility saves; Brutal Critical adds a die on melee crits', async () => {
  const { ABILITIES, resolveSaveAbility } = await import('../shared/rules.js')
  const v: any = { id: 'v', name: 'Vanguard', faction: 'party', archetype: 'vanguard', level: 9, hp: 60, maxHp: 60, defense: 16, x: 1, z: 0, conditions: [], attributes: { might: 16, agility: 10 } }
  const mage: any = { id: 'm', name: 'Mage', faction: 'enemy', level: 5, hp: 40, maxHp: 40, defense: 10, x: 0, z: 0, conditions: [], attributes: { intellect: 16 } }
  const save = resolveSaveAbility(mage, v, ABILITIES.fireball, () => 0.5, { others: [mage, v] })
  assert.ok(/Danger Sense/.test(save.rolls[0].label))
  const crit = resolveAttack(v, mage, { label: 'Greatsword', attribute: 'might', dice: '2d6', melee: true, rng: () => 0.99 } as any)
  assert.ok(crit.lines.some((l: string) => /Brutal Critical/.test(l)))
  v.level = 8
  const plain = resolveAttack(v, mage, { label: 'Greatsword', attribute: 'might', dice: '2d6', melee: true, rng: () => 0.99 } as any)
  assert.ok(!plain.lines.some((l: string) => /Brutal Critical/.test(l)))
})

test('Character sheet: every class feature a hero carries has a description', async () => {
  const { ensureCommonTactics, passiveNotes, SUBCLASSES } = await import('../shared/rules.js')
  const notes = passiveNotes()
  for (const archetype of ['vanguard', 'shadowblade', 'arcanist', 'warden', 'ranger', 'bard', 'warlock', 'monk']) {
    const e: any = { id: archetype, name: archetype, faction: 'party', archetype, level: 10, hp: 50, maxHp: 50, x: 0, z: 0, conditions: [], attributes: {}, abilities: [], abilityUses: {}, passives: [] }
    ensureCommonTactics(e)
    for (const p of e.passives) assert.ok(notes[p], `${archetype}: no description for ${p}`)
  }
  for (const sc of Object.values(SUBCLASSES) as any[]) if (sc.passiveName) assert.ok(notes[sc.passiveName])
  const { RACES } = await import('../shared/races.js')
  for (const r of Object.values(RACES) as any[]) assert.ok(notes[r.passiveTrait], r.passiveTrait)
})

test('Race gifts: dwarf poison resistance, tiefling fire resistance, halfling luck, half-orc endurance, gnome cunning', async () => {
  const { adjustForAffinity, rollCheck, ABILITIES, resolveSaveAbility } = await import('../shared/rules.js')
  const { applyEffect } = await import('../shared/state.js')
  const mk = (race: string, extra: any = {}): any => ({ id: race, name: race, faction: 'party', race, archetype: 'vanguard', level: 3, hp: 30, maxHp: 30, x: 0, z: 0, conditions: [], attributes: {}, ...extra })
  assert.equal(adjustForAffinity(mk('dwarf'), 10, 'poison').amount, 5)
  assert.equal(adjustForAffinity(mk('tiefling'), 10, 'fire').amount, 5)
  assert.equal(adjustForAffinity(mk('human'), 10, 'fire').amount, 10)
  // Halfling Luck: a 1 is rerolled (the stub gives 1, then 20).
  let calls = 0
  const oneThenTwenty = () => (calls++ === 0 ? 0 : 0.99)
  assert.equal(rollCheck(mk('halfling'), 'agility', 10, 'Tumble', 'none', oneThenTwenty).dice.length >= 1, true)
  calls = 0
  assert.ok(rollCheck(mk('halfling'), 'agility', 10, 'Tumble', 'none', oneThenTwenty).success)
  calls = 0
  assert.ok(!rollCheck(mk('human'), 'agility', 10, 'Tumble', 'none', oneThenTwenty).success)
  // Relentless Endurance: once per long rest.
  const s: any = createStarterGameState()
  const h = s.entities[s.partyIds[0]]
  h.race = 'orc'; h.hp = 10; h.maxHp = 30; h.relentlessUsed = undefined
  applyEffect(s, { type: 'damage', targetId: h.id, amount: 15 } as any)
  assert.equal(h.hp, 1)
  applyEffect(s, { type: 'damage', targetId: h.id, amount: 5 } as any)
  assert.equal(h.hp, 0)
  // Gnomish Cunning: advantage on a mental save against a spell.
  const mage: any = { id: 'm', name: 'Mage', faction: 'enemy', level: 5, hp: 40, maxHp: 40, x: 0, z: 1, conditions: [], attributes: { presence: 16 } }
  const r = resolveSaveAbility(mage, mk('gnome'), ABILITIES.hypnotic_pattern, () => 0.5, { others: [] })
  assert.ok(/Gnomish Cunning/.test(r.rolls[0].label))
})

test('Hero traits: Shield Bastion, Elemental Affinity, Infernal Retribution, Eldritch Spear range, Tenacious Spirit', async () => {
  const { effectiveDefense, ensureCommonTactics, isWithinAbilityRange, ABILITIES, resolveSaveAbility, TRAITS } = await import('../shared/rules.js')
  const mk = (traits: string[], extra: any = {}): any => ({ id: Math.random().toString(36).slice(2), name: 'Hero', faction: 'party', archetype: 'vanguard', level: 3, hp: 30, maxHp: 30, defense: 14, x: 0, z: 0, conditions: [], attributes: { might: 14, intellect: 16, presence: 16 }, abilities: [], abilityUses: {}, passives: traits.map((t) => TRAITS[t].name), ...extra })
  const bastion = mk(['shield_bastion'])
  const ally = mk([], { x: 1 })
  assert.equal(effectiveDefense(ally, [bastion, ally]), 15)
  ally.x = 3
  assert.equal(effectiveDefense(ally, [bastion, ally]), 14)
  const foe: any = { id: 'f', name: 'Foe', faction: 'enemy', level: 1, hp: 50, maxHp: 50, defense: 5, x: 1, z: 0, conditions: [], attributes: {} }
  const mage = mk(['elemental_affinity'])
  const bolt = resolveAttack(mage, foe, { label: 'Fire Bolt', attribute: 'intellect', dice: '1d10', damageType: 'fire', melee: false, rng: () => 0.5 } as any)
  assert.ok(/Elemental Affinity/.test(bolt.rolls[1].label))
  const tiefling = mk(['infernal_retribution'])
  const hit = resolveAttack(foe, tiefling, { label: 'Claw', attribute: 'might', dice: '1d6', melee: true, rng: () => 0.9 } as any)
  assert.ok(hit.effects.some((fx: any) => fx.type === 'damage' && fx.targetId === 'f' && fx.damageType === 'fire'))
  const lock = mk(['eldritch_spear'], { archetype: 'warlock', abilities: ['eldritch_blast'] })
  ensureCommonTactics(lock)
  assert.equal(lock.rangeBonus?.eldritch_blast, 3)
  assert.ok(isWithinAbilityRange(lock, { x: 13, z: 0 }, ABILITIES.eldritch_blast))
  assert.ok(!isWithinAbilityRange({ x: 0, z: 0 }, { x: 13, z: 0 }, ABILITIES.eldritch_blast))
  const tough = mk(['tenacious_spirit'], { attributes: { agility: 10 } })
  const caster: any = { id: 'c', name: 'Caster', faction: 'enemy', level: 3, hp: 20, maxHp: 20, x: 2, z: 0, conditions: [], attributes: { intellect: 10 } }
  // DC 8 + 2 + 0 = 10 vs d20 9 + 0 (no Agility proficiency for a vanguard) = 9: missed by 1.
  const save = resolveSaveAbility(caster, tough, ABILITIES.fireball, () => 0.42, { others: [] })
  assert.ok(/Tenacious Spirit/.test(save.rolls[0].label), save.rolls[0].label + ' ' + save.rolls[0].total + ' vs ' + save.rolls[0].dc)
})

test('Levels 6-10 grant class powers, and a level with a subclass power grants the class power too', async () => {
  const { applyLevelUp } = await import('../shared/state.js')
  const { CLASS_LEVEL_UNLOCKS, ABILITIES, getSubclassesForArchetype } = await import('../shared/rules.js')
  for (const arch of ['vanguard', 'shadowblade', 'arcanist', 'warden', 'ranger', 'bard', 'warlock', 'monk']) {
    const s: any = createStarterGameState()
    const h = s.entities[s.partyIds[0]]
    h.archetype = arch
    h.level = 1
    h.subclass = undefined
    for (let l = 2; l <= 10; l++) {
      const choices: any = {}
      if (l === 3) choices.chosenSubclassId = getSubclassesForArchetype(arch)[0]?.id
      applyLevelUp(s, h.id, choices)
    }
    for (const l of [3, 4, 6, 8, 10]) {
      const id = CLASS_LEVEL_UNLOCKS[arch][l]?.abilityId
      assert.ok(id && ABILITIES[id], `${arch} L${l}`)
      assert.ok(h.abilities.includes(id), `${arch} missing ${id} at L${l}`)
    }
    const sc = getSubclassesForArchetype(arch)[0]
    const l7 = sc?.unlocksByLevel?.[7]?.abilityId
    assert.ok(l7 && ABILITIES[l7] && h.abilities.includes(l7), `${arch} ${sc?.id} missing level 7 power`)
  }
})

test('Reaction switches: a hero can turn off opportunity attacks and Counterspell', async () => {
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { canReactorOpportunityAttack, reactionOn } = await import('../shared/rules.js')
  const s: any = createStarterGameState()
  const h = s.entities[s.partyIds[0]]
  assert.equal(canReactorOpportunityAttack(h), true)
  const r1 = executeGameAction({ action: 'toggle_reaction', state: s, actorId: h.id, abilityId: 'opportunity_attack' } as any)
  const h1 = r1.state.entities[h.id]
  assert.deepEqual(h1.reactionsOff, ['opportunity_attack'])
  assert.equal(canReactorOpportunityAttack(h1), false)
  assert.equal(reactionOn(h1, 'counterspell'), true)
  const r2 = executeGameAction({ action: 'toggle_reaction', state: r1.state, actorId: h.id, abilityId: 'opportunity_attack' } as any)
  assert.equal(canReactorOpportunityAttack(r2.state.entities[h.id]), true)
  const r3 = executeGameAction({ action: 'toggle_reaction', state: r2.state, actorId: h.id, abilityId: 'not_a_reaction' } as any)
  assert.deepEqual(r3.state.entities[h.id].reactionsOff, [])
})
