// Bosses: Legendary Resistance turns three failed saves against control effects into successes.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, resolveSaveAbility } from '../shared/rules.js'

const caster: any = { id: 'c', name: 'Mage', faction: 'party', level: 5, hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { might: 20, intellect: 20, presence: 20, awareness: 20 } }
const fail = () => 0.0 // natural 1

test('a boss passes three failed control saves, then fails', () => {
  const boss: any = { id: 'b', name: 'Warlord', faction: 'enemy', isBoss: true, hp: 80, maxHp: 80, x: 1, z: 0, conditions: [], attributes: {} }
  const ab = ABILITIES.shove
  for (let i = 0; i < 3; i++) {
    const out = resolveSaveAbility(caster, boss, ab, fail)
    assert.equal(out.rolls[0].success, true)
    assert.ok(out.lines.some((l) => /Legendary Resistance/.test(l)))
  }
  assert.equal(boss.legendaryResistances, 0)
  assert.equal(resolveSaveAbility(caster, boss, ab, fail).rolls[0].success, false)
})

test('ordinary foes have none', () => {
  const grunt: any = { id: 'g', name: 'Raider', faction: 'enemy', hp: 10, maxHp: 10, x: 1, z: 0, conditions: [], attributes: {} }
  assert.equal(resolveSaveAbility(caster, grunt, ABILITIES.shove, fail).rolls[0].success, false)
})

test('a boss at half HP roars into Bloodied Fury once', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  s.entities.b = { id: 'b', name: 'Warlord', faction: 'enemy', disposition: 'hostile', isBoss: true, level: 4, hp: 40, maxHp: 100, defense: 15, speed: 0, x: 25, z: 25, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'b'], combatantResources: {} }
  let st = s
  for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
  assert.equal(st.entities.b.bloodied, true)
  assert.ok((st.entities.b.tempHp || 0) > 0)
  assert.ok(st.log.some((l: any) => /Bloodied|bloodied/.test(l.text)))
})

test('melee hits on a stunned foe are criticals; ranged ones are not', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 16, agility: 16 } }
  const foe: any = { id: 'f', name: 'Ogre', faction: 'enemy', hp: 50, maxHp: 50, defense: 5, x: 1, z: 0, conditions: [{ id: 'stunned', name: 'Stunned', turns: 1 }], attributes: {} }
  const rng = () => 0.5 // d20 = 11, hits defense 5
  const melee = resolveAttack(hero, foe, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng } as any)
  assert.equal(melee.rolls[0].critical, true)
  const ranged = resolveAttack(hero, foe, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, rng } as any)
  assert.equal(ranged.rolls[0].critical, false)
})

test('feats: Sharpshooter ignores low ground and adds damage; all four can be picked', async () => {
  const { resolveAttack, FEATS } = await import('../shared/rules.js')
  for (const f of ['great_weapon_master', 'sharpshooter', 'crossbow_expert', 'sentinel']) assert.ok(FEATS[f], f)
  const mk = (feats: string[]): any => ({ id: 'h', name: 'Archer', faction: 'party', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], feats, attributes: { agility: 16 } })
  const foe: any = { id: 'f', name: 'Ogre', faction: 'enemy', hp: 50, maxHp: 50, defense: 5, x: 5, z: 0, conditions: [], attributes: {} }
  const rng = () => 0.5
  const plain = resolveAttack(mk([]), foe, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, lowGround: true, rng } as any)
  const sharp = resolveAttack(mk(['sharpshooter']), foe, { label: 'Shot', attribute: 'agility', dice: '1d8', melee: false, lowGround: true, rng } as any)
  assert.equal(sharp.rolls[0].modifier, plain.rolls[0].modifier + 2)
  const dmg = (o: any) => o.effects.find((e: any) => e.type === 'damage')?.amount ?? 0
  assert.equal(dmg(sharp), dmg(plain) + 2)
})

test('pack hunters get advantage with a friend beside the target', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const wolf: any = { id: 'w', name: 'Wolf', template: 'shadow_direwolf', faction: 'enemy', hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 14 } }
  const mate: any = { ...wolf, id: 'w2', x: 2, z: 1 }
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', hp: 30, maxHp: 30, defense: 12, x: 1, z: 0, conditions: [], attributes: {} }
  const alone = resolveAttack(wolf, hero, { label: 'Bite', attribute: 'might', dice: '1d6', melee: true, others: [wolf, hero], rng: () => 0.5 } as any)
  const pack = resolveAttack(wolf, hero, { label: 'Bite', attribute: 'might', dice: '1d6', melee: true, others: [wolf, mate, hero], rng: () => 0.5 } as any)
  assert.ok(!/Pack Tactics/.test(alone.rolls[0].label))
  assert.ok(/Pack Tactics/.test(pack.rolls[0].label) && /advantage/.test(pack.rolls[0].label))
})

test('a troll regenerates unless burned', async () => {
  const realRandom = Math.random
  Math.random = () => 0.42 // no natural 20s or stray hits: this test is about the rule, not the dice
  try {
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const mk = () => {
    const s: any = createStarterGameState()
    s.entities.t = { id: 't', name: 'Troll', template: 'cavern_troll', faction: 'enemy', disposition: 'hostile', level: 4, hp: 50, maxHp: 84, defense: 15, speed: 0, x: 25, z: 25, conditions: [], abilities: ['basic_attack'], attributes: {} }
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 't'], combatantResources: {} }
    return s
  }
  const run = (s: any) => { let st = s; for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state; return st }
  assert.equal(run(mk()).entities.t.hp, 60)
  const burned = mk()
  applyEffect(burned, { type: 'damage', targetId: 't', amount: 5, damageType: 'fire' } as any)
  const afterBurn = burned.entities.t.hp
  assert.ok(afterBurn < 50)
  assert.equal(run(burned).entities.t.hp, afterBurn)
  } finally {
    Math.random = realRandom
  }
})

test('a bard\'s Cutting Words turn a hit on an ally into a miss, twice per short rest', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const ogre: any = { id: 'o', name: 'Ogre', faction: 'enemy', hp: 50, maxHp: 50, x: 0, z: 0, conditions: [], attributes: { might: 10 } }
  const ally: any = { id: 'a', name: 'Ally', faction: 'party', hp: 30, maxHp: 30, defense: 12, x: 1, z: 0, conditions: [], attributes: {}, abilities: [] }
  const bard: any = { id: 'b', name: 'Bard', faction: 'party', hp: 20, maxHp: 20, x: 3, z: 3, conditions: [], attributes: {}, abilities: ['cutting_words'], abilityUses: { cutting_words: 2 } }
  const res: any = { b: { reactionAvailable: true } }
  // d20 = 13 (+0) vs 12 hits; 1d8 then rolls 8 (rng 0.99 for the cut).
  let n = 0
  const rng = () => (n++ === 0 ? 0.6 : 0.99)
  const out = resolveAttack(ogre, ally, { label: 'Club', attribute: 'might', dice: '1d6', melee: true, others: [ogre, ally, bard], combatantResources: res, rng } as any)
  assert.equal(out.rolls[0].success, false, out.lines.join(' | '))
  assert.ok(/Cutting Words/.test(out.rolls[0].label))
  assert.equal(bard.abilityUses.cutting_words, 1)
  assert.equal(res.b.reactionAvailable, false)
  n = 0
  const again = resolveAttack(ogre, ally, { label: 'Club', attribute: 'might', dice: '1d6', melee: true, others: [ogre, ally, bard], combatantResources: res, rng } as any)
  assert.equal(again.rolls[0].success, true, 'no reaction left this round')
})

