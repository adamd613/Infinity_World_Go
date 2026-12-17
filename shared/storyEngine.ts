/**
 * Infinite AI Story Engine & Living Party Helpers
 * Manages the hidden 3-act CampaignArc spine, dynamic faction reputation,
 * recurring NPC memory, companion approval tiers, class/race/origin dialogue tags,
 * and contextual party banter. 100% deterministic & Node-headless safe.
 */

import type {
  ApprovalTier,
  CampaignArc,
  CampaignBeat,
  Effect,
  Entity,
  FactionStanding,
  FactionTier,
  GameState,
  Quest,
  RecurringNpcMemory,
  Theme,
} from './types.js'
import { ARCHETYPES, RACES } from './rules.js'
import { getOrigin } from './origins.js'

export function computeFactionTier(reputation: number): FactionTier {
  if (reputation <= -50) return 'Hostile'
  if (reputation <= -15) return 'Unfriendly'
  if (reputation < 20) return 'Neutral'
  if (reputation < 55) return 'Friendly'
  return 'Allied'
}

export function computeApprovalTier(score: number): ApprovalTier {
  if (score <= -40) return 'Rival'
  if (score <= -10) return 'Cold'
  if (score < 15) return 'Neutral'
  if (score < 45) return 'Warm'
  if (score < 75) return 'Trusted'
  return 'Devoted'
}

function slugifyKey(raw: string): string {
  return (raw || '')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '') || 'faction'
}

/**
 * Deterministically seeds a grounded 3-act narrative campaign spine derived directly
 * from the campaign's premise, title, and starting theme.
 */
export function seedCampaignArcFromPremise(
  premise: string,
  title: string,
  theme: Theme
): CampaignArc {
  const cleanPremise = (premise || '').trim()
  const cleanTitle = (title || 'Uncharted Frontier').trim()

  // Extract a grounded conflict phrase directly from the premise without injecting cosmic cliches
  const lower = cleanPremise.toLowerCase()
  let threatSummary = `A mounting local crisis gripping the region around ${cleanTitle}`
  if (/cult|ritual|blood|lich|necromanc|undead|crypt|vampire|sanguine/.test(lower)) {
    threatSummary = 'A secret cabal or sovereign undead force tightening its hold from hidden sanctuaries'
  } else if (/pirate|corsair|sea|kraken|harbor|ship|smuggler|island|ocean/.test(lower)) {
    threatSummary = 'Lawless sea-raiders and cursed maritime relics threatening the shipping lanes'
  } else if (/syndicate|heist|guild|guard|mafia|cartel|mayor|city|cyber|corp|neon/.test(lower)) {
    threatSummary = 'A ruthless syndicate and corrupt power brokers fighting over street and vault control'
  } else if (/dragon|wyrm|goblin|raider|siege|bandit|orc|warlord|volcano/.test(lower)) {
    threatSummary = 'A predatory warband and entrenched stronghold unsettling the frontier'
  } else if (/steam|clockwork|aether|foundry|airship|sky|automaton/.test(lower)) {
    threatSummary = 'Rogue foundry magnates tampering with volatile aether engines above the city'
  } else if (/curse|blight|hag|forest|swamp|corruption|rot/.test(lower)) {
    threatSummary = 'A spreading territorial blight twisting the wilds and driving beasts into villages'
  } else if (/void|astral|star|warp|space|station|mind\s*flayer/.test(lower)) {
    threatSummary = 'A hostile planar incursion and psionic command nexus'
  }

  const snippet = cleanPremise.length > 110 ? `${cleanPremise.slice(0, 107)}...` : cleanPremise

  const beats: CampaignBeat[] = [
    {
      id: 'beat_act1_lead',
      act: 1,
      title: 'Initial Foothold & First Leads',
      summary: snippet
        ? `Uncover the truth behind "${cleanTitle}": ${snippet}`
        : `Investigate local rumors, forge alliances, and uncover the opening trail in ${cleanThemeLabel(theme)}.`,
      status: 'active',
    },
    {
      id: 'beat_act2_machinations',
      act: 2,
      title: 'Web of Alliances & Hidden Rivals',
      summary: `Confront the lieutenants, rival factions, and hidden stronghold fueling ${threatSummary.toLowerCase()}.`,
      status: 'upcoming',
    },
    {
      id: 'beat_act3_reckoning',
      act: 3,
      title: 'The Decisive Reckoning',
      summary: `Storm the heart of power behind ${cleanTitle} and decide the lasting fate of its people.`,
      status: 'upcoming',
    },
  ]

  return {
    act: 1,
    title: cleanTitle,
    overarchingThreat: threatSummary,
    beats,
    worldConsequences: [],
  }
}

