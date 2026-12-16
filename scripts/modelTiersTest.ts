// Model tiers: which turns go to the fast, standard and strongest models.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { claudeTierModel, dmTurnTier, geminiTierCandidates, markModelOutOfQuota, openaiTierModel, resetModelCooldowns } from '../shared/modelTiers.js'

const calm = { combat: { active: false } }
const fight = { combat: { active: true } }

test('chatter is fast, travel is deep, combat and actions are standard', () => {
  assert.equal(dmTurnTier({ kind: 'chat', message: 'I hum a marching song.', state: calm }), 'fast')
  assert.equal(dmTurnTier({ kind: 'chat', message: 'I taunt the skeleton.', state: fight }), 'standard')
  assert.equal(dmTurnTier({ kind: 'action', message: 'I set out for the Drowned Bell. A chapel under the sea.', state: calm }), 'deep')
  assert.equal(dmTurnTier({ kind: 'action', message: 'I journey to an uncharted realm: a city of glass', state: calm }), 'deep')
  assert.equal(dmTurnTier({ kind: 'action', message: 'I attack the ghoul.', state: fight }), 'standard')
  assert.equal(dmTurnTier({ kind: 'system', message: 'Resolve the check.', state: calm }), 'standard')
})

test('each provider gets a model per tier, and IW_MODEL_TIERS=off turns tiers off', () => {
  resetModelCooldowns()
  assert.match(geminiTierCandidates('fast')[0], /lite/)
  assert.match(geminiTierCandidates('deep')[0], /pro/)
  assert.equal(geminiTierCandidates('standard', 'gemini-3.8-flash')[0], 'gemini-3.8-flash')
  assert.ok(geminiTierCandidates('deep').includes('gemini-3.8-flash'), 'deep falls back to the standard models')
  assert.match(claudeTierModel('fast'), /haiku/)
  assert.match(claudeTierModel('deep'), /opus/)
  assert.equal(openaiTierModel('standard', 'gpt-custom'), 'gpt-custom')
  process.env.IW_MODEL_TIERS = 'off'
  try {
    assert.equal(dmTurnTier({ kind: 'chat', state: calm }), 'standard')
    assert.deepEqual(geminiTierCandidates('deep'), geminiTierCandidates('standard'))
    assert.match(claudeTierModel('deep'), /sonnet/)
  } finally {
    delete process.env.IW_MODEL_TIERS
  }
})

test('a model that ran out of quota is skipped for a while', () => {
  resetModelCooldowns()
  const top = geminiTierCandidates('deep')[0]
  markModelOutOfQuota(top)
  assert.notEqual(geminiTierCandidates('deep')[0], top)
  markModelOutOfQuota(top, Date.now() - 3 * 60 * 1000)
  assert.equal(geminiTierCandidates('deep')[0], top)
  resetModelCooldowns()
})