test('a level 3 monk deflects arrows; a level 5 shadowblade evades blasts', async () => {
  const { resolveAttack, resolveSaveAbility, ABILITIES } = await import('../shared/rules.js')
  const archer: any = { id: 'a', name: 'Archer', faction: 'enemy', hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { agility: 10 } }
  const monk: any = { id: 'm', name: 'Monk', faction: 'party', archetype: 'monk', level: 3, hp: 30, maxHp: 30, defense: 5, x: 5, z: 0, conditions: [], attributes: { agility: 16 } }
  const res: any = { reactionAvailable: true }
  const shot = resolveAttack(archer, monk, { label: 'Arrow', attribute: 'agility', dice: '1d6', damageType: 'piercing', melee: false, defenderResource: res, rng: () => 0.5 } as any)
  assert.ok(shot.lines.some((l) => /Deflect Missiles/.test(l)), shot.lines.join(' | '))
  assert.equal(res.reactionAvailable, false)
  const blast = Object.values(ABILITIES).find((a: any) => a.kind === 'save' && a.dice && (a.saveAttribute ?? 'agility') === 'agility') as any
  const rogue: any = { id: 'r', name: 'Rogue', faction: 'party', archetype: 'shadowblade', level: 5, hp: 30, maxHp: 30, x: 2, z: 0, conditions: [], attributes: { agility: 20 } }
  const saved = resolveSaveAbility(archer, rogue, blast, () => 0.99)
  assert.equal(saved.effects.filter((e: any) => e.type === 'damage').length, 0, saved.lines.join(' | '))
})

test('a warden turns nearby undead; turned undead flee and recover when hurt', async () => {
  const realRandom = Math.random
  Math.random = () => 0.42 // no natural 20s or stray hits: this test is about the rule, not the dice
  try {
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  const w = s.entities[s.partyIds[0]]
  w.archetype = 'warden'; w.level = 3; w.abilities = ['dash', 'turn_undead']; w.abilityUses = { turn_undead: 1 }; w.attributes.awareness = 30
  s.entities.sk = { id: 'sk', name: 'Skeleton', template: 'skeleton_warrior', faction: 'enemy', disposition: 'hostile', level: 1, hp: 13, maxHp: 13, defense: 13, speed: 6, x: w.x + 2, z: w.z, conditions: [], abilities: ['basic_attack'], attributes: { awareness: 1 } }
  s.entities.gob = { id: 'gob', name: 'Raider', template: 'gnarlkin_raider', faction: 'enemy', disposition: 'hostile', level: 1, hp: 10, maxHp: 10, defense: 12, speed: 6, x: w.x - 2, z: w.z, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'sk', 'gob'], combatantResources: {} }
  const out = executeGameAction({ action: 'ability', state: s, actorId: w.id, abilityId: 'turn_undead', targetId: w.id } as any)
  const sk = out.state.entities.sk
  assert.ok(sk.conditions.some((c: any) => c.id === 'turned'), out.combatLines.join(' | '))
  assert.ok(!out.state.entities.gob.conditions.some((c: any) => c.id === 'turned'))
  applyEffect(out.state, { type: 'damage', targetId: 'sk', amount: 2, damageType: 'bludgeoning' } as any)
  assert.ok(!out.state.entities.sk.conditions.some((c: any) => c.id === 'turned'))
  } finally {
    Math.random = realRandom
  }
})

test('Arcane Recovery restores one spent long-rest spell on a short rest, once per long rest', async () => {
  const { createStarterGameState, performShortRest } = await import('../shared/state.js')
  const s: any = createStarterGameState()
  const m = s.entities[s.partyIds[0]]
  m.archetype = 'arcanist'; m.level = 3; m.abilities = ['ember_bolt', 'frost_nova', 'fireball']; m.abilityUses = { frost_nova: 0, fireball: 0 }
  s.combat = { active: false }
  const r1 = performShortRest(s)
  assert.ok(r1.success)
  assert.equal(m.abilityUses.fireball, 1) // the stronger spell comes back first
  assert.equal(m.abilityUses.frost_nova, 0)
  performShortRest(s)
  assert.equal(m.abilityUses.frost_nova, 0)
})

test('difficulty modes scale foes; Balanced is the default and applies once', async () => {
  const { applyDifficulty, createEnemy, attackBonus } = await import('../shared/rules.js')
  const base = createEnemy('gnarlkin_raider' as any, 'a', undefined, 0, 0, 1)
  const bal = applyDifficulty(createEnemy('gnarlkin_raider' as any, 'b', undefined, 0, 0, 1))
  const exp = applyDifficulty(createEnemy('gnarlkin_raider' as any, 'c', undefined, 0, 0, 1), 'explorer')
  const tac = applyDifficulty(createEnemy('gnarlkin_raider' as any, 'd', undefined, 0, 0, 1), 'tactician')
  assert.ok(exp.maxHp < base.maxHp && base.maxHp < bal.maxHp && bal.maxHp < tac.maxHp)
  assert.equal(attackBonus(bal, 'might'), attackBonus(base, 'might') + 1)
  const hp = bal.maxHp
  applyDifficulty(bal, 'tactician')
  assert.equal(bal.maxHp, hp)
})

test('set_difficulty switches the mode', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const out = executeGameAction({ action: 'set_difficulty', state: createStarterGameState(), mode: 'tactician' } as any)
  assert.equal(out.state.difficulty, 'tactician')
})

test('a level 5 arcanist counterspells a foe\'s fireball once', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    const mage = s.entities[s.partyIds[0]]
    mage.archetype = 'arcanist'; mage.level = 5; mage.abilities = ['ember_bolt', 'counterspell']; mage.abilityUses = { counterspell: 1 }
    s.entities.cult = { id: 'cult', name: 'Cultist', faction: 'enemy', disposition: 'hostile', level: 5, hp: 40, maxHp: 40, defense: 12, speed: 0, x: mage.x + 3, z: mage.z, conditions: [], abilities: ['fireball'], abilityUses: { fireball: 2 }, attributes: { intellect: 16 } }
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'cult'], combatantResources: {} }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.ok(st.log.some((l: any) => /Counterspell/.test(l.text)), st.log.slice(-6).map((l: any) => l.text).join(' | '))
    assert.equal(st.entities[mage.id].abilityUses.counterspell, 0)
  } finally {
    Math.random = realRandom
  }
})

test('Devil\'s Sight lets a level 2 warlock see in the dark', async () => {
  const { hasDarkvision } = await import('../shared/light.js')
  assert.equal(hasDarkvision({ faction: 'party', archetype: 'warlock', level: 2, race: 'human' } as any), true)
  assert.equal(hasDarkvision({ faction: 'party', archetype: 'warlock', level: 1, race: 'human' } as any), false)
})

test('regeneration gives out after half the monster\'s max HP', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    s.entities.t = { id: 't', name: 'Troll', template: 'cavern_troll', faction: 'enemy', disposition: 'hostile', level: 4, hp: 10, maxHp: 40, regenSpent: 15, defense: 15, speed: 0, x: 25, z: 25, conditions: [], abilities: ['basic_attack'], attributes: {} }
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 't'], combatantResources: {} }
    let st = s
    for (let r = 0; r < 3; r++) for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.equal(st.entities.t.hp, 15)
    assert.ok(st.log.some((l: any) => /regeneration is exhausted/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Magic Resistance: githyanki save against spells with advantage, not against shoves', async () => {
  const { resolveSaveAbility, ABILITIES } = await import('../shared/rules.js')
  const mage: any = { id: 'm', name: 'Mage', faction: 'party', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { intellect: 16, might: 16 } }
  const gith: any = { id: 'g', name: 'Gith', template: 'githyanki_warrior', faction: 'enemy', hp: 30, maxHp: 30, x: 2, z: 0, conditions: [], attributes: {} }
  const spell = resolveSaveAbility(mage, gith, ABILITIES.fireball, () => 0.3)
  assert.ok(/Magic Resistance/.test(spell.rolls[0].label))
  assert.equal(spell.rolls[0].dice.length, 2)
  const shove = resolveSaveAbility(mage, gith, ABILITIES.shove, () => 0.3)
  assert.ok(!/Magic Resistance/.test(shove.rolls[0].label))
})

