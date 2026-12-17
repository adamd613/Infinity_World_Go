// Light and darkness. Each cell is bright (2), dim (1) or dark (0). Dark places (crypts, caves,
// dungeons, anything underground) start dark and are lit by braziers, campfires, lamps, fire on the
// ground and the party's torchbearer; night outdoors is dim. Darkness hides: enemies without
// darkvision see into dark cells only up close, and ranged attacks into darkness have disadvantage.
import type { Entity, GameState, SceneBlueprint } from './types.js'

export type Light = 0 | 1 | 2
export const DARK: Light = 0
export const DIM: Light = 1
export const BRIGHT: Light = 2

const DARK_THEME_RE = /crypt|cave|cavern|sewer|dungeon|catacomb|tomb|mine|abyss|vault|underdark|barrow/i

const LIT_INTERACTABLES: Record<string, [number, number]> = {
  brazier: [3, 6],
  campfire: [3, 6],
  portal: [2, 4],
  crystal_beacon: [2, 4],
  hanging_chandelier: [3, 5],
}
const LIT_OBSTACLES: Record<string, [number, number]> = {
  brazier_pedestal: [2, 4],
  gothic_candelabra: [2, 4],
  grand_chandelier: [3, 5],
  tiki_torch: [2, 4],
  street_lantern: [2, 4],
  street_light: [3, 5],
  cyber_street_light: [3, 5],
  gas_lamp: [2, 4],
  hearth_oven: [2, 4],
  incense_burner: [1, 3],
  lava_geyser: [2, 4],
  hellfire_pillar: [2, 4],
  magma_vent: [2, 4],
  glowing_spore_pod: [1, 3],
  lava: [1, 3],
}
const LIT_SURFACES: Record<string, [number, number]> = { fire: [1, 2], lava: [1, 3] }
/** The torch the party carries in the dark (matches the light drawn on the board). */
export const TORCH_RADII: [number, number] = [3, 5]

/** Open-air areas follow the world clock: dim from evening to before dawn (so sneaking is easier). */
export function syncDaylight(state: GameState): void {
  const sc = state.scene
  if (!sc || sc.isCamp || state.hour === undefined) return
  if (sc.ambient?.timeOfDay === 'underground' || DARK_THEME_RE.test(String(sc.theme || ''))) return
  const h = state.hour
  const tod: 'day' | 'dusk' | 'night' = h >= 19 || h < 5 ? 'night' : (h >= 17 || h < 7) ? 'dusk' : 'day'
  if (sc.ambient) sc.ambient.timeOfDay = tod
  else (sc as any).ambient = { timeOfDay: tod }
}

/** The light a scene has before any lamps: dark underground, dim at night, otherwise bright. */
export function baseLight(scene: SceneBlueprint): Light {
  if (scene.isCamp) return BRIGHT
  const tod = scene.ambient?.timeOfDay
  if (tod === 'underground' || DARK_THEME_RE.test(String(scene.theme || ''))) return DARK
  if (tod === 'night') return DIM
  return BRIGHT
}

/** Who carries the torch in dark places: the leader, or else the first conscious party member. */
export function torchbearerOf(state: GameState): Entity | undefined {
  const ids = state.partyIds || []
  const order = state.leaderId && ids.includes(state.leaderId) ? [state.leaderId, ...ids] : ids
  for (const id of order) {
    const e = state.entities[id]
    if (e && e.hp > 0) return e
  }
  return undefined
}

