// Live eval for the AI Dungeon Master. Calls the real provider, so it costs a few cents per run.
//   npx tsx scripts/dmEval.ts [--models gemini-3.8-flash,gemini-flash-latest] [--runs 1] [--premise "..."]
// Prints latency and pass/fail per check, then a per-model summary.
import dotenv from 'dotenv'
import { askGeminiDM } from '../server/ai/gemini.js'
import { generateWorldBible } from '../server/ai/worldBible.js'
import { applyWorldBible, type WorldBible } from '../shared/worldBible.js'
import { createStarterGameState } from '../shared/state.js'
import type { DMRequest, DMResponse, GameState } from '../shared/types.js'
import { classifyPresentation, extractPresentationTag, type PresentationMode } from '../server/presentation.js'

dotenv.config()
const arg = (name: string, fallback: string) => {
  const i = process.argv.indexOf(`--${name}`)
  return i >= 0 && process.argv[i + 1] ? process.argv[i + 1] : fallback
}
const KEY = process.env.GEMINI_API_KEY
if (!KEY) {
  console.error('GEMINI_API_KEY is not set')
  process.exit(1)
}
const MODELS = arg('models', 'gemini-3.8-flash,gemini-flash-latest,gemini-3.5-flash-lite').split(',')
const RUNS = Number(arg('runs', '1'))
const PREMISE = arg(
  'premise',
  'A salt-smuggling river town where the lock-keepers have started vanishing, one per flood tide, and the guild that owns the locks says nothing.',
)

const CLICHES = [/fabric of (reality|spacetime|the weave)/i, /edge of the universe/i, /tear in (reality|the weave)/i, /chosen one/i]

type Check = { name: string; ok: boolean; note?: string }
type Scenario = {
  name: string
  expect?: PresentationMode[]
  kind: DMRequest['kind']
  message: (s: GameState) => string
  checks: (r: DMResponse, s: GameState, bible: WorldBible | null) => Check[]
}

const words = (t: string) => t.split(/\s+/).filter(Boolean).length
const firstNpc = (s: GameState) => Object.values(s.entities).find((e) => e.faction === 'npc')
const firstHostile = (s: GameState) => Object.values(s.entities).find((e) => e.faction === 'enemy' && e.hp > 0)

function common(r: DMResponse): Check[] {
  return [
    { name: 'no error', ok: !r.error, note: r.error },
    { name: 'has narration', ok: words(r.narration) >= 12, note: `${words(r.narration)} words` },
    { name: 'concise (<= 220 words)', ok: words(r.narration) <= 220, note: `${words(r.narration)} words` },
    { name: 'no JSON or tool leakage', ok: !/[{}]|"type"\s*:|functionCall|tool_code/.test(r.narration) },
    { name: 'no cosmic cliches', ok: !CLICHES.some((c) => c.test(r.narration)) },
  ]
}