test('Undead Fortitude: a ghoul may get back up, but never from radiant', async () => {
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const realRandom = Math.random
  Math.random = () => 0.99 // a natural 20 on the Fortitude save
  try {
    const s: any = createStarterGameState()
    s.entities.gh = { id: 'gh', name: 'Ash Ghoul', template: 'ash_ghoul', faction: 'enemy', hp: 4, maxHp: 20, x: 20, z: 20, conditions: [], attributes: { resilience: 12 } }
    applyEffect(s, { type: 'damage', targetId: 'gh', amount: 6, damageType: 'slashing' } as any)
    assert.equal(s.entities.gh.hp, 1)
    applyEffect(s, { type: 'damage', targetId: 'gh', amount: 3, damageType: 'radiant' } as any)
    assert.equal(s.entities.gh.hp, 0)
  } finally {
    Math.random = realRandom
  }
})

test('Nimble Escape: a gnarlkin archer in melee slips away without opportunity attacks', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    const h = s.entities[s.partyIds[0]]
    const a = createEnemy('gnarlkin_archer' as any, 'arch', undefined, h.x + 1, h.z, 1)
    s.entities.arch = a
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'arch'], combatantResources: {} }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/Nimble Escape/.test(text), text.slice(-600))
    assert.ok(!/OPPORTUNITY ATTACK/.test(text))
  } finally {
    Math.random = realRandom
  }
})

test('Displacement: disadvantage against a displacer beast until it is hit', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 3, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 16 } }
  const s: any = createStarterGameState()
  s.entities.db = { id: 'db', name: 'Displacer Beast', template: 'displacer_beast', faction: 'enemy', hp: 40, maxHp: 40, defense: 12, x: 1, z: 0, conditions: [], attributes: {} }
  const a = resolveAttack(hero, s.entities.db, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
  assert.ok(/Displacement/.test(a.rolls[0].label))
  applyEffect(s, { type: 'damage', targetId: 'db', amount: 3, damageType: 'slashing' } as any)
  const b = resolveAttack(hero, s.entities.db, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
  assert.ok(!/Displacement/.test(b.rolls[0].label))
})

test('a boss takes two Legendary Actions a round, after heroes end their turns', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    const [h1, h2] = s.partyIds.map((id: string) => s.entities[id])
    h1.hp = h1.maxHp = 200; h2.hp = h2.maxHp = 200
    s.entities.b = { id: 'b', name: 'Warlord', faction: 'enemy', disposition: 'hostile', isBoss: true, level: 4, hp: 300, maxHp: 300, defense: 15, speed: 0, x: h1.x + 1, z: h1.z, conditions: [], abilities: ['rusty_scimitar'], attributes: { might: 16 } }
    s.combat = { active: true, round: 1, turnIndex: 0, order: [h1.id, 'b', h2.id], combatantResources: {} }
    const one = executeGameAction({ action: 'end_turn', state: s, actorId: h1.id } as any).state
    const count = (st: any) => st.log.filter((l: any) => /Legendary Action/.test(l.text)).length
    assert.equal(count(one), 1, one.log.slice(-6).map((l: any) => l.text).join(' | '))
  } finally {
    Math.random = realRandom
  }
})

test('Recharge 5-6: a drake breathes once, then bites until a 5 or 6 brings the breath back', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.3 // d6 rolls of 2: no recharge
  try {
    const s: any = createStarterGameState()
    const ids = s.partyIds
    for (const id of ids) { s.entities[id].hp = s.entities[id].maxHp = 300 }
    const h = s.entities[ids[0]]
    const d = createEnemy('fire_drake' as any, 'drake', undefined, h.x + 1, h.z, 4)
    d.disposition = 'hostile'
    s.entities.drake = d
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...ids, 'drake'], combatantResources: {} }
    let st = s
    const breaths = () => st.log.map((l: any) => l.text).join('\n').split('Turn of Infernal Fire Drake').filter((turn: string) => /Fire Breath (hits|misses)/.test(turn)).length
    for (let round = 0; round < 3; round++) for (const id of ids) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.ok(breaths() <= 1, st.log.slice(-20).map((l: any) => l.text).join(' | '))
    if (breaths() >= 1) assert.deepEqual(st.entities.drake.recharging, ['fire_breath'])
    assert.ok(st.log.some((l: any) => /Drake Bite/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Frightful Presence: a boss frightens heroes who fail; they attack at disadvantage and cannot close in', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { resolveAttack } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.01 // every save fails
  try {
    const s: any = createStarterGameState()
    const ids = s.partyIds
    for (const id of ids) { s.entities[id].hp = s.entities[id].maxHp = 300 }
    const h = s.entities[ids[0]]
    s.entities.b = { id: 'b', name: 'Warlord', faction: 'enemy', disposition: 'hostile', isBoss: true, level: 4, hp: 300, maxHp: 300, defense: 15, speed: 0, x: h.x + 3, z: h.z, conditions: [], abilities: ['rusty_scimitar'], attributes: { might: 16, presence: 14 } }
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...ids, 'b'], combatantResources: {} }
    let st = s
    for (const id of ids) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const hero = st.entities[ids[0]]
    const fear = hero.conditions.find((c: any) => c.id === 'frightened')
    assert.ok(fear, st.log.slice(-8).map((l: any) => l.text).join(' | '))
    assert.equal(fear.sourceId, 'b')
    const a = resolveAttack(hero, st.entities.b, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
    assert.ok(/Frightened/.test(a.rolls[0].label))
    const b = st.entities.b
    hero.x = b.x - 4; hero.z = b.z
    const before = { x: hero.x, z: hero.z }
    st = executeGameAction({ action: 'move', state: st, actorId: hero.id, targetX: b.x - 2, targetZ: b.z } as any).state
    assert.deepEqual({ x: st.entities[ids[0]].x, z: st.entities[ids[0]].z }, before)
    assert.ok(st.log.some((l: any) => /too frightened/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Parry: a rune knight turns aside one close melee hit a round, but not a clear one', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 1, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 10 } }
  const knight: any = { id: 'k', name: 'Knight', template: 'rune_knight', faction: 'enemy', hp: 40, maxHp: 40, defense: 12, x: 1, z: 0, conditions: [], attributes: {} }
  // d20 of 11 + 2 proficiency = 13 vs Defense 12: a hit by 1, parried.
  const a = resolveAttack(hero, knight, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
  assert.ok(/Parried/.test(a.rolls[0].label))
  assert.equal(a.rolls[0].success, false)
  // Already used this round: the next close hit lands.
  const b = resolveAttack(hero, knight, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.5 } as any)
  assert.ok(!/Parried/.test(b.rolls[0].label))
  assert.equal(b.rolls[0].success, true)
  // A clear hit is never parried.
  knight.parryUsed = false
  const c = resolveAttack(hero, knight, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.9 } as any)
  assert.ok(!/Parried/.test(c.rolls[0].label))
})

test('Hollow Star Priest heals a badly hurt ally instead of attacking', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    const ids = s.partyIds
    for (const id of ids) { s.entities[id].hp = s.entities[id].maxHp = 300 }
    const h = s.entities[ids[0]]
    const pr = createEnemy('hollow_priest' as any, 'pr', undefined, h.x + 3, h.z, 3)
    const cu = createEnemy('hollow_cultist' as any, 'cu', undefined, h.x + 1, h.z, 3)
    pr.disposition = 'hostile'; cu.disposition = 'hostile'
    cu.hp = 2
    s.entities.pr = pr; s.entities.cu = cu
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...ids, 'pr', 'cu'], combatantResources: {} }
    let st = s
    for (const id of ids) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.ok(st.entities.cu.hp > 2, st.log.slice(-8).map((l: any) => l.text).join(' | '))
    assert.equal(st.entities.pr.abilityUses.unholy_mend, 1)
  } finally {
    Math.random = realRandom
  }
})

