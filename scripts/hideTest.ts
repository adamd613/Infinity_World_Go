// Hiding in plain view of a watcher takes a Stealth check; heavy armor makes it harder.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { ABILITIES, resolveAbility, wearsHeavyArmor } from '../shared/rules.js'

const hero = (armor?: string): any => ({ id: 'h', name: 'Hero', faction: 'party', level: 1, hp: 10, maxHp: 10, x: 0, z: 0, conditions: [], attributes: { agility: 10 }, equipment: armor ? { armor: { name: armor } } : {} })
const owl: any = { id: 'o', name: 'Sentry', faction: 'enemy', hp: 10, maxHp: 10, x: 3, z: 0, conditions: [], attributes: { awareness: 30 } }
const hidden = (out: any) => out.effects.some((e: any) => e.type === 'condition' && e.condition.id === 'hidden')

test('unwatched, hiding just works', () => {
  assert.ok(hidden(resolveAbility(hero(), ABILITIES.hide, [hero()], { watchers: [] })))
})

test('a sharp-eyed watcher sees through an ordinary roll', () => {
  const out = resolveAbility(hero(), ABILITIES.hide, [hero()], { watchers: [owl], lightHere: 2, rng: () => 0.5 })
  assert.equal(hidden(out), false)
  assert.ok(out.rolls.some((r: any) => /Stealth/.test(r.label)))
  const lucky = resolveAbility(hero(), ABILITIES.hide, [hero()], { watchers: [{ ...owl, attributes: { awareness: 10 } }], lightHere: 2, rng: () => 0.9 })
  assert.equal(hidden(lucky), true)
})

test('heavy armor is noticed', () => {
  assert.equal(wearsHeavyArmor(hero('Dwarven Plate')), true)
  assert.equal(wearsHeavyArmor(hero('Leather Jerkin')), false)
  const out = resolveAbility(hero('Dwarven Plate'), ABILITIES.hide, [hero()], { watchers: [{ ...owl, attributes: { awareness: 10 } }], lightHere: 2 })
  assert.match(out.rolls[0].label, /heavy armor/)
})
