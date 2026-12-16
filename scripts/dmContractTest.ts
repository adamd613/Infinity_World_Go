// DM contract: the model says how hard something hits; the engine rolls the number.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { narrativeDice, processGeminiFunctionCalls, rollNarrativeAmount } from '../shared/aiGeminiShared.js'

test('severity bands scale with party level', () => {
  assert.equal(narrativeDice('damage', 'light', 1), '1d6')
  assert.equal(narrativeDice('damage', 'deadly', 1), '3d10')
  assert.equal(narrativeDice('damage', 'moderate', 6), '4d6')
  assert.equal(narrativeDice('heal', 'minor', 1), '1d4+1')
})

test('an invented huge number is snapped to a band and rolled within its dice', () => {
  const state: any = createStarterGameState()
  for (let i = 0; i < 50; i++) {
    const r = rollNarrativeAmount('damage', undefined, 999, state)
    assert.equal(r.band, 'deadly')
    assert.ok(r.total >= 3 && r.total <= 30, String(r.total))
  }
  assert.equal(rollNarrativeAmount('damage', undefined, 4, state).band, 'light')
})

test('deal_damage and heal_target produce engine-rolled effects and visible rolls', () => {
  const state: any = createStarterGameState()
  const foe: any = Object.values(state.entities).find((e: any) => e.faction === 'enemy')
  const out = processGeminiFunctionCalls([
    { name: 'deal_damage', args: { targetId: foe.id, severity: 'moderate', damageType: 'fire' } },
    { name: 'heal_target', args: { targetId: state.leaderId, strength: 'minor' } },
  ], { state, message: 'I hurl the lantern.', kind: 'action' } as any, 'The lantern bursts.')
  const dmg: any = out.effects.find((e) => e.type === 'damage')
  assert.ok(dmg.amount >= 2 && dmg.amount <= 12)
  assert.ok(out.rolls.some((r) => r.kind === 'damage' && /Fire damage \(moderate, 2d6\)/.test(r.label)))
  assert.ok(out.rolls.some((r) => r.kind === 'heal'))
})

test('gold and XP from the DM are capped by party level', () => {
  const state: any = createStarterGameState()
  const out = processGeminiFunctionCalls([
    { name: 'give_gold', args: { amount: 100000 } },
    { name: 'award_xp', args: { amount: 99999 } },
  ], { state, message: 'I open the chest.', kind: 'action' } as any, 'Gold spills out.')
  assert.equal((out.effects.find((e) => e.type === 'give_gold') as any).amount, 60)
  assert.equal((out.effects.find((e) => e.type === 'award_xp') as any).amount, 150)
})

