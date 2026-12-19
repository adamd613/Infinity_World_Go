import { impactMark } from '../server/gameEngine.js'
import { generateScenePuzzle } from '../shared/puzzles.js'
import { StreamSanitizer } from '../server/streamText.js'
import { buildGrid, idx, isWalkable, mainRegion } from '../shared/grid.js'
import { resolveSurfaceAlchemy } from '../shared/surfaceAlchemy.js'
import { ABILITIES } from '../shared/rules.js'
import { extractJsonAndSanitizeNarration } from '../shared/aiGeminiShared.js'
import test from 'node:test'
import assert from 'node:assert/strict'
import { applyDMResponseToState, executeGameAction } from '../server/gameEngine.js'
import { createStarterGameState, enterScene } from '../shared/state.js'
import { defaultSpec, generateScene, THEMES } from '../shared/sceneBuilder.js'
import { detectCheckPrompt } from '../server/checks.js'

test('DM remembers the player and grants each reward once', () => {
  const state = createStarterGameState()
  const xp = state.entities[state.leaderId].xp || 0
  const result = applyDMResponseToState(state, {
    provider: 'gemini', effects: [{type: 'award_xp', amount: 35}],
    rolls: [], narration: 'The archivist accepts your evidence. +35 XP.'
  }, {kind: 'action', message: 'I hand over the missing ledger.'})
  assert.equal(result.state.entities[state.leaderId].xp, xp + 35)
  assert.equal(result.state.log.filter(e => e.kind === 'player' && e.text.includes('ledger')).length, 1)
})

test('atlas restores the retained zone and refuses unknown locations', () => {
  const state = createStarterGameState()
  const scene = state.scene!
  scene.description = 'A bell hangs over the shattered gate.'
  enterScene(state, generateScene(defaultSpec('island','Moon Reef','A salt marsh','medium',1)))
  const blocked = executeGameAction({state, action:'return_to_zone',sceneId:'unexplored'})
  assert.equal(blocked.state.scene?.name, 'Moon Reef')
  const result = executeGameAction({state, action:'return_to_zone',sceneId:scene.id})
  assert.equal(result.state.scene?.description,scene.description)
})

test('choice tags preserve skill and DC through adjudication', () => {
  const request = '[Arcana DC 17] Read the glyph.'
  const check = detectCheckPrompt(request)!
  assert.equal(check.attr,'intellect')
  const result = executeGameAction({action:'skill_check', skill:check.attr, rollDc:check.dc,
    rollLabel:check.label, actionTemplate:request, state:createStarterGameState()})
  assert.equal(result.rolls?.[0].dc,17)
  assert.ok(result.dmFollowUpPrompt?.includes(request))
})

import { askDM } from '../server/ai/provider.js'

for (const provider of ['claude','openai'] as const) {
  test(provider + ' uses the selected key and resolves tool outcomes once', async t => {
    const state = createStarterGameState()
    let count = 0
    t.mock.method(globalThis, 'fetch', async (url: string, init: RequestInit) => {
      const headers = new Headers(init.headers)
      const body = JSON.parse(String(init.body))
      const name = 'award_xp'
      const input = {amount: 17}
      const text = 'The archivist has recorded your deed.'
      count++
      if (provider === 'claude') {
        assert.equal(String(url),'https://api.anthropic.com/v1/messages')
        assert.equal(headers.get('x-api-key'),'claude-test')
        assert.ok(body.tools.some((tool:any) => tool.name === name))
        if (count > 1) assert.equal(body.messages[2].content[0].tool_use_id,'call1')
        return Response.json({content:count === 1 ? [{type:'tool_use', id:'call1', name, input}] : [{type:'text',text}]})
      }
      assert.equal(String(url),'https://api.openai.com/v1/chat/completions')
      assert.equal(headers.get('authorization'),'Bearer openai-test')
      if (count > 1) assert.equal(body.messages.at(-1).tool_call_id,'call1')
      const message = count === 1 ? {role:'assistant',content:null,tool_calls:[
        {id:'call1',type:'function',function:{name,arguments:JSON.stringify(input)}}]} : {role:'assistant',content:text}
      return Response.json({choices:[{message}]})
    })
    const result = await askDM({kind:'action', message:'Deliver the evidence', actorId:state.leaderId,state},
      {provider, geminiKey:'unused', claudeKey:'claude-test', openaiKey:'openai-test'})
    assert.equal(count,2)
    assert.equal(result.provider,provider)
    assert.match(result.narration,/archivist/)
    assert.deepEqual(result.effects.filter(e=>e.type==='award_xp'),[{type:'award_xp',amount:17}])
  })
}