function cleanThemeLabel(theme: Theme): string {
  return (theme || 'frontier').replace(/_/g, ' ')
}

export function ensureStoryState(state: GameState): void {
  if (!state.campaignArc) {
    state.campaignArc = seedCampaignArcFromPremise(
      state.premise,
      state.campaignTitle,
      state.scene?.theme || 'ruins'
    )
  }
  if (!state.factions) state.factions = {}
  if (!state.recurringNpcs) state.recurringNpcs = {}
  if (!state.companionApproval) state.companionApproval = {}

  const rosterIds = [...(state.partyIds || []), ...(state.campPartyIds || [])]
  for (const cid of rosterIds) {
    const ent = state.entities?.[cid]
    if (!ent || ent.isPlayer || cid === state.leaderId) continue
    if (!state.companionApproval[cid]) {
      state.companionApproval[cid] = {
        entityId: cid,
        score: 10,
        tier: computeApprovalTier(10),
        recentReason: 'Fellow traveler on the road ahead.',
      }
    }
  }
}

export function applyFactionReputation(
  state: GameState,
  factionName: string,
  delta: number,
  reason: string
): { line: string; standing: FactionStanding } {
  ensureStoryState(state)
  const cleanName = (factionName || 'Local Realm').trim()
  const key = slugifyKey(cleanName)
  const existing = state.factions![key] || {
    id: key,
    name: cleanName,
    reputation: 0,
    tier: 'Neutral' as FactionTier,
    notes: [],
  }

  const nextRep = Math.max(-100, Math.min(100, Math.round(existing.reputation + delta)))
  const nextTier = computeFactionTier(nextRep)
  const notes = [...existing.notes]
  if (reason?.trim()) {
    notes.push(`${delta >= 0 ? '+' : ''}${Math.round(delta)}: ${reason.trim()}`)
  }
  const standing: FactionStanding = {
    id: key,
    name: existing.name || cleanName,
    reputation: nextRep,
    tier: nextTier,
    notes: notes.slice(-6),
  }
  state.factions![key] = standing

  const sign = delta >= 0 ? `+${Math.round(delta)}` : `${Math.round(delta)}`
  const line = `🏛️ **${standing.name}** reputation ${sign} → **${standing.tier}** (${standing.reputation})${reason ? ` — ${reason}` : ''}`
  return { line, standing }
}

