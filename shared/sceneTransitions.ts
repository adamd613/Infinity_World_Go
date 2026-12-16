/**
 * Area transitions: what an exit looks like (portal, door, path, stairs), where a way back
 * appears when the party reaches a new area, and how both ends of a walked route stay linked.
 */
import type { Exit, ExitKind, GridPoint, PendingTravel, SceneBlueprint, Theme } from './types.js'
import { buildGrid, flood, idx, isWalkable } from './grid.js'

export type ExitSide = 'north' | 'south' | 'east' | 'west'
export const EXIT_SIDES: ExitSide[] = ['north', 'south', 'east', 'west']

const OPPOSITE: Record<ExitSide, ExitSide> = { north: 'south', south: 'north', east: 'west', west: 'east' }
export const oppositeSide = (s: ExitSide): ExitSide => OPPOSITE[s]

/** Themes where moving between areas is normally through built doors, hatches or gates. */
const INDOOR_THEMES = new Set<Theme>(['crypt', 'tavern', 'temple', 'castle', 'sewer', 'space', 'steampunk'])
/** Themes where reality itself is thin, so a rift or portal is the natural way out. */
const ARCANE_THEMES = new Set<Theme>(['astral', 'celestial', 'abyssal', 'sanguine'])

const PORTAL_WORDS = /\b(portal|rift|waygate|warp|teleport\w*|vortex|nexus|veil|fissure|stargate|tele-?node|gateway to|dimensional|planar|astral gate|moongate|mirror)\b/i
const STAIRS_WORDS = /\b(stair\w*|steps|ladder|descent|descend\w*|ascend\w*|spiral|lift|elevator|shaft|trapdoor|well shaft)\b/i
const DOOR_WORDS = /\b(doors?|doorway|hatch|airlock|threshold|vault door|portcullis|gate|gates|entrance|cellar|hall|chamber|corridor|passageway|bulkhead|archway)\b/i
const PATH_WORDS = /\b(path|trail|road|pass|bridge|track|route|crossing|ford|street|alley|avenue|lane|causeway|tunnel|cave mouth|clearing|shore|beach|dunes?|ridge|valley|river|riverbank|outskirts|woods|forest|field|meadow|gangway|dock|pier)\b/i

/**
 * Pick a transition style that fits the label and the environment. Explicit words in the
 * exit's name win ("Cellar Stairs" is stairs, "Shimmering Rift" is a portal); otherwise
 * indoor themes use doors, arcane realms use portals, and the outdoors uses open paths.
 */
export function inferExitKind(label: string, leadsTo: string, theme: Theme | string | undefined): ExitKind {
  const text = `${label} ${leadsTo}`
  if (PORTAL_WORDS.test(label)) return 'portal'
  if (STAIRS_WORDS.test(label)) return 'stairs'
  if (DOOR_WORDS.test(label)) return 'door'
  if (PATH_WORDS.test(label)) return 'path'
  if (PORTAL_WORDS.test(text)) return 'portal'
  const t = (theme || '') as Theme
  if (ARCANE_THEMES.has(t)) return 'portal'
  if (INDOOR_THEMES.has(t)) return 'door'
  if (t === 'cavern' && STAIRS_WORDS.test(text)) return 'stairs'
  return 'path'
}

/** Edge an exit sits on, from its stored side or its position. */
export function exitSideOf(ex: Pick<Exit, 'x' | 'z' | 'side'>, w: number, d: number): ExitSide {
  if (ex.side && EXIT_SIDES.includes(ex.side)) return ex.side
  const dist: [ExitSide, number][] = [
    ['north', ex.z],
    ['south', d - 1 - ex.z],
    ['west', ex.x],
    ['east', w - 1 - ex.x],
  ]
  dist.sort((a, b) => a[1] - b[1])
  return dist[0][0]
}

/** Fill in kind/side on every exit of a scene (older saves and AI specs may omit them). */
export function normalizeSceneExits(scene: SceneBlueprint): void {
  for (const ex of scene.exits || []) {
    if (!ex.side) ex.side = exitSideOf(ex, scene.width, scene.depth)
    if (!ex.kind) ex.kind = inferExitKind(ex.label || '', ex.leadsTo || '', scene.theme)
  }
}

