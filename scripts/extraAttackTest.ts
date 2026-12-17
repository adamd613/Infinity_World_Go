// Extra Attack: a level 5 martial hero follows a weapon attack with a second one.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES } from '../shared/rules.js'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'

function setup(archetype: string, level: number): any {
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  hero.archetype = archetype
  hero.level = level
  hero.abilities = ['cleaving_strike', 'dash']
  s.entities.foe = { id: 'foe', name: 'Ogre', faction: 'enemy', disposition: 'hostile', hp: 500, maxHp: 500, defense: 1, x: hero.x + 1, z: hero.z, conditions: [], abilities: ['basic_attack'], attributes: {} }
  s.combat = { active: true, round: 1, turnIndex: 0, order: [hero.id, ...s.partyIds.slice(1), 'foe'], combatantResources: {} }
  return s
}
const swing = (s: any) => executeGameAction({ action: 'ability', state: s, actorId: s.partyIds[0], abilityId: 'cleaving_strike', targetId: 'foe' } as any)

test('wardens, rangers and monks get Extra Attack too', () => {
  for (const arch of ['warden', 'ranger', 'monk']) {
    const one = swing(setup(arch, 5))
    assert.ok(one.systemMessages.some((m: string) => /Extra Attack/.test(m)), arch)
  }
})

test('a level 5 vanguard swings twice, then is done', () => {
  assert.ok(ABILITIES.cleaving_strike && !ABILITIES.cleaving_strike.uses)
  const s = setup('vanguard', 5)
  const one = swing(s)
  assert.ok(one.systemMessages.some((m: string) => /Extra Attack/.test(m)), one.systemMessages.join(' | '))
  const two = swing(one.state)
  assert.ok(two.state.entities.foe.hp < one.state.entities.foe.hp || two.combatLines.some((l: string) => /miss/i.test(l)), two.systemMessages.join(' | '))
  assert.ok(!two.systemMessages.some((m: string) => /already spent/.test(m)))
  const three = swing(two.state)
  assert.ok(three.systemMessages.some((m: string) => /already spent/.test(m)), three.systemMessages.join(' | '))
})

test('below level 5, or an arcanist, gets one swing', () => {
  for (const [arch, lvl] of [['vanguard', 4], ['arcanist', 6]] as const) {
    const one = swing(setup(arch, lvl))
    const two = swing(one.state)
    assert.ok(two.systemMessages.some((m: string) => /already spent/.test(m)), `${arch} ${lvl}: ${two.systemMessages.join(' | ')}`)
  }
})

test('cantrips grow at levels 5 and 11; big spells and weapons do not', async () => {
  const { scaleCantrip } = await import('../shared/rules.js')
  const mage = (level: number): any => ({ faction: 'party', level })
  assert.equal(scaleCantrip(mage(1), ABILITIES.ember_bolt).dice, '1d10')
  assert.equal(scaleCantrip(mage(5), ABILITIES.ember_bolt).dice, '2d10')
  assert.equal(scaleCantrip(mage(11), ABILITIES.eldritch_blast).dice, '3d10')
  assert.equal(scaleCantrip(mage(11), ABILITIES.hurl_through_hell).dice, ABILITIES.hurl_through_hell.dice)
  assert.equal(scaleCantrip(mage(11), ABILITIES.cleaving_strike).dice, ABILITIES.cleaving_strike.dice)
})

test('Action Surge gives a level 2 vanguard a second Action, once per short rest', () => {
  const s = setup('vanguard', 2)
  s.entities[s.partyIds[0]].abilities.push('action_surge')
  const one = swing(s)
  const surge = executeGameAction({ action: 'ability', state: one.state, actorId: s.partyIds[0], abilityId: 'action_surge', targetId: s.partyIds[0] } as any)
  assert.ok(surge.systemMessages.some((m: string) => /Action Surge/.test(m)), surge.systemMessages.join(' | '))
  const two = swing(surge.state)
  assert.ok(!two.systemMessages.some((m: string) => /already spent/.test(m)), two.systemMessages.join(' | '))
  const again = executeGameAction({ action: 'ability', state: two.state, actorId: s.partyIds[0], abilityId: 'action_surge', targetId: s.partyIds[0] } as any)
  assert.ok(again.systemMessages.some((m: string) => /no uses/.test(m)), again.systemMessages.join(' | '))
})

test('a blade in each hand grants an Off-Hand Strike; a shield does not', async () => {
  const { syncWeaponAction } = await import('../shared/rules.js')
  const hero: any = { faction: 'party', abilities: ['dash'], equipment: { mainHand: { name: 'Longsword', kind: 'weapon' }, offHand: { name: 'Parrying Stiletto', kind: 'weapon' } } }
  syncWeaponAction(hero)
  assert.ok(hero.abilities.includes('offhand_strike'))
  hero.equipment.offHand = { name: 'Oak Round Shield', kind: 'armor' }
  syncWeaponAction(hero)
  assert.ok(!hero.abilities.includes('offhand_strike'))
  const s = setup('shadowblade', 3)
  const h = s.entities[s.partyIds[0]]
  h.equipment = { mainHand: { name: 'Dagger', kind: 'weapon' }, offHand: { name: 'Dagger', kind: 'weapon' } }
  syncWeaponAction(h)
  const one = swing(s)
  const jab = executeGameAction({ action: 'ability', state: one.state, actorId: h.id, abilityId: 'offhand_strike', targetId: 'foe' } as any)
  assert.ok(!jab.systemMessages.some((m: string) => /already spent/.test(m)), jab.systemMessages.join(' | '))
  assert.ok(jab.combatLines.some((l: string) => /Off-Hand/i.test(l)), jab.combatLines.join(' | '))
})