function movementFixture() {
  const state = createStarterGameState()
  const hero = state.entities[state.leaderId]
  hero.x = 2
  hero.z = 3
  state.entities = { [hero.id]: hero }
  state.combat.active = false
  Object.assign(state.scene!, {
    obstacles: [{ type: 'wall', x: 3, z: 2, w: 1, d: 3 }],
    heights: [], interactables: [], surfaces: [],
    exits: [{id:'gate', x:6, z:3, label:'Right arch', leadsTo:'Golden Vale'}],
  })
  return state
}

test('Jump is a movement segment, never a projectile, and cannot cross a wall', () => {
  const state = movementFixture()
  const jump = (targetX: number, targetZ: number) => executeGameAction({state, action:'ability', abilityId:'jump', actorId:state.leaderId, targetX, targetZ})
  const blocked = jump(4,3)
  assert.equal(blocked.state.entities[state.leaderId].x, 2)
  const ok = jump(2,5)
  assert.deepEqual(ok.walkedPaths?.[state.leaderId], [{x:2,z:3},{x:2,z:5,jump:true}])
  assert.equal(ok.actionAnims.length, 0)
  assert.ok(!ok.sfxCues.includes('SFX_SpellCast'))
})

test('Walking takes a route around the entire wall without clipping a corner', () => {
  const state = movementFixture()
  const move = executeGameAction({state, action:'move', actorId:state.leaderId, targetX:4, targetZ:3})
  const route = move.walkedPaths![state.leaderId]
  assert.ok(route.length > 4)
  assert.deepEqual(route.at(-1), {x:4,z:3})
  for (const point of route) assert.ok(point.x !== 3 || point.z < 2 || point.z > 4)
})

test('Exit requires proximity, a valid unlocked gate and no combat', () => {
  const state = movementFixture()
  const travel = (exitId = 'gate') => executeGameAction({state, action:'travel_exit', actorId:state.leaderId, exitId})
  assert.ok(!travel().needsDmFollowUp)
  state.entities[state.leaderId].x = 5
  assert.ok(!travel('missing').needsDmFollowUp)
  state.scene!.exits[0].locked = true
  assert.ok(!travel().needsDmFollowUp)
  state.scene!.exits[0].locked = false
  // A real fight has a living foe in it (a fight with none left ends on its own).
  const leader = state.entities[state.leaderId]
  state.entities.foe = { ...leader, id: 'foe', name: 'Foe', faction: 'enemy', disposition: 'hostile', x: 0, z: 0, conditions: [] } as any
  state.combat.active = true
  assert.ok(!travel().needsDmFollowUp)
  state.combat.active = false
  delete state.entities.foe
  assert.ok(travel().needsDmFollowUp)
})

import { detectThemeFromPrompt, sanitizeSpec } from '../shared/sceneBuilder.js'

test('offline themes distinguish airships from ships and floating islands from beaches', () => {
  for (const [text, theme] of [
    ['aboard a ship', 'ocean'], ['a reef', 'ocean'], ['a ship on the reef', 'ocean'],
    ['an airship', 'sky'], ['floating islands', 'sky'], ['floating isle', 'sky'],
    ['ancient oaks', 'forest'], ['fey', 'forest'], ['woods', 'forest'],
    ['a tropical island', 'island'], ['spaceship', 'space'], ['clockwork foundry', 'steampunk'],
  ]) assert.equal(detectThemeFromPrompt(text), theme, text)
})

