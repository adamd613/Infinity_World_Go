// Plays whole campaigns through the rules engine with no AI: explore, fight every fight to the end,
// loot, take exits into freshly generated areas, camp, rest, level up. Checks the state after every
// step and reports anything broken. Usage: npx tsx scripts/playthrough.ts [campaigns=6] [areas=5] [seed]
import { createPartyMember } from '../shared/rules.js'
import { isMerchant } from '../shared/trade.js'
import { writeFileSync } from 'node:fs'
import { executeGameAction } from '../server/gameEngine.js'
import { createStarterGameState, applyEffect, rationsHeld } from '../shared/state.js'
import { generateScene, sanitizeSpec } from '../shared/sceneBuilder.js'
import { ABILITIES } from '../shared/rules.js'
import { buildGrid, isWalkable, flood, adjacentReachable, pathTo } from '../shared/grid.js'

const CAMPAIGNS = Number(process.argv[2] || 6)
const AREAS = Number(process.argv[3] || 5)
let seed = Number(process.argv[4] || 1)
const rand = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
Math.random = rand
// Scene and actor IDs include timestamps, and feed into procedural generation.
let clock = 1700000000000
Date.now = () => clock++
const THEMES = ['crypt', 'forest', 'cavern', 'ruins', 'village', 'swamp', 'temple', 'castle', 'sewer', 'desert', 'tavern', 'glacier']

type Problem = { campaign: number; area: number; step: number; what: string }
const problems: Problem[] = []
const stats = { lowestHpPct: [] as number[], downs: 0, fedNights: 0, hungryNights: 0, heals: 0, potions: 0, byDiff: {} as Record<string, [number, number]>, steps: 0, fights: 0, victories: 0, wipes: 0, areas: 0, camps: 0, levelUps: 0, loots: 0, stuck: 0, errors: 0, msgs: new Map<string, number>() }

let lastAct = ''
function act(state: any, payload: any): any {
  stats.steps++
  lastAct = payload.action
  ;((globalThis as any).__hist ||= []).push(`${payload.action} ${payload.abilityId || ''} ${payload.actorId || ''}->${payload.targetId || ''} ${payload.targetX ?? ''},${payload.targetZ ?? ''}`)
  if ((globalThis as any).__hist.length > 30) (globalThis as any).__hist.shift()
  const out = executeGameAction({ ...payload, state } as any)
  for (const m of out.systemMessages || []) stats.msgs.set(m.replace(/\d+/g, '#').slice(0, 90), (stats.msgs.get(m.replace(/\d+/g, '#').slice(0, 90)) || 0) + 1)
  return out
}

const party = (s: any) => (s.partyIds || []).map((id: string) => s.entities[id]).filter(Boolean)
const hostiles = (s: any) => Object.values(s.entities).filter((e: any) => e && e.hp > 0 && (e.faction === 'enemy' || e.disposition === 'hostile')) as any[]
// Party members and peaceful NPCs can be squeezed past, as the engine allows.
const friendsOf = (s: any) => Object.values(s.entities).filter((e: any) => e && e.hp > 0 && (e.faction === 'party' || (e.faction === 'npc' && e.disposition !== 'hostile'))).map((e: any) => e.id)
const cheb = (a: any, b: any) => Math.max(Math.abs(a.x - b.x), Math.abs(a.z - b.z))

