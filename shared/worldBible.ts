// World Bible: a hidden campaign canon generated once from the root prompt.
// It replaces the keyword-matched arc seed, and every DM turn reads a compact slice of it,
// so the antagonist, factions and mysteries stay consistent across scenes.
import type { CampaignArc, CampaignBeat, FactionStanding, GameState } from './types.js'
import { computeFactionTier } from './storyEngine.js'

export interface WorldBible {
  title: string
  tone: string
  /** Three to five short rules the DM keeps true (genre, technology, magic, what is taboo). */
  pillars: string[]
  antagonist: { name: string; goal: string; method: string; secret: string }
  factions: { name: string; goal: string; stance: 'ally' | 'neutral' | 'rival' | 'hostile' }[]
  locations: { name: string; hook: string }[]
  npcs: { name: string; role: string; secret: string }[]
  mysteries: string[]
  acts: { act: 1 | 2 | 3; title: string; summary: string }[]
  /** A mid-campaign reveal; never stated to players until act 2. */
  twist: string
}

const str = (v: unknown, max = 220): string => (typeof v === 'string' ? v.replace(/\s+/g, ' ').trim().slice(0, max) : '')
const list = <T>(v: unknown, n: number, map: (x: any) => T | null): T[] =>
  (Array.isArray(v) ? v : []).map(map).filter((x): x is T => !!x).slice(0, n)

/** Validates model output; returns null when the core of the canon is missing. */
export function sanitizeWorldBible(raw: any, fallbackTitle: string): WorldBible | null {
  if (!raw || typeof raw !== 'object') return null
  const ant = raw.antagonist || {}
  const stances = ['ally', 'neutral', 'rival', 'hostile']
  const bible: WorldBible = {
    title: (str(raw.title, 80).split(' ').length <= 7 && str(raw.title, 80)) || fallbackTitle,
    tone: str(raw.tone, 160),
    pillars: list(raw.pillars, 5, (p) => str(p, 160) || null),
    antagonist: { name: str(ant.name, 60), goal: str(ant.goal), method: str(ant.method), secret: str(ant.secret) },
    factions: list(raw.factions, 4, (f) => {
      const name = str(f?.name, 60)
      if (!name) return null
      const stance = stances.includes(f?.stance) ? f.stance : 'neutral'
      return { name, goal: str(f?.goal), stance }
    }),
    locations: list(raw.locations, 6, (l) => (str(l?.name, 60) ? { name: str(l.name, 60), hook: str(l?.hook) } : null)),
    npcs: list(raw.npcs, 6, (n) => (str(n?.name, 60) ? { name: str(n.name, 60), role: str(n?.role, 80), secret: str(n?.secret) } : null)),
    mysteries: list(raw.mysteries, 4, (m) => str(m) || null),
    acts: list(raw.acts, 3, (a) => {
      const act = Number(a?.act)
      if (![1, 2, 3].includes(act) || !str(a?.summary)) return null
      return { act: act as 1 | 2 | 3, title: str(a?.title, 80) || `Act ${act}`, summary: str(a.summary, 320) }
    }).sort((a, b) => a.act - b.act),
    twist: str(raw.twist, 260),
  }
  if (!bible.antagonist.name || bible.acts.length < 3) return null
  return bible
}

export function worldBibleToArc(bible: WorldBible): CampaignArc {
  const beats: CampaignBeat[] = bible.acts.map((a) => ({
    id: `beat_act${a.act}`,
    act: a.act,
    title: a.title,
    summary: a.summary,
    status: a.act === 1 ? 'active' : 'upcoming',
  }))
  return {
    act: 1,
    title: bible.title,
    overarchingThreat: `${bible.antagonist.name}: ${bible.antagonist.goal}`,
    antagonistName: bible.antagonist.name,
    beats,
    worldConsequences: [],
  }
}

const STANCE_REP: Record<WorldBible['factions'][number]['stance'], number> = { ally: 25, neutral: 0, rival: -15, hostile: -40 }

export function worldBibleFactions(bible: WorldBible): Record<string, FactionStanding> {
  const out: Record<string, FactionStanding> = {}
  for (const f of bible.factions) {
    const id = f.name.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_+|_+$/g, '') || 'faction'
    const reputation = STANCE_REP[f.stance]
    out[id] = { id, name: f.name, reputation, tier: computeFactionTier(reputation), notes: [f.goal].filter(Boolean) }
  }
  return out
}

/** Installs the bible on a fresh game state: arc, factions, and the canon itself. */
export function applyWorldBible(state: GameState, bible: WorldBible): void {
  state.worldBible = bible
  state.campaignArc = worldBibleToArc(bible)
  state.factions = { ...worldBibleFactions(bible), ...(state.factions || {}) }
}