export function applyCompanionApproval(
  state: GameState,
  targetRef: string,
  delta: number,
  reason: string
): {
  line: string
  entityId: string
  companionName: string
  delta: number
  approval: CompanionApprovalResult
} | null {
  ensureStoryState(state)
  const refLower = (targetRef || '').toLowerCase().trim()
  const rosterIds = [...(state.partyIds || []), ...(state.campPartyIds || [])]

  // Match companion by exact ID or name/first-name (never apply approval onto the player avatar)
  let comp: Entity | undefined
  for (const cid of rosterIds) {
    const ent = state.entities?.[cid]
    if (!ent || ent.isPlayer || cid === state.leaderId) continue
    const eName = (ent.name || '').toLowerCase().trim()
    if (
      cid.toLowerCase() === refLower ||
      eName === refLower ||
      (refLower.length >= 3 && (eName.includes(refLower) || refLower.includes(eName.split(/\s+/)[0])))
    ) {
      comp = ent
      break
    }
  }
  if (!comp) return null

  const prev = state.companionApproval![comp.id] || {
    entityId: comp.id,
    score: 10,
    tier: computeApprovalTier(10),
  }
  // One choice moves a companion at most 15 points, so a single scene can't flip them entirely.
  const roundedDelta = Math.max(-15, Math.min(15, Math.round(delta)))
  const nextScore = Math.max(-100, Math.min(100, prev.score + roundedDelta))
  const nextTier = computeApprovalTier(nextScore)
  const updated: CompanionApprovalResult = {
    entityId: comp.id,
    score: nextScore,
    tier: nextTier,
    recentReason: reason?.trim() || prev.recentReason,
  }
  state.companionApproval![comp.id] = updated

  const verb = roundedDelta >= 0 ? 'approves' : 'disapproves'
  const icon = roundedDelta >= 0 ? '💛' : '💔'
  let line = `${icon} **${comp.name} ${verb}** (${roundedDelta >= 0 ? '+' : ''}${roundedDelta} → ${nextTier})${reason ? `: ${reason}` : ''}`
  // Pushed past breaking point, a companion walks away, as in BG3. They stay in the scene as an
  // NPC who remembers why, so the party can try to win them back.
  if (nextTier === 'Rival' && prev.tier !== 'Rival') {
    if (leaveParty(state, comp)) {
      line += `\n🚪 **${comp.name} has had enough and leaves the party.**`
      const key = slugifyKey(comp.name)
      state.recurringNpcs![key] = {
        id: key,
        name: comp.name,
        role: 'former companion',
        lastSeenScene: state.scene?.name,
        attitude: 'hostile',
        summary: `Left the party in anger${reason ? `: ${reason}` : ''}.`,
        alive: comp.hp > 0,
        interactions: state.recurringNpcs![key]?.interactions,
      }
    }
  }
  return {
    line,
    entityId: comp.id,
    companionName: comp.name,
    delta: roundedDelta,
    approval: updated,
  }
}

type CompanionApprovalResult = NonNullable<GameState['companionApproval']>[string]

function leaveParty(state: GameState, comp: Entity): boolean {
  const inParty = (state.partyIds || []).includes(comp.id)
  const inCamp = (state.campPartyIds || []).includes(comp.id)
  if (!inParty && !inCamp) return false
  state.partyIds = (state.partyIds || []).filter((id) => id !== comp.id)
  state.campPartyIds = (state.campPartyIds || []).filter((id) => id !== comp.id)
  if (state.combat?.active) state.combat.order = state.combat.order.filter((id) => id !== comp.id)
  if (state.partyGroups) delete state.partyGroups[comp.id]
  if (inCamp && !inParty) {
    // Away at camp: they simply don't come back.
    delete state.entities[comp.id]
  } else {
    comp.faction = 'npc'
    comp.isNpc = true
    comp.disposition = 'neutral'
  }
  return true
}