test('Leadership: a hobgoblin warlord rallies nearby allies once a fight', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    const ids = s.partyIds
    for (const id of ids) { s.entities[id].hp = s.entities[id].maxHp = 300 }
    const h = s.entities[ids[0]]
    const w = createEnemy('hobgoblin_warlord' as any, 'w', undefined, h.x + 2, h.z, 4)
    const r = createEnemy('gnarlkin_raider' as any, 'r', undefined, h.x + 1, h.z, 4)
    w.disposition = 'hostile'; r.disposition = 'hostile'
    s.entities.w = w; s.entities.r = r
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...ids, 'w', 'r'], combatantResources: {} }
    let st = s
    for (const id of ids) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.ok(st.log.some((l: any) => /Leadership/.test(l.text)), st.log.slice(-8).map((l: any) => l.text).join(' | '))
    assert.equal(st.entities.w.leadershipUsed, true)
    const rallies = () => st.log.filter((l: any) => /rallying cry/.test(l.text)).length
    for (const id of ids) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.equal(rallies(), 1)
  } finally {
    Math.random = realRandom
  }
})

test('Spellcasting foes: a mind flayer casts Shield twice a fight, once a round', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const hero: any = { id: 'h', name: 'Hero', faction: 'party', level: 1, hp: 20, maxHp: 20, x: 0, z: 0, conditions: [], attributes: { might: 10 } }
  const mf: any = { id: 'm', name: 'Mind Flayer', template: 'mind_flayer', faction: 'enemy', hp: 60, maxHp: 60, defense: 12, x: 1, z: 0, conditions: [], attributes: {} }
  const swing = () => resolveAttack(hero, mf, { label: 'Swing', attribute: 'might', dice: '1d8', melee: true, rng: () => 0.6 } as any)
  assert.ok(/Shield/.test(swing().rolls[0].label))
  assert.ok(!/Shield/.test(swing().rolls[0].label)) // reaction spent this round
  mf.parryUsed = false
  assert.ok(/Shield/.test(swing().rolls[0].label))
  mf.parryUsed = false
  assert.ok(!/Shield/.test(swing().rolls[0].label)) // out of Shields
})

test('Rampage: a gnoll that drops a hero lunges at another beside it', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.95 // every attack hits hard
  try {
    const s: any = createStarterGameState()
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.hp = 1; b.hp = b.maxHp = 300
    a.defense = 10; b.defense = 18 // the gnoll goes for the wounded, lightly armored hero first
    a.race = 'human'; b.race = 'human' // no Relentless Endurance or Halfling Luck to muddy the roll
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    b.x = a.x; b.z = a.z + 1
    const g = createEnemy('gnoll_hunter' as any, 'g', undefined, a.x + 1, a.z, 1)
    g.disposition = 'hostile'
    s.entities.g = g
    s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'g'], combatantResources: {} }
    let st = s
    st.combat.focusTargetId = a.id
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/Rampage/.test(text), text.slice(-700))
  } finally {
    Math.random = realRandom
  }
})

test('Lair actions: from round 2 a boss lair erupts around a hero', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.x = 2; a.z = 2; b.x = 3; b.z = 2
    a.hp = a.maxHp = b.hp = b.maxHp = 300
    const boss = createEnemy('fire_drake' as any, 'boss', undefined, 12, 12, 3)
    boss.isBoss = true
    boss.disposition = 'hostile'
    s.entities.boss = boss
    s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'boss'], combatantResources: {} }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/Lair action/.test(text), text.slice(-1500).replace(/\n/g, " "))
    assert.ok(/Fire Eruption/.test(text))
  } finally {
    Math.random = realRandom
  }
})

test('Foe Counterspell: a mire hag snuffs out one big hero spell per fight', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.42
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.x = 2; a.z = 2; b.x = 2; b.z = 4
    a.abilities = [...a.abilities, 'fireball']
    a.abilityUses = { ...(a.abilityUses || {}), fireball: 2 }
    const hag = createEnemy('mire_hag' as any, 'hag', undefined, 8, 2, 3)
    hag.disposition = 'hostile'
    hag.hp = hag.maxHp = 300
    s.entities.hag = hag
    s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'hag'], combatantResources: {} }
    const r1 = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'fireball', targetId: 'hag' } as any)
    assert.ok(r1.state.log.some((l: any) => /casts Counterspell/.test(l.text)))
    assert.equal(r1.state.entities.hag.hp, 300)
    assert.equal(r1.state.entities[a.id].abilityUses.fireball, 1)
    r1.state.combat.combatantResources[a.id].actionAvailable = true
    const r2 = executeGameAction({ action: 'ability', state: r1.state, actorId: a.id, abilityId: 'fireball', targetId: 'hag' } as any)
    assert.ok(r2.state.entities.hag.hp < 300)
  } finally {
    Math.random = realRandom
  }
})

test('Call for Help: a hurt gnoll howls, and another gnoll arrives the next round', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.5
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    if (s.scene) { s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = [] }
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.race = 'human'; b.race = 'human'
    a.hp = a.maxHp = 300; b.hp = b.maxHp = 300
    a.x = 3; a.z = 3; b.x = 3; b.z = 4
    const g = createEnemy('gnoll_hunter' as any, 'g', undefined, 10, 10, 1)
    g.disposition = 'hostile'
    g.hp = Math.floor(g.maxHp * 0.5)
    s.entities.g = g
    s.combat = { active: true, round: 2, turnIndex: 0, order: [a.id, b.id, 'g'], combatantResources: {} }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/howls/.test(text), text.slice(-600))
    assert.ok(st.entities.g.calledForHelp)
    const gnolls = Object.values(st.entities).filter((e: any) => e.template === 'gnoll_hunter' && e.hp > 0)
    assert.equal(gnolls.length, 2, text.slice(-600))
    assert.ok(/Reinforcements answer/.test(text))
  } finally {
    Math.random = realRandom
  }
})

test('Weather: storms hide long shots and rain puts out fires', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy, checkAttackTerrain } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
  s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = []; s.scene.lightMap = undefined
  s.scene.ambient = { ...(s.scene.ambient || {}), fogLevel: 'none', weather: 'heavy_storm' }
  const [a, b] = s.partyIds.map((id: string) => s.entities[id])
  a.x = 1; a.z = 1; b.x = 1; b.z = 2
  const far = createEnemy('gnarlkin_archer' as any, 'far', undefined, 9, 1, 1)
  const near = createEnemy('gnarlkin_archer' as any, 'near', undefined, 5, 1, 1)
  assert.equal(checkAttackTerrain(a, far, s.scene).obscured, true)
  assert.equal(checkAttackTerrain(a, near, s.scene).obscured, false)
  s.scene.ambient.weather = 'none'
  assert.equal(checkAttackTerrain(a, far, s.scene).obscured, false)
  s.scene.ambient.weather = 'rain'
  far.disposition = 'hostile'
  far.hp = far.maxHp = 500 // a reaction strike mustn't end the fight before round 2
  s.entities.far = far
  a.conditions = [{ id: 'burning', name: 'Burning', turns: 3 }]
  s.scene.surfaces = [{ x: 4, z: 4, type: 'fire', turns: 5 }]
  s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'far'], combatantResources: {} }
  let st = s
  for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
  assert.ok(!st.scene.surfaces.some((x: any) => x.type === 'fire'))
  assert.ok(!st.entities[a.id].conditions.some((c: any) => c.id === 'burning'))
})