function check(s: any, ctx: Omit<Problem, 'what'>) {
  const add = (what: string) => problems.push({ ...ctx, what })
  const sc = s.scene
  if (!sc) return add('no scene')
  const occupied = new Map<string, string>()
  for (const e of Object.values(s.entities) as any[]) {
    if (!e) continue
    for (const k of ['hp', 'maxHp', 'x', 'z']) if (!Number.isFinite(e[k])) add(`${e.name}: ${k} is ${e[k]}`)
    if (e.hp > e.maxHp) add(`${e.name}: hp ${e.hp} > max ${e.maxHp}`)
    if (e.hp < 0) add(`${e.name}: hp below 0 (${e.hp})`)
    if (e.x < 0 || e.z < 0 || e.x >= sc.width || e.z >= sc.depth) add(`${e.name} off the map at ${e.x},${e.z}`)
    if (e.hp > 0) {
      const key = `${e.x},${e.z}`
      if (occupied.has(key) && process.env.SHOW_OVERLAP && !(globalThis as any).__shown) { (globalThis as any).__shown = 1; console.log('OVERLAP ' + e.name + ' / ' + occupied.get(key) + ' at ' + key + ' after ' + lastAct + ':\n' + s.log.slice(-10).map((l: any) => '  ' + String(l.text).slice(0, 200)).join('\n')) }
      if (occupied.has(key)) add(`${e.name} and ${occupied.get(key)} share a cell after ${lastAct} (${e.faction}/${(s.entities[Object.keys(s.entities).find((k) => s.entities[k].name === occupied.get(key)) || '']?.faction)}) in ${sc.isCamp ? 'camp' : sc.theme}`)
      occupied.set(key, e.name)
    }
  }
  const g = buildGrid(sc)
  for (const e of Object.values(s.entities) as any[]) {
    if (e && e.hp > 0 && !isWalkable(g, e.x, e.z)) add(`${e.name} stands inside an obstacle at ${e.x},${e.z} in ${sc.theme} after ${lastAct} (${sc.surfaces?.find((t: any) => t.x === e.x && t.z === e.z)?.type ?? "solid"})`)
  }
  // Every living foe must be reachable from the party, or a fight can never end.
  const lead = party(s).find((p: any) => p.hp > 0)
  if (lead && !sc.isCamp) {
    const f = flood(g, { x: lead.x, z: lead.z })
    const ok = (x: number, z: number) => x >= 0 && z >= 0 && x < g.w && z < g.d && Number.isFinite(f.dist[z * g.w + x])
    for (const e of hostiles(s)) {
      if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([a, b]) => ok(e.x + a, e.z + b))) {
        const k = `${sc.id}|${e.id}`
        if (!(globalThis as any).__walled?.has(k)) {
          ;((globalThis as any).__walled ||= new Set()).add(k)
          if (process.env.DUMP_WALLED) writeFileSync(process.env.DUMP_WALLED, JSON.stringify({ scene: sc, hero: { x: lead.x, z: lead.z }, foe: { x: e.x, z: e.z }, history: (globalThis as any).__hist }))
          add(`${e.name} walled off from the party after ${lastAct} in ${sc.theme}/${sc.layout ?? ''} (${(s.log || []).slice(-3).map((l: any) => String(l.text).slice(0, 80)).join(' | ')})`)
        }
      }
    }
  }
  if (s.combat?.active) {
    const order = s.combat.order || []
    if (!order.length) add('combat active with empty order')
    for (const id of order) if (!s.entities[id]) add(`combat order has missing entity ${id}`)
    if (!hostiles(s).length) add('combat still active with no hostiles')
  }
  for (const l of (s.log || []).slice(-6)) {
    if (/undefined|NaN|\[object Object\]/.test(l.text || '')) add(`log text: ${String(l.text).slice(0, 120)}`)
  }
}

let currentDiff = 'start'
function newArea(s: any, partyLevel: number) {
  const theme = THEMES[Math.floor(rand() * THEMES.length)]
  currentDiff = ['light', 'medium', 'hard'][Math.floor(rand() * 3)]
  // BOSS_RATE=0.3 makes about that share of areas boss fights, to check boss balance.
  if (process.env.BOSS_RATE && rand() < Number(process.env.BOSS_RATE)) currentDiff = 'boss'
  const scene = generateScene(sanitizeSpec({ theme, difficulty: currentDiff, partyLevel, name: `${theme} test ${stats.areas}` }))
  applyEffect(s, { type: 'new_scene', scene } as any)
}

function attackPick(hero: any): string {
  const abs: string[] = hero.abilities || []
  return abs.find((a) => /strike|attack|blast|bolt|shot|javelin|slash|stab|smite/.test(a) && (hero.abilityUses?.[a] ?? 1) > 0) || 'basic_attack'
}

