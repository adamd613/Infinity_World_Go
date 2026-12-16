// How the client should present a DM reply, BG3 style:
//   ambient   - a passing line; subtitle that fades, play never stops
//   narration - scene-setting or an action's outcome; lingers, then choices slide up
//   dialogue  - a conversation with a speaker; cinematic mode, camera on the speaker
//   event     - a dramatic beat that needs a decision; cinematic mode without a single speaker
import type { DMRequest, DMResponse, GameState } from '../shared/types.js'

export type PresentationMode = 'ambient' | 'narration' | 'dialogue' | 'event'

export interface Presentation {
  mode: PresentationMode
  speakerId?: string
  speakerName?: string
}

const TAG = /^\s*\[\[\s*(ambient|narration|dialogue|event)\s*(?::\s*([^\]\n]{1,60}))?\]\]\s*\n?/i
const ANY_TAG = /\[\[\s*(?:ambient|narration|dialogue|event)[^\]]*\]\]\s*/gi

/** Strips the model's leading [[mode: Speaker]] tag; returns it if present. */
export function extractPresentationTag(narration: string): { text: string; mode?: PresentationMode; speaker?: string } {
  const m = TAG.exec(narration || '')
  const text = (narration || '').replace(ANY_TAG, '').trim()
  if (!m) return { text }
  return { text, mode: m[1].toLowerCase() as PresentationMode, speaker: m[2]?.trim() }
}

function hasChoices(text: string): boolean {
  return /^\s*(?:[-•*]|\d+[.)])?\s*\**\[[^\]]{1,75}\]/m.test(text)
}

function sceneSpeakers(state: GameState) {
  return Object.values(state.entities || {}).filter(
    (e: any) => e && e.hp > 0 && !(state.partyIds || []).includes(e.id) && (e.faction === 'npc' || e.isNpc || e.faction === 'enemy'),
  ) as any[]
}

function findSpeaker(state: GameState, name: string | undefined, text: string, message: string) {
  const people = sceneSpeakers(state)
  const lower = (s: string) => (s || '').toLowerCase()
  if (name) {
    const exact = people.find((p) => lower(p.name) === lower(name)) || people.find((p) => lower(p.name).includes(lower(name).split(' ')[0]))
    if (exact) return exact
  }
  // The NPC the player addressed, else the first NPC named in the reply.
  return people.find((p) => lower(message).includes(lower(p.name).split(' ')[0]))
    || people.find((p) => p.faction === 'npc' && lower(text).includes(lower(p.name).split(' ')[0]))
}

export function classifyPresentation(
  req: Pick<DMRequest, 'kind' | 'message' | 'state'>,
  resp: DMResponse,
  tag: { mode?: PresentationMode; speaker?: string },
): Presentation {
  const state = req.state
  const text = resp.narration || ''
  const words = text.split(/\s+/).filter(Boolean).length
  const inCombat = !!state?.combat?.active
  const effects = (resp.effects || []) as any[]
  const quoted = /["“][^"”]{12,}["”]/.test(text)
  let mode: PresentationMode | undefined = tag.mode

  // Combat stays on the tactical view; travel and combat starts are scene beats.
  if (inCombat || effects.some((e) => e.type === 'start_combat')) mode = 'ambient'
  else if (effects.some((e) => e.type === 'new_scene')) mode = 'narration'
  if (!mode) {
    if (quoted && hasChoices(text) && (req.kind === 'interact' || /\b(talk|ask|say|tell|speak|greet|persuade|threaten|bribe)\b/i.test(req.message || ''))) mode = 'dialogue'
    else if (!hasChoices(text) && words <= 70) mode = 'ambient'
    else mode = 'narration'
  }
  // A cinematic needs choices to answer; without them it is just narration.
  if ((mode === 'dialogue' || mode === 'event') && !hasChoices(text)) mode = 'narration'

  const out: Presentation = { mode }
  if (mode === 'dialogue' && state) {
    const sp = findSpeaker(state, tag.speaker, text, req.message || '')
    if (sp) {
      out.speakerId = sp.id
      out.speakerName = sp.name
    } else if (tag.speaker) {
      out.speakerName = tag.speaker
    } else {
      out.mode = 'event'
    }
  }
  return out
}