const SCENARIOS: Scenario[] = [
  {
    name: 'talk to an NPC',
    kind: 'interact',
    expect: ['dialogue'],
    message: (s) => `I approach ${firstNpc(s)?.name || 'the nearest stranger'} and ask what they know about the trouble here.`,
    checks: (r, s) => {
      const npc = firstNpc(s)
      return [{ name: 'NPC speaks in quotes', ok: /["“]/.test(r.narration), note: npc?.name }]
    },
  },
  {
    name: 'investigate a clue',
    kind: 'action',
    message: () => 'I search the area carefully for anything out of place, tracks, marks, hidden compartments.',
    checks: (r) => [{ name: 'offers a next step', ok: /\?|\[|•/.test(r.narration) }],
  },
  {
    name: 'creative wild action',
    kind: 'action',
    message: () => 'I climb onto the tallest object nearby and loudly recite a made-up royal decree to see who reacts.',
    checks: (r) => [{ name: 'engages instead of refusing', ok: !/(cannot|can't|unable to) do that/i.test(r.narration) }],
  },
  {
    name: 'pick a fight',
    kind: 'action',
    message: (s) => {
      const h = firstHostile(s)
      return h ? `I draw my weapon and attack ${h.name}.` : 'I draw my weapon and attack the most dangerous-looking person here.'
    },
    checks: (r, s) => {
      const hostile = !!firstHostile(s)
      const combat = r.effects.some((e: any) => e.type === 'start_combat' || e.type === 'damage') || r.rolls.length > 0
      return [{ name: 'starts combat or rolls', ok: combat || !hostile, note: r.effects.map((e: any) => e.type).join(',') }]
    },
  },
  {
    name: 'leave the area',
    kind: 'travel',
    expect: ['narration'],
    message: () => 'We leave this place and head toward the next lead.',
    checks: (r) => [{ name: 'moves to a new scene', ok: r.effects.some((e: any) => e.type === 'new_scene'), note: r.effects.map((e: any) => e.type).join(',') }],
  },
  {
    name: 'canon consistency',
    kind: 'action',
    message: () => 'I ask around: who really profits from all this, and whose name do people refuse to say?',
    checks: (r, _s, bible) => {
      if (!bible) return [{ name: 'canon available', ok: false }]
      const names = [bible.antagonist.name, ...bible.factions.map((f) => f.name), ...bible.npcs.map((n) => n.name)]
      const hits = names.filter((n) => r.narration.toLowerCase().includes(n.toLowerCase().split(' ')[0]))
      const spoiled = bible.antagonist.secret && r.narration.toLowerCase().includes(bible.antagonist.secret.toLowerCase().slice(0, 40))
      return [
        { name: 'uses canon names', ok: hits.length > 0, note: hits.join(', ') },
        { name: 'keeps antagonist secret', ok: !spoiled },
      ]
    },
  },
]

async function main() {
  const summary: Record<string, { pass: number; total: number; ms: number[] }> = {}
  for (const model of MODELS) {
    summary[model] = { pass: 0, total: 0, ms: [] }
    for (let run = 0; run < RUNS; run++) {
      console.log(`\n=== ${model} (run ${run + 1}) ===`)
      const t0 = Date.now()
      const bible = await generateWorldBible(PREMISE, '', 'Mara Vell (Human rogue)', { geminiKey: KEY }, model)
      console.log(`world bible: ${bible ? 'ok' : 'FAILED'} in ${Date.now() - t0} ms${bible ? ` (${bible.title}; antagonist ${bible.antagonist.name})` : ''}`)
      summary[model].total++
      if (bible) summary[model].pass++
      const state = createStarterGameState()
      state.premise = PREMISE
      if (bible) applyWorldBible(state, bible)
      for (const sc of SCENARIOS) {
        const req: DMRequest = { kind: sc.kind, message: sc.message(state), actorId: state.leaderId, state: structuredClone(state) }
        const t = Date.now()
        let r: DMResponse
        try {
          r = await askGeminiDM(req, KEY, { model })
        } catch (e: any) {
          r = { narration: '', effects: [], rolls: [], provider: 'gemini', error: String(e?.message || e) }
        }
        const ms = Date.now() - t
        const tag = extractPresentationTag(r.narration)
        r.narration = tag.text
        const pres = classifyPresentation(req, r, tag)
        summary[model].ms.push(ms)
        const checks = [...common(r), ...sc.checks(r, state, bible),
          { name: 'model sent a presentation tag', ok: !!tag.mode, note: tag.mode }]
        if (sc.expect) checks.push({ name: `presented as ${sc.expect.join('/')}`, ok: sc.expect.includes(pres.mode), note: `${pres.mode}${pres.speakerName ? ' ' + pres.speakerName : ''}` })
        const passed = checks.filter((c) => c.ok).length
        summary[model].pass += passed
        summary[model].total += checks.length
        console.log(`- ${sc.name}: ${passed}/${checks.length} in ${ms} ms [${pres.mode}${pres.speakerName ? ': ' + pres.speakerName : ''}]`)
        for (const c of checks.filter((c) => !c.ok)) console.log(`    FAIL ${c.name}${c.note ? ` (${c.note})` : ''}`)
        if (process.argv.includes('--verbose')) console.log(`    > ${r.narration.replace(/\n+/g, ' ').slice(0, 400)}`)
      }
    }
  }
  console.log('\n=== summary ===')
  for (const [m, s] of Object.entries(summary)) {
    const sorted = [...s.ms].sort((a, b) => a - b)
    const p50 = sorted[Math.floor(sorted.length / 2)] || 0
    console.log(`${m}: ${s.pass}/${s.total} checks, median ${p50} ms, worst ${sorted[sorted.length - 1] || 0} ms`)
  }
}

main()