test('explicit DM atmosphere survives scene creation, including false and none', () => {
  const spec = sanitizeSpec({...defaultSpec('forest', 'Orchard', 'A peaceful orchard.', 'medium', 1),
    skyPreset:'blood_moon', weather:'none', landmarkVista:'none', fogLevel:'spectral', godRays:false})
  const a = generateScene(spec).ambient
  assert.deepEqual([a.skyPreset, a.weather, a.landmarkVista, a.fogLevel, a.hasGodRays],
    ['blood_moon', 'none', 'none', 'spectral', false])
})

test('melting an ice effect leaves walkable ground while a thawed pool stays deep', () => {
  const scene = createStarterGameState().scene
  scene.obstacles = []
  scene.interactables = []
  scene.heights = Array(scene.width * scene.depth).fill(0)
  scene.surfaces = [{ x: 4, z: 4, type: 'water' }]
  for (const x of [3, 4]) {
    resolveSurfaceAlchemy(scene, x, 4, 'ice')
    resolveSurfaceAlchemy(scene, x, 4, 'fire')
    assert.equal(isWalkable(buildGrid(scene), x, 4), x === 3)
  }
})

test('camp swaps exchange both positions and protect the leader from dismissal', () => {
  const state = createStarterGameState()
  state.scene.isCamp = true
  const memberId = state.partyIds.find(id => id !== state.leaderId)!
  const outgoing = state.entities[memberId]
  const campId = 'waiting'
  state.campPartyIds = [campId]
  state.entities[campId] = { ...outgoing, id: campId, name: 'Wren', x: 3, z: 2 }
  const { x, z } = outgoing
  const swapped = executeGameAction({ state, action: 'swap_camp_companion', memberId, campId }).state
  assert.ok(swapped.partyIds.includes(campId))
  assert.ok(swapped.campPartyIds?.includes(memberId))
  assert.deepEqual([swapped.entities[campId].x, swapped.entities[campId].z], [x, z])
  assert.deepEqual([swapped.entities[memberId].x, swapped.entities[memberId].z], [3, 2])
  const kept = executeGameAction({ state: swapped, action: 'dismiss_companion', memberId: state.leaderId }).state
  assert.ok(kept.entities[state.leaderId])
  const dismissed = executeGameAction({ state: kept, action: 'dismiss_companion', memberId }).state
  assert.equal(dismissed.entities[memberId], undefined)
  assert.ok(!dismissed.campPartyIds?.includes(memberId))
})

test('a dead foe cannot be attacked again and pays XP only once', () => {
  let state = createStarterGameState()
  const hero = state.entities[state.leaderId]
  const foeId = Object.keys(state.entities).find((id) => state.entities[id].faction === 'enemy')!
  const foe = state.entities[foeId]
  foe.x = hero.x + 1; foe.z = hero.z
  foe.hp = 0
  const before = hero.xp || 0
  for (let i = 0; i < 3; i++) {
    state = executeGameAction({ state, action: 'ability', abilityId: 'attack', actorId: state.leaderId, targetId: foeId } as any).state
  }
  assert.ok((state.entities[state.leaderId].xp || 0) - before <= (foe.xpValue || 60), 'XP is paid at most once')
  const log = JSON.stringify(state.log?.slice(-6) ?? [])
  assert.match(log, /already dead/)
})

test('travelling through an exit arrives somewhere even when the DM sends no new scene', () => {
  let state = createStarterGameState()
  const exit = state.scene.exits[0]
  for (const id of state.partyIds) { state.entities[id].x = exit.x; state.entities[id].z = exit.z }
  for (const id of Object.keys(state.entities)) if (state.entities[id].faction === 'enemy') state.entities[id].hp = 0
  state.combat.active = false
  const from = state.scene.id
  const out = executeGameAction({ state, action: 'travel_exit', exitId: exit.id, actorId: state.leaderId } as any)
  assert.equal(out.state.scene.id, from)
  const prompt = `The party leads the party along the path '${exit.label}' toward somewhere, transitioning to the new location.`
  const after = applyDMResponseToState(out.state, { narration: 'You return to the bazaar.' } as any, { kind: 'action', message: prompt })
  assert.notEqual(after.state.scene.id, from)
  const chat = applyDMResponseToState(after.state, { narration: 'Nothing happens.' } as any, { kind: 'action', message: 'look around' })
  assert.equal(chat.state.scene.id, after.state.scene.id)
})