/** Compact canon for the DM prompt. Secrets are marked so the DM reveals them only through play. */
export function formatWorldBibleForPrompt(bible: WorldBible | undefined, act: number): string {
  if (!bible) return ''
  const a = bible.antagonist
  const lines = [
    `[WORLD BIBLE (hidden canon; stay consistent with it; reveal secrets only through discovery)]:`,
    bible.tone ? `- Tone: ${bible.tone}` : '',
    bible.pillars.length ? `- World rules: ${bible.pillars.join(' | ')}` : '',
    `- Antagonist: ${a.name}. Goal: ${a.goal}. Method: ${a.method}. SECRET: ${a.secret}`,
    bible.factions.length ? `- Factions: ${bible.factions.map((f) => `${f.name} (${f.stance}; wants ${f.goal})`).join('; ')}` : '',
    bible.locations.length ? `- Places: ${bible.locations.map((l) => `${l.name}: ${l.hook}`).join('; ')}` : '',
    bible.npcs.length ? `- Key NPCs: ${bible.npcs.map((n) => `${n.name}, ${n.role} (SECRET: ${n.secret})`).join('; ')}` : '',
    bible.mysteries.length ? `- Open mysteries: ${bible.mysteries.join(' | ')}` : '',
    act >= 2 && bible.twist ? `- Twist (now in play): ${bible.twist}` : bible.twist ? `- Twist (do not reveal before Act 2): ${bible.twist}` : '',
  ]
  return lines.filter(Boolean).join('\n')
}

/** JSON schema in the Gemini/OpenAPI subset used by responseSchema. */
export const WORLD_BIBLE_SCHEMA = {
  type: 'OBJECT',
  properties: {
    title: { type: 'STRING' },
    tone: { type: 'STRING' },
    pillars: { type: 'ARRAY', items: { type: 'STRING' } },
    antagonist: {
      type: 'OBJECT',
      properties: { name: { type: 'STRING' }, goal: { type: 'STRING' }, method: { type: 'STRING' }, secret: { type: 'STRING' } },
      required: ['name', 'goal', 'method', 'secret'],
    },
    factions: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: { name: { type: 'STRING' }, goal: { type: 'STRING' }, stance: { type: 'STRING', enum: ['ally', 'neutral', 'rival', 'hostile'] } },
        required: ['name', 'goal', 'stance'],
      },
    },
    locations: {
      type: 'ARRAY',
      items: { type: 'OBJECT', properties: { name: { type: 'STRING' }, hook: { type: 'STRING' } }, required: ['name', 'hook'] },
    },
    npcs: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: { name: { type: 'STRING' }, role: { type: 'STRING' }, secret: { type: 'STRING' } },
        required: ['name', 'role', 'secret'],
      },
    },
    mysteries: { type: 'ARRAY', items: { type: 'STRING' } },
    acts: {
      type: 'ARRAY',
      items: {
        type: 'OBJECT',
        properties: { act: { type: 'INTEGER' }, title: { type: 'STRING' }, summary: { type: 'STRING' } },
        required: ['act', 'title', 'summary'],
      },
    },
    twist: { type: 'STRING' },
  },
  required: ['title', 'tone', 'pillars', 'antagonist', 'factions', 'locations', 'npcs', 'mysteries', 'acts', 'twist'],
}

export function buildWorldBiblePrompt(premise: string, title: string, hero: string): string {
  return `Design the hidden canon for a new tabletop RPG campaign. The players never see this document; the Dungeon Master uses it to keep the story coherent.

ROOT PROMPT (the player's premise; honor its genre, setting and tone exactly, whether fantasy, sci-fi, noir, horror or anything else):
"""${premise.slice(0, 2000)}"""
${title ? `Campaign title: ${title}\n` : ''}Protagonist: ${hero}

Write:
- title: an evocative 2 to 5 word campaign title (keep the given one if provided; never copy the premise).
- tone: one sentence on mood and pacing.
- pillars: 3 to 5 short world rules the DM must keep true (technology level, how magic or its equivalent works, what is taboo, what the setting feels like).
- antagonist: a specific named villain with a concrete goal, a method the players can discover and disrupt, and a secret that recontextualizes them.
- factions: 3 or 4 named groups with conflicting goals and a starting stance toward the protagonist.
- locations: 4 to 6 named places, each with a one-line adventure hook.
- npcs: 4 to 6 named NPCs (allies, informants, rivals), each with a role and a secret.
- mysteries: 2 to 4 questions the campaign will answer.
- acts: exactly 3 acts (act 1, 2, 3), each with a title and a 1 to 2 sentence summary of what the players pursue and what escalates.
- twist: one reveal for act 2 that the early acts quietly foreshadow.

Be concrete and grounded in the premise. Avoid generic cosmic stakes, "tears in reality" and chosen-one prophecies unless the premise asks for them. Keep each field short.`
}
