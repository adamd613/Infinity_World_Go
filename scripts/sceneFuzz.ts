// Generates many scenes across every theme and checks that every foe, NPC and exit can be reached
// from where the party enters, that nobody stands inside an obstacle or on another unit.
// Usage: npx tsx scripts/sceneFuzz.ts [perTheme=30] [seed=1]
import { generateScene, sanitizeSpec, THEMES } from '../shared/sceneBuilder.js'
import { buildGrid, flood, isWalkable } from '../shared/grid.js'

const PER = Number(process.argv[2] || 30)
let seed = Number(process.argv[3] || 1)
Math.random = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
let clock = 1700000000000
Date.now = () => clock++
const problems = new Map<string, string[]>()
const add = (k: string, ex: string) => { const a = problems.get(k) || []; a.push(ex); problems.set(k, a) }
for (const theme of THEMES) {
  for (let i = 0; i < PER; i++) {
    const difficulty = (['light', 'medium', 'hard', 'boss'] as const)[i % 4]
    let scene: any
    try {
      scene = generateScene(sanitizeSpec({ theme, difficulty, partyLevel: 1 + (i % 5), name: `${theme} ${i}` } as any))
    } catch (e: any) { add(`generateScene threw`, `${theme}: ${e.message}`); continue }
    const g = buildGrid(scene)
    const start = scene.partySpawns?.[0]
    if (!start) { add('no party spawn', theme); continue }
    const f = flood(g, start)
    const reach = (x: number, z: number) => x >= 0 && z >= 0 && x < g.w && z < g.d && Number.isFinite(f.dist[z * g.w + x])
    const near = (x: number, z: number) => reach(x, z) || [[1,0],[-1,0],[0,1],[0,-1],[1,1],[1,-1],[-1,1],[-1,-1]].some(([a,b]) => reach(x+a, z+b))
    const cells = new Map<string, string>()
    const units = [...(scene.enemies || []).map((e: any) => ({ ...e, kind: 'foe' })), ...(scene.npcs || []).map((e: any) => ({ ...e, kind: 'npc' })), ...(scene.partySpawns || []).map((p: any, j: number) => ({ ...p, name: `spawn${j}`, kind: 'spawn' }))]
    for (const u of units) {
      const k = `${u.x},${u.z}`
      if (cells.has(k)) add(`${u.kind} shares a cell with ${cells.get(k)}`, `${theme}/${difficulty} #${i} ${u.name}@${k}`)
      cells.set(k, u.kind)
      if (!isWalkable(g, u.x, u.z)) add(`${u.kind} inside an obstacle`, `${theme}/${difficulty} #${i} ${u.name}@${k}`)
      else if (!reach(u.x, u.z)) add(`${u.kind} unreachable from the party`, `${theme}/${difficulty} #${i} ${u.name}@${k}`)
    }
    let stranded = 0, at = ''
    for (let z = 0; z < g.d; z++) for (let x = 0; x < g.w; x++) if (isWalkable(g, x, z) && !reach(x, z)) { stranded++; at ||= `${x},${z}` }
    if (stranded) add('walkable floor cut off from the party', `${theme}/${scene.layout ?? ''} #${i} ${stranded} cells e.g. ${at}`)
    for (const ex of scene.exits || []) if (!near(ex.x, ex.z)) add('exit unreachable', `${theme} #${i} ${ex.label}@${ex.x},${ex.z}`)
    for (const it of scene.interactables || []) if (!it.hidden && !near(it.x, it.z)) add('interactable unreachable', `${theme} #${i} ${it.type}@${it.x},${it.z}`)
  }
}
console.log(`scenes ${THEMES.length * PER}`)
for (const [k, v] of problems) console.log(`${v.length}\t${k}\t e.g. ${v.slice(0, 3).join(' | ')}`)