test('Summons: a warlock calls a pact imp that fights on its own and fades when the fight ends', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.6
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = []
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.archetype = 'warlock'; a.level = 3; a.race = 'human'; b.race = 'human'
    a.hp = a.maxHp = 200; b.hp = b.maxHp = 200
    a.x = 2; a.z = 2; b.x = 2; b.z = 3
    const g = createEnemy('gnarlkin_raider' as any, 'g', undefined, 7, 2, 1)
    g.disposition = 'hostile'
    g.hp = g.maxHp = 200
    s.entities.g = g
    s.combat = { active: true, round: 1, turnIndex: 0, order: [a.id, b.id, 'g'], combatantResources: {} }
    // ensureCommonTactics grants Find Familiar to a level 3 warlock on any action.
    let st = executeGameAction({ action: 'end_turn', state: s, actorId: b.id } as any).state
    assert.ok(st.entities[a.id].abilities.includes('find_familiar'))
    st = executeGameAction({ action: 'ability', state: st, actorId: a.id, abilityId: 'find_familiar', targetId: a.id } as any).state
    const imp: any = Object.values(st.entities).find((e: any) => e.summonerId === a.id)
    assert.ok(imp, st.log.slice(-3).map((l: any) => l.text).join(' | '))
    assert.equal(imp.faction, 'npc')
    st = executeGameAction({ action: 'end_turn', state: st, actorId: a.id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/Pact Imp/.test(text))
    assert.ok(st.entities.g.hp < 200 || /bounds toward/.test(text), text.slice(-800))
    // The fight ends: the imp fades.
    st.entities.g.hp = 0
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    assert.ok(!Object.values(st.entities).some((e: any) => e.summonerId), `${st.combat.active} ` + st.log.slice(-4).map((l: any) => l.text).join(' | '))
  } finally {
    Math.random = realRandom
  }
})

test('Boss wind-up: a big area attack is marked first and misses heroes who get clear', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { createEnemy } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  Math.random = () => 0.3
  try {
    const s: any = createStarterGameState()
    for (const id of Object.keys(s.entities)) if (!s.partyIds.includes(id)) delete s.entities[id]
    s.scene.obstacles = []; s.scene.heights = undefined; s.scene.surfaces = []; s.scene.interactables = []
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    a.race = 'human'; b.race = 'human'
    a.hp = a.maxHp = 300; b.hp = b.maxHp = 300
    a.x = 4; a.z = 4; b.x = 5; b.z = 4
    const boss = createEnemy('infernal_pyrolord' as any, 'boss', undefined, 4, 9, 5)
    boss.disposition = 'hostile'
    boss.hp = boss.maxHp = 500
    boss.abilities = ['calamity_eruption']
    s.entities.boss = boss
    s.combat = { active: true, round: 3, turnIndex: 0, order: [a.id, b.id, 'boss'], combatantResources: {} }
    let st = s
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const tg = st.combat.telegraphs || []
    assert.equal(tg.length, 1, st.log.slice(-4).map((l: any) => l.text).join(' | '))
    assert.ok(/gathers power/.test(st.log.map((l: any) => l.text).join(' ')))
    // Both heroes step well clear, then the blow lands on empty ground.
    st.entities[a.id].x = 15; st.entities[a.id].z = 15; st.entities[b.id].x = 16; st.entities[b.id].z = 15
    for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
    const text = st.log.map((l: any) => l.text).join(' | ')
    assert.ok(/got clear/.test(text), text.slice(-600))
    assert.equal((st.combat.telegraphs || []).length, 0)
  } finally {
    Math.random = realRandom
  }
})