test('a silent DM reply to a journey still describes the arrival', () => {
  const state = createStarterGameState()
  const exit = state.scene.exits[0]
  for (const id of Object.keys(state.entities)) if (state.entities[id].faction === 'enemy') state.entities[id].hp = 0
  for (const id of state.partyIds) { state.entities[id].x = exit.x; state.entities[id].z = exit.z }
  const out = executeGameAction({ state, action: 'travel_exit', exitId: exit.id, actorId: state.leaderId } as any)
  const prompt = `The party leads the party along the path '${exit.label}' toward Gullhaven, transitioning to the new location.`
  const after = applyDMResponseToState(out.state, { narration: '' } as any, { kind: 'action', message: prompt })
  assert.notEqual(after.state.scene.id, state.scene.id)
  assert.ok(after.narration.trim().length > 20, 'arrival narration')
})

test('winning a fight asks the DM for an aftermath naming the fallen foes', () => {
  let out: any
  let lastName = ''
  // A natural 1 still misses, so try a few fresh fights.
  for (let tries = 0; tries < 8; tries++) {
    const state = createStarterGameState()
    const foes = Object.keys(state.entities).filter((id) => state.entities[id].faction === 'enemy')
    state.combat = { active: true, round: 1, turnIndex: 0, order: [state.leaderId, ...foes], combatantResources: {} } as any
    for (const id of foes.slice(1)) state.entities[id].hp = 0
    const last = state.entities[foes[0]]
    last.hp = 1; last.defense = 1
    const hero = state.entities[state.leaderId]
    last.x = hero.x + 1; last.z = hero.z
    lastName = last.name
    out = executeGameAction({ state, action: 'ability', abilityId: 'attack', actorId: state.leaderId, targetId: last.id } as any)
    if (!out.state.combat.active) break
  }
  assert.equal(out.state.combat.active, false, 'the last foe falls')
  assert.ok(out.needsDmFollowUp)
  assert.match(out.dmFollowUpPrompt || '', new RegExp(lastName))
})

test('finding a secret cache never seals a foe or townsperson into a nook', () => {
  const realRandom = Math.random
  let seed = 1
  Math.random = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
  try {
    for (const theme of THEMES) {
      for (let i = 0; i < 6; i++) {
        const sc = generateScene(sanitizeSpec({ theme, difficulty: (['light', 'medium', 'hard'] as const)[i % 3], partyLevel: 1 + (i % 3), name: `${theme} ${i}` } as any))
        for (const it of sc.interactables) it.hidden = false
        const g = buildGrid(sc, { entities: [] })
        const region = mainRegion(g)
        for (const u of [...sc.enemies, ...(sc.npcs || [])]) {
          const raised = (sc.heights?.[idx(g, u.x, u.z)] ?? 0) > 0
          assert.ok(region[idx(g, u.x, u.z)] || raised, `${u.name} cut off in ${theme} #${i} at ${u.x},${u.z}`)
        }
      }
    }
  } finally {
    Math.random = realRandom
  }
})

test('fixed puzzle pieces leave a one-tile passage open', () => {
  const scene = createStarterGameState().scene!
  scene.obstacles = []
  scene.interactables = []
  scene.surfaces = []
  scene.heights = scene.heights?.map(() => 0)
  scene.partySpawns = [{ x: 3, z: 6 }]
  scene.puzzles = []
  for (let z = 0; z < scene.depth; z++) {
    if (z !== 6) scene.obstacles.push({ type: 'wall', x: 5, z, w: 1, d: 1, h: 2 } as any)
  }
  const puzzle = generateScenePuzzle(scene, { enabled: true, archetype: 'elemental_braziers', difficulty: 'medium' }, 1)
  assert.equal(puzzle?.nodeIds.length, 3)
  const grid = buildGrid(scene)
  assert.ok(isWalkable(grid, 5, 6))
  const region = mainRegion(grid)
  assert.ok(region[idx(grid, 3, 6)] && region[idx(grid, 8, 6)])
})

