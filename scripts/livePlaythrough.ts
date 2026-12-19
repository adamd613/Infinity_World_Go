// Plays real campaigns against the live AI Dungeon Master through the game server, the way the Godot
// client does: new game from a premise, choices, talking to NPCs, travelling through exits, fights,
// skill checks and follow-ups. Checks every reply and the state after it, and prints what broke.
// Uses the Gemini key in .env, so it costs quota.
//   npx tsx scripts/livePlaythrough.ts [turnsPerCampaign=12] [port=8797]
import { spawn } from 'node:child_process'
import { writeFileSync } from 'node:fs'
import { buildGrid, flood, isWalkable } from '../shared/grid.js'

const TURNS = Number(process.argv[2] || 12)
const PORT = Number(process.argv[3] || 8797)
const BASE = `http://127.0.0.1:${PORT}`
const PREMISES = [
  { title: 'The Drowned Bell', text: 'A fishing village where the church bell rings by itself at low tide, and every time it does, someone walks into the sea.' },
  { title: 'Ash Market', text: 'A night market built inside the ribcage of a dead fire giant, where the stalls sell memories and someone has started selling yours.' },
  { title: 'The Last Lamplighter', text: 'In a city where darkness is alive, the final lamplighter has gone missing and the streets are going out one by one.' },
]
const ARCHETYPES = ['vanguard', 'arcanist', 'shadowblade']

type Problem = { premise: string; turn: number; what: string }
const problems: Problem[] = []
const stats = { busy: 0, dmCalls: 0, dmMs: 0, actions: 0, travels: 0, arrived: 0, fights: 0, victories: 0, checks: 0, parleys: 0, errors: 0 }
const transcript: string[] = []

const LEAKS: [RegExp, string][] = [
  [/\[\/?\s*div\b|<\/?(div|span|p|br|b|i)\b[^>]*>/i, 'layout markup'],
  [/\{\s*"(type|effects|narration)"|"\w+"\s*:\s*[\[{"]/, 'raw JSON'],
  [/\b(scene|char|npc|enemy)_[a-z0-9]{5,}/i, 'internal id'],
  [/\bundefined\b|\bNaN\b|\[object Object\]/, 'undefined/NaN'],
  [/\b(function_call|tool_call|recruit_npc|spawn_enemies|set_scene)\b/i, 'tool name'],
]

async function post(path: string, body: unknown): Promise<any> {
  const r = await fetch(BASE + path, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) })
  const text = await r.text()
  try {
    return { status: r.status, ...(JSON.parse(text) as object) }
  } catch {
    return { status: r.status, error: 'not JSON', raw: text.slice(0, 200) }
  }
}

// Streams a DM reply as the client does, returning the final payload and the text the player saw stream in.
const PACE_MS = Number(process.env.PACE_MS || 7000)
let lastCall = 0
async function dm(state: any, message: string, kind: string, actorId: string, attempt = 0): Promise<{ data: any; streamed: string; ms: number }> {
  // Free Gemini keys allow about ten requests a minute: space them out as the game's AI pacing does.
  const wait = lastCall + PACE_MS - Date.now()
  if (wait > 0) await new Promise((r) => setTimeout(r, wait))
  lastCall = Date.now()
  const t0 = Date.now()
  stats.dmCalls++
  const r = await fetch(BASE + '/api/dm-stream', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ state, message, kind, actorId }) })
  const body = await r.text()
  let streamed = ''
  let data: any = null
  for (const block of body.split('\n\n')) {
    const ev = /^event: (\w+)/m.exec(block)?.[1]
    const raw = /^data: (.*)$/m.exec(block)?.[1]
    if (!ev || raw === undefined) continue
    const d = JSON.parse(raw)
    if (ev === 'delta') streamed += d.t
    if (ev === 'reset') streamed = ''
    if (ev === 'done') data = d
  }
  const ms = Date.now() - t0
  stats.dmMs += ms
  if (data?.error === 'DM_BUSY' && attempt < 3) {
    stats.busy++
    await new Promise((r) => setTimeout(r, 30000 * (attempt + 1)))
    return dm(state, message, kind, actorId, attempt + 1)
  }
  return { data: data ?? { error: `no done event (HTTP ${r.status})` }, streamed, ms }
}

const party = (s: any) => (s.partyIds || []).map((id: string) => s.entities[id]).filter(Boolean)
const hostiles = (s: any) => Object.values(s.entities).filter((e: any) => e && e.hp > 0 && (e.faction === 'enemy' || e.disposition === 'hostile')) as any[]
const npcs = (s: any) => Object.values(s.entities).filter((e: any) => e && e.hp > 0 && e.faction === 'npc' && e.disposition !== 'hostile') as any[]
const cheb = (a: any, b: any) => Math.max(Math.abs(a.x - b.x), Math.abs(a.z - b.z))

function choicesOf(text: string): string[] {
  const out: string[] = []
  for (const line of text.split('\n')) {
    const clean = line.trim().replace(/\*/g, '')
    const m = /^(?:[-•*]|\d+[.)])?\s*\[([^\]]{1,75})\]\s*[:—-]?\s*(.+)$/.exec(clean) || /^(\d+)[.)]\s+(.+)$/.exec(clean)
    if (m && !/^\/?div$/i.test(m[1].trim())) out.push(`[${m[1]}] ${m[2].trim()}`)
  }
  return out.slice(0, 5)
}

