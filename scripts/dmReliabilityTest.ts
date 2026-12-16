// DM reliability: busy Gemini errors are recognised as worth retrying; bad keys are not.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { geminiErrorStatus, isTransientGeminiStatus } from '../server/ai/gemini.js'

test('reads the status of Gemini failures', () => {
  assert.equal(geminiErrorStatus({ message: '{"error":{"code":503,"message":"high demand","status":"UNAVAILABLE"}}' }), 503)
  assert.equal(geminiErrorStatus({ status: 429 }), 429)
  assert.equal(geminiErrorStatus({ name: 'TimeoutError', message: 'aborted' }), 408)
  assert.equal(geminiErrorStatus({ message: 'something odd' }), 0)
})

test('busy, quota and timeouts are transient; retired models and bad keys are not', () => {
  for (const s of [408, 429, 500, 502, 503, 504]) assert.ok(isTransientGeminiStatus(s), String(s))
  for (const s of [400, 401, 403, 404, 0]) assert.ok(!isTransientGeminiStatus(s), String(s))
})