for (const weapon of ['shortbow', 'rusty_scimitar']) test(`a foe with a ${weapon} walks around a wall before attacking`, () => {
  const state = createStarterGameState()
  const foes = Object.keys(state.entities).filter((id) => state.entities[id].faction === 'enemy')
  for (const id of foes.slice(1)) delete state.entities[id]
  const foe = state.entities[foes[0]]
  const hero = state.entities[state.leaderId]
  for (const id of state.partyIds) if (id !== hero.id) delete state.entities[id]
  state.partyIds = [hero.id]
  const sc = state.scene
  sc.obstacles = []
  sc.interactables = []
  sc.surfaces = []
  sc.heights = sc.heights?.map(() => 0)
  // A wall along x = 10 with one gap far to the south; the foe stands just behind it.
  for (let z = 0; z < sc.depth; z++) if (z !== sc.depth - 2) sc.obstacles.push({ type: 'wall', x: 10, z, w: 1, d: 1, h: 2 } as any)
  foe.x = 9; foe.z = 4
  hero.x = 11; hero.z = 4
  foe.abilities = [weapon]
  state.combat = { active: true, round: 1, turnIndex: 0, order: [hero.id, foe.id], combatantResources: {} } as any
  const out = executeGameAction({ state, action: 'end_turn' } as any)
  assert.equal(out.actionAnims.some(anim => anim.entityId === foe.id), false)
  const moved = out.state.entities[foe.id]
  assert.ok(moved.x !== 9 || moved.z !== 4, `the foe should set off around the wall (stayed at ${moved.x},${moved.z})`)
})

