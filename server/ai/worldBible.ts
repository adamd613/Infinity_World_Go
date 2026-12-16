import { claudeJSON } from './claude.js'
import { geminiErrorStatus } from './gemini.js'
import { geminiTierCandidates, markModelOutOfQuota, openaiTierModel } from '../../shared/modelTiers.js'
import { logDMFailure } from '../dmFailureLog.js'
import { geminiThinkingConfig } from '../../shared/aiGeminiShared.js'
import { WORLD_BIBLE_SCHEMA, buildWorldBiblePrompt, sanitizeWorldBible, type WorldBible } from '../../shared/worldBible.js'

/**
 * Generates the hidden campaign canon from the player's root prompt.
 * Returns null on any failure; callers fall back to the keyword-seeded arc.
 */
export async function generateWorldBible(
  premise: string,
  title: string,
  hero: string,
  keys: { geminiKey?: string; openaiKey?: string; claudeKey?: string },
  geminiModel?: string,
): Promise<WorldBible | null> {
  const prompt = buildWorldBiblePrompt(premise || 'A frontier adventure', title, hero)
  let raw: unknown = null
  try {
    if (keys.claudeKey) {
      raw = await claudeJSON(keys.claudeKey, prompt)
    } else if (keys.geminiKey) {
      const { GoogleGenAI } = await import('@google/genai')
      const ai = new GoogleGenAI({ apiKey: keys.geminiKey })
      for (const model of geminiTierCandidates('deep', geminiModel)) {
        for (let attempt = 0; attempt < 2 && !raw; attempt++) try {
          const resp = await ai.models.generateContent({
            model,
            contents: prompt,
            config: {
              responseMimeType: 'application/json',
              responseSchema: WORLD_BIBLE_SCHEMA as any,
              maxOutputTokens: 3000,
              temperature: 0.95,
              ...geminiThinkingConfig(model),
              abortSignal: AbortSignal.timeout(35000),
            },
          })
          if (resp?.text) {
            raw = JSON.parse(resp.text)
            if (!sanitizeWorldBible(raw, title)) {
              raw = null
              logDMFailure({ provider: 'gemini', model, attempt, note: 'world bible: unusable JSON' })
            }
          }
        } catch (err) {
          const status = geminiErrorStatus(err)
          logDMFailure({ provider: 'gemini', model, status, attempt, note: 'world bible' })
          if (status === 429) markModelOutOfQuota(model)
          // Servers busy: one short retry on this model; anything else, try the next model.
          if (status >= 500 && status !== 501 && attempt === 0) await new Promise((r) => setTimeout(r, 1500))
          else break
        }
        if (raw) break
      }
    } else if (keys.openaiKey) {
      const { OpenAI } = await import('openai')
      const openai = new OpenAI({ apiKey: keys.openaiKey })
      const comp = await openai.chat.completions.create({
        model: openaiTierModel('deep'),
        messages: [{ role: 'user', content: `${prompt}\n\nReturn one JSON object with exactly these keys: title, tone, pillars, antagonist {name, goal, method, secret}, factions [{name, goal, stance}], locations [{name, hook}], npcs [{name, role, secret}], mysteries, acts [{act, title, summary}], twist.` }],
        response_format: { type: 'json_object' },
      })
      const content = comp.choices[0]?.message?.content
      if (content) raw = JSON.parse(content)
    }
  } catch {
    return null
  }
  return sanitizeWorldBible(raw, title)
}

/** A few lines of canon for the opening-scene prompt, so the first scene belongs to the campaign. */
export function worldBibleOpeningHint(bible: WorldBible | null): string {
  if (!bible) return ''
  const act1 = bible.acts.find((a) => a.act === 1)
  return `\n\nCAMPAIGN CANON (hidden from players; make the opening scene belong to this story and foreshadow it subtly):
- Tone: ${bible.tone}
- World rules: ${bible.pillars.join(' | ')}
- Act 1: ${act1?.summary || ''}
- The antagonist ${bible.antagonist.name} is not met yet; show only traces of their method (${bible.antagonist.method}).
- Possible NPCs to place here: ${bible.npcs.slice(0, 3).map((n) => `${n.name} (${n.role})`).join('; ')}
- Nearby places for exits: ${bible.locations.slice(0, 3).map((l) => l.name).join('; ')}`
}