function checkState(s: any, add: (w: string) => void) {
  const sc = s.scene
  if (!sc) return add('no scene')
  const g = buildGrid(sc)
  const cells = new Map<string, string>()
  for (const e of Object.values(s.entities) as any[]) {
    if (!e) continue
    if (!Number.isFinite(e.hp) || e.hp > e.maxHp || e.hp < 0) add(`${e.name} hp ${e.hp}/${e.maxHp}`)
    if (e.x < 0 || e.z < 0 || e.x >= sc.width || e.z >= sc.depth) add(`${e.name} off the map at ${e.x},${e.z}`)
    if (e.hp <= 0) continue
    if (!isWalkable(g, e.x, e.z)) add(`${e.name} stands inside an obstacle at ${e.x},${e.z} (${sc.theme})`)
    const k = `${e.x},${e.z}`
    if (cells.has(k)) add(`${e.name} and ${cells.get(k)} share a cell at ${k}`)
    cells.set(k, e.name)
  }
  const lead = party(s).find((p: any) => p.hp > 0)
  if (lead && !sc.isCamp) {
    const f = flood(g, { x: lead.x, z: lead.z })
    const ok = (x: number, z: number) => x >= 0 && z >= 0 && x < g.w && z < g.d && Number.isFinite(f.dist[z * g.w + x])
    for (const e of [...hostiles(s), ...npcs(s)]) {
      if (![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([a, b]) => ok(e.x + a, e.z + b))) add(`${e.name} (${e.faction}) cannot be reached in ${sc.name}`)
    }
    for (const ex of sc.exits || []) {
      if (!ex.locked && ![[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [1, -1], [-1, 1], [-1, -1]].some(([a, b]) => ok(ex.x + a, ex.z + b))) add(`exit ${ex.label} cannot be reached in ${sc.name}`)
    }
  }
  if (s.combat?.active && !hostiles(s).length) add('combat still active with no hostiles')
}

function checkReply(text: string, streamed: string, add: (w: string) => void) {
  for (const [re, what] of LEAKS) {
    const m = re.exec(text)
    if (m) add(`${what} in narration: …${text.slice(Math.max(0, m.index - 40), m.index + 60).replace(/\n/g, ' ')}…`)
    const ms = re.exec(streamed)
    if (ms && !m) add(`${what} in the streamed subtitles only: …${streamed.slice(Math.max(0, ms.index - 40), ms.index + 60).replace(/\n/g, ' ')}…`)
  }
}

async function playCampaign(pi: number) {
  const premise = PREMISES[pi % PREMISES.length]
  let turn = 0
  const add = (what: string) => {
    problems.push({ premise: premise.title, turn, what })
    console.log(`  ✗ [${premise.title} t${turn}] ${what}`)
  }
  console.log(`\n=== ${premise.title}`)
  const ng = await post('/api/new-game', {
    character: { name: ['Wren Ashdown', 'Tamsin Vey', 'Orrin Hale'][pi % 3], archetype: ARCHETYPES[pi % 3], race: 'human', raceName: 'Human' },
    premisePreset: premise,
  })
  if (!ng.scene) {
    add(`new game failed: HTTP ${ng.status} ${ng.message || ng.error || ''}`)
    return
  }
  let state: any = ng
  delete state.status
  checkState(state, add)
  let lastText = String((state.log || []).filter((l: any) => (l.type || l.kind) === 'dm' || /Dungeon Master/.test(l.speaker || '')).slice(-1)[0]?.text || '')
  checkReply(lastText, '', add)
  transcript.push(`\n##### ${premise.title}\n${lastText}`)
  const actor = () => (party(state).find((p: any) => p.hp > 0) || {}).id || state.leaderId

  // Sends a DM message, applies the result, and follows any follow-up (accepting checks at once) like the client.
  async function say(message: string, kind = 'action', depth = 0): Promise<any> {
    const before = state
    const { data, streamed, ms } = await dm(state, message, kind, actor())
    transcript.push(`\n> (${kind}) ${message}\n[${ms} ms]\n${data.narration || data.error || ''}`)
    console.log(`  ${turn}. ${kind}: ${message.slice(0, 70)} → ${ms} ms, ${String(data.narration || '').length} chars${data.error ? ' ERROR ' + data.error : ''}`)
    if (data.error) {
      stats.errors++
      if (data.error !== 'ACTION_UNAVAILABLE') add(`DM error ${data.error}: ${String(data.narration || '').slice(0, 120)}`)
      return before
    }
    if (data.state) state = data.state
    const text = String(data.narration || '')
    if (!text.trim() && !data.needsDmFollowUp) add(`empty narration for "${message.slice(0, 60)}"`)
    if (ms > 45000) add(`slow reply: ${Math.round(ms / 1000)} s`)
    checkReply(text, streamed, add)
    checkState(state, add)
    if (text.trim()) lastText = text
    if (data.needsDmFollowUp && data.dmFollowUpPrompt && depth < 3) {
      if (/check|roll|DC/i.test(String(data.dmFollowUpPrompt))) stats.checks++
      return say(String(data.dmFollowUpPrompt), 'system', depth + 1)
    }
    return state
  }

  async function act(payload: any): Promise<any> {
    stats.actions++
    const out = await post('/api/action', { ...payload, state })
    if (out.status !== 200 || !out.state) {
      add(`action ${payload.action} failed: HTTP ${out.status} ${out.error || ''}`)
      return out
    }
    state = out.state
    checkState(state, add)
    if (out.needsDmFollowUp && out.dmFollowUpPrompt) await say(String(out.dmFollowUpPrompt), 'system', 1)
    return out
  }

  async function fight() {
    const checkpoint = structuredClone(state)
    stats.fights++
    let guard = 0
    while (state.combat?.active && guard++ < 80) {
      const cur = state.combat.order?.[state.combat.turnIndex]
      const hero = state.entities[cur]
      if (!hero || hero.faction !== 'party' || hero.hp <= 0) {
        await act({ action: 'end_turn' })
        continue
      }
      const foe = hostiles(state).sort((a, b) => cheb(a, hero) - cheb(b, hero))[0]
      if (foe) {
        const ability = (hero.abilities || []).find((a: string) => /strike|blast|bolt|shot|slash|stab|smite/.test(a)) || 'attack'
        await act({ action: 'ability', actorId: hero.id, abilityId: ability, targetId: foe.id })
        const me = state.entities[hero.id]
        const target = state.entities[foe.id]
        if (state.combat?.active && target?.hp > 0 && cheb(me, target) > 1) {
          // Walk as far toward the foe as this turn's movement allows, then strike if now in reach.
          const feet = state.combat.combatantResources?.[hero.id]?.movementLeft ?? me.speed ?? 30
          const g = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [hero.id] })
          const f = flood(g, { x: me.x, z: me.z })
          let best: any = null
          for (let z = 0; z < g.d; z++) for (let x = 0; x < g.w; x++) {
            const d = f.dist[z * g.w + x]
            if (!Number.isFinite(d) || d * 5 > feet) continue
            const score = cheb({ x, z }, target)
            if (!best || score < best.score || (score === best.score && d < best.d)) best = { x, z, d, score }
          }
          if (best && (best.x !== me.x || best.z !== me.z)) {
            await act({ action: 'move', actorId: hero.id, targetX: best.x, targetZ: best.z })
            if (state.combat?.active && best.score <= 1) await act({ action: 'ability', actorId: hero.id, abilityId: 'attack', targetId: foe.id })
          }
        }
      }
      if (state.combat?.active) await act({ action: 'end_turn' })
    }
    if (state.combat?.active) {
      add(`fight did not finish in 80 steps (${hostiles(state).map((e: any) => e.name).join(', ')})`)
      writeFileSync(`${process.env.DUMP_DIR || '/tmp'}/stuck_fight_${premise.title.replace(/\W+/g, '_')}.json`, JSON.stringify(state))
    }
    else if (party(state).some((p: any) => p.hp > 0)) stats.victories++
    else {
      state = checkpoint
    }
  }

  for (turn = 1; turn <= TURNS; turn++) {
    if (state.combat?.active) {
      await fight()
      continue
    }
    const choices = choicesOf(lastText)
    const someone = npcs(state).sort((a, b) => cheb(a, party(state)[0]) - cheb(b, party(state)[0]))[0]
    const exits = (state.scene?.exits || []).filter((e: any) => !e.locked)
    const plan = turn % 4
    if (turn % 6 === 5) {
      // Pick a fight, to see the DM start combat and narrate its aftermath.
      const foe = hostiles(state)[0]
      await say(foe ? `I draw my weapon and charge ${foe.name}.` : someone ? `I draw my weapon and attack ${someone.name}!` : 'I pick a fight with the most dangerous-looking creature in sight, weapon drawn.')
    } else if (plan === 2 && someone) {
      stats.parleys++
      await say(`Parley with ${someone.name}.`)
      const talk = choicesOf(lastText)
      if (talk.length) await say(talk[0])
    } else if (plan === 0 && exits.length) {
      const ex = exits[turn % exits.length]
      const fromId = state.scene.id
      const hero = party(state).find((p: any) => p.hp > 0)
      await act({ action: 'move', actorId: hero.id, targetX: ex.x, targetZ: ex.z })
      if (state.combat?.active) continue
      stats.travels++
      await act({ action: 'travel_exit', actorId: hero.id, exitId: ex.id })
      if (state.scene.id !== fromId) stats.arrived++
      else add(`travelling through "${ex.label}" left the party in ${state.scene.name}`)
    } else if (choices.length) {
      await say(choices[(turn * 7) % choices.length])
    } else {
      add('no choices offered after a story reply')
      await say('I search the area carefully for anything useful.')
    }
  }
}