// Nearest foe the hero can actually get next to (or shoot at), as a player would choose.
function pickFoe(s: any, hero: any): any {
  const g = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [hero.id] })
  const f = flood(g, { x: hero.x, z: hero.z })
  const foes = hostiles(s).map((e: any) => ({ e, d: Math.min(...adjacentReachable(g, f, e, 1).map((p) => f.dist[p.z * g.w + p.x]), cheb(e, hero) <= 1 ? 0 : Infinity) }))
  foes.sort((a, b) => a.d - b.d || cheb(a.e, hero) - cheb(b.e, hero))
  return foes[0]?.e
}

function walkTo(s: any, hero: any, x: number, z: number) {
  return act(s, { action: 'move', actorId: hero.id, targetX: x, targetZ: z }).state
}

function fight(s: any, ctx: Omit<Problem, 'what'>): any {
  stats.fights++
  let lowest = 1
  const downed = new Set<string>()
  let guard = 0
  let lastSig = ''
  let same = 0
  while (s.combat?.active && guard++ < 400 && s.combat.round < 60) {
    const hpNow = party(s).reduce((a: number, p: any) => a + Math.max(0, p.hp), 0) / Math.max(1, party(s).reduce((a: number, p: any) => a + p.maxHp, 0))
    lowest = Math.min(lowest, hpNow)
    for (const p of party(s)) if (p.hp <= 0) downed.add(p.id)
    const order = s.combat.order
    const curId = order[s.combat.turnIndex] || order[0]
    const cur = s.entities[curId]
    if (!cur || cur.faction !== 'party') {
      // The engine runs enemy turns itself; if we are stuck on one, nudge with end_turn.
      s = act(s, { action: 'end_turn', actorId: curId }).state
    } else if (cur.hp <= 0) {
      s = act(s, { action: 'end_turn', actorId: cur.id }).state
    } else {
      // Look after the party first: heal whoever is lowest when someone is badly hurt.
      const hurt = party(s).filter((p: any) => p.hp < p.maxHp * 0.4).sort((a: any, b: any) => a.hp / a.maxHp - b.hp / b.maxHp)[0]
      const healAb = (cur.abilities || []).find((a: string) => ABILITIES[a]?.kind === 'heal' && (cur.abilityUses?.[a] ?? 1) > 0)
      const potion = (s.inventory || []).find((it: any) => /potion of healing|healing potion|health potion/i.test(it.name || it))
      let acted = false
      if (hurt && healAb) {
        const r = act(s, { action: 'ability', actorId: cur.id, abilityId: healAb, targetId: ABILITIES[healAb].target === 'self' ? cur.id : hurt.id })
        acted = r.state.log.length !== s.log.length
        s = r.state
        if (acted) stats.heals++
      } else if (hurt && potion && hurt.id === cur.id) {
        s = act(s, { action: 'use_item', actorId: cur.id, itemName: potion.name || potion, targetId: cur.id }).state
        stats.potions++
      }
      const foe = pickFoe(s, s.entities[cur.id])
      if (!foe) break
      if (s.entities[cur.id].hp > 0) {
        const before = s.log.length
        const r = act(s, { action: 'ability', actorId: cur.id, abilityId: attackPick(s.entities[cur.id]), targetId: foe.id })
        s = r.state
        // Too far to strike this turn: close the distance as far as movement allows, like a player would.
        if ((r.systemMessages || []).some((m: string) => /Out of range|cannot reach|No clear shot|Line of sight blocked/.test(m))) {
          const me = s.entities[cur.id]
          const left = s.combat.combatantResources?.[me.id]?.movementLeft ?? 0
          const g = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [me.id], passThrough: friendsOf(s) })
          const f = flood(g, { x: me.x, z: me.z })
          const goal = adjacentReachable(g, f, foe, 1)[0]
          const path = goal ? pathTo(g, f, goal) : null
          if (path && left > 0) {
            let stop: any = null
            for (const p of path) { if (f.dist[p.z * g.w + p.x] <= left && !g.noStop?.has(p.z * g.w + p.x)) stop = p }
            if (stop) s = act(s, { action: 'move', actorId: me.id, targetX: stop.x, targetZ: stop.z }).state
          }
        }
        void before
      }
      s = act(s, { action: 'end_turn', actorId: cur.id }).state
    }
    check(s, ctx)
    const sig = JSON.stringify([s.combat?.turnIndex, s.combat?.round, Object.values(s.entities).map((e: any) => [e.hp, e.x, e.z])])
    same = sig === lastSig ? same + 1 : 0
    lastSig = sig
    if (same > 12) {
      problems.push({ ...ctx, what: `combat stuck: round ${s.combat.round}, turn of ${s.entities[order[s.combat.turnIndex]]?.name}; last log: ${s.log.slice(-2).map((l: any) => l.text).join(' | ').slice(0, 200)}` })
      stats.stuck++
    if (process.env.DUMP_STUCK) writeFileSync(process.env.DUMP_STUCK, JSON.stringify(s))
      break
    }
  }
  if (s.combat?.active && (guard >= 400 || s.combat.round >= 60)) {
    if (process.env.DUMP_STUCK) writeFileSync(process.env.DUMP_STUCK, JSON.stringify(s))
    const g0 = buildGrid(s.scene)
    const hero0 = party(s).find((p: any) => p.hp > 0)
    const f0 = hero0 ? flood(g0, { x: hero0.x, z: hero0.z }) : null
    const hs = hostiles(s).map((e: any) => `${e.name} ${f0 && adjacentReachable(g0, f0, e, 1).length ? 'reachable' : 'UNREACHABLE'} h${s.scene.heights?.[e.z * g0.w + e.x] ?? 0} ${e.hp}hp@${e.x},${e.z}${e.conditions?.length ? '[' + e.conditions.map((c: any) => c.id || c.type || c).join(',') + ']' : ''}`)
    const ps = party(s).map((e: any) => `${e.name} ${e.hp}hp@${e.x},${e.z}`)
    const msgs = s.log.slice(-4).map((l: any) => String(l.text).slice(0, 90))
    stats.stuck++
    problems.push({ ...ctx, what: `combat did not end: hero ${hero0 ? 'h' + (s.scene.heights?.[hero0.z * g0.w + hero0.x] ?? 0) : ''} round ${s.combat.round}; foes ${hs.join(', ')}; party ${ps.join(', ')}; log ${msgs.join(' | ')}` })
  }
  stats.lowestHpPct.push(Math.round(lowest * 100))
  stats.downs += downed.size
  if (!s.combat?.active) {
    const won = party(s).some((p: any) => p.hp > 0)
    if (won) stats.victories++
    const key = `${currentDiff} L${Math.max(...party(s).map((p: any) => p.level))} n${party(s).length}`
    const b = (stats.byDiff[key] ||= [0, 0])
    b[won ? 0 : 1]++
  }
  return s
}

