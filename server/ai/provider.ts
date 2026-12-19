import { askClaudeDM } from './claude.js'
import { dmTurnTier, geminiTierCandidates, openaiTierModel } from '../../shared/modelTiers.js'
import { logDMFailure } from '../dmFailureLog.js'
import type { AIProviderId, DMRequest, DMResponse } from '../../shared/types.js'
import { askGeminiDM, isGeminiAvailable, geminiErrorStatus } from './gemini.js'
import { askOpenAIDM, isOpenAIAvailable } from './openai.js'

export function getAvailableProviders(): Record<AIProviderId, boolean> {
  return {
    gemini: isGeminiAvailable(),
    openai: isOpenAIAvailable(),
    claude: !!process.env.ANTHROPIC_API_KEY,
  }
}

export function getDefaultProvider(): AIProviderId {
  const preferred = (process.env.DEFAULT_PROVIDER || 'gemini').toLowerCase() as AIProviderId
  const available = getAvailableProviders()
  if (available[preferred]) return preferred
  if (available.gemini) return 'gemini'
  if (available.openai) return 'openai'
  if (available.claude) return 'claude'
  return 'gemini'
}

export async function askDM(
  req: DMRequest,
  userKeys?: {
    geminiKey?: string
    openaiKey?: string
    claudeKey?: string
    provider?: AIProviderId
    geminiModel?: string
    openaiModel?: string
    claudeModel?: string
    /** Try the other providers (with keys) when the chosen one fails. */
    failover?: boolean
    maxTokens?: number
    temperature?: number
  },
  hooks?: import('./gemini.js').DMStreamHooks,
): Promise<DMResponse> {
  const keys = {
    gemini: userKeys?.geminiKey || process.env.GEMINI_API_KEY,
    openai: userKeys?.openaiKey || process.env.OPENAI_API_KEY,
    claude: userKeys?.claudeKey || process.env.ANTHROPIC_API_KEY,
  }
  const chosen = userKeys?.provider || req.provider
  const order: AIProviderId[] = chosen && !userKeys?.failover ? [chosen] : [chosen || getDefaultProvider(), 'gemini', 'openai', 'claude']
  let failed = false
  let busy = true
  let rateLimited = false
  for (const provider of new Set(order)) {
    const key = keys[provider]
    if (!key) continue
    try {
      const tier = dmTurnTier(req)
      if (provider === 'claude') return await askClaudeDM(req, key, tier, {model: userKeys?.claudeModel, temperature: userKeys?.temperature})
      const opts = {model:provider === 'gemini' ? userKeys?.geminiModel : openaiTierModel(tier, userKeys?.openaiModel),
        candidates: provider === 'gemini' ? geminiTierCandidates(tier, userKeys?.geminiModel) : undefined,
        temperature:userKeys?.temperature, maxTokens:userKeys?.maxTokens}
      if (provider === 'openai') return await askOpenAIDM(req, key, opts)
      if (provider === 'gemini') return await askGeminiDM(req, key, opts, hooks)
    } catch (err: any) {
      failed = true
      const status = provider === 'gemini' ? geminiErrorStatus(err) : Number(err?.status)
      if (status === 429) rateLimited = true
      else if (!err?.transient) busy = false
      if (provider !== 'gemini') logDMFailure({ provider, status: Number(err?.status) || 0 })
    }
  }
  return {
    provider: chosen || getDefaultProvider(), effects: [], rolls: [],
    error: !failed ? 'AI_KEY_REQUIRED' : busy ? 'DM_BUSY' : 'DM_UNAVAILABLE',
    narration: !failed
      ? 'Open Settings and enter an API key for the selected Dungeon Master.'
      : busy && rateLimited
        ? 'The DM provider hit a rate or quota limit (429). Your action is safe. Wait and retry, or check your provider quota.'
      : busy
        ? "The Dungeon Master's servers are busy right now. Nothing happened yet, so your action is safe. Try again in a moment."
        : 'The selected DM could not respond. Check the API key and provider credits, then retry.',
  }
}