export function applyStoryBeat(
  state: GameState,
  fx: Extract<Effect, { type: 'story_beat' }>
): string {
  ensureStoryState(state)
  const arc = state.campaignArc!
  const summary = (fx.summary || '').trim()

  if (fx.action === 'advance_act') {
    const nextAct = Math.min(3, Math.max(1, arc.act + 1)) as 1 | 2 | 3
    // Resolve previous active beat and activate next act's beat
    for (const b of arc.beats) {
      if (b.act < nextAct && b.status !== 'resolved') {
        b.status = 'resolved'
        b.resolvedNote = b.resolvedNote || summary || 'Chapter concluded.'
      } else if (b.act === nextAct && b.status === 'upcoming') {
        b.status = 'active'
      }
    }
    arc.act = nextAct
    if (summary) {
      arc.worldConsequences.push({
        id: `cons_${Date.now().toString(36)}_${arc.worldConsequences.length}`,
        summary,
        sceneName: state.scene?.name,
        ts: Date.now(),
      })
    }
    return `📖 **Campaign Chapter — Act ${arc.act} Begins!** ${summary || fx.title || ''}`.trim()
  }

  if (fx.action === 'resolve_beat') {
    const targetTitle = (fx.title || '').toLowerCase().trim()
    let matched = arc.beats.find(
      (b) =>
        b.status === 'active' ||
        (targetTitle && b.title.toLowerCase().includes(targetTitle))
    )
    if (!matched) {
      matched = arc.beats.find((b) => b.status === 'upcoming')
    }
    if (matched) {
      matched.status = 'resolved'
      matched.resolvedNote = summary || matched.summary
    }
    const nextUpcoming = arc.beats.find((b) => b.status === 'upcoming')
    if (nextUpcoming) {
      nextUpcoming.status = 'active'
      if (nextUpcoming.act > arc.act) arc.act = nextUpcoming.act
    }
    if (summary) {
      arc.worldConsequences.push({
        id: `cons_${Date.now().toString(36)}_${arc.worldConsequences.length}`,
        summary,
        sceneName: state.scene?.name,
        ts: Date.now(),
      })
    }
    return `📜 **Story Milestone Resolved:** ${matched?.title || fx.title || 'Chapter Beat'}${summary ? ` — ${summary}` : ''}`
  }

  if (fx.action === 'set_twist') {
    arc.currentTwist = summary || fx.title || arc.currentTwist
    if (summary) {
      arc.worldConsequences.push({
        id: `cons_${Date.now().toString(36)}_${arc.worldConsequences.length}`,
        summary: `Plot Twist: ${summary}`,
        sceneName: state.scene?.name,
        ts: Date.now(),
      })
    }
    return `🌒 **A Twist Unfolds:** ${summary}`
  }

  if (fx.action === 'add_fact') {
    if (summary) addFact(state, summary)
    return ''
  }

  if (fx.action === 'track_npc') {
    const npcName = (fx.npcName || fx.title || '').trim()
    if (npcName) {
      const key = slugifyKey(npcName)
      const prev = state.recurringNpcs![key]
      const slainLower = (state.slain || []).map((s) => s.toLowerCase())
      const isAlreadyDead = slainLower.some((s) => s.includes(npcName.toLowerCase()))
      state.recurringNpcs![key] = {
        id: key,
        name: prev?.name || npcName,
        role: fx.npcRole || prev?.role,
        lastSeenScene: state.scene?.name || prev?.lastSeenScene,
        attitude: fx.npcAttitude || prev?.attitude || 'neutral',
        summary: summary || prev?.summary || 'Encountered on the trail.',
        alive: isAlreadyDead ? false : prev ? prev.alive : true,
      }
      return `👤 **Contact Remembered — ${npcName}:** ${summary || 'Recorded in World Chronicle.'}`
    }
  }

  // Default: add_consequence
  if (summary) {
    arc.worldConsequences.push({
      id: `cons_${Date.now().toString(36)}_${arc.worldConsequences.length}`,
      summary,
      sceneName: state.scene?.name,
      ts: Date.now(),
    })
  }
  return `🌍 **World Consequence:** ${summary}`
}

export function markRecurringNpcSlain(state: GameState, name: string): void {
  if (!state.recurringNpcs || !name) return
  const clean = name.toLowerCase().trim()
  for (const mem of Object.values(state.recurringNpcs)) {
    if (mem.name.toLowerCase().trim() === clean || clean.includes(mem.name.toLowerCase().trim())) {
      mem.alive = false
    }
  }
}

/**
 * Matches a DM choice bracket tag against the active hero's Class, Race, or Origin
 * (e.g., "[Vanguard • Intimidation DC 12]", "[Elf]", "[Exiled Noble • Persuasion]").
 */
export function detectIdentityTagMatch(
  tag: string | undefined,
  actor?: Entity
): { kind: 'class' | 'race' | 'origin'; label: string } | null {
  if (!tag || !actor) return null
  const lower = tag.toLowerCase()

  const archName = actor.archetype ? ARCHETYPES[actor.archetype]?.name : undefined
  if (archName) {
    const aLower = archName.toLowerCase()
    const matchRegex = new RegExp(`\\b${aLower.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`, 'i')
    if (matchRegex.test(lower)) {
      return { kind: 'class', label: archName }
    }
  }

  const raceDef = actor.race ? RACES[actor.race] : undefined
  const raceName = actor.raceName || raceDef?.name
  if (raceName) {
    const rLower = raceName.toLowerCase()
    const matchRegex = new RegExp(`\\b${rLower.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`, 'i')
    if (matchRegex.test(lower)) {
      return { kind: 'race', label: raceName }
    }
  }

  const originDef = actor.origin ? getOrigin(actor.origin) : undefined
  if (originDef?.name) {
    const oLower = originDef.name.toLowerCase()
    const matchRegex = new RegExp(`\\b${oLower.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}\\b`, 'i')
    if (matchRegex.test(lower)) {
      return { kind: 'origin', label: originDef.name }
    }
  }

  return null
}