async function main() {
  const server = spawn(process.execPath, ['--import', 'tsx', 'server/index.ts'], { env: { ...process.env, PORT: String(PORT), IW_SERVER_PORT: String(PORT) }, stdio: ['ignore', 'ignore', 'pipe'] })
  let serverErr = ''
  server.stderr.on('data', (d) => (serverErr += d))
  for (let i = 0; i < 60; i++) {
    try {
      if ((await fetch(BASE + '/api/health')).ok) break
    } catch {}
    await new Promise((r) => setTimeout(r, 500))
  }
  try {
    for (let i = 0; i < PREMISES.length; i++) if (!process.env.ONLY || process.env.ONLY.split(',').includes(String(i))) await playCampaign(i)
  } finally {
    server.kill()
  }
  writeFileSync(process.env.TRANSCRIPT || '/tmp/live_transcript.md', transcript.join('\n'))
  console.log('\nSTATS', JSON.stringify({ ...stats, avgDmMs: Math.round(stats.dmMs / Math.max(1, stats.dmCalls)) }))
  console.log(`PROBLEMS ${problems.length}`)
  for (const p of problems) console.log(`  [${p.premise} t${p.turn}] ${p.what}`)
  if (serverErr.trim()) console.log('SERVER STDERR\n' + serverErr.slice(-2000))
}
main()