function hashSeed(s: string): number {
  let h = 2166136261
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i)
    h = Math.imul(h, 16777619)
  }
  return h >>> 0
}

export function seededRng(seed: string): () => number {
  let a = hashSeed(seed) || 1
  return () => {
    a |= 0
    a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const edgeDistance = (side: ExitSide, x: number, z: number, w: number, d: number) =>
  side === 'north' ? z : side === 'south' ? d - 1 - z : side === 'west' ? x : w - 1 - x

/**
 * Choose a reachable cell near the preferred map edge for a new exit (the way back). It must be
 * walkable, connected to the party's entry area, have room around it, and keep clear of other
 * exits and of enemies so the party never arrives inside a fight. Position along the edge is
 * varied by the seed so arrivals don't always land in the same spot.
 */
export function findEdgeExitCell(scene: SceneBlueprint, preferred: ExitSide | undefined, seed: string): { cell: GridPoint; side: ExitSide } | null {
  const w = scene.width
  const d = scene.depth
  const grid = buildGrid(scene)
  const rng = seededRng(seed)

  // Flood from the builder's entry spawns (always kept clear) to find the main walkable region.
  let start: GridPoint | null = null
  for (const sp of scene.partySpawns || []) {
    if (isWalkable(grid, sp.x, sp.z)) {
      start = sp
      break
    }
  }
  if (!start) {
    for (let i = 0; i < w * d && !start; i++) if (Number.isFinite(grid.cost[i])) start = { x: i % w, z: Math.floor(i / w) }
  }
  if (!start) return null
  const field = flood(grid, start)

  const walkableNeighbours = (x: number, z: number) => {
    let n = 0
    for (let dx = -1; dx <= 1; dx++)
      for (let dz = -1; dz <= 1; dz++) {
        if (!dx && !dz) continue
        if (isWalkable(grid, x + dx, z + dz) && Number.isFinite(field.dist[idx(grid, x + dx, z + dz)])) n++
      }
    return n
  }
  const nearOther = (x: number, z: number) =>
    (scene.exits || []).some((e) => Math.max(Math.abs(e.x - x), Math.abs(e.z - z)) < 4) ||
    (scene.enemies || []).some((e) => Math.max(Math.abs(e.x - x), Math.abs(e.z - z)) < 5) ||
    (scene.interactables || []).some((it) => it.x === x && it.z === z)

  const sideOrder: ExitSide[] = preferred
    ? [preferred, ...EXIT_SIDES.filter((s) => s !== preferred).sort(() => rng() - 0.5)]
    : [...EXIT_SIDES].sort(() => rng() - 0.5)

  for (const side of sideOrder) {
    const cands: { p: GridPoint; e: number }[] = []
    for (let z = 0; z < d; z++)
      for (let x = 0; x < w; x++) {
        const i = idx(grid, x, z)
        if (!Number.isFinite(field.dist[i]) || !isWalkable(grid, x, z)) continue
        if (grid.heights && grid.heights[i] < 0) continue
        if (walkableNeighbours(x, z) < 3 || nearOther(x, z)) continue
        // Stay off the extreme corners so the exit reads as being "on" this side.
        const along = side === 'north' || side === 'south' ? x : z
        const len = side === 'north' || side === 'south' ? w : d
        if (along < 2 || along > len - 3) continue
        cands.push({ p: { x, z }, e: edgeDistance(side, x, z, w, d) })
      }
    if (!cands.length) continue
    const best = Math.min(...cands.map((c) => c.e))
    // Only accept this side if something reachable actually gets close to its edge.
    const limit = Math.floor((side === 'north' || side === 'south' ? d : w) / 3)
    if (best > limit) continue
    const band = cands.filter((c) => c.e <= best + 1)
    const pick = band[Math.floor(rng() * band.length)]
    return { cell: pick.p, side }
  }
  return null
}

export function returnExitLabel(kind: ExitKind, originName: string): string {
  const name = originName.length > 28 ? `${originName.slice(0, 27)}…` : originName
  switch (kind) {
    case 'door':
      return `Door back to ${name}`
    case 'stairs':
      return `Stairs to ${name}`
    case 'portal':
      return `Portal to ${name}`
    default:
      return `Path to ${name}`
  }
}

/** The kind of the way back: magic links stay magic both ways; otherwise fit the new place. */
export function returnExitKind(departKind: ExitKind | undefined, destTheme: Theme | string | undefined): ExitKind {
  if (departKind === 'portal') return 'portal'
  if (departKind === 'stairs') return 'stairs'
  return inferExitKind('', '', destTheme)
}

const BACK_PLACEHOLDER = /^(?:back\s+the\s+way\s+the\s+party\s+came|the\s+way\s+you\s+came|previous_location|back)$/i
const PLACEHOLDER_DEST = /^(?:back\s+the\s+way\s+the\s+party\s+came|the\s+way\s+you\s+came|deeper\s+into\s+the\s+unknown|somewhere\s+unknown|previous_location|unknown|onward)$/i

/**
 * Called as the party enters `dest` from `origin`. Makes sure both ends of the route are linked:
 * the exit they used now leads to `dest`, and `dest` has a way back to `origin` (added near the
 * edge opposite the one they left by when it doesn't exist yet). Returns the cell the party
 * should arrive next to, or null to use the scene's default entry.
 */
export function linkArrival(
  origin: SceneBlueprint | null | undefined,
  dest: SceneBlueprint,
  travel: PendingTravel | undefined,
  allowCreate: boolean
): GridPoint | null {
  normalizeSceneExits(dest)
  if (!origin || origin.id === dest.id) return null
  if (!dest.exits) dest.exits = []

  const originName = (origin.name || '').toLowerCase().trim()
  let back =
    dest.exits.find((e) => e.linkedSceneId === origin.id) ||
    dest.exits.find((e) => !e.linkedSceneId && (e.leadsTo || '').toLowerCase().trim() === originName)

  // Scene specs often include a generic "the way you came" exit: adopt it as the way back,
  // moving it to the edge that matches the direction the party actually came from.
  const placeholderBack = !back && allowCreate
    ? dest.exits.find((e) => !e.linkedSceneId && BACK_PLACEHOLDER.test((e.leadsTo || '').trim()))
    : undefined
  if (placeholderBack) {
    const preferred = travel?.side ? oppositeSide(travel.side) : undefined
    const kind = returnExitKind(travel?.kind, dest.theme)
    if (preferred && placeholderBack.side !== preferred) {
      dest.exits = dest.exits.filter((e) => e !== placeholderBack)
      const spot = findEdgeExitCell(dest, preferred, `${dest.id}|${origin.id}`)
      dest.exits.push(placeholderBack)
      if (spot) {
        placeholderBack.x = spot.cell.x
        placeholderBack.z = spot.cell.z
        placeholderBack.side = spot.side
      }
    }
    placeholderBack.kind = kind
    placeholderBack.label = returnExitLabel(kind, origin.name)
    placeholderBack.isReturn = true
    back = placeholderBack
  }

  if (!back && allowCreate) {
    const preferred = travel?.side ? oppositeSide(travel.side) : undefined
    const spot = findEdgeExitCell(dest, preferred, `${dest.id}|${origin.id}`)
    if (spot) {
      const kind = returnExitKind(travel?.kind, dest.theme)
      back = {
        id: `${dest.id}_back_${origin.id}`.slice(0, 80),
        x: spot.cell.x,
        z: spot.cell.z,
        label: returnExitLabel(kind, origin.name),
        leadsTo: origin.name,
        kind,
        side: spot.side,
        linkedSceneId: origin.id,
        isReturn: true,
      }
      dest.exits.push(back)
    }
  }
  if (back) {
    back.linkedSceneId = origin.id
    if (!back.leadsTo || PLACEHOLDER_DEST.test(back.leadsTo.trim())) back.leadsTo = origin.name
  }

  if (travel) {
    const used = (origin.exits || []).find((e) => e.id === travel.exitId)
    if (used) {
      used.linkedSceneId = dest.id
      used.leadsTo = dest.name
    }
  }
  return back ? { x: back.x, z: back.z } : null
}
