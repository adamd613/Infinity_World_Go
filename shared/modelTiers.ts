// Model tiers: a fast model for chatter and flavor, the usual model for ordinary DM turns, and the
// strongest model for the calls that shape a campaign (World Bible, new scenes, premises).
// IW_MODEL_TIERS=off sends everything to the standard model. Per-provider env overrides:
// GEMINI_MODEL_FAST / GEMINI_MODEL_DEEP, ANTHROPIC_MODEL_FAST / ANTHROPIC_MODEL / ANTHROPIC_MODEL_DEEP,
// OPENAI_MODEL_FAST / OPENAI_MODEL / OPENAI_MODEL_DEEP.
import { getGeminiModelCandidates } from './aiGeminiShared.js'

export type ModelTier = 'fast' | 'standard' | 'deep'

const env = (name: string): string | undefined => {
  const v = typeof process !== 'undefined' ? process.env?.[name] : undefined
  return v && v.trim() ? v.trim() : undefined
}

export function tiersEnabled(): boolean {
  return (env('IW_MODEL_TIERS') || 'on').toLowerCase() !== 'off'
}

const TRAVEL_RE = /^\s*I (journey|set out|travel|head out|leave for|sail|ride) /i

/** Which tier a DM turn needs. Chatter outside combat is fast; travel to a new place builds a scene. */
export function dmTurnTier(req: { kind?: string; message?: string; state?: any }): ModelTier {
  if (!tiersEnabled()) return 'standard'
  const inCombat = !!req.state?.combat?.active
  if (req.kind === 'chat' && !inCombat) return 'fast'
  if (req.kind === 'start' || req.kind === 'travel' || (!inCombat && TRAVEL_RE.test(req.message || ''))) return 'deep'
  return 'standard'
}

// Models that just answered 429 (quota) are skipped for a while, so a tier whose top model is out of
// quota (a free key and a Pro model, say) doesn't pay for that refusal on every call.
const busyUntil = new Map<string, number>()
const BUSY_MS = 2 * 60 * 1000

export function markModelOutOfQuota(model: string, now = Date.now()): void {
  busyUntil.set(model, now + BUSY_MS)
}

/** Drops models that are cooling off after a quota refusal, but never returns an empty list. */
export function withoutCoolingModels(models: string[], now = Date.now()): string[] {
  const ok = models.filter((m) => (busyUntil.get(m) || 0) <= now)
  return ok.length ? ok : models.slice(-1)
}

export function resetModelCooldowns(): void {
  busyUntil.clear()
}

const GEMINI_FAST = ['gemini-3.5-flash-lite', 'gemini-flash-lite-latest']
const GEMINI_DEEP = ['gemini-pro-latest', 'gemini-3.1-pro-preview']

/** Gemini models to try, best first, for a tier. A model the player picked in Settings leads the standard tier. */
export function geminiTierCandidates(tier: ModelTier, playerModel?: string): string[] {
  const standard = getGeminiModelCandidates(playerModel)
  let list = standard
  if (tiersEnabled() && tier === 'fast') list = [...(env('GEMINI_MODEL_FAST') ? [env('GEMINI_MODEL_FAST')!] : GEMINI_FAST), ...standard]
  if (tiersEnabled() && tier === 'deep') list = [...(env('GEMINI_MODEL_DEEP') ? [env('GEMINI_MODEL_DEEP')!] : GEMINI_DEEP), ...standard]
  return withoutCoolingModels(Array.from(new Set(list)))
}

export function claudeTierModel(tier: ModelTier): string {
  const standard = env('ANTHROPIC_MODEL') || 'claude-sonnet-5-5'
  if (!tiersEnabled()) return standard
  if (tier === 'fast') return env('ANTHROPIC_MODEL_FAST') || 'claude-haiku-5-5'
  if (tier === 'deep') return env('ANTHROPIC_MODEL_DEEP') || 'claude-opus-5-5'
  return standard
}

export function openaiTierModel(tier: ModelTier, playerModel?: string): string {
  const standard = playerModel || env('OPENAI_MODEL') || 'gpt-5-mini'
  if (!tiersEnabled()) return standard
  if (tier === 'fast') return env('OPENAI_MODEL_FAST') || 'gpt-5-nano'
  if (tier === 'deep') return env('OPENAI_MODEL_DEEP') || 'gpt-5'
  return standard
}