export type BanterTrigger =
  | 'scene_enter'
  | 'combat_victory'
  | 'low_hp'
  | 'trap_spotted'
  | 'rest'
  | 'loot'

const ARCHETYPE_BANTER: Record<string, Record<BanterTrigger, string[]>> = {
  vanguard: {
    scene_enter: [
      'Eyes up. Check every flank before we advance.',
      'Good footing here — if iron talks, I hold the front.',
    ],
    combat_victory: [
      'Well fought! Nobody standing against us lasts long.',
      'Catch your breath and wipe the steel clean.',
    ],
    low_hp: ['Still standing! Patch me up and let me swing again.'],
    trap_spotted: ['Whoa — watch your boot! Trap rig just ahead!'],
    rest: ['Nothing beats sharpening blades beside a steady fire.'],
    loot: ['Fair spoils. Let us see what helps keep us alive.'],
  },
  shadowblade: {
    scene_enter: [
      'Notice the blind spots? Plenty of places to vanish.',
      'Quiet boots now. Every lock here has a price.',
    ],
    combat_victory: [
      'Clean work. Hardly left a trace behind.',
      'And that is why you always strike first from the shade.',
    ],
    low_hp: ['Okay, that stung more than expected! A potion, please?'],
    trap_spotted: ['Amateur tripwork ahead. Give me a second with my picks!'],
    rest: ['Even shadows need an hour off their feet.'],
    loot: ['Oh, now you are speaking my language. Shiny!'],
  },
  arcanist: {
    scene_enter: [
      'Do you feel that ambient resonance? Stay sharp.',
      'Fascinating architecture — tread lightly around the sigils.',
    ],
    combat_victory: [
      'Precision triumphs over brute force once again.',
      'Threat neutralized. Let us study what they were guarding.',
    ],
    low_hp: ['My wards are failing — cover me!'],
    trap_spotted: ['Wait! Unstable runes etched just ahead!'],
    rest: ['A moment to transcribe formulas and calm the mind.'],
    loot: ['Curious craftsmanship. Let me inspect the enchantments.'],
  },
  warden: {
    scene_enter: [
      'May the light guide our steps in this place.',
      'Tread with reverence — even dark stones remember older vows.',
    ],
    combat_victory: [
      'Mercy to the fallen, strength to those who endure.',
      'The storm passes. Are everyone’s wounds tended?',
    ],
    low_hp: ['Hold fast... I can still stand with a blessing.'],
    trap_spotted: ['Stay back! Danger lurks upon the floor ahead!'],
    rest: ['Let us tend wounds and share quiet gratitude.'],
    loot: ['Take only what serves our burden well.'],
  },
  ranger: {
    scene_enter: [
      'Fresh tracks across the ground... stay close.',
      'Wind carries scent cleanly here. Keep eyes on the perimeter.',
    ],
    combat_victory: [
      'Clean shots, no wasted arrows.',
      'Area is clear — checking for stragglers.',
    ],
    low_hp: ['Pinned down! Give me room to draw!'],
    trap_spotted: ['Hold! Pressure mechanism hidden right ahead!'],
    rest: ['I will take first watch while the embers settle.'],
    loot: ['Good salvage for the long trail ahead.'],
  },
  bard: {
    scene_enter: [
      'What acoustics! Remind me to compose a verse about this place.',
      'Charming ambiance, assuming nothing eats us before dinner.',
    ],
    combat_victory: [
      'Encore! Though maybe fewer bruised ribs next verse.',
      'Now THAT was a finale worthy of a tavern ballad!',
    ],
    low_hp: ['A little dramatic tension is fine, just not THIS much!'],
    trap_spotted: ['Hold the applause — nasty little snare right ahead!'],
    rest: ['Pull up a log, friends — time for a proper tune.'],
    loot: ['Oh, exquisite! A fine addition to the tour fund.'],
  },
  warlock: {
    scene_enter: [
      'Whispers echo thin between the stones here.',
      'Power lingers in the corners... tread carefully.',
    ],
    combat_victory: [
      'Shadows always claim their toll in the end.',
      'Ashes and silence. Just how I prefer it.',
    ],
    low_hp: ['The pact demands endurance... heal me soon.'],
    trap_spotted: ['Careful. Malice coils beneath those flagstones.'],
    rest: ['Even bound souls must rest before the next bargain.'],
    loot: ['Power takes many forms. Claim it before it fades.'],
  },
  monk: {
    scene_enter: [
      'Breathe steady. Still water sees every ripple.',
      'Balance your stance — uncertainty tests the mind first.',
    ],
    combat_victory: [
      'Discipline conquers fury.',
      'Center your breath; the clash has ended.',
    ],
    low_hp: ['Pain is fleeting, yet aid would be welcome.'],
    trap_spotted: ['Halt! Disturbed dust betrays a hidden snare ahead.'],
    rest: ['Stillness restores what motion spent.'],
    loot: ['Lighten only the burden we need carry.'],
  },
}

