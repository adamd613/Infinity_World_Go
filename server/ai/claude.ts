import type { DMRequest, DMResponse } from '../../shared/types.js'
import { DM_SYSTEM_PROMPT, buildStateContext } from './prompts.js'
import { claudeTierModel, type ModelTier } from '../../shared/modelTiers.js'
import { GEMINI_TOOLS_CONFIG, buildDMUserPrompt, buildNarrativeFallback, processGeminiFunctionCalls,
  reconcileCombatEffects, extractJsonAndSanitizeNarration } from '../../shared/aiGeminiShared.js'

type Block = {type: 'text', text: string} | {type: 'tool_use', id: string, name: string, input: Record<string, unknown>}
const tools = GEMINI_TOOLS_CONFIG[0].functionDeclarations.map(tool => ({
  name: tool.name, description: tool.description, input_schema: tool.parametersJsonSchema,
}))

async function message(key: string, params: Record<string, unknown>): Promise<Block[]> {
  const response = await fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(42000),
    headers: {'content-type':'application/json', 'x-api-key':key, 'anthropic-version':'2023-06-01'},
    body: JSON.stringify({model: claudeTierModel('standard'), ...params}),
  })
  if (!response.ok) throw new Error('Claude HTTP ' + response.status)
  const data = await response.json()
  if (!Array.isArray(data.content) || data.stop_reason === 'max_tokens') throw new Error('Incomplete Claude response')
  return data.content
}

function prose(blocks: Block[]) {
  return blocks.map(b => b.type === 'text' ? b.text : '').join('\n').trim()
}

export async function claudeJSON(key: string, prompt: string, tier: ModelTier = 'deep') {
  const output = await message(key, {model: claudeTierModel(tier), max_tokens: 5400, system: 'Return a single JSON object only, without markdown.',
    messages: [{role:'user', content:prompt}]})
  const text = prose(output)
  return JSON.parse(text.slice(text.indexOf('{'), text.lastIndexOf('}') + 1))
}

export async function askClaudeDM(req: DMRequest, key: string, tier: ModelTier = 'standard',
  opts: {model?: string, temperature?: number} = {}): Promise<DMResponse> {
  // A model picked in Settings wins over the tier default.
  const model = opts.model || claudeTierModel(tier)
  const sampling = typeof opts.temperature === 'number' && Number.isFinite(opts.temperature)
    ? {temperature: Math.max(0, Math.min(1, opts.temperature))} : {}
  const system = DM_SYSTEM_PROMPT + '\n\n' + buildStateContext(req.state, req.actorId)
  const user = {role: 'user', content: buildDMUserPrompt(req)}
  const blocks = await message(key, {model, system, tools, messages: [user], max_tokens: 4096, ...sampling})
  const calls = blocks.filter(b => b.type === 'tool_use')
  const first = extractJsonAndSanitizeNarration(prose(blocks))
  const normalized = calls.map(c => ({name:c.name, args:c.input}))
  const {effects, rolls, extraNarration, combatReason} = processGeminiFunctionCalls(
    normalized.length ? normalized : first.extractedCalls, req, first.cleanText, {deferEmptyCombatReconcile: true})
  let narration = first.cleanText
  if (calls.length && (!narration || rolls.length)) {
    const results = calls.map(c => ({type:'tool_result', tool_use_id:c.id,
      content:JSON.stringify({rolls, appliedEffects:effects.map(e => e.type)})}))
    try {
      const reply = await message(key, {model, system, tools, tool_choice:{type:'none'}, max_tokens:2048, ...sampling,
        messages:[user, {role:'assistant', content:blocks}, {role:'user', content:[...results,
          {type:'text',text:'Narrate the resolved outcome using the actual rolls. Offer next choices.'}]}]})
      narration = extractJsonAndSanitizeNarration(prose(reply)).cleanText
    } catch {
      narration = buildNarrativeFallback(req, effects, rolls)
    }
  }
  narration = (narration || buildNarrativeFallback(req, effects, rolls)) + extraNarration
  reconcileCombatEffects(effects, req, narration, combatReason)
  return {provider:'claude', narration, effects, rolls}
}