test('a tool call the DM wrote into the story is applied, not shown', () => {
  const text = 'You find a brass key hanging just out of plain sight.\n\n```tool_call\ndefault_api: award_xp{amount:100}\n```\n\n* **[Interact]** Take the key.'
  const out = extractJsonAndSanitizeNarration(text)
  assert.doesNotMatch(out.cleanText, /award_xp|default_api|tool_call|```/)
  assert.match(out.cleanText, /brass key/)
  assert.deepEqual(out.extractedCalls[0], { name: 'award_xp', args: { amount: 100 } })
  const bare = extractJsonAndSanitizeNarration('The door groans open.\ndefault_api.award_xp(amount=50)\n')
  assert.doesNotMatch(bare.cleanText, /default_api/)
  assert.equal(bare.extractedCalls[0]?.name, 'award_xp')
})

test('inline commands leave the surrounding story intact and malformed arguments have no effects', () => {
  for (const command of ['default_api.award_xp(amount=75)', 'tool_call: award_xp(amount=75)', '<tool_call>award_xp(amount=75)</tool_call>']) {
    const out = extractJsonAndSanitizeNarration('The key turns. ' + command + ' A lock clicks.')
    assert.equal(out.cleanText.replace(/ +/g, ' '), 'The key turns. A lock clicks.')
    assert.deepEqual(out.extractedCalls, [{ name: 'award_xp', args: { amount: 75 } }])
  }
  const printed = extractJsonAndSanitizeNarration('A lock clicks. print(default_api.award_xp(amount=75))')
  assert.equal(printed.cleanText, 'A lock clicks.')
  assert.equal(printed.extractedCalls[0]?.args.amount, 75)
  assert.deepEqual(extractJsonAndSanitizeNarration('tool_call: award_xp(amount=75, nonsense)').extractedCalls, [])
})

test('streamed tool markers stay hidden at every chunk boundary', () => {
  for (const marker of ['tool_call:', 'TOOL_CODE', 'default_api.', 'print(', '<function_call>', '<tool_call>', '{"']) {
    const input = 'The key turns. ' + marker + 'award_xp(amount=75)'
    for (let i = 0; i <= input.length; i++) {
      let preview = ''
      const stream = new StreamSanitizer(delta => { preview += delta }, () => {})
      stream.push(input.slice(0, i))
      stream.push(input.slice(i))
      stream.end()
      assert.equal(preview, 'The key turns. ', marker + ' at ' + i)
    }
  }
})

test('a tool-only response grants XP once without restoring raw code as narration', () => {
  const state = createStarterGameState()
  const before = state.entities[state.leaderId].xp ?? 0
  const fence = String.fromCharCode(96).repeat(3)
  const narration = fence + 'tool_call\n{"name":"award_xp","args":{"amount":25}}\n' + fence
  const out = applyDMResponseToState(state, {provider:'gemini', effects:[], rolls:[], narration}, {kind:'action',message:'I turn the key.'})
  assert.equal(out.state.entities[state.leaderId].xp, before + 25)
  assert.doesNotMatch(out.narration ?? '', /award_xp|tool_call/)
  assert.ok(!out.state.log.some(entry => entry.text.includes('award_xp')))
  assert.equal(extractJsonAndSanitizeNarration('tool_call: award_xp(amount=25)').extractedCalls[0]?.args.amount, 25)
})

test('Quick Start offers a local cast and a valid opening in every realm', async () => {
  const {quickStart} = await import('../server/ai/campaignHero.js')
  const names = new Set<string>()
  for (const theme of THEMES) {
    const s = quickStart(theme)
    const hero = s.entities[s.leaderId]
    assert.equal(s.scene?.theme, theme)
    assert.ok(hero.name && hero.race && hero.origin && hero.archetype && s.premise)
    assert.ok(s.scene?.exits.length)
    names.add(hero.name)
  }
  assert.equal(names.size, THEMES.length)
})

test('a DM draft uses the current campaign and accepts only playable hero fields', async () => {
  const {heroPrompt, readHero, campaignHero} = await import('../server/ai/campaignHero.js')
  const prompt = heroPrompt('Skywake', 'My gnome captain charts an airship route to the missing observatory.')
  const draft = { name:'Ada Spindle', frame:'feminine', race:'Gnome', archetype:'Arcanist', origin:'Wandering Scholar',
    pronouns:'she/her', bio:'I built the observatory. I must find it before the storm.', cloth:'#114477', level:99, theme:'crypt' }
  const original = globalThis.fetch
  try {
    globalThis.fetch = async (url, options) => {
      assert.equal(url, 'https://api.anthropic.com/v1/messages')
      const input = JSON.parse(String(options?.body)).messages[0].content
      assert.match(input, /Skywake/)
      assert.match(input, /gnome captain/)
      return Response.json({content:[{type:'text',text:JSON.stringify(draft)}]})
    }
    const result = await campaignHero(prompt,'claude','test-only')
    assert.equal(result.origin, 'wandering_scholar')
    assert.equal(result.race,'gnome')
    assert.equal(result.frame,'feminine')
    assert.equal(result.attributes.intellect, 15)
    assert.ok(!('level' in result || 'theme' in result))
    assert.throws(() => readHero({...draft, race:'unknown'}))
    assert.throws(() => readHero({...draft, cloth:'invalid'}))
  } finally {
    globalThis.fetch = original
  }
})

test('combat marks distinguish damage types, slams and harmless hits', () => {
  for (const [type, mark] of Object.entries({fire:'scorch',thunder:'scorch',cold:'frost',poison:'acid',acid:'acid',slashing:'blood'}))
    assert.equal(impactMark(5,type),mark)
  assert.equal(impactMark(4,'bludgeoning','earthshaker'),'crater')
  assert.equal(impactMark(0,'fire'),undefined)
})

test('a confirmed join during dialogue promotes the existing NPC, an offer does not', () => {
  const s = createStarterGameState()
  const npc = Object.values(s.entities).find(e => e.faction === 'npc')!
  npc.name = 'Mira Ashfall'
  const reply = (narration: string) => applyDMResponseToState(s, { narration } as any, { kind: 'interact', message: 'Parley with Mira.' }).state
  assert.deepEqual(reply('Mira asks if she can join your party.').partyIds, s.partyIds)
  const joined = reply('She smiles. **Mira** has joined your party!')
  assert.equal(joined.partyIds.filter(id => joined.entities[id].name === npc.name).length, 1)
  assert.ok(!joined.entities[npc.id])
})

test('a portal cannot retain its own source or accept a duplicate DM destination', () => {
  const state = createStarterGameState()
  const origin = state.scene!
  const exit = origin.exits[0]
  Object.assign(exit, { kind: 'portal', label: 'Forward', linkedSceneId: origin.id, leadsTo: origin.name, locked: false })
  state.scenes = { [origin.id]: origin }
  for (const e of Object.values(state.entities)) {
    if (e.faction === 'party') Object.assign(e, {x: exit.x, z: exit.z})
    if (e.faction === 'enemy') e.hp = 0
  }
  const out = executeGameAction({state, action:'travel_exit', exitId:exit.id, actorId:state.leaderId})
  assert.ok(out.needsDmFollowUp)
  const after = applyDMResponseToState(out.state, {narration:'You emerge beyond the gate.', effects:[{type:'new_scene', scene:{...origin, id:'clone'}}]} as any, {kind:'action',message:out.dmFollowUpPrompt})
  assert.notEqual(after.state.scene?.name, origin.name)
  assert.notEqual(after.state.scene?.id, origin.id)
  assert.ok(after.state.scene?.exits.some(e => e.linkedSceneId === origin.id))
})

test('a missed swing and its Riposte resolve on separate animation beats', t => {
  const state = createStarterGameState()
  const hero = state.entities[state.leaderId]
  const foe = Object.values(state.entities).find(e => e.faction === 'enemy')!
  Object.assign(state.scene!, { width: 9, depth: 9, obstacles: [], surfaces: [], heights: [], exits: [], interactables: [] })
  Object.assign(hero, { x: 3, z: 4, hp: 100, maxHp: 100, defense: 1, conditions: [] })
  Object.assign(foe, { x: 4, z: 4, hp: 100, maxHp: 100, defense: 99, conditions: [], abilities: ['attack', 'riposte'] })
  state.partyIds = [hero.id]
  state.entities = { [hero.id]: hero, [foe.id]: foe }
  state.combat = {active:true, round:1, turnIndex:0, order:[hero.id,foe.id],combatantResources:{}} as any
  t.mock.method(Math, 'random', () => 0.5)
  const result = executeGameAction({state, action:'ability', abilityId:'attack', actorId:hero.id, targetId:foe.id})
  const miss = result.floatingTexts.find(f => f.text === 'MISS!')!
  const hit = result.floatingTexts.find(f => f.mark)!
  assert.equal(result.actionAnims[miss.animationIndex!].entityId, hero.id)
  assert.deepEqual(result.actionAnims[miss.animationIndex!].hitIds, [])
  assert.equal(result.actionAnims[hit.animationIndex!].entityId, foe.id)
  assert.deepEqual(result.actionAnims[hit.animationIndex!].hitIds, [hero.id])
})

test('studio completes partial builds and handles missing cosmetic fields', async () => {
  const {completeHeroChoices, localCampaignHero, readHero} = await import('../server/ai/campaignHero.js')
  const hero = localCampaignHero('Starship', 'A spaceship drifts through deep space.')
  assert.equal(hero.name, 'Nova Kepler')
  assert.equal(readHero({...hero, cloth:'aa1133', pronouns:undefined}).cloth, '#aa1133')
  const suggested = completeHeroChoices({...hero, attributes:{}})
  assert.equal(suggested.attributes.intellect,15)
  assert.equal(new Set(suggested.traits).size, 2)
  for (let score=8; score<=15; score++) {
    const actual = completeHeroChoices({...hero, traits:[suggested.traits[1]], attributes:{might:score}})
    assert.equal(actual.traits[0], suggested.traits[1])
    assert.equal(new Set(actual.traits).size, 2)
    assert.ok(actual.attributes.might >= score)
    assert.equal(Object.values(actual.attributes).reduce((s,n) => s+[0,1,2,3,4,5,7,9][n-8],0),27)
  }
})
