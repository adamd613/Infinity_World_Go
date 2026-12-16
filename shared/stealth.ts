// Stealth: what enemies can see. Each enemy looks one way (facing) with a cone of sight, and notices
// anyone close by all around. Hidden heroes are seen only at shorter range. Sentries turn on a
// schedule outside combat, so sneaking past them is about timing as well as angles.
import type { Entity, GameState } from './types.js'
import { annotateLight, BRIGHT, seenLight, type Light } from './light.js'

export interface VisionShape {
  /** Degrees: 0 = north (-z), 90 = east (+x), 180 = south (+z), 270 = west (-x). */
  facing: number
  coneRange: number
  coneHalfAngle: number
  /** Noticed all around within this distance (hearing, peripheral sight). */
  nearRange: number
}

export const CONE_HALF_ANGLE = 55
/** In dim light enemies see this fraction as far. */
export const DIM_CONE_SCALE = 0.65
const SEEN = { cone: 8, near: 3.5 }
const SEEN_HIDDEN = { cone: 4.5, near: 1.5 }

function hashId(id: string): number {
  let h = 2166136261
  for (let i = 0; i < id.length; i++) h = Math.imul(h ^ id.charCodeAt(i), 16777619)
  return h >>> 0
}

/** An enemy's facing: stored, or a stable direction picked from its id. */
export function facingOf(en: Entity): number {
  if (typeof en.facing === 'number' && Number.isFinite(en.facing)) return ((en.facing % 360) + 360) % 360
  return (hashId(en.id) % 4) * 90
}

export function visionOf(en: Entity, targetHidden: boolean): VisionShape {
  const r = targetHidden ? SEEN_HIDDEN : SEEN
  return { facing: facingOf(en), coneRange: r.cone, coneHalfAngle: CONE_HALF_ANGLE, nearRange: r.near }
}

/** Angle in degrees, same convention as facing, from `from` toward `to`. */
export function bearing(from: { x: number; z: number }, to: { x: number; z: number }): number {
  const deg = (Math.atan2(to.x - from.x, -(to.z - from.z)) * 180) / Math.PI
  return (deg + 360) % 360
}

/**
 * Whether `en` would notice someone at `pt` (line of sight is checked by the caller). `light` is the
 * light where the target stands: in darkness only the close circle counts, in dim light the cone is shorter.
 */
export function inVision(en: Entity, pt: { x: number; z: number }, targetHidden: boolean, light: Light = BRIGHT): boolean {
  const v = visionOf(en, targetHidden)
  const dist = Math.hypot(pt.x - en.x, pt.z - en.z)
  if (dist <= v.nearRange) return true
  const seen = seenLight(en, light)
  if (seen === 0) return false
  const range = seen === 1 ? v.coneRange * DIM_CONE_SCALE : v.coneRange
  if (dist > range) return false
  const diff = Math.abs(((bearing(en, pt) - v.facing + 540) % 360) - 180)
  return diff <= v.coneHalfAngle
}

/** Sentries (about half the enemies, chosen by id) turn 90 degrees each time the world moves on out of combat. */
export function advanceSentries(state: GameState): void {
  if (state.combat?.active) return
  for (const en of Object.values(state.entities || {})) {
    if (!en || en.hp <= 0 || !(en.faction === 'enemy' || en.disposition === 'hostile')) continue
    if (hashId(en.id) % 2 !== 0) continue
    en.facing = (facingOf(en) + 90) % 360
  }
}

/** Writes a facing on every enemy that lacks one, so the client draws them looking the right way. */
export function ensureFacings(state: GameState): void {
  annotateLight(state)
  for (const en of Object.values(state.entities || {})) {
    if (!en || !(en.faction === 'enemy' || en.disposition === 'hostile')) continue
    if (typeof en.facing !== 'number') en.facing = facingOf(en)
  }
}