test('Perception: a hero walking near a hidden cache can spot it, once per hero', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  try {
    const s: any = createStarterGameState()
    s.combat.active = false
    const [a, b] = s.partyIds.map((id: string) => s.entities[id])
    s.scene.interactables = [{ id: 'cache', type: 'chest', x: a.x + 2, z: a.z, name: 'Hidden Cache', description: '', hidden: true, inspectDC: 12 }]
    b.x = a.x + 30; b.z = a.z // far away
    Math.random = () => 0.0 // natural 1: miss
    let st = executeGameAction({ action: 'end_turn', state: s, actorId: a.id } as any).state
    let it = st.scene.interactables[0]
    assert.equal(it.hidden, true)
    assert.deepEqual(it.perceivedBy, [a.id])
    Math.random = () => 0.99 // the same hero doesn't get a second try
    st = executeGameAction({ action: 'end_turn', state: st, actorId: a.id } as any).state
    assert.equal(st.scene.interactables[0].hidden, true)
    // A second hero comes close and spots it.
    st.entities[b.id].x = it.x; st.entities[b.id].z = it.z + 1
    st = executeGameAction({ action: 'end_turn', state: st, actorId: a.id } as any).state
    it = st.scene.interactables[0]
    assert.equal(it.hidden, false)
    assert.ok(st.log.some((l: any) => /notices something: Hidden Cache/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Karmic Dice: after two misses a hero rerolls a missed attack once; the option can be turned off', async () => {
  const { resolveAttack } = await import('../shared/rules.js')
  const { createStarterGameState } = await import('../shared/state.js')
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  hero.race = 'human'
  const foe: any = { ...hero, id: 'foe', name: 'Dummy', faction: 'enemy', defense: 15, conditions: [], hp: 50, maxHp: 50 }
  const seq = (vals: number[]) => { let i = 0; return () => (vals[i++ % vals.length] - 1) / 20 + 0.001 }
  const atk = (rng: () => number) => resolveAttack(hero, foe, { label: 'Swing', attribute: 'might', damageDice: '1d4', damageType: 'slashing', melee: true, rng } as any)
  hero.missStreak = 0
  atk(seq([2])); atk(seq([2]))
  assert.equal(hero.missStreak, 2)
  const third = atk(seq([2, 19]))
  assert.ok(/Karmic Dice/.test(third.rolls[0].label), third.rolls[0].label)
  assert.equal(third.rolls[0].success, true)
  assert.equal(hero.missStreak, 0)
  hero.missStreak = 2; hero.karmicOff = true
  const off = atk(seq([2, 19]))
  assert.equal(off.rolls[0].success, false)
  assert.equal(hero.missStreak, 3)
})

test('Campfire talks: after a full Long Rest a companion opens up, once per approval tier', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  let s: any = createStarterGameState()
  s.combat.active = false
  s = executeGameAction({ action: 'enter_camp', state: s, actorId: s.leaderId } as any).state
  assert.equal(s.scene.isCamp, true)
  s.inventory.push({ id: 'r', name: 'Rations', quantity: 20, kind: 'consumable', description: '' })
  const comp = s.partyIds.map((id: string) => s.entities[id]).find((e: any) => e.id !== s.leaderId)
  assert.ok(comp)
  let r = executeGameAction({ action: 'long_rest', state: s, actorId: s.leaderId } as any)
  assert.equal(r.needsDmFollowUp, true)
  assert.match(r.dmFollowUpPrompt || '', /CAMPFIRE TALK/)
  assert.ok(r.state.log.some((l: any) => /🔥/.test(l.text)))
  // Same tier the next night: nothing new to say.
  r = executeGameAction({ action: 'long_rest', state: r.state, actorId: r.state.leaderId } as any)
  assert.ok(!/CAMPFIRE TALK/.test(r.dmFollowUpPrompt || ''))
  // Approval rises to Devoted: a new talk, with a personal quest.
  r.state.companionApproval[comp.id].score = 90
  r.state.companionApproval[comp.id].tier = 'Devoted'
  r = executeGameAction({ action: 'long_rest', state: r.state, actorId: r.state.leaderId } as any)
  assert.match(r.dmFollowUpPrompt || '', new RegExp(`${comp.name}.*manage_quest`))
})

test('Throw: a hero hurls the chosen flask at a spot, it breaks there and is used up', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { createEnemy } = await import('../shared/rules.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.5
    const s: any = createStarterGameState()
    s.scene.obstacles = []; s.scene.interactables = []; s.scene.surfaces = []
    const a = s.entities[s.leaderId]
    for (const id of s.partyIds) if (id !== a.id) { s.entities[id].x = a.x - 2; s.entities[id].z = a.z }
    const foe = createEnemy('gnarlkin_archer' as any, 'foe', undefined, a.x + 3, a.z, 1)
    foe.hp = foe.maxHp = 40
    s.entities.foe = foe
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
    const before = s.inventory.find((i: any) => i.name === "Alchemist's Fire")?.quantity || 0
    assert.ok(before > 0)
    const r = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'throw_item', targetId: 'foe', itemName: "Alchemist's Fire" } as any)
    assert.ok(r.state.entities.foe.hp < 40)
    assert.ok(r.state.entities.foe.conditions.some((c: any) => c.id === 'burning'))
    assert.equal(r.state.inventory.find((i: any) => i.name === "Alchemist's Fire")?.quantity || 0, before - 1)
    assert.equal(r.state.combat.combatantResources[a.id].actionAvailable, false)
    // Out of reach is refused.
    r.state.combat.combatantResources[a.id].actionAvailable = true
    const far = executeGameAction({ action: 'ability', state: r.state, actorId: a.id, abilityId: 'throw_item', targetX: a.x + 20, targetZ: a.z, itemName: 'Improvised Stone' } as any)
    assert.ok(far.state.log.some((l: any) => /too far to throw/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Special arrows: a bow hero shoots an Arrow of Fire, it burns the target and the ground; Thunder knocks back', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { createEnemy, createPartyMember } = await import('../shared/rules.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.95 // hits
    const s: any = createStarterGameState()
    s.scene.obstacles = []; s.scene.interactables = []; s.scene.surfaces = []; s.scene.heights = undefined
    const a = s.entities[s.leaderId]
    const rogue = createPartyMember('shadowblade', 'Bowyer', a.x, a.z, 1)
    rogue.race = 'human'
    s.entities[rogue.id] = rogue
    s.partyIds = [rogue.id]; s.leaderId = rogue.id
    delete s.entities[a.id]
    const foe = createEnemy('gnarlkin_archer' as any, 'foe', undefined, rogue.x + 4, rogue.z, 1)
    foe.hp = foe.maxHp = 80
    s.entities.foe = foe
    s.inventory.push({ id: 'af', name: 'Arrow of Fire', quantity: 2, kind: 'misc', description: '' })
    s.inventory.push({ id: 'at', name: 'Arrow of Roaring Thunder', quantity: 1, kind: 'misc', description: '' })
    s.combat = { active: true, round: 1, turnIndex: 0, order: [rogue.id, 'foe'], combatantResources: {} }
    let r = executeGameAction({ action: 'end_turn', state: s, actorId: 'nobody' } as any) // let ensureCommonTactics run
    r.state.combat.active = true
    r.state.combat.order = [rogue.id, 'foe']; r.state.combat.turnIndex = 0; r.state.combat.combatantResources = {}
    assert.ok(r.state.entities[rogue.id].abilities.includes('special_arrow'))
    r = executeGameAction({ action: 'ability', state: r.state, actorId: rogue.id, abilityId: 'special_arrow', targetId: 'foe', itemName: 'Arrow of Fire' } as any)
    const f = r.state.entities.foe
    assert.ok(f.hp < 80, r.state.log.slice(-4).map((l: any) => l.text).join(' | '))
    assert.ok(r.state.log.some((l: any) => /Arrow of Fire bursts/.test(l.text)))
    assert.ok(r.state.scene.surfaces.some((x: any) => x.type === 'fire'))
    assert.equal(r.state.inventory.find((i: any) => i.name === 'Arrow of Fire').quantity, 1)
    r.state.combat.combatantResources[rogue.id].actionAvailable = true
    const x0 = f.x
    r = executeGameAction({ action: 'ability', state: r.state, actorId: rogue.id, abilityId: 'special_arrow', targetId: 'foe', itemName: 'Arrow of Roaring Thunder' } as any)
    assert.ok(r.state.entities.foe.x > x0, r.state.log.slice(-4).map((l: any) => l.text).join(' | '))
    assert.ok(!r.state.inventory.some((i: any) => i.name === 'Arrow of Roaring Thunder' && i.quantity > 0))
  } finally {
    Math.random = realRandom
  }
})

test('Read Scroll: any hero casts the scroll spell once, the scroll is used up, own uses untouched', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { createEnemy } = await import('../shared/rules.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.1 // foes fail saves
    const s: any = createStarterGameState()
    s.scene.obstacles = []; s.scene.interactables = []; s.scene.surfaces = []
    const a = s.entities[s.leaderId]
    for (const id of s.partyIds) if (id !== a.id) { s.entities[id].x = a.x - 3; s.entities[id].z = a.z }
    const foe = createEnemy('gnarlkin_archer' as any, 'foe', undefined, a.x + 5, a.z, 1)
    foe.hp = foe.maxHp = 80
    s.entities.foe = foe
    s.inventory.push({ id: 'sf', name: 'Scroll of Fireball', quantity: 1, kind: 'scroll', description: '' })
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
    const r = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'read_scroll', targetX: foe.x, targetZ: foe.z, itemName: 'Scroll of Fireball' } as any)
    assert.ok(r.state.entities.foe.hp < 80, r.state.log.slice(-4).map((l: any) => l.text).join(' | '))
    assert.ok(!r.state.inventory.some((i: any) => i.name === 'Scroll of Fireball' && i.quantity > 0))
    assert.equal(r.state.entities[a.id].abilityUses?.fireball, undefined)
    assert.ok(r.state.log.some((l: any) => /crumbles to dust/.test(l.text)))
  } finally {
    Math.random = realRandom
  }
})