for (let c = 0; c < CAMPAIGNS; c++) {
  let s: any = createStarterGameState()
  // PARTY=4 fills the party out with two more heroes (a cleric-type and a caster), to test full-party balance.
  if (Number(process.env.PARTY || 2) > s.partyIds.length) {
    const extra: any[] = [['warden', 'Test Warden'], ['arcanist', 'Test Arcanist'], ['ranger', 'Test Ranger']]
    const lead = s.entities[s.partyIds[0]]
    for (let k = 0; s.partyIds.length < Number(process.env.PARTY) && k < extra.length; k++) {
      const id = `pt_extra_${k}`
      const m: any = createPartyMember(extra[k][0], extra[k][1], id)
      m.x = lead.x + k + 1; m.z = lead.z + 1
      s.entities[id] = m
      s.partyIds.push(id)
    }
  }
  currentDiff = 'start'
  for (let a = 0; a < AREAS; a++) {
    const ctx = { campaign: c, area: a, step: 0 }
    try {
      check(s, ctx)
      // Fight whatever is here: walk at the nearest enemy until combat starts.
      let tries = 0
      while (hostiles(s).length && tries++ < 12) {
        // Whoever is closest to a foe goes first, as a player would (a companion may be in the doorway).
        const alive = party(s).filter((p: any) => p.hp > 0)
        const hero = alive.map((h: any) => ({ h, d: Math.min(...hostiles(s).map((e: any) => cheb(e, h))) })).sort((a: any, b: any) => a.d - b.d)[0]?.h
        if (!hero) break
        if (!s.combat?.active) {
          const foe = pickFoe(s, hero)
          if (!foe) break
          s = act(s, { action: 'ability', actorId: hero.id, abilityId: attackPick(hero), targetId: foe.id }).state
          check(s, ctx)
          // If an attack couldn't close the distance (e.g. behind cover), walk
          // around it instead of issuing the same failed attack twelve times.
          if (!s.combat?.active && s.entities[foe.id]?.hp > 0) {
            const actor = s.entities[hero.id]
            const grid = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [hero.id], passThrough: friendsOf(s) })
            const field = flood(grid, actor)
            const near = adjacentReachable(grid, field, s.entities[foe.id])[0]
            if (near && (near.x !== actor.x || near.z !== actor.z)) {
              s = walkTo(s, actor, near.x, near.z)
              check(s, ctx)
            }
          }
        }
        if (s.combat?.active) s = fight(s, ctx)
      }
      if (hostiles(s).length && !s.combat?.active && party(s).some((p: any) => p.hp > 0)) {
        const hero = party(s).find((p: any) => p.hp > 0)
        const g = buildGrid(s.scene)
        const f = flood(g, { x: hero.x, z: hero.z })
        const detail = hostiles(s).map((e: any) => {
          const around: string[] = []
          for (let dz = -1; dz <= 1; dz++) { let row = ''; for (let dx = -1; dx <= 1; dx++) { const x = e.x + dx, z = e.z + dz; row += x < 0 || z < 0 || x >= g.w || z >= g.d ? '#' : !isWalkable(g, x, z) ? 'X' : Number.isFinite(f.dist[z * g.w + x]) ? '.' : 'o' } around.push(row) }
          const obs = (s.scene.obstacles || []).filter((o: any) => Math.abs(o.x - e.x) <= 1 && Math.abs(o.z - e.z) <= 1).map((o: any) => `${o.type}@${o.x},${o.z}`)
          return `${e.name}@${e.x},${e.z} [${around.join('/')}] ${obs.join(' ')}`
        })
        const ge = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [hero.id] })
        const fe = flood(ge, { x: hero.x, z: hero.z }, 100)
        let reach = 0
        for (const v of fe.dist) if (Number.isFinite(v)) reach++
        const near = Object.values(s.entities).filter((e: any) => e.hp > 0 && cheb(e, hero) <= 1 && e.id !== hero.id).map((e: any) => `${e.name}(${e.faction})@${e.x},${e.z}`)
        let hr = ''
        for (let dz = -1; dz <= 1; dz++) { for (let dx = -1; dx <= 1; dx++) { const x = hero.x + dx, z = hero.z + dz; hr += x < 0 || z < 0 || x >= g.w || z >= g.d ? '#' : !isWalkable(g, x, z) ? 'X' : String(s.scene.heights?.[z * g.w + x] ?? 0) + (g.stairs?.has(z * g.w + x) ? 's' : '') } hr += '/' }
        if (process.env.DUMP_NOFIGHT) writeFileSync(process.env.DUMP_NOFIGHT, JSON.stringify(s))
        if (process.env.DUMP_STUCK) writeFileSync(process.env.DUMP_STUCK, JSON.stringify({ scene: s.scene, hero: { x: party(s)[0].x, z: party(s)[0].z }, foe: { x: hostiles(s)[0]?.x, z: hostiles(s)[0]?.z }, history: (globalThis as any).__hist, ents: Object.values(s.entities).map((e: any) => [e.name, e.x, e.z, e.hp, e.faction]) }))
        problems.push({ ...ctx, what: `could not start or finish a fight: ${detail.join(' ; ')} scene=${s.scene.theme}/${s.scene.layout} hero ${hero.name}@${hero.x},${hero.z} [${hr}] reach-with-entities=${reach} neighbours=${near.join(',')} combat=${s.combat?.active}` })
      }
      if (!party(s).some((p: any) => p.hp > 0)) {
        stats.wipes++
        if (!s.defeated) { problems.push({ ...ctx, what: 'party all down but no defeat state' }); if (process.env.DUMP_WIPE) writeFileSync(process.env.DUMP_WIPE, JSON.stringify(s)) }
        if (s.combat?.active) problems.push({ ...ctx, what: 'party all down but combat still running' })
        s = act(s, { action: 'recover_from_defeat' }).state
        if (!s.scene?.isCamp || s.defeated || !party(s).every((p: any) => p.hp >= 1)) problems.push({ ...ctx, what: `wake at camp failed: camp=${s.scene?.isCamp} defeated=${s.defeated}` })
        s = act(s, { action: 'long_rest' }).state
        s = act(s, { action: 'leave_camp' }).state
        check(s, ctx)
        continue
      }
      // Loot chests and corpses.
      for (const it of (s.scene.interactables || []).filter((i: any) => ['chest', 'corpse'].includes(i.type) && i.state !== 'open' && !i.hidden)) {
        const hero = party(s).find((p: any) => p.hp > 0)
        const before = (s.inventory || []).length + s.gold
        for (let tries = 0; tries < 3 && s.scene.interactables.find((x: any) => x.id === it.id)?.state !== 'open' && !s.combat?.active; tries++) {
          s = act(s, { action: 'interact', actorId: hero.id, interactableId: it.id }).state
        }
        if (s.combat?.active) s = fight(s, ctx)
        if ((s.inventory || []).length + s.gold !== before) stats.loots++
        check(s, ctx)
      }
      // Level up whoever can.
      for (const p of party(s)) {
        const opts = act(s, { action: 'get_level_up_options', actorId: p.id }) as any
        if (opts.levelUpOptions) {
          const o = opts.levelUpOptions
          const choices: any = {}
          if (o.abilityChoices?.length) choices.abilityId = o.abilityChoices[0].id
          if (o.subclassChoices?.length) choices.subclass = o.subclassChoices[0].id
          if (o.featChoices?.length) choices.featId = o.featChoices[0].id
          const r = act(s, { action: 'level_up', actorId: p.id, choices })
          if (r.state.entities[p.id].level > p.level) stats.levelUps++
          s = r.state
        }
      }
      // Stock up on food from any trader here, as a player would before camping (two nights' worth).
      for (const npc of Object.values(s.entities).filter((e: any) => isMerchant(e))) {
        for (let k = 0; k < 8 && rationsHeld(s) < party(s).length * 2; k++) {
          const before = rationsHeld(s)
          s = act(s, { action: 'buy', npcId: (npc as any).id, itemName: 'Rations' }).state
          if (rationsHeld(s) === before) break
        }
      }
      // Camp every other area.
      if (a % 2 === 1) {
        s = act(s, { action: 'enter_camp' }).state
        check(s, ctx)
        if (!s.scene?.isCamp) problems.push({ ...ctx, what: 'enter_camp did not reach camp' })
        const fed = rationsHeld(s) >= party(s).length
        s = act(s, { action: 'long_rest' }).state
        if (!fed) stats.hungryNights++
        else stats.fedNights++
        if (fed) for (const p of party(s)) if (p.hp < p.maxHp) problems.push({ ...ctx, what: `${p.name} not healed by long rest (${p.hp}/${p.maxHp})` })
        s = act(s, { action: 'leave_camp' }).state
        check(s, ctx)
        if (s.scene?.isCamp) problems.push({ ...ctx, what: 'leave_camp stayed in camp' })
        stats.camps++
      }
      // Pick up anyone a trap or the last fight left on the ground (as a player would, with Help).
      for (const down of party(s).filter((p: any) => p.hp <= 0 && !p.deathSaves?.dead)) {
        const helper = party(s).find((p: any) => p.hp > 0)
        if (!helper) break
        const g = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [helper.id] })
        const f = flood(g, { x: helper.x, z: helper.z })
        const spot = cheb(helper, down) <= 1 ? null : adjacentReachable(g, f, down, 1)[0]
        if (spot) s = act(s, { action: 'move', actorId: helper.id, targetX: spot.x, targetZ: spot.z }).state
        s = act(s, { action: 'ability', actorId: helper.id, abilityId: 'help_ally', targetId: down.id }).state
        if (s.entities[down.id].hp <= 0) problems.push({ ...ctx, what: `could not Help ${down.name} up outside combat` })
      }
      // Leave by an exit.
      let hero = party(s).find((p: any) => p.hp > 0)
      if (!hero) { stats.wipes++; break }
      const exits = (s.scene.exits || []).filter((e: any) => !e.locked)
      if (!exits.length) {
        problems.push({ ...ctx, what: `no usable exit in ${s.scene.name} (${(s.scene.exits || []).length} locked)` })
      } else {
        const ex = exits[Math.floor(rand() * exits.length)]
        const why: string[] = []
        const atExit = () => party(s).find((p: any) => p.hp > 0 && cheb(p, ex) <= 1)
        for (let leg = 0; leg < 6 && !atExit(); leg++) {
          // A trap can drop the lead hero mid-route. Replan with a conscious survivor.
          hero = party(s).find((p: any) => p.hp > 0)
          if (!hero) break
          const g = buildGrid(s.scene, { entities: Object.values(s.entities), ignore: [hero.id], passThrough: friendsOf(s) })
          const f = flood(g, { x: hero.x, z: hero.z })
          const spot = adjacentReachable(g, f, ex, 1)[0] ?? (Number.isFinite(f.dist[ex.z * g.w + ex.x]) && !g.noStop?.has(ex.z * g.w + ex.x) ? ex : null)
          if (!spot) {
            why.push('no free cell next to the exit')
            if (process.env.DUMP_EXIT) writeFileSync(process.env.DUMP_EXIT, JSON.stringify({ s, ex, hero: hero.id }))
            break
          }
          const r = act(s, { action: 'move', actorId: hero.id, targetX: spot.x, targetZ: spot.z })
          why.push(...(r.systemMessages || []).filter((m: string) => !/ — |needs \d+ XP/.test(m)), ...(r.combatLines || []).slice(0, 1))
          s = r.state
          if (s.combat?.active) { why.push('combat started'); break }
        }
        if (!party(s).some((p: any) => p.hp > 0)) { stats.wipes++; break }
        hero = atExit()
        if (!hero) {
          problems.push({ ...ctx, what: `could not walk to exit: ${why.join(' | ').slice(0, 220)} [${s.scene.theme}/${s.scene.layout}]` })
        } else {
          const out = act(s, { action: 'travel_exit', actorId: hero.id, exitId: ex.id }) as any
          s = out.state
          if (out.needsDmFollowUp || out.dmFollowUpPrompt) newArea(s, Math.max(...party(s).map((p: any) => p.level)))
          stats.areas++
        }
      }
      check(s, ctx)
    } catch (err: any) {
      stats.errors++
      problems.push({ ...ctx, what: `exception: ${err?.stack?.split('\n').slice(0, 4).join(' / ')}` })
      break
    }
  }
}

const grouped = new Map<string, number>()
for (const p of problems) {
  const k = /^(could not|combat did not|exception)/.test(p.what) || / share a cell /.test(p.what) ? p.what : p.what.replace(/\d+/g, '#').slice(0, 140)
  grouped.set(k, (grouped.get(k) || 0) + 1)
}
const lows = [...stats.lowestHpPct].sort((a, b) => a - b)
console.log(`CLOSENESS median lowest party HP ${lows[Math.floor(lows.length / 2)] ?? '-'}%, fights under 25%: ${lows.filter((v) => v < 25).length}/${lows.length}, heroes downed: ${stats.downs}`)
console.log(JSON.stringify({ ...stats, msgs: undefined, lowestHpPct: undefined }, null, 0))
console.log(`PROBLEMS ${problems.length}`)
for (const [k, n] of [...grouped.entries()].sort((a, b) => b[1] - a[1]).slice(0, 30)) console.log(`${String(n).padStart(4)}  ${k}`)
console.log('TOP SYSTEM MESSAGES')
for (const [k, n] of [...stats.msgs.entries()].sort((a, b) => b[1] - a[1]).slice(0, 15)) console.log(`${String(n).padStart(4)}  ${k}`)
