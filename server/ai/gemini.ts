import { GoogleGenAI } from '@google/genai'
import type { DMRequest, DMResponse } from '../../shared/types.js'
import { DM_SYSTEM_PROMPT, buildStateContext } from '../../shared/aiPrompts.js'
import {
  GEMINI_CANDIDATE_MODELS,
  geminiThinkingConfig,
  getGeminiModelCandidates,
  GEMINI_TOOLS_CONFIG,
  processGeminiFunctionCalls,
  extractJsonAndSanitizeNarration,
  buildDMUserPrompt,
  buildFollowUpPrompt,
  buildNarrativeFallback,
  reconcileCombatEffects,
} from '../../shared/aiGeminiShared.js'
import { createStarterGameState } from '../../shared/state.js'

export { getGeminiModelCandidates }

export function isGeminiAvailable(): boolean {
  return !!process.env.GEMINI_API_KEY
}

/** Callbacks for streaming the narration while the model writes it. */
export interface DMStreamHooks {
  onText: (delta: string) => void
  /** The text streamed so far is void (model retry, or a second call writes the narration). */
  onReset: () => void
}

/** generateContent, or generateContentStream when hooks are given; returns { text, functionCalls }. */
async function generate(ai: GoogleGenAI, params: any, hooks?: DMStreamHooks): Promise<{ text: string; functionCalls: any[] }> {
  if (!hooks) {
    const r: any = await ai.models.generateContent(params)
    return { text: r?.text || '', functionCalls: r?.functionCalls || [] }
  }
  hooks.onReset()
  const stream = await ai.models.generateContentStream(params)
  let text = ''
  const functionCalls: any[] = []
  for await (const chunk of stream as any) {
    const parts: any[] = chunk?.candidates?.[0]?.content?.parts || []
    for (const p of parts) {
      if (typeof p.text === 'string' && !p.thought) {
        text += p.text
        hooks.onText(p.text)
      }
      if (p.functionCall) functionCalls.push(p.functionCall)
    }
  }
  return { text, functionCalls }
}

export async function askGeminiDM(
  req: DMRequest,
  overrideApiKey?: string,
  options?: { model?: string; maxTokens?: number; temperature?: number },
  hooks?: DMStreamHooks,
): Promise<DMResponse> {
  const apiKey = overrideApiKey || process.env.GEMINI_API_KEY
  if (!apiKey) {
    throw new Error('GEMINI_API_KEY is not set')
  }
  const ai = new GoogleGenAI({ apiKey })
  if (!req.state) {
    req.state = createStarterGameState()
  }

  const candidateModels = getGeminiModelCandidates(options?.model)
  const stateContext = buildStateContext(req.state, req.actorId)
  const systemInstruction = `${DM_SYSTEM_PROMPT}\n\n${stateContext}`
  const userPrompt = buildDMUserPrompt(req)

  let response: any = null
  let lastError: any = null
  let successfulModel = candidateModels[0]

  for (const modelName of candidateModels) {
    try {
      response = await generate(ai, {
        model: modelName,
        contents: userPrompt,
        config: {
          systemInstruction,
          tools: GEMINI_TOOLS_CONFIG,
          maxOutputTokens: Math.max(options?.maxTokens || 2048, 2048),
          temperature: options?.temperature !== undefined ? options.temperature : 0.7,
          ...geminiThinkingConfig(modelName),
          abortSignal: AbortSignal.timeout(22000),
        },
      }, hooks)
      if (response) {
        successfulModel = modelName
        break
      }
    } catch (mErr: any) {
      lastError = mErr
      console.warn('Infinity World request failed or was interrupted.')
    }
  }

  if (!response) {
    throw lastError || new Error('All Gemini candidate models failed to generate content')
  }

  const rawFirstText = response.text || ''
  const sanitizedFirst = extractJsonAndSanitizeNarration(rawFirstText)
  let narration = sanitizedFirst.cleanText
  const functionCalls = [...(response.functionCalls || []), ...sanitizedFirst.extractedCalls]
  const deferReconcile = !narration && functionCalls.length > 0
  const { effects, rolls, extraNarration, combatReason } = processGeminiFunctionCalls(functionCalls, req, narration, {
    deferEmptyCombatReconcile: deferReconcile,
  })
  if (extraNarration) {
    narration += extraNarration
  }

  // Multi-turn tool execution follow-up:
  // When Gemini calls function tools, it emits functionCalls without narrative text.
  // We feed the executed tool results & rolls to Gemini to generate the full narrative & NPC dialogue.
  if (!narration && functionCalls.length > 0) {
    try {
      const followUpPrompt = buildFollowUpPrompt(systemInstruction, req, functionCalls, rolls, effects)
      const followUp = await generate(ai, {
        model: successfulModel,
        contents: followUpPrompt,
        config: {
          maxOutputTokens: Math.max(options?.maxTokens || 900, 900),
          temperature: options?.temperature !== undefined ? options.temperature : 0.7,
          ...geminiThinkingConfig(successfulModel),
          abortSignal: AbortSignal.timeout(15000),
        },
      }, hooks)
      if (followUp?.text) {
        const sanitizedFollowUp = extractJsonAndSanitizeNarration(followUp.text)
        narration = sanitizedFollowUp.cleanText
        const extra = processGeminiFunctionCalls(sanitizedFollowUp.extractedCalls, req, narration, {
          disableTravelFallback: true,
        })
        for (const fx of extra.effects) {
          if (fx.type === 'award_xp' && effects.some((e) => e.type === 'award_xp')) continue
          if (fx.type === 'new_scene' && effects.some((e) => e.type === 'new_scene')) continue
          if (fx.type === 'recruit_npc' && effects.some((e) => e.type === 'recruit_npc')) continue
          if (fx.type === 'start_combat' && effects.some((e) => e.type === 'start_combat')) continue
          if (fx.type === 'dismiss_companion' && effects.some((e) => e.type === 'dismiss_companion' && e.targetId === fx.targetId)) continue
          effects.push(fx)
        }
        rolls.push(...extra.rolls)
        if (extra.extraNarration) narration += extra.extraNarration
      }
    } catch (fErr: any) {
      console.warn('Infinity World request failed or was interrupted.')
    }
  }

  reconcileCombatEffects(effects, req, narration, combatReason)

  // Fallback narrative if both attempts generated no text
  if (!narration) {
    narration = buildNarrativeFallback(req, effects, rolls)
  }

  return {
    narration,
    effects,
    rolls,
    provider: 'gemini',
  }
}