test('Champions: affixes toughen a foe; Vampiric heals off its hits, Blazing sets heroes burning, Regenerating regrows', async () => {
  const { createEnemy, makeChampion, monsterRegeneration } = await import('../shared/rules.js')
  const plain = createEnemy('gnoll_hunter' as any, 'g1', undefined, 0, 0, 2)
  const champ = makeChampion(createEnemy('gnoll_hunter' as any, 'g2', undefined, 0, 0, 2), 'vampiric')
  assert.match(champ.name, /^Vampiric /)
  assert.ok(champ.maxHp > plain.maxHp)
  makeChampion(champ, 'swift') // safe twice
  assert.equal(champ.champion, 'vampiric')
  const regen = makeChampion(createEnemy('gnoll_hunter' as any, 'g3', undefined, 0, 0, 2), 'regenerating')
  assert.ok(monsterRegeneration(regen)!.amount >= 2)
  const ward = makeChampion(createEnemy('gnoll_hunter' as any, 'g4', undefined, 0, 0, 2), 'shielded')
  assert.ok((ward.tempHp || 0) > 0)

  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.95 // foes hit
    for (const affix of ['vampiric', 'fiery'] as const) {
      const s: any = createStarterGameState()
      s.scene.obstacles = []; s.scene.interactables = []; s.scene.surfaces = []
      const heroes = s.partyIds.map((id: string) => s.entities[id])
      for (const h of heroes) { h.race = 'human'; h.reactionsOff = ['opportunity_attack', 'shield_reaction', 'uncanny_dodge', 'hellish_rebuke'] }
      const a = heroes[0]
      const foe = makeChampion(createEnemy('gnoll_hunter' as any, 'foe', undefined, a.x + 1, a.z, 2), affix)
      foe.hp = Math.floor(foe.maxHp / 2)
      s.entities.foe = foe
      s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
      let st = s
      for (const id of s.partyIds) st = executeGameAction({ action: 'end_turn', state: st, actorId: id } as any).state
      if (affix === 'vampiric') assert.ok(st.log.some((l: any) => /drinks deep/.test(l.text)), st.log.slice(-6).map((l: any) => l.text).join(' | '))
      else assert.ok(heroes.some((h: any) => st.entities[h.id].conditions.some((c: any) => c.id === 'burning')), st.log.slice(-6).map((l: any) => l.text).join(' | '))
    }
  } finally {
    Math.random = realRandom
  }
})

test('Bestiary: defeating a foe records its kind once per kill, with notes', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { createEnemy } = await import('../shared/rules.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.95
    const s: any = createStarterGameState()
    s.scene.obstacles = []; s.scene.interactables = []; s.scene.surfaces = []
    const a = s.entities[s.leaderId]
    const foe = createEnemy('gnoll_hunter' as any, 'foe', undefined, a.x + 1, a.z, 1)
    foe.hp = 1
    s.entities.foe = foe
    s.combat = { active: true, round: 1, turnIndex: 0, order: [...s.partyIds, 'foe'], combatantResources: {} }
    const r = executeGameAction({ action: 'attack', state: s, actorId: a.id, targetId: 'foe' } as any)
    assert.ok(r.state.entities.foe.hp <= 0)
    const entry = r.state.bestiary?.gnoll_hunter
    assert.ok(entry, JSON.stringify(r.state.bestiary))
    assert.equal(entry.defeated, 1)
    assert.ok(entry.notes.length > 0)
  } finally {
    Math.random = realRandom
  }
})

// Hero creation: chosen traits land on the hero, but only ones the race and class allow, at most two.
test('a new hero keeps only allowed traits', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const s: any = createStarterGameState({ character: { name: 'Vex', archetype: 'warlock', race: 'dwarf', traits: ['pact_vitality', 'shield_bastion', 'stone_sentinel', 'alert_scout'] } as any })
  const hero = s.entities[s.leaderId]
  assert.ok(hero.passives.includes('Pact Vitality'), JSON.stringify(hero.passives))
  assert.ok(hero.passives.includes('Stone Sentinel'))
  assert.ok(!hero.passives.includes('Shield Bastion'))
  assert.ok(!hero.passives.includes('Alert Scout'), 'only two traits')
})

// BG3-style: shoot the chain of a hanging chandelier and it crashes onto whoever stands beneath.
test('shooting a hanging chandelier drops it on foes below', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const { createEnemy } = await import('../shared/rules.js')
  const realRandom = Math.random
  try {
    Math.random = () => 0.5
    const s: any = createStarterGameState({ character: { name: 'R', archetype: 'ranger', race: 'human' } as any })
    s.scene.obstacles = []; s.scene.surfaces = []
    const a = s.entities[s.leaderId]
    s.scene.interactables = [{ id: 'ch', type: 'hanging_chandelier', x: a.x + 4, z: a.z, name: 'Chandelier', state: 'lit', blocksMovement: false }]
    s.entities.foe = createEnemy('gnoll_hunter' as any, 'foe', undefined, a.x + 4, a.z + 1, 1)
    const before = s.entities.foe.hp
    const r = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'pinning_shot', targetX: a.x + 4, targetZ: a.z } as any)
    assert.equal(r.state.scene.interactables[0].state, 'used')
    assert.ok(r.state.entities.foe.hp < before, 'the foe below is crushed')
  } finally {
    Math.random = realRandom
  }
})

// Searching a body pays out once, then the corpse is marked searched.
test('searching a corpse gives coins once', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  s.scene.obstacles = []; s.scene.surfaces = []
  const a = s.entities[s.leaderId]
  s.scene.interactables = [{ id: 'body', type: 'corpse', x: a.x + 1, z: a.z, name: 'Fallen Courier', state: '', lootGold: 7 }]
  const gold0 = s.gold
  const r = executeGameAction({ action: 'interact', state: s, actorId: a.id, interactableId: 'body' } as any)
  assert.equal(r.state.gold, gold0 + 7)
  assert.equal(r.state.scene.interactables[0].state, 'used')
  const r2 = executeGameAction({ action: 'interact', state: r.state, actorId: a.id, interactableId: 'body' } as any)
  assert.equal(r2.state.gold, gold0 + 7)
})

// Guidance cantrip: +1d4 on the next ability check, then spent.
test('Guidance adds 1d4 to the next check and is used up', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState({ character: { name: 'W', archetype: 'warden', race: 'human' } as any })
  s.scene.obstacles = []; s.scene.surfaces = []
  const a = s.entities[s.leaderId]
  assert.ok(a.abilities.includes('guidance'))
  const r = executeGameAction({ action: 'ability', state: s, actorId: a.id, abilityId: 'guidance', targetId: a.id } as any)
  assert.ok(r.state.entities[a.id].conditions.some((c: any) => c.id === 'guided'), 'guided after casting')
  const r2 = executeGameAction({ action: 'skill_check', state: r.state, actorId: a.id, skill: 'persuasion', rollDc: 10 } as any)
  const roll = r2.events?.rolls?.[0] ?? (r2 as any).rolls?.[0]
  assert.ok(String(roll?.label || '').includes('Guidance'), JSON.stringify(roll))
  assert.ok(!r2.state.entities[a.id].conditions.some((c: any) => c.id === 'guided'), 'spent')
})

// Speak with Dead: a Warden questions a body once; the DM voices it.
test('Speak with Dead asks the DM to voice the body, once', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState({ character: { name: 'W', archetype: 'warden', race: 'human' } as any })
  s.scene.obstacles = []; s.scene.surfaces = []
  const a = s.entities[s.leaderId]
  s.scene.interactables = [{ id: 'body', type: 'corpse', x: a.x + 1, z: a.z, name: 'Ambushed Courier', description: 'torn livery' }]
  const r = executeGameAction({ action: 'interact', state: s, actorId: a.id, interactableId: 'body', interactMode: 'speak_with_dead' } as any)
  assert.ok(r.needsDmFollowUp)
  assert.match(String(r.dmFollowUpPrompt), /SPEAK WITH DEAD/)
  const r2 = executeGameAction({ action: 'interact', state: r.state, actorId: a.id, interactableId: 'body', interactMode: 'speak_with_dead' } as any)
  assert.ok(!r2.needsDmFollowUp, 'the dead speak only once')
})

