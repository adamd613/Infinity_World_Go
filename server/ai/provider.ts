import { askClaudeDM } from './claude.js'
import type { AIProviderId, DMRequest, DMResponse } from '../../shared/types.js'
import { askGeminiDM, isGeminiAvailable } from './gemini.js'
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
  const order: AIProviderId[] = chosen ? [chosen] : [getDefaultProvider(), 'gemini', 'openai', 'claude']
  let failed = false
  for (const provider of new Set(order)) {
    const key = keys[provider]
    if (!key) continue
    try {
      if (provider === 'claude') return await askClaudeDM(req, key)
      const opts = {model:provider === 'gemini' ? userKeys?.geminiModel : userKeys?.openaiModel,
        temperature:userKeys?.temperature, maxTokens:userKeys?.maxTokens}
      if (provider === 'openai') return await askOpenAIDM(req, key, opts)
      if (provider === 'gemini') return await askGeminiDM(req, key, opts, hooks)
    } catch {
      failed = true
    }
  }
  return {
    provider: chosen || getDefaultProvider(), effects: [], rolls: [],
    error: failed ? 'DM_UNAVAILABLE' : 'AI_KEY_REQUIRED',
    narration: failed ? 'The selected DM could not respond. Check the API key and provider credits, then retry.'
      : 'Open Settings and enter an API key for the selected Dungeon Master.',
  }
}