const GENERIC_BANTER: Record<BanterTrigger, string[]> = {
  scene_enter: ['Stay close and watch each corner.', 'Let us see what waits ahead.'],
  combat_victory: ['We prevailed! Check your gear and stay alert.'],
  low_hp: ['Need healing over here!'],
  trap_spotted: ['Careful! Hidden hazard spotted just ahead!'],
  rest: ['A welcome breather after the road.'],
  loot: ['A fine find for the party!'],
}

export function pickCompanionBanter(
  state: GameState,
  trigger: BanterTrigger,
  seedSalt = 0
): { entityId: string; speakerName: string; line: string } | null {
  const candidates = (state.partyIds || [])
    .map((id) => state.entities?.[id])
    .filter(
      (e): e is Entity =>
        Boolean(e) && !e.isPlayer && e.id !== state.leaderId && e.hp > 0
    )

  if (candidates.length === 0) return null

  const sceneTheme = state.scene?.theme || 'ruins'
  const hashSeed =
    (state.log?.length || 0) +
    (state.visited?.length || 0) * 7 +
    seedSalt +
    sceneTheme.length
  const chosen = candidates[Math.abs(hashSeed) % candidates.length]
  const pool =
    (chosen.archetype && ARCHETYPE_BANTER[chosen.archetype]?.[trigger]) ||
    GENERIC_BANTER[trigger]
  const line = pool[Math.abs(hashSeed * 3 + chosen.name.length) % pool.length]

  return {
    entityId: chosen.id,
    speakerName: chosen.name,
    line,
  }
}


const MAX_FACTS = 30
const MAX_NPC_INTERACTIONS = 6

/** Records something the DM established as true. Near-duplicates replace the older wording. */
export function addFact(state: GameState, fact: string): void {
  const clean = fact.replace(/\s+/g, ' ').trim().slice(0, 220)
  if (!clean) return
  const facts = (state.facts ||= [])
  const norm = (t: string) => t.toLowerCase().replace(/[^a-z0-9 ]/g, '').replace(/\s+/g, ' ').trim()
  const dup = facts.findIndex((f) => norm(f) === norm(clean))
  if (dup >= 0) facts.splice(dup, 1)
  facts.push(clean)
  if (facts.length > MAX_FACTS) facts.splice(0, facts.length - MAX_FACTS)
}