/** Per-cell light for the current scene, row by row (index z * width + x). */
export function computeLightMap(state: GameState, includeTorch = true): Uint8Array | null {
  const scene = state.scene
  if (!scene) return null
  const w = scene.width
  const d = scene.depth
  const base = baseLight(scene)
  const map = new Uint8Array(w * d).fill(base)
  if (base === BRIGHT) return map
  const lightUp = (cx: number, cz: number, [bright, dim]: [number, number]) => {
    const r = Math.ceil(dim)
    for (let z = Math.max(0, cz - r); z <= Math.min(d - 1, cz + r); z++) {
      for (let x = Math.max(0, cx - r); x <= Math.min(w - 1, cx + r); x++) {
        const dist = Math.hypot(x - cx, z - cz)
        const lv = dist <= bright ? BRIGHT : dist <= dim ? DIM : DARK
        const i = z * w + x
        if (lv > map[i]) map[i] = lv
      }
    }
  }
  for (const it of scene.interactables || []) {
    const radii = LIT_INTERACTABLES[it.type]
    if (radii && it.state !== 'unlit' && !it.hidden) lightUp(it.x, it.z, radii)
  }
  for (const o of scene.obstacles || []) {
    const radii = LIT_OBSTACLES[o.type]
    if (radii) lightUp(o.x + Math.floor((o.w ?? 1) / 2), o.z + Math.floor((o.d ?? 1) / 2), radii)
  }
  for (const s of scene.surfaces || []) {
    const radii = LIT_SURFACES[s.type]
    if (radii) lightUp(s.x, s.z, radii)
  }
  if (base === DARK && includeTorch) {
    const tb = torchbearerOf(state)
    if (tb) lightUp(tb.x, tb.z, TORCH_RADII)
  }
  return map
}

export function lightAt(map: Uint8Array | string | null | undefined, scene: SceneBlueprint | null | undefined, x: number, z: number): Light {
  if (!map || !scene || x < 0 || z < 0 || x >= scene.width || z >= scene.depth) return BRIGHT
  const v = typeof map === 'string' ? Number(map[z * scene.width + x]) : map[z * scene.width + x]
  return (v === 0 || v === 1 ? v : BRIGHT) as Light
}

const DARKVISION_RACES = ['elf', 'dwarf', 'gnome', 'half_orc', 'half-orc', 'orc', 'tiefling', 'drow', 'duergar', 'goblin']
const DARKVISION_RE = /skelet|zombie|ghoul|ghast|wight|wraith|lich|undead|vampire|demon|devil|fiend|imp\b|drow|duergar|goblin|hobgoblin|bugbear|kobold|orc|spider|troll|beholder|mind flayer|illithid|hag|owlbear|gnoll|shadow|bat\b|rat\b/i

/** Elves, dwarves, undead, fiends and most things that live underground see in the dark. */
export function hasDarkvision(en: Entity): boolean {
  if (en.darkvision !== undefined) return en.darkvision
  // Devil's Sight: a Warlock's patron lets them see in the dark from level 2.
  if (en.faction === 'party' && en.archetype === 'warlock' && (en.level || 1) >= 2) return true
  const race = String(en.race || '').toLowerCase()
  if (DARKVISION_RACES.some((r) => race.includes(r))) return true
  return DARKVISION_RE.test(`${en.name || ''} ${en.template || ''} ${en.role || ''}`)
}

/** How well `viewer` can see a cell at light level `light`: darkvision treats dark as dim and dim as bright. */
export function seenLight(viewer: Entity, light: Light): Light {
  return hasDarkvision(viewer) ? (Math.min(BRIGHT, light + 1) as Light) : light
}

function torchLight(dist: number): Light {
  return dist <= TORCH_RADII[0] ? BRIGHT : dist <= TORCH_RADII[1] ? DIM : DARK
}

/** Light at a cell from what's written in the scene: the fixed light map plus the party's torch. */
export function sceneLightAt(scene: SceneBlueprint | null | undefined, x: number, z: number): Light {
  if (!scene?.lightMap) return BRIGHT
  const fixed = lightAt(scene.lightMap, scene, x, z)
  if (!scene.torch) return fixed
  return Math.max(fixed, torchLight(Math.hypot(x - scene.torch.x, z - scene.torch.z))) as Light
}

/**
 * Writes the light into the state for the client and the rules: the fixed light map (lamps, fires),
 * where the party's torch is, and each creature's darkvision. The torch is kept apart so the board
 * can light it around the torchbearer as they walk.
 */
export function annotateLight(state: GameState): void {
  if (!state.scene) return
  syncDaylight(state)
  const dark = baseLight(state.scene) !== BRIGHT
  const map = dark ? computeLightMap(state, false) : null
  state.scene.lightMap = map ? Array.from(map).join('') : undefined
  const tb = dark && baseLight(state.scene) === DARK ? torchbearerOf(state) : undefined
  state.scene.torch = tb ? { x: tb.x, z: tb.z, bearerId: tb.id } : undefined
  for (const en of Object.values(state.entities || {})) {
    if (en && en.darkvision === undefined && hasDarkvision(en)) en.darkvision = true
  }
}