// Companions carry a personal quest; finishing it raises their approval.
test('companions get a personal quest, and finishing it raises approval', async () => {
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState()
  s.scene.obstacles = []
  const a = s.entities[s.leaderId]
  const r = executeGameAction({ action: 'move', state: s, actorId: a.id, targetX: a.x, targetZ: a.z } as any)
  const compId = r.state.partyIds.find((id: string) => id !== r.state.leaderId)
  const q = r.state.quests.find((x: any) => x.companionId === compId)
  assert.ok(q, JSON.stringify(r.state.quests.map((x: any) => x.title)))
  assert.equal(q.category, 'companion')
  assert.ok(!r.state.quests.some((x: any) => x.companionId === r.state.leaderId), 'not for the player hero')
  const before = r.state.companionApproval?.[compId]?.score ?? 0
  applyEffect(r.state, { type: 'quest', quest: { title: q.title, status: 'done', note: 'Settled.' } } as any)
  const after = r.state.companionApproval?.[compId]?.score ?? 0
  assert.ok(after > before, `approval ${before} -> ${after}`)
})

// Sleep: foes that fail fall asleep, bosses shrug it off, and damage wakes a sleeper.
test('Sleep puts foes to sleep until hurt; bosses are immune', async () => {
  const { createStarterGameState, applyEffect } = await import('../shared/state.js')
  const { createEnemy, makeCondition } = await import('../shared/rules.js')
  const { executeGameAction } = await import('../server/gameEngine.js')
  const s: any = createStarterGameState({ character: { name: 'A', archetype: 'arcanist', race: 'human' } as any })
  s.scene.obstacles = []; s.scene.surfaces = []
  const a = s.entities[s.leaderId]
  assert.ok(a.abilities.includes('sleep'))
  const foe: any = createEnemy('gnarlkin_raider', 'f1', 'Raider', a.x + 3, a.z, 1)
  foe.attributes.resilience = 1
  s.entities.f1 = foe
  let slept = false
  for (let i = 0; i < 12 && !slept; i++) {
    const st = JSON.parse(JSON.stringify(s))
    const r = executeGameAction({ action: 'ability', state: st, actorId: a.id, abilityId: 'sleep', targetId: 'f1', x: foe.x, z: foe.z } as any)
    slept = r.state.entities.f1.conditions.some((c: any) => c.id === 'asleep')
  }
  assert.ok(slept, 'a weak-willed foe falls asleep')
  applyEffect(s, { type: 'condition', targetId: 'f1', condition: makeCondition('asleep', 2) } as any)
  applyEffect(s, { type: 'damage', targetId: 'f1', amount: 1, damageType: 'fire' } as any)
  assert.ok(!s.entities.f1.conditions.some((c: any) => c.id === 'asleep'), 'damage wakes it')
  foe.isBoss = true
  applyEffect(s, { type: 'condition', targetId: 'f1', condition: makeCondition('asleep', 2) } as any)
  assert.ok(!s.entities.f1.conditions.some((c: any) => c.id === 'asleep'), 'bosses are immune')
})

// World clock: travel costs an hour, a short rest an hour, a long rest wakes the party next morning.
test('World clock moves with travel and rests', async () => {
  const { createStarterGameState, advanceClock, sleepUntilMorning, timeOfDay, enterScene } = await import('../shared/state.js')
  const s: any = createStarterGameState({ character: { name: 'A', archetype: 'vanguard', race: 'human' } as any })
  const d0 = s.day ?? 1, h0 = s.hour ?? 9
  enterScene(s, { ...s.scene, id: 'elsewhere', name: 'Elsewhere' })
  assert.equal(s.hour, h0 + 1)
  advanceClock(s, 20)
  assert.equal(s.day, d0 + 1)
  sleepUntilMorning(s)
  assert.equal(s.day, d0 + 2); assert.equal(s.hour, 8)
  assert.equal(timeOfDay(23), 'night'); assert.equal(timeOfDay(18), 'dusk'); assert.equal(timeOfDay(8), 'morning')
})

// Night outdoors is dim (shorter sight for sentries); dungeons stay dark whatever the hour.
test('Outdoor light follows the clock', async () => {
  const { createStarterGameState } = await import('../shared/state.js')
  const { annotateLight, baseLight, DIM, BRIGHT, DARK } = await import('../shared/light.js')
  const s: any = createStarterGameState({ character: { name: 'A', archetype: 'vanguard', race: 'human' } as any })
  s.scene.theme = 'forest'; s.scene.isCamp = false; s.scene.ambient = undefined
  s.hour = 23; annotateLight(s)
  assert.equal(baseLight(s.scene), DIM)
  s.hour = 12; annotateLight(s)
  assert.equal(baseLight(s.scene), BRIGHT)
  s.scene.theme = 'crypt'; s.hour = 12; annotateLight(s)
  assert.equal(baseLight(s.scene), DARK)
})

test('early bosses have less endurance against a small party only', async () => {
  const { createStarterGameState, enterScene } = await import('../shared/state.js')
  const { createEnemy, applyDifficulty, createPartyMember } = await import('../shared/rules.js')
  for (const [size, level, factor] of [[2, 1, 0.8], [3, 1, 1], [2, 5, 1]]) {
    const s = createStarterGameState()
    while (s.partyIds.length < size) {
      const id = 'extra' + s.partyIds.length
      s.entities[id] = createPartyMember('warden', 'Warden', id)
      s.partyIds.push(id)
    }
    for (const id of s.partyIds) s.entities[id].level = level
    const scene = structuredClone(s.scene)
    scene.id = 'early-boss'
    scene.name = 'The Rime Throne'
    scene.enemies = [{ ...scene.enemies[0], id: 'drake', template: 'rime_colossus' }]
    enterScene(s, scene)
    const baseline = applyDifficulty(createEnemy('rime_colossus', 'drake', undefined, 0, 0, level), s.difficulty)
    assert.equal(s.entities.drake.maxHp, Math.round(baseline.maxHp * factor))
    assert.equal(s.entities.drake.hp, s.entities.drake.maxHp)
    assert.equal(s.entities.drake.defense, baseline.defense)
  }
})

test('early small parties get shorter group fights except against boss escorts', async () => {
  const { createStarterGameState, enterScene } = await import('../shared/state.js')
  const { createEnemy, applyDifficulty, createPartyMember } = await import('../shared/rules.js')
  for (const [size, level, count, boss, factor] of [
    [2, 3, 3, false, 0.8], [3, 3, 3, false, 1], [2, 5, 3, false, 1],
    [2, 3, 1, false, 1], [2, 3, 2, false, 0.8], [2, 3, 3, true, 1],
  ] as const) {
    const s = createStarterGameState()
    while (s.partyIds.length < size) {
      const id = 'extra' + s.partyIds.length
      s.entities[id] = createPartyMember('warden', 'Warden', id)
      s.partyIds.push(id)
    }
    for (const id of s.partyIds) s.entities[id].level = level
    const scene = structuredClone(s.scene!)
    // The id "d" would guarantee a champion in a non-boss band.
    scene.name = 'Watchtower'
    scene.id = boss ? 'd' : 'a'
    const base = scene.enemies[0]
    scene.enemies = Array.from({ length: count }, (_, i) => ({ ...base, id: 'guard' + i, x: 3 + i }))
    if (boss) scene.enemies.push({ ...base, id: 'boss', template: 'rime_colossus', x: 6 })
    enterScene(s, scene)
    const baseline = applyDifficulty(createEnemy(base.template, 'guard0', undefined, 0, 0, level), s.difficulty)
    for (let i = 0; i < count; i++) {
      const foe = s.entities['guard' + i]
      assert.ok(!foe.champion)
      assert.equal(foe.maxHp, Math.round(baseline.maxHp * factor))
      assert.equal(foe.hp, foe.maxHp)
    }
  }
})