function firstSentences(text: string, max: number): string {
  const flat = (text || '').replace(/\[[^\]]{0,80}\][^\n]*/g, '').replace(/[*_#>]/g, '').replace(/\s+/g, ' ').trim()
  // Whole sentences until there is enough to remember the gist.
  const sentences = flat.match(/[^.!?]+[.!?]+["”']?/g) || [flat]
  let out = ''
  for (const sen of sentences) {
    out = (out + ' ' + sen.trim()).trim()
    if (out.length >= 70) break
  }
  return out.length > max ? out.slice(0, max - 1).trimEnd() + '…' : out
}

/**
 * Remembers one exchange between the party and an NPC, without relying on the model to call a tool:
 * the NPC who spoke (or was addressed) gets a short line with what the party said and how it went.
 */
export function recordNpcInteraction(
  state: GameState,
  opts: { speakerId?: string; speakerName?: string; message?: string; narration?: string; actorName?: string },
): void {
  ensureStoryState(state)
  const ents = Object.values(state.entities || {})
  const party = new Set(state.partyIds || [])
  let npc = opts.speakerId ? state.entities?.[opts.speakerId] : undefined
  if (!npc && opts.speakerName) {
    const lower = opts.speakerName.toLowerCase()
    npc = ents.find((e) => !party.has(e.id) && e.name?.toLowerCase() === lower)
  }
  if (!npc && opts.message) {
    const msg = opts.message.toLowerCase()
    npc = ents.find((e) => !party.has(e.id) && e.faction !== 'party' && e.hp > 0 && e.name && msg.includes(e.name.toLowerCase().split(/[\s-]/)[0]))
  }
  if (!npc || party.has(npc.id) || !npc.name) return
  const key = slugifyKey(npc.name)
  const prev = state.recurringNpcs![key]
  const disp = (npc as any).disposition
  const attitude: RecurringNpcMemory['attitude'] = prev?.attitude
    || (disp === 'hostile' || npc.faction === 'enemy' ? 'hostile' : disp === 'friendly' ? 'warm' : 'neutral')
  const said = (opts.message || '').replace(/\s+/g, ' ').trim()
  const line = `${state.scene?.name ? `${state.scene.name}: ` : ''}${opts.actorName || 'The party'}${said ? ` said "${said.length > 90 ? said.slice(0, 89) + '…' : said}"` : ' spoke with them'} — ${firstSentences(opts.narration || '', 150)}`
  const interactions = [...(prev?.interactions || []), line].slice(-MAX_NPC_INTERACTIONS)
  state.recurringNpcs![key] = {
    id: key,
    name: prev?.name || npc.name,
    role: prev?.role || (npc as any).role,
    lastSeenScene: state.scene?.name || prev?.lastSeenScene,
    attitude,
    summary: prev?.summary || (npc as any).description || 'Met on the road.',
    alive: npc.hp > 0,
    interactions,
  }
}


/** What a companion opens up about at the campfire, by how they feel about the party (BG3 camp nights). */
const CAMPFIRE_TOPICS: Partial<Record<ApprovalTier, string>> = {
  Cold: 'airs a grievance about how the party has been acting, plainly and in character',
  Neutral: 'shares where they come from and why they took to the road',
  Warm: 'tells a cherished memory and asks the leader something personal in return',
  Trusted: 'confides a secret or a fear they have kept from everyone',
  Devoted: 'asks the party for help with something deeply personal: offer it as a new personal quest',
}

/**
 * After a full Long Rest, one companion seeks the party out by the fire, once per approval tier.
 * Returns the log line and a prompt for the Dungeon Master, or null when nobody has anything new to say.
 */
export function pickCampfireTalk(state: GameState): { companionId: string; tier: ApprovalTier; line: string; prompt: string } | null {
  ensureStoryState(state)
  if (!state.campfireTalks) state.campfireTalks = {}
  const options = (state.partyIds || [])
    .map((id) => state.entities?.[id])
    .filter((e): e is Entity => Boolean(e) && !e!.isPlayer && e!.id !== state.leaderId && e!.hp > 0 && !e!.deathSaves?.dead)
    .map((e) => ({ e, a: state.companionApproval![e.id] }))
    .filter(({ e, a }) => a && CAMPFIRE_TOPICS[a.tier] && !(state.campfireTalks![e.id] || []).includes(a.tier))
  if (!options.length) return null
  // The companion who feels most strongly (either way) speaks first.
  options.sort((x, y) => Math.abs(y.a.score - 10) - Math.abs(x.a.score - 10))
  const { e, a } = options[0]
  state.campfireTalks[e.id] = [...(state.campfireTalks[e.id] || []), a.tier]
  const leader = state.entities?.[state.leaderId]
  const who = [e.raceName || e.race, e.archetype].filter(Boolean).join(' ')
  const line = a.tier === 'Cold'
    ? `🔥 ${e.name} sits apart by the fire, arms crossed, and finally speaks up.`
    : `🔥 As the fire burns low, ${e.name} sits down beside ${leader?.name || 'the party'}.`
  const prompt = [
    `CAMPFIRE TALK (camp, night, after the long rest). Companion ${e.name}${who ? ` (${who})` : ''} ${CAMPFIRE_TOPICS[a.tier]}.`,
    e.bio ? `Their background: ${e.bio}` : '',
    `Their approval of the party is ${a.tier} (${a.score})${a.recentReason ? `; lately: ${a.recentReason}` : ''}.`,
    `Write a short, intimate scene (under 150 words) mostly in ${e.name}'s own voice, grounded in the campaign so far, then offer 3 or 4 reply choices for ${leader?.name || 'the leader'}.`,
    `When the player answers, call 'update_companion_approval' for ${e.name} according to how the reply lands.`,
    a.tier === 'Devoted' ? `Also call 'manage_quest' to add their personal quest.` : '',
    'No combat, no new enemies, no rewards.',
  ].filter(Boolean).join(' ')
  return { companionId: e.id, tier: a.tier, line, prompt }
}


// ─────────────────────────────────────────── Companion personal quests (BG3-style)

/** Personal quest seeds, by what drives the companion. {name} is the companion's first name. */
const PERSONAL_QUESTS: Array<{ title: string; note: string; objective: string; fits?: string[] }> = [
  { title: 'The Debt Unpaid', note: '{name} owes a dangerous creditor and wants it settled before it catches up with the party.', objective: 'Learn who holds {name}\'s debt', fits: ['shadowblade', 'bard', 'warlock'] },
  { title: 'An Heirloom Lost', note: '{name}\'s family heirloom was taken in a raid. They think it is still somewhere in these lands.', objective: 'Find a trace of the stolen heirloom' },
  { title: 'The One Who Betrayed', note: 'Someone {name} trusted sold out their old company. {name} wants answers, or more.', objective: 'Hear a rumour of the betrayer', fits: ['vanguard', 'ranger', 'shadowblade'] },
  { title: 'A Patron\'s Price', note: 'The power {name} draws on is asking for something in return, and the asking is getting louder.', objective: 'Discover what the patron wants', fits: ['warlock', 'arcanist'] },
  { title: 'Oath in Ashes', note: '{name} broke a sacred vow once. They want to make it right before the end.', objective: 'Find a shrine or elder of {name}\'s order', fits: ['warden', 'monk', 'vanguard'] },
  { title: 'The Missing Sibling', note: '{name}\'s younger sibling left home to chase adventure and never wrote back.', objective: 'Ask after the sibling in a settlement' },
  { title: 'A Song Unfinished', note: '{name} is writing the ballad of their life and needs a verse worth singing.', objective: 'Do something legendary together', fits: ['bard'] },
  { title: 'The Forbidden Page', note: '{name} saw one page of a forbidden tome and cannot stop thinking about the rest of it.', objective: 'Find a lead on the forbidden tome', fits: ['arcanist', 'warlock'] },
  { title: 'Home, Burned', note: '{name}\'s village was burned years ago. They never learned who gave the order.', objective: 'Find someone who remembers the burning', fits: ['ranger', 'warden', 'monk'] },
]

/** A personal quest for a companion, picked by class (stable per companion id). */
export function personalQuestFor(companion: Entity): Quest {
  const first = (companion.name || 'Companion').split(' ')[0]
  const arch = String(companion.archetype || '')
  const fitting = PERSONAL_QUESTS.filter((q) => !q.fits || q.fits.includes(arch))
  let h = 0
  for (const ch of companion.id) h = (h * 31 + ch.charCodeAt(0)) >>> 0
  const seed = fitting[h % fitting.length]
  const fill = (t: string) => t.replace(/\{name\}/g, first)
  return {
    id: `personal_${companion.id}`,
    title: `${first}: ${seed.title}`,
    status: 'active',
    note: fill(seed.note),
    description: fill(seed.note),
    category: 'companion',
    companionId: companion.id,
    objectives: [{ id: 'lead', text: fill(seed.objective), completed: false }],
    history: [{ text: fill(seed.note), status: 'active', timestamp: Date.now() }],
    startedAt: Date.now(),
  }
}

/** Every companion in the company (party or camp, not the player's own hero) carries a personal quest. */
export function ensurePersonalQuests(state: GameState): void {
  if (!state.quests) state.quests = []
  for (const id of [...(state.partyIds || []), ...(state.campPartyIds || [])]) {
    const e = state.entities[id]
    if (!e || e.isPlayer || id === state.leaderId || e.faction !== 'party' || e.summonerId) continue
    if (state.quests.some((q) => q.companionId === id)) continue
    state.quests.push(personalQuestFor(e))
  }
}
