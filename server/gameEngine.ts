import { annotateGear } from '../shared/equipment.js'
import { baseLight, BRIGHT, computeLightMap, DARK, lightAt, torchbearerOf } from '../shared/light.js'
import { advanceSentries, ensureFacings, inVision } from '../shared/stealth.js'
import { buyFromMerchant, buyPriceFor, ensureShopStock, haggleRate, isMerchant, isSellable, itemPrice, merchantKind, sellPrice, sellPriceFor, sellToMerchant } from '../shared/trade.js'
import { pickCampfireTalk, pickCompanionBanter, ensurePersonalQuests, type BanterTrigger } from '../shared/storyEngine.js'
import type {
  Ability,
  Attribute,
  DMRequest,
  DMResponse,
  Entity,
  EnemyTemplateId,
  GameState,
  GridPoint,
  Item,
  RollRecord,
} from '../shared/types.js'
import {
  ABILITIES,
  ARCHETYPES,
  CLASS_LEVEL_UNLOCKS,
  FEATS,
  SUBCLASSES,
  XP_THRESHOLDS,
  areEntitiesHostile,
  assessCombatEscape,
  attemptCombatEscape,
  canEntityLevelUp,
  canProvokeOpportunityAttack,
  canReactorOpportunityAttack,
  checkAttackTerrain,
  chebyshev,
  chooseTacticalEnemyPlan,
  computeTacticalHitPreview,
  effectiveSpeed,
  getAvailableFeats,
  getSubclassesForArchetype,
  hasCondition,
  initiativeBonus,
  initialUses,
  isLeavingMeleeReach,
  isTileMovementAbility,
  isWithinAbilityRange,
  maxHpFor,
  resolveAbility,
  adjustForAffinity,
  syncWeaponAction,
  rollSavingThrow,
  monsterRegeneration,
  PACK_TACTICS,
  hasMagicResistance,
  hasUndeadFortitude,
  resolveThrowItem,
  listPartyThrowables,
  specialArrowSpec,
  heroBowAbility,
  makeCondition,
  scrollSpellId,
  CHAMPION_AFFIXES,
  makeChampion,
  ENEMY_TEMPLATES,
  createEnemy,
  SUMMONS,
  weatherNote,
  CALLS_FOR_HELP,
  reactionOn,
  TOGGLEABLE_REACTIONS,
  FOE_COUNTERSPELL,
  hasTrait,
  STENCH,
  POUNCE,
  resolveSaveAbility,
  DEATH_BURST,
  hasSunlightSensitivity,
  areaHitsAllies,
  hasSculptSpells,
  RAMPAGE,
  FOE_SHIELD,
  LEADERSHIP,
  PARRY,
  hasFrightfulPresence,
  isRechargeAbility,
  saveDC,
  NIMBLE_ESCAPE,
  ensureCommonTactics,
  damageAffinity,
  rollDeathSave,
  resolveOpportunityAttack,
  resolveSurfaceEffect,
  rollCheck,
  validateTileMovementDestination,
} from '../shared/rules.js'
import {
  applyEffect,
  applyLevelUp,
  applyPuzzleEvalRewards,
  awardXp,
  bringCampCompanionToActive,
  buildZoneArrivalMessage,
  clone,
  createStarterGameState,
  currentActor,
  dismissCompanion,
  enterScene,
  findEntity,
  getActiveSharedBlock,
  getGroupFollowers,
  getPartyMemberGroup,
  hostiles,
  isEntityInActiveBlock,
  isPlaceholderSceneName,
  lockSceneLogChoices,
  makeLog,
  orderEffectsForExecution,
  party,
  performLongRest,
  performShortRest,
  RATIONS_DESC,
  standClear,
  itemUse,
  pushPendingWorldEvent,
  sceneLogMeta,
  sendActiveMemberToCamp,
  setPartyMemberGroup,
  swapPartyAndCampMember,
  tagLogsWithCurrentScene,
  togglePartyGroupAll,
  updateZoneSummary,
  useInventoryItem,
  advanceClock,
  sleepUntilMorning,
  buildPostCombatNarrationPrompt,
} from '../shared/state.js'
import { removeDuplicateCompanyMembers } from '../shared/recruitment.js'
import {
  checkPassivePerception,
  disarmTrap,
  evaluatePuzzles,
  fireSiegeBallista,
  interactPuzzleNode,
  resolveAbilityOnEnvironment,
  isBreakableProp,
  resolveStepTriggers,
} from '../shared/puzzles.js'
import {
  rollProceduralLoot,
  equipItemToEntity,
  unequipItemFromEntity,
  getItemBonuses,
  inferItemSlot,
  isItemEquipable,
} from '../shared/equipment.js'
import { rollDice } from '../shared/dice.js'
import { resolveSurfaceAlchemy } from '../shared/surfaceAlchemy.js'
import { adjacentReachable, backOffAllies, buildGrid, flood, idx, isWalkable, lineOfSight, nearestFree, pathTo } from '../shared/grid.js'
import { calculateEncounterRating } from '../shared/combatRating.js'
import { attrMod, rollD20 } from '../shared/dice.js'
import { buildCampBlueprint, defaultSpec, generateScene } from '../shared/sceneBuilder.js'
import { exitSideOf, inferExitKind } from '../shared/sceneTransitions.js'
import {
  detectCombatDamageFromText,
  detectProvokedExistingNpc,
  detectRecruitmentFromNarration,
  detectXpFromNarration,
  extractJsonAndSanitizeNarration,
} from '../shared/aiGeminiShared.js'

export type ImpactMark = 'blood' | 'scorch' | 'frost' | 'acid' | 'crater'

export function impactMark(amount: number, damage?: string, ability?: string): ImpactMark | undefined {
  if (amount <= 0) return
  if (ability === 'earthshaker' || ability === 'sunburst_slam') return 'crater'
  if (damage === 'fire' || damage === 'thunder' || damage === 'lightning') return 'scorch'
  if (damage === 'cold') return 'frost'
  if (damage === 'acid' || damage === 'poison') return 'acid'
  return 'blood'
}

export interface FloatingTextEvent {
  animationIndex?: number
  mark?: ImpactMark
  x: number
  z: number
  text: string
  color: string
}

export interface ActionAnimEvent {
  hitIds?: string[]
  targetId?: string
  entityId: string
  actionType: 'attack' | 'cast' | 'interact' | 'heal' | 'hit' | 'death'
  targetX: number
  targetZ: number
}

export interface FleeAssessmentPayload {
  canFlee: boolean
  isActorsTurn: boolean
  hasAction: boolean
  isDisengaged: boolean
  standingOnExit: boolean
  adjacentFoeCount: number
  livingFoeCount: number
  escapeDc: number
  hasAdvantage: boolean
  dcBreakdown: string[]
  previousSceneName?: string
  reason?: string
}

export interface LevelUpOptionsPayload {
  heroId: string
  heroName: string
  archetype: string
  currentLevel: number
  nextLevel: number
  currentMaxHp: number
  baseNextMaxHp: number
  needsSubclass: boolean
  currentSubclassId?: string
  currentSubclassName?: string
  subclasses: {
    id: string
    name: string
    tagline: string
    passiveName: string
    passiveDesc: string
    nextUnlockTitle?: string
    nextUnlockDesc?: string
    nextUnlockAbilityId?: string
  }[]
  feats: {
    id: string
    name: string
    effectSummary: string
    description: string
  }[]
  classUnlockTitle?: string
  classUnlockDesc?: string
  classUnlockAbilityId?: string
}

export interface GameEngineResponse {
  ok: boolean
  state: GameState
  narration?: string
  systemMessages: string[]
  combatLines: string[]
  choices?: string[]
  rolls: RollRecord[]
  floatingTexts: FloatingTextEvent[]
  actionAnims: ActionAnimEvent[]
  walkedPaths?: Record<string, (GridPoint & { jump?: boolean })[]>
  sfxCues: string[]
  selectedEntityId?: string
  combatAlert?: string
  xpGained?: number
  levelUpReadyIds?: string[]
  levelUpOptions?: LevelUpOptionsPayload
  /** A merchant's wares and prices, after get_shop, buy or sell. */
  shop?: Record<string, unknown>
  fleeAssessment?: FleeAssessmentPayload
  needsDmFollowUp?: boolean
  dmFollowUpPrompt?: string
  error?: string
}

interface EventSink {
  systemMessages: string[]
  combatLines: string[]
  rolls: RollRecord[]
  floatingTexts: FloatingTextEvent[]
  actionAnims: ActionAnimEvent[]
  walkedPaths: Record<string, (GridPoint & { jump?: boolean })[]>
  sfxCues: string[]
  selectedEntityId?: string
  combatAlert?: string
  xpGained: number
  awardedEnemyIds: Set<string>
}

function makeEventSink(): EventSink {
  return {
    systemMessages: [],
    combatLines: [],
    rolls: [],
    floatingTexts: [],
    actionAnims: [],
    walkedPaths: {},
    sfxCues: [],
    xpGained: 0,
    awardedEnemyIds: new Set<string>(),
  }
}

const signed = (n: number) => (n >= 0 ? `+${n}` : `${n}`)

function pushCombatLog(state: GameState, events: EventSink, text: string, roll?: RollRecord) {
  state.log.push(
    makeLog('combat', text, {
      ...sceneLogMeta(state),
      isCombat: true,
      ...(roll ? { roll } : {}),
    })
  )
  events.combatLines.push(text)
  if (roll) events.rolls.push(roll)
}

function pushSystemLog(state: GameState, events: EventSink, text: string) {
  state.log.push(makeLog('system', text, sceneLogMeta(state)))
  events.systemMessages.push(text)
}

function addSfx(events: EventSink, cue: string) {
  if (!events.sfxCues.includes(cue)) {
    events.sfxCues.push(cue)
  }
}

const EXTRA_ATTACK_CLASSES = new Set(['vanguard', 'warden', 'ranger', 'monk'])

/** A plain weapon attack: an Action, no limited uses, swung or shot with Might or Agility. */
function isExtraAttackWeapon(ab: Ability): boolean {
  return ab.kind === 'attack' && ab.cost === 'action' && !ab.uses && ab.target === 'enemy' && (ab.attribute === 'might' || ab.attribute === 'agility')
}

/** 5e Extra Attack: from level 5, martial heroes follow a weapon attack with a second one in the same Action. */
function spendActionWithExtraAttack(state: GameState, actor: Entity, res: NonNullable<GameState["combat"]["combatantResources"]>[string], ab: Ability, events: EventSink): void {
  if (ab.id === 'action_surge') {
    // Free: it costs neither Action nor Bonus Action, and grants a fresh Action.
    res.extraActionAvailable = true
    pushSystemLog(state, events, `💢 Action Surge! ${actor.name} gains an extra Action this turn.`)
    return
  }
  if (ab.cost === 'action' && res.extraAttackReady && !res.actionAvailable && !res.extraActionAvailable && isExtraAttackWeapon(ab)) {
    res.extraAttackReady = false
    return
  }
  consumeCombatResource(res, ab.cost)
  if (actor.faction === 'party' && (actor.level || 1) >= 5 && EXTRA_ATTACK_CLASSES.has(actor.archetype || '') && isExtraAttackWeapon(ab) && actor.hp > 0) {
    res.extraAttackReady = true
    pushSystemLog(state, events, `⚔️ Extra Attack: ${actor.name} can make one more weapon attack this turn.`)
  }
}

function consumeCombatResource(res: NonNullable<GameState['combat']['combatantResources']>[string], cost: Ability['cost']) {
  if (cost === 'action') {
    if (res.extraActionAvailable) res.extraActionAvailable = false
    else res.actionAvailable = false
  } else if (cost === 'bonus') {
    res.bonusAvailable = false
  } else if (cost === 'reaction') {
    res.reactionAvailable = false
  }
}

function ensureCombatantResource(state: GameState, actor: Entity) {
  if (!state.combat.combatantResources) state.combat.combatantResources = {}
  if (!state.combat.combatantResources[actor.id]) {
    state.combat.combatantResources[actor.id] = {
      actionAvailable: true,
      extraActionAvailable: hasCondition(actor, 'hasted'),
      bonusAvailable: !hasCondition(actor, 'slowed'),
      reactionAvailable: !hasCondition(actor, 'slowed'),
      movementLeft: effectiveSpeed(actor, Math.max(1, state.combat.round || 1), hostiles(state).length > 0),
      turnEnded: false,
    }
  }
  return state.combat.combatantResources[actor.id]
}

function syncTopLevelCombatResources(state: GameState, actorId: string) {
  const res = state.combat.combatantResources?.[actorId]
  if (res) {
    state.combat.actionAvailable = res.actionAvailable || Boolean(res.extraActionAvailable) || Boolean(res.extraAttackReady)
    state.combat.bonusAvailable = res.bonusAvailable
    state.combat.reactionAvailable = res.reactionAvailable ?? true
    state.combat.movementLeft = res.movementLeft
  }
}

function processPuzzleStepTriggers(state: GameState, mover: Entity, pt: GridPoint, events: EventSink): boolean {
  if (!state.scene) return false
  const perc = checkPassivePerception(state.scene, mover)
  if (perc.spotted.length > 0) {
    addSfx(events, 'SFX_SpellCast')
    for (const spotted of perc.spotted) {
      events.floatingTexts.push({ x: spotted.x, z: spotted.z, text: 'TRAP SPOTTED!', color: '#fbbf24' })
    }
    for (const m of perc.messages) {
      pushCombatLog(state, events, m)
      pushPendingWorldEvent(state, m)
    }
  }

  const stepRes = resolveStepTriggers(state.scene, state.entities, mover, pt)
  if (stepRes.triggered) {
    for (const dmg of stepRes.damageTaken) {
      applyEffect(state, { type: 'damage', targetId: dmg.targetId, amount: dmg.amount, damageType: dmg.damageType })
      addSfx(events, 'SFX_HitImpact')
      events.floatingTexts.push({ x: pt.x, z: pt.z, text: `-${dmg.amount} SPIKES`, color: '#ef4444' })
    }
    for (const msg of stepRes.messages) {
      pushCombatLog(state, events, msg, stepRes.rolls[0])
    }
    if (stepRes.messages.length > 0) {
      pushPendingWorldEvent(state, stepRes.messages.join(' '))
    }
    if (stepRes.evaluation && (stepRes.evaluation.changed || stepRes.evaluation.solvedIds.length > 0)) {
      const rewardLines: string[] = []
      applyPuzzleEvalRewards(state, stepRes.evaluation, rewardLines)
      for (const l of rewardLines) pushSystemLog(state, events, l)
      if (stepRes.evaluation.solvedIds.length > 0) {
        events.floatingTexts.push({ x: pt.x, z: pt.z, text: 'PUZZLE SOLVED!', color: '#fbbf24' })
      }
    }
    const post = state.entities[mover.id]
    if (post && post.hp <= 0) return true
  } else if (state.scene.interactables.some((i) => !i.hidden && i.type === 'pressure_plate')) {
    const evalRes = evaluatePuzzles(state.scene, state.entities)
    if (evalRes.changed || evalRes.solvedIds.length > 0) {
      const rewardLines: string[] = []
      applyPuzzleEvalRewards(state, evalRes, rewardLines)
      for (const l of rewardLines) pushSystemLog(state, events, l)
    }
  }
  return false
}

function runEnvironmentalAbility(state: GameState, actor: Entity, ab: Ability, centerPos: GridPoint, events: EventSink): boolean {
  if (!state.scene) return false
  const envRes = resolveAbilityOnEnvironment(state.scene, state.entities, actor, ab, centerPos)
  if (!envRes.triggered) return false
  for (const s of envRes.spawnedSurfaces) {
    applyEffect(state, { type: 'spawn_surface', x: s.x, z: s.z, surface: s.surface, radius: s.radius })
  }
  if (envRes.directDamage?.length) {
    for (const dd of envRes.directDamage) {
      applyEffect(state, { type: 'damage', targetId: dd.targetId, amount: dd.amount, damageType: dd.damageType })
      if (dd.condition) {
        applyEffect(state, { type: 'condition', targetId: dd.targetId, condition: dd.condition })
      }
      const ent = state.entities[dd.targetId]
      if (ent) {
        events.floatingTexts.push({ x: ent.x, z: ent.z, text: `-${dd.amount} ${dd.damageType}`, color: '#f59e0b' })
      }
    }
  }
  if (envRes.blastAreaDamage) {
    const b = envRes.blastAreaDamage
    addSfx(events, 'SFX_SpellImpact')
    events.floatingTexts.push({ x: b.x, z: b.z, text: `-${b.amount} BLAST!`, color: '#f97316' })
    for (const ent of Object.values(state.entities)) {
      if (ent.hp > 0 && chebyshev(ent, b) <= b.radius) {
        applyEffect(state, { type: 'damage', targetId: ent.id, amount: b.amount, damageType: b.damageType })
        events.floatingTexts.push({ x: ent.x, z: ent.z, text: `-${b.amount} ${b.damageType}`, color: '#ef4444' })
      }
    }
  }
  if (envRes.lootGold && envRes.lootGold > 0) {
    applyEffect(state, { type: 'give_gold', amount: envRes.lootGold, reason: 'Destroyed container' })
  }
  if (envRes.lootItems?.length) {
    for (const li of envRes.lootItems) applyEffect(state, { type: 'give_item', item: li })
  }
  for (const msg of envRes.messages) pushCombatLog(state, events, msg)
  if (envRes.messages.length > 0) pushPendingWorldEvent(state, envRes.messages.join(' '))
  if (envRes.evaluation && (envRes.evaluation.changed || envRes.evaluation.solvedIds.length > 0)) {
    const rewardLines: string[] = []
    applyPuzzleEvalRewards(state, envRes.evaluation, rewardLines)
    for (const l of rewardLines) pushSystemLog(state, events, l)
  }
  return true
}

function grantPartyXp(state: GameState, amount: number, reason: string, events: EventSink) {
  if (amount <= 0) return
  events.xpGained += amount
  // Announce "level up ready" only when this award crosses the threshold, not on every gain after it.
  const readyBefore = new Set(party(state).filter((m) => canEntityLevelUp(m)).map((m) => m.id))
  awardXp(state, amount, false)
  addSfx(events, 'SFX_DiceSuccess')
  for (const m of party(state)) {
    if (m.hp > 0) {
      events.floatingTexts.push({ x: m.x, z: m.z, text: `+${amount} XP`, color: '#fbbf24' })
      if (canEntityLevelUp(m) && !readyBefore.has(m.id)) {
        events.floatingTexts.push({ x: m.x, z: m.z, text: 'LEVEL UP READY!', color: '#f59e0b' })
      }
    }
  }
  pushCombatLog(state, events, `+${amount} XP (${reason})`)
}

/**
 * Lair actions (5e): at the top of each round from round 2, a boss's lair lashes out. The ground erupts
 * around one hero in the boss's own element: everyone within 1 cell makes an Agility save for half, and
 * fire, ice or poison is left behind where it fits.
 */
function lairAction(state: GameState, round: number, events: EventSink): void {
  if (round < 2 || !state.combat?.active) return
  const boss = Object.values(state.entities).find((e) => e.isBoss && e.hp > 0 && e.faction === 'enemy')
  if (!boss) return
  const heroes = party(state).filter((p) => p.hp > 0)
  if (!heroes.length) return
  const target = heroes[Math.floor(Math.random() * heroes.length)]
  const element = (boss.abilities || []).map((id) => ABILITIES[id]?.damageType).find((d) => d && d !== 'slashing' && d !== 'piercing' && d !== 'bludgeoning') || 'bludgeoning'
  const surface = element === 'fire' ? 'fire' : element === 'cold' ? 'ice' : element === 'poison' || element === 'acid' ? 'poison' : undefined
  const name = element === 'bludgeoning' ? 'Falling Rubble' : `${element[0].toUpperCase()}${element.slice(1)} Eruption`
  const ab = { id: 'lair_action', name, icon: '🌋', cost: 'bonus', kind: 'save', target: 'any', range: 0, radius: 1, attribute: 'presence', saveAttribute: 'agility', dice: '2d6', damageType: element, description: '' } as unknown as Ability
  pushCombatLog(state, events, `🌋 Lair action: ${boss.name}'s lair lashes out! ${name} around ${target.name}.`)
  events.floatingTexts.push({ x: target.x, z: target.z, text: name.toUpperCase(), color: '#f97316' })
  if (state.scene && surface) applyEffect(state, { type: 'spawn_surface', x: target.x, z: target.z, surface, radius: 1 })
  for (const t of heroes.filter((h) => chebyshev(h, target) <= 1)) {
    const out = resolveSaveAbility(boss, t, ab, Math.random, { others: Object.values(state.entities), scene: state.scene || undefined })
    for (const line of out.lines) pushCombatLog(state, events, line)
    events.rolls.push(...out.rolls)
    for (const fx of out.effects) {
      logConcentration(state, events, applyEffect(state, fx))
      if (fx.type === 'damage') events.floatingTexts.push({ x: t.x, z: t.z, text: `-${fx.amount}`, mark: impactMark(fx.amount, fx.damageType), color: '#f97316' })
    }
  }
}

/**
 * Call for Help: some foes, once hurt, spend their turn sounding a horn or a shriek. Help arrives at the
 * far edge of the field at the top of the next round, so dropping the caller fast is worth it.
 */
function callForHelp(state: GameState, enemy: Entity, events: EventSink): boolean {
  const call = enemy.template ? CALLS_FOR_HELP[enemy.template] : undefined
  if (!call || enemy.calledForHelp || !state.scene || !state.combat?.active) return false
  // One call per fight: once help has been sent for, the rest of the pack fights on.
  if (state.combat.helpCalled) return false
  if ((state.combat.round || 1) < 2 || enemy.hp > enemy.maxHp * 0.6) return false
  if (hasCondition(enemy, 'stunned') || hasCondition(enemy, 'asleep') || hasCondition(enemy, 'frozen')) return false
  const heroes = party(state).filter((p) => p.hp > 0)
  if (!heroes.length) return false
  enemy.calledForHelp = true
  state.combat.helpCalled = true
  // The far edge from the party.
  const w = state.scene.width
  const d = state.scene.depth
  const cx = heroes.reduce((a, h) => a + h.x, 0) / heroes.length
  const cz = heroes.reduce((a, h) => a + h.z, 0) / heroes.length
  const edges = [{ x: Math.floor(w / 2), z: 1 }, { x: Math.floor(w / 2), z: d - 2 }, { x: 1, z: Math.floor(d / 2) }, { x: w - 2, z: Math.floor(d / 2) }]
  const spot = edges.sort((a, b) => Math.hypot(b.x - cx, b.z - cz) - Math.hypot(a.x - cx, a.z - cz))[0]
  if (!state.combat.reinforcements) state.combat.reinforcements = []
  state.combat.reinforcements.push({ template: call.answer, count: call.count, round: (state.combat.round || 1) + 1, x: spot.x, z: spot.z, caller: enemy.name })
  events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'CALLS FOR HELP', color: '#f59e0b' })
  pushCombatLog(state, events, `📯 ${enemy.name} ${call.call}! Something answers from the edge of the field. Help arrives next round.`)
  return true
}

function arriveReinforcements(state: GameState, round: number, events: EventSink): void {
  const due = (state.combat.reinforcements || []).filter((r) => r.round <= round)
  if (!due.length) return
  state.combat.reinforcements = (state.combat.reinforcements || []).filter((r) => r.round > round)
  for (const r of due) {
    for (let i = 0; i < r.count; i++) {
      if (!state.scene) break
      const g = buildGrid(state.scene, { entities: Object.values(state.entities) })
      const taken = new Set(Object.values(state.entities).filter((e) => e.hp > 0).map((e) => idx(g, e.x, e.z)))
      const spot = nearestFree(g, r.x, r.z, taken)
      if (!spot) break
      const before = new Set(Object.keys(state.entities))
      applyEffect(state, { type: 'spawn_enemy', template: r.template as EnemyTemplateId, x: spot.x, z: spot.z })
      // Those who answer a call don't call in turn.
      for (const id of Object.keys(state.entities)) {
        if (before.has(id)) continue
        state.entities[id].calledForHelp = true
        // Reinforcements are passing through: they aren't part of the scene's standing garrison.
        if (state.scene.enemies) state.scene.enemies = state.scene.enemies.filter((e) => e.id !== id)
      }
    }
    pushCombatLog(state, events, `⚔️ Reinforcements answer ${r.caller}'s call: ${r.count > 1 ? `${r.count} more foes join` : 'another foe joins'} the fight!`)
    events.floatingTexts.push({ x: r.x, z: r.z, text: 'REINFORCEMENTS', color: '#ef4444' })
  }
}

/** Rain and storms put out the fight's fires at the top of each round. */
function weatherTick(state: GameState, events: EventSink): void {
  const w = state.scene?.ambient?.weather
  if (!state.scene || (w !== 'rain' && w !== 'heavy_storm')) return
  const fires = (state.scene.surfaces || []).filter((s) => s.type === 'fire')
  if (fires.length) {
    state.scene.surfaces = (state.scene.surfaces || []).filter((s) => s.type !== 'fire')
    pushCombatLog(state, events, `🌧️ The ${w === 'rain' ? 'rain' : 'storm'} hisses on the flames and puts them out.`)
  }
  for (const e of Object.values(state.entities)) {
    if (e.hp > 0 && hasCondition(e, 'burning')) {
      e.conditions = e.conditions.filter((c) => c.id !== 'burning')
      events.floatingTexts.push({ x: e.x, z: e.z, text: 'DOUSED', color: '#60a5fa' })
    }
  }
}

/** A boss's marked area attack lands: everyone still inside takes it, with three-quarters more dice. */
function releaseTelegraph(state: GameState, enemy: Entity, events: EventSink): boolean {
  const t = (state.combat.telegraphs || []).find((x) => x.casterId === enemy.id)
  if (!t) return false
  state.combat.telegraphs = (state.combat.telegraphs || []).filter((x) => x !== t)
  const base = ABILITIES[t.abilityId]
  if (!base) return false
  const empowered = (base.dice || '').replace(/^(\d+)d/, (_m, n) => `${Math.ceil(parseInt(n, 10) * 1.75)}d`)
  const ab: Ability = { ...base, dice: empowered || base.dice, name: `Empowered ${base.name}` }
  if (base.uses) {
    if (!enemy.abilityUses) enemy.abilityUses = initialUses(enemy.abilities || [])
    enemy.abilityUses[base.id] = Math.max(0, (enemy.abilityUses[base.id] ?? base.uses) - 1)
  }
  if (isRechargeAbility(base) && (enemy.abilities || []).some((id) => id !== base.id && ABILITIES[id]?.kind === 'attack' && !isRechargeAbility(ABILITIES[id]))) {
    enemy.recharging = [...(enemy.recharging || []).filter((id) => id !== base.id), base.id]
  }
  const caught = Object.values(state.entities).filter((e) => e.hp > 0 && chebyshev(t, e) <= t.radius
    && (e.faction === 'party' || e.summonerId || (areaHitsAllies(base) && !hasSculptSpells(enemy) && e.faction === 'enemy' && e.id !== enemy.id)))
  events.actionAnims.push({ entityId: enemy.id, actionType: 'cast', targetX: t.x, targetZ: t.z })
  addSfx(events, 'SFX_SpellCast')
  if (!caught.length) {
    pushCombatLog(state, events, `💥 ${enemy.name} unleashes ${ab.name}, but everyone got clear!`)
    events.floatingTexts.push({ x: t.x, z: t.z, text: 'DODGED!', color: '#22c55e' })
    return true
  }
  pushCombatLog(state, events, `💥 ${enemy.name} unleashes ${ab.name} on the marked area!`)
  const outcome = resolveAbility(enemy, ab, caught, { others: Object.values(state.entities), scene: state.scene || undefined, center: { x: t.x, z: t.z }, combatantResources: state.combat?.combatantResources })
  applyOutcomeWithFeedback(state, enemy, ab, { x: t.x, z: t.z }, caught, outcome, events)
  processSlainEnemies(state, enemy, caught, events)
  return true
}

/** Call a summoned ally into the fight beside its summoner. It acts at the end of the round order. */
function summonAlly(state: GameState, summoner: Entity, abilityId: string, events: EventSink): void {
  const def = SUMMONS[abilityId]
  if (!def || !state.scene) return
  // One summon per hero: a new call replaces the old one.
  for (const old of Object.values(state.entities).filter((e) => e.summonerId === summoner.id)) dismissSummon(state, old, events, 'fades as a new ally answers')
  const g = buildGrid(state.scene, { entities: Object.values(state.entities) })
  const taken = new Set(Object.values(state.entities).filter((e) => e.hp > 0).map((e) => idx(g, e.x, e.z)))
  const spot = nearestFree(g, summoner.x, summoner.z, taken)
  if (!spot) return
  const lvl = summoner.level || 1
  const id = `summon_${summoner.id}_${state.combat.round || 1}`
  const base = createEnemy(def.template as EnemyTemplateId, id, def.name, spot.x, spot.z, lvl)
  const s: Entity = {
    ...base,
    faction: 'npc',
    disposition: 'friendly',
    isNpc: true,
    summonerId: summoner.id,
    hp: def.hp(lvl),
    maxHp: def.hp(lvl),
    defense: def.defense(lvl),
    speed: def.speed,
    attributes: { ...def.attributes },
    abilities: [def.ability],
    abilityUses: {},
    xpValue: 0,
    isBoss: false,
    tier: 'minion',
    level: lvl,
    conditions: [],
  }
  state.entities[id] = s
  if (!state.combat.order.includes(id)) state.combat.order.push(id)
  if (!state.combat.combatantResources) state.combat.combatantResources = {}
  state.combat.combatantResources[id] = { actionAvailable: true, bonusAvailable: true, reactionAvailable: true, movementLeft: def.speed, turnEnded: false }
  events.actionAnims.push({ entityId: summoner.id, actionType: 'cast', targetX: spot.x, targetZ: spot.z })
  events.floatingTexts.push({ x: spot.x, z: spot.z, text: def.name.toUpperCase(), color: '#a7f3d0' })
  pushCombatLog(state, events, `✨ ${summoner.name} calls a ${def.name} (${s.hp} HP) to fight at their side. It acts on its own each round.`)
}

function dismissSummon(state: GameState, s: Entity, events: EventSink, why: string): void {
  delete state.entities[s.id]
  state.combat.order = (state.combat.order || []).filter((id) => id !== s.id)
  if (state.combat.combatantResources) delete state.combat.combatantResources[s.id]
  pushCombatLog(state, events, `${s.name} ${why}.`)
}

/**
 * BG3-style Perception: a hero who comes within 3 cells of something hidden (a cache, a trap plate, a
 * secret lever) rolls Awareness once against its DC; on a success it is revealed for the party.
 */
function passivePerception(state: GameState, events: EventSink): void {
  const hidden = (state.scene?.interactables || []).filter((i) => i.hidden)
  if (!hidden.length) return
  const heroes = party(state).filter((p) => p.hp > 0 && !hasCondition(p, 'blinded'))
  for (const it of hidden) {
    for (const h of heroes) {
      if (!it.hidden || chebyshev(h, it) > 3 || (it.perceivedBy || []).includes(h.id)) continue
      it.perceivedBy = [...(it.perceivedBy || []), h.id]
      const dc = it.inspectDC ?? 14
      // Like BG3, only a success is shown: a failed roll would give away that something is there.
      const roll = rollCheck(h, 'awareness', dc, `Perception`)
      if (roll.success) {
        events.rolls.push(roll)
        it.hidden = false
        // Searching can uncover a cache beneath an actor. Don't turn the
        // occupied square into a solid obstacle while they stand on it.
        if (it.type === 'chest' && Object.values(state.entities).some(e => e.hp > 0 && e.x === it.x && e.z === it.z)) {
          it.blocksMovement = false
        }
        events.floatingTexts.push({ x: it.x, z: it.z, text: 'DISCOVERED!', color: '#facc15' })
        pushSystemLog(state, events, `🔍 ${h.name} notices something: ${it.name}! (Perception ${roll.total} vs DC ${dc})`)
      }
    }
  }
}

/** Summons leave when they drop or when the fight is over; a fallen boss's wind-up fizzles. */
function cleanupSummons(state: GameState, events: EventSink): void {
  if (state.combat.telegraphs?.length) {
    state.combat.telegraphs = state.combat.active ? state.combat.telegraphs.filter((t) => (state.entities[t.casterId]?.hp ?? 0) > 0) : []
  }
  for (const s of Object.values(state.entities).filter((e) => e.summonerId)) {
    const summoner = state.entities[s.summonerId!]
    if (s.hp <= 0) dismissSummon(state, s, events, 'is destroyed and fades away')
    else if (!state.combat.active) dismissSummon(state, s, events, 'fades away as the fight ends')
    else if (!summoner || summoner.hp <= 0) dismissSummon(state, s, events, 'loses its bond and fades away')
  }
}

/** A summoned ally's turn: close on the nearest foe and attack it. */
function executeSummonTurn(state: GameState, s: Entity, events: EventSink): void {
  const foes = hostiles(state).filter((e) => e.hp > 0)
  if (!foes.length || !state.scene) return
  foes.sort((a, b) => chebyshev(a, s) - chebyshev(b, s))
  const target = foes[0]
  const ab = ABILITIES[(s.abilities || [])[0]]
  if (!ab) return
  if (chebyshev(target, s) > 1 && !hasCondition(s, 'rooted') && !hasCondition(s, 'grappled')) {
    const g = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [s.id] })
    const field = flood(g, { x: s.x, z: s.z })
    const taken = new Set(Object.values(state.entities).filter((e) => e.hp > 0 && e.id !== s.id).map((e) => idx(g, e.x, e.z)))
    const dest = adjacentReachable(g, field, target, 1).find((p) => !taken.has(idx(g, p.x, p.z)))
    const path = dest ? pathTo(g, field, dest) : null
    if (path && path.length) {
      const speed = effectiveSpeed(s, state.combat.round || 1, true)
      let stop = -1
      for (let i = 0; i < path.length; i++) {
        if (field.dist[idx(g, path[i].x, path[i].z)] > speed) break
        if (!taken.has(idx(g, path[i].x, path[i].z))) stop = i
      }
      if (stop >= 0) {
        events.walkedPaths[s.id] = [{ x: s.x, z: s.z }, ...path.slice(0, stop + 1)]
        s.x = path[stop].x
        s.z = path[stop].z
      }
    }
  }
  if (chebyshev(target, s) <= 1) {
    events.actionAnims.push({ entityId: s.id, actionType: 'attack', targetX: target.x, targetZ: target.z })
    const outcome = resolveAbility(s, ab, [target], { others: Object.values(state.entities), scene: state.scene || undefined, combatantResources: state.combat?.combatantResources })
    applyOutcomeWithFeedback(state, s, ab, { x: target.x, z: target.z }, [target], outcome, events)
    processSlainEnemies(state, s, [target], events)
  } else {
    pushCombatLog(state, events, `${s.name} bounds toward ${target.name}.`)
  }
}

/** Death Burst: some creatures explode as they fall, and everyone close by makes an Agility save for half. */
function deathBurst(state: GameState, dead: Entity, events: EventSink): void {
  const burst = dead.template ? DEATH_BURST[dead.template] : undefined
  if (!burst) return
  const ab: Ability = { id: 'death_burst', name: burst.name, icon: '💥', cost: 'bonus', kind: 'save', target: 'any', range: 0, radius: burst.radius, attribute: 'resilience', saveAttribute: 'agility', dice: burst.dice, damageType: burst.damageType as Ability['damageType'], description: '' } as unknown as Ability
  const caught = Object.values(state.entities).filter((e) => e.id !== dead.id && e.hp > 0 && chebyshev(dead, e) <= burst.radius && (e.faction === 'party' || e.faction === 'enemy'))
  pushCombatLog(state, events, `💥 ${dead.name} bursts apart as it falls: ${burst.name}!`)
  if (state.scene && burst.surface) applyEffect(state, { type: 'spawn_surface', x: dead.x, z: dead.z, surface: burst.surface, radius: 1 })
  for (const t of caught) {
    const out = resolveSaveAbility(dead, t, ab, Math.random, { others: Object.values(state.entities), scene: state.scene || undefined })
    for (const line of out.lines) pushCombatLog(state, events, line)
    events.rolls.push(...out.rolls)
    for (const fx of out.effects) {
      logConcentration(state, events, applyEffect(state, fx))
      if (fx.type === 'damage') events.floatingTexts.push({ x: t.x, z: t.z, text: `-${fx.amount}`, mark: impactMark(fx.amount, fx.damageType), color: '#f97316' })
    }
  }
}

/** Adds a defeated foe to the party's Bestiary (BG3-style monster notes in the journal). */
function recordBestiary(state: GameState, foe: Entity) {
  if (foe.faction === 'party' || foe.summonerId || (foe as any).bestiaryCounted) return
  ;(foe as any).bestiaryCounted = true
  const key = foe.template || foe.name.toLowerCase()
  const tpl = foe.template ? ENEMY_TEMPLATES[foe.template as EnemyTemplateId] : undefined
  if (!state.bestiary) state.bestiary = {}
  const prev = state.bestiary[key]
  // Notes describe the kind, not this one fight: leave out champion affixes and spent-this-fight markers.
  const notes = affinityNote({ ...foe, champion: undefined, counterspellUsed: false, calledForHelp: false, leadershipUsed: false, parryUsed: false, displacementBroken: false, recharging: [] } as Entity)
    .split('\n').filter((l) => !/ left$|Legendary Resistance/.test(l)).join('\n')
  state.bestiary[key] = {
    name: tpl?.name || foe.name,
    description: tpl?.description || prev?.description,
    defeated: (prev?.defeated || 0) + 1,
    notes: notes || prev?.notes || 'Nothing unusual about it.',
    firstScene: prev?.firstScene || state.scene?.name,
  }
}

function processSlainEnemies(state: GameState, killer: Entity | undefined, candidates: Entity[], events: EventSink) {
  const partyLvl = Math.max(1, ...party(state).map((p) => p.level || 1))
  const isFiendWarlock = Boolean(
    killer?.subclass?.toLowerCase() === 'fiend' ||
    killer?.passives?.some((p) => p.toLowerCase().includes("dark one"))
  )

  for (const cand of candidates) {
    const targetAfter = state.entities[cand.id]
    if (targetAfter && targetAfter.hp > 0) delete (targetAfter as any).slainHandled
    if (targetAfter && targetAfter.hp <= 0) {
      // A foe dies once: hitting the body again (or a later sweep over every entity) must not replay
      // the death, the loot or the XP. Revived foes clear the mark when they get hit points back.
      if ((targetAfter as any).slainHandled) continue
      ;(targetAfter as any).slainHandled = true
      events.actionAnims.push({
        entityId: targetAfter.id,
        actionType: 'death',
        targetX: targetAfter.x,
        targetZ: targetAfter.z,
      })
      if (!state.slain) state.slain = []
      const record = `${targetAfter.name}${targetAfter.role ? ` (${targetAfter.role})` : ''}`
      if (!state.slain.includes(record)) state.slain.push(record)
      if (state.scene?.npcs) {
        state.scene.npcs = state.scene.npcs.filter((sn) => sn.id !== cand.id && sn.name !== targetAfter.name)
      }
      if ((cand.faction === 'enemy' || cand.disposition === 'hostile') && !events.awardedEnemyIds.has(cand.id)) {
        events.awardedEnemyIds.add(cand.id)
        if (isFiendWarlock && killer && killer.hp > 0) {
          applyEffect(state, { type: 'temp_hp', targetId: killer.id, amount: 4 })
          events.floatingTexts.push({ x: killer.x, z: killer.z, text: '+4 Temp HP', color: '#c084fc' })
          pushCombatLog(state, events, `Dark One's Blessing: ${killer.name} gains 4 Temp HP on slaying ${targetAfter.name}!`)
        }
        deathBurst(state, targetAfter, events)
        // Pact Vitality: heroes with the trait drink in a foe's death nearby (3 temp HP).
        for (const h of party(state).filter((p) => p.hp > 0 && chebyshev(p, targetAfter) <= 3 && hasTrait(p, 'pact_vitality'))) {
          applyEffect(state, { type: 'temp_hp', targetId: h.id, amount: 3 })
          events.floatingTexts.push({ x: h.x, z: h.z, text: '+3 Temp HP', color: '#c084fc' })
        }
        recordBestiary(state, targetAfter)
        const earnedXp = targetAfter.xpValue || (targetAfter as any).xp || 60
        grantPartyXp(state, earnedXp, `Defeated ${targetAfter.name}`, events)

        const enemyLevel = targetAfter.level || 1
        const goldMin = Math.max(2, enemyLevel * 3)
        const goldMax = goldMin + Math.max(5, enemyLevel * 5)
        const goldDrop = Math.floor(goldMin + Math.random() * (goldMax - goldMin))
        if (goldDrop > 0) {
          applyEffect(state, { type: 'give_gold', amount: goldDrop, reason: `Looted ${targetAfter.name}` })
          events.floatingTexts.push({ x: targetAfter.x, z: targetAfter.z, text: `+${goldDrop} gp`, color: '#fbbf24' })
        }

        if ((targetAfter.potions || 0) > 0) {
          applyEffect(state, { type: 'give_item', item: { name: 'Healing Draught', quantity: targetAfter.potions || 1, kind: 'potion', description: 'Restores 2d4+2 HP.' } })
          pushCombatLog(state, events, `${targetAfter.name} never got to drink their Healing Draught: the party takes it.`)
          targetAfter.potions = 0
        }
        // Champions drop loot from the better table, like a boss.
        const isBossFoe = Boolean(targetAfter.isBoss || targetAfter.champion || (targetAfter.maxHp || 0) >= 40)
        const isEliteFoe = Boolean((targetAfter.maxHp || 0) >= 24)
        if (isBossFoe || isEliteFoe || Math.random() < 0.35) {
          const lootItem = rollProceduralLoot(partyLvl, isBossFoe)
          applyEffect(state, { type: 'give_item', item: lootItem })
          pushCombatLog(
            state,
            events,
            `Loot Dropped! ${targetAfter.name} dropped ${lootItem.name} (${lootItem.rarity || 'uncommon'}).`
          )
          events.floatingTexts.push({ x: targetAfter.x, z: targetAfter.z, text: lootItem.name, color: '#fbbf24' })
        }
      }
    }
  }
}

function applyOutcomeWithFeedback(
  state: GameState,
  actor: Entity,
  ab: Ability,
  centerPos: GridPoint,
  affectedTargets: Entity[],
  outcome: ReturnType<typeof resolveAbility>,
  events: EventSink
) {
  // Keep each roll and damage number attached to its own blow in a batched turn.
  const feedbackStart = events.floatingTexts.length
  let index = events.actionAnims.length - 1
  while (index >= 0 && (events.actionAnims[index].entityId !== actor.id || !['attack', 'cast', 'heal'].includes(events.actionAnims[index].actionType))) index--
  if (ab.radius && ab.radius > 0) {
    if (ab.id === 'fireball' || ab.id === 'meteor_strike') {
      applyEffect(state, { type: 'spawn_surface', x: centerPos.x, z: centerPos.z, surface: 'fire', radius: 2 })
    } else if (ab.id === 'dragon_breath' || ab.id === 'ancient_cataclysm_breath') {
      applyEffect(state, { type: 'spawn_surface', x: centerPos.x, z: centerPos.z, surface: 'fire', radius: 1 })
    } else if (ab.id === 'frost_nova') {
      applyEffect(state, { type: 'spawn_surface', x: centerPos.x, z: centerPos.z, surface: 'ice', radius: 1 })
    } else if (ab.id === 'fan_of_knives') {
      applyEffect(state, { type: 'spawn_surface', x: centerPos.x, z: centerPos.z, surface: 'poison', radius: 1 })
    }
  }

  // Champion affixes: Vampiric foes drink what they deal, Blazing foes set their victims alight.
  if (actor.champion === 'vampiric' || actor.champion === 'fiery') {
    const dealt = outcome.effects.filter((fx) => fx.type === 'damage' && fx.targetId !== actor.id && state.entities[fx.targetId]?.faction !== actor.faction) as { targetId: string; amount: number }[]
    if (dealt.length && actor.champion === 'vampiric') {
      const drink = Math.floor(dealt.reduce((n, fx) => n + ((fx as any).amount || 0), 0) / 2)
      if (drink > 0 && actor.hp > 0) {
        outcome.effects.push({ type: 'heal', targetId: actor.id, amount: drink })
        outcome.lines.push(`🩸 ${actor.name} drinks deep, healing ${drink}.`)
      }
    }
    if (actor.champion === 'fiery') {
      for (const id of new Set(dealt.map((fx) => (fx as any).targetId as string))) outcome.effects.push({ type: 'condition', targetId: id, condition: makeCondition('burning', 2) })
    }
  }

  const impactedTargets = new Set<string>()
  let counterIndex: number | undefined
  let riposteIndex: number | undefined
  for (const fx of outcome.effects) {
    if (fx.type === 'reaction_spent' && fx.counter) {
      counterIndex = events.actionAnims.length
      if (fx.counter === 'riposte') riposteIndex = counterIndex
      events.actionAnims.push({ entityId: fx.targetId, actionType: fx.counter === 'rebuke' ? 'cast' : 'attack',
        targetId: actor.id, targetX: actor.x, targetZ: actor.z, hitIds: [] })
    }
    const prevHp = fx.type === 'damage' ? (state.entities[fx.targetId]?.hp ?? 0) : 0
    logConcentration(state, events, applyEffect(state, fx))
    if (fx.type === 'damage') {
      const hitEnt = state.entities[fx.targetId]
      const px = hitEnt ? hitEnt.x : centerPos.x
      const pz = hitEnt ? hitEnt.z : centerPos.z
      const animationIndex = fx.targetId === actor.id ? counterIndex : undefined
      if (animationIndex !== undefined) events.actionAnims[animationIndex].hitIds = [actor.id]
      else if (fx.amount > 0) impactedTargets.add(fx.targetId)
      events.floatingTexts.push({ animationIndex, x: px, z: pz, text: `-${fx.amount}`, mark: impactMark(fx.amount, fx.damageType || ab.damageType, ab.id), color: '#ef4444' })
      if (prevHp > 0 && hitEnt && hitEnt.hp <= 0) {
        events.floatingTexts.push({ animationIndex, x: px, z: pz, text: 'SLAIN!', color: '#f87171' })
      }
      addSfx(events, 'SFX_HitImpact')
    } else if (fx.type === 'heal') {
      const hitEnt = state.entities[fx.targetId]
      if (hitEnt) {
        events.floatingTexts.push({ x: hitEnt.x, z: hitEnt.z, text: `+${fx.amount} HP`, color: '#2ecc71' })
        addSfx(events, 'SFX_HealChime')
      }
    } else if (fx.type === 'temp_hp') {
      const hitEnt = state.entities[fx.targetId]
      if (hitEnt) {
        events.floatingTexts.push({ x: hitEnt.x, z: hitEnt.z, text: `+${fx.amount} Temp HP`, color: '#38bdf8' })
      }
    } else if (fx.type === 'condition') {
      const condEnt = state.entities[fx.targetId]
      if (condEnt) {
        if (fx.targetId !== actor.id) impactedTargets.add(fx.targetId)
        if (!(fx.condition.id === 'hidden' && fx.targetId === actor.id)) {
          events.floatingTexts.push({ x: condEnt.x, z: condEnt.z, text: fx.condition.name.toUpperCase(), color: '#c084fc' })
        }
      }
    } else if (fx.type === 'remove_condition' && fx.conditionId === 'hidden') {
      events.floatingTexts.push({ x: actor.x, z: actor.z, text: 'REVEALED!', color: '#f59e0b' })
    } else if (fx.type === 'move') {
      const isChasm = outcome.lines.some((l) => l.includes('CHASM FALL'))
      const isCliff = outcome.lines.some((l) => l.includes('CLIFF FALL'))
      if (isChasm) events.floatingTexts.push({ x: fx.x, z: fx.z, text: 'CHASM FALL!', color: '#ef4444' })
      else if (isCliff) events.floatingTexts.push({ x: fx.x, z: fx.z, text: 'CLIFF FALL!', color: '#f97316' })
    }
  }

  for (const hitId of impactedTargets) {
    if (hitId !== actor.id && state.entities[hitId]) {
      const hEnt = state.entities[hitId]
      events.actionAnims.push({
        entityId: hitId,
        actionType: hEnt.hp <= 0 ? 'death' : 'hit',
        targetX: actor.x,
        targetZ: actor.z,
      })
    }
  }

  for (const r of outcome.rolls) {
    if (r.kind === 'attack') {
      const animationIndex = r.label?.startsWith('Riposte Reaction') ? riposteIndex : undefined
      const point = animationIndex === undefined ? centerPos : actor
      if (r.critical) {
        addSfx(events, 'SFX_DiceSuccess')
        events.floatingTexts.push({ animationIndex, x: point.x, z: point.z, text: 'CRIT!', color: '#fbbf24' })
      } else if (!r.success) {
        addSfx(events, 'SFX_DiceFail')
        events.floatingTexts.push({ animationIndex, x: point.x, z: point.z, text: 'MISS!', color: '#94a3b8' })
      }
    } else if (r.kind === 'save' && r.success) {
      events.floatingTexts.push({ x: centerPos.x, z: centerPos.z, text: 'SAVED!', color: '#94a3b8' })
    }
  }

  if (index >= 0) {
    const anim = events.actionAnims[index]
    anim.hitIds = [...impactedTargets].filter(id => id !== actor.id)
    anim.targetId = affectedTargets.find(t => t.x === centerPos.x && t.z === centerPos.z)?.id
    for (const text of events.floatingTexts.slice(feedbackStart)) text.animationIndex ??= index
  }

  outcome.lines.forEach((line, i) => {
    pushCombatLog(state, events, line, outcome.rolls[i] ?? outcome.rolls[0])
  })

  if ((ab.id === 'temporal_haste' || ab.id === 'call_of_the_wild') && state.combat.active) {
    if (!state.combat.combatantResources) state.combat.combatantResources = {}
    for (const bt of affectedTargets) {
      const btRes = state.combat.combatantResources[bt.id]
      if (btRes) {
        btRes.movementLeft += 3
        if (ab.id === 'temporal_haste') btRes.extraActionAvailable = true
        if (bt.id === actor.id) state.combat.movementLeft = btRes.movementLeft
      }
    }
  }
}

function gatherAoETargets(state: GameState, actor: Entity, ab: Ability, centerTarget: Entity): Entity[] {
  if (!ab.radius || ab.radius <= 0) {
    return centerTarget.id === '__ground_tile__' ? [] : [centerTarget]
  }
  const isFriendly = ab.kind === 'heal' || ab.kind === 'buff'
  // Friendly fire (BG3): a hero's area spell hits everyone in the blast, the caster and the party included.
  // An Evoker's Sculpt Spells shapes a pocket of safety around allies.
  const hitsFriends = !isFriendly && actor.faction === 'party' && areaHitsAllies(ab) && !hasSculptSpells(actor)
  return Object.values(state.entities).filter((ent) => {
    if (ent.hp <= 0 && ab.kind !== 'heal') return false
    if (chebyshev(centerTarget, ent) > (ab.radius || 0)) return false
    if (isFriendly) return ent.faction === 'party' || ent.disposition === 'friendly'
    if (hitsFriends && (ent.faction === 'party' || ent.disposition === 'friendly')) return true
    if (ent.id === actor.id || ent.faction === 'party') return false
    return ent.faction === 'enemy' || ent.disposition === 'hostile' || (ent.id === centerTarget.id && centerTarget.id !== '__ground_tile__')
  })
}

const MINDLESS_FOE = /skeleton|zombie|golem|ooze|cube|construct|sentinel|wight|ghoul|spawn|mimic|devourer|treant|behemoth|elemental|undead|wraith|specter|revenant/i
const BEAST_FOE = /wolf|bear|drake|owlbear|harpy|beast|gryphon|spider|basilisk|stalker|hound|boar|rat|bat|serpent|crocodile|cat/i

/** Bolt as far from the party as this turn allows. */
function fleeFromParty(state: GameState, enemy: Entity, events: EventSink): void {
  if (!state.scene) return
  const heroes = party(state).filter((p) => p.hp > 0)
  if (!heroes.length) return
  const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [enemy.id] })
  const speed = effectiveSpeed(enemy, state.combat.round || 1, true)
  const field = flood(grid, { x: enemy.x, z: enemy.z }, Math.max(1, speed))
  let best: GridPoint | null = null
  let bestD = -1
  for (let z = 0; z < grid.d; z++) {
    for (let x = 0; x < grid.w; x++) {
      if (!Number.isFinite(field.dist[idx(grid, x, z)])) continue
      const d = Math.min(...heroes.map((h) => chebyshev(h, { x, z })))
      if (d > bestD) { bestD = d; best = { x, z } }
    }
  }
  if (best) {
    const path = pathTo(grid, field, best)
    if (path && path.length) {
      events.walkedPaths[enemy.id] = [{ x: enemy.x, z: enemy.z }, ...path]
      enemy.x = best.x
      enemy.z = best.z
    }
  }
}

/**
 * Badly hurt and losing, a living foe may break: beasts flee, people throw down their weapons and
 * beg for mercy, so a fight can end in talk. Bosses and the mindless fight on. Returns true when the
 * enemy broke (their turn is spent).
 */
export function checkEnemyMorale(state: GameState, enemy: Entity, events: EventSink, rng: () => number = Math.random): boolean {
  if (enemy.moraleTested || enemy.isBoss || enemy.tier === 'boss') return false
  const kind = `${enemy.template || ''} ${enemy.name || ''}`
  if (MINDLESS_FOE.test(kind)) return false
  const foes = hostiles(state).filter((e) => e.hp > 0)
  const heroes = party(state).filter((p) => p.hp > 0)
  const ratio = enemy.hp / Math.max(1, enemy.maxHp)
  const alone = foes.length === 1
  const outnumbered = heroes.length >= foes.length * 2
  if (!((ratio <= 0.25 && (alone || outnumbered)) || (ratio <= 0.4 && alone && heroes.length >= 3))) return false
  enemy.moraleTested = true
  const roll = rollD20('none', rng).kept
  const total = roll + attrMod(enemy.attributes?.presence ?? 10)
  if (total >= 12) {
    pushCombatLog(state, events, `${enemy.name} grits their teeth and fights on (morale ${total} vs 12).`)
    return false
  }
  const beast = BEAST_FOE.test(kind)
  state.combat.order = state.combat.order.filter((id) => id !== enemy.id)
  enemy.faction = 'npc'
  enemy.isNpc = true
  enemy.disposition = 'neutral'
  enemy.conditions = [...(enemy.conditions || []).filter((c) => c.id !== 'surrendered' && c.id !== 'fleeing'),
    { id: beast ? 'fleeing' : 'surrendered', name: beast ? 'Fleeing' : 'Surrendered', turns: -1 }]
  if (beast && state.scene) {
    fleeFromParty(state, enemy, events)
    events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'FLEES', color: '#facc15' })
    pushCombatLog(state, events, `${enemy.name} breaks and flees the fight!`)
  } else {
    events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'SURRENDERS', color: '#facc15' })
    pushCombatLog(state, events, `${enemy.name} throws down their weapon and begs for mercy! You could question them, let them go, or finish it.`)
  }
  return true
}

/**
 * A grapple holds only while the grappler is up, free to act and beside its victim. Heroes who are held get an
 * Escape Grapple action on their bar for as long as the hold lasts.
 */
function frightenedBlocksMove(state: GameState, actor: Entity, to: GridPoint): boolean {
  const fear = actor.conditions?.find((c) => c.id === 'frightened')
  const src = fear?.sourceId ? state.entities[fear.sourceId] : undefined
  if (!fear || !src || src.hp <= 0 || !state.combat.active) return false
  return chebyshev(to, src) < chebyshev(actor, src)
}

function releaseBrokenGrapples(state: GameState, events: EventSink): void {
  for (const e of Object.values(state.entities)) {
    // Fear ends when its source falls.
    const fear = e.conditions?.find((c) => c.id === 'frightened' && c.sourceId)
    if (fear && !((state.entities[fear.sourceId!]?.hp ?? 0) > 0)) {
      e.conditions = e.conditions.filter((c) => c !== fear)
      if (e.hp > 0) pushCombatLog(state, events, `${e.name} is no longer frightened.`)
    }
    const hold = e.conditions?.find((c) => c.id === 'grappled')
    if (hold) {
      const g = hold.sourceId ? state.entities[hold.sourceId] : undefined
      const broken = !g || g.hp <= 0 || e.hp <= 0 || chebyshev(g, e) > 1
        || hasCondition(g, 'stunned') || hasCondition(g, 'asleep') || hasCondition(g, 'frozen') || hasCondition(g, 'turned') || hasCondition(g, 'surrendered')
      if (broken) {
        e.conditions = e.conditions.filter((c) => c.id !== 'grappled')
        if (e.hp > 0) pushCombatLog(state, events, `${e.name} is no longer grappled.`)
      }
    }
    if (e.faction === 'party' && Array.isArray(e.abilities)) {
      const held = e.conditions?.some((c) => c.id === 'grappled')
      const has = e.abilities.includes('escape_grapple')
      if (held && !has) e.abilities.push('escape_grapple')
      if (!held && has) e.abilities = e.abilities.filter((a) => a !== 'escape_grapple')
    }
  }
}

/**
 * Legendary Actions: after a hero ends their turn, a boss may lash out with a quick at-will attack, twice a round,
 * as 5e bosses do. No movement, and not while it is stunned, frozen or Turned.
 */
function legendaryActions(state: GameState, events: EventSink): void {
  for (const boss of hostiles(state)) {
    if (!(boss.isBoss || boss.tier === 'boss') || boss.hp <= 0 || boss.faction !== 'enemy') continue
    if ((boss.legendaryActions ?? 1) <= 0) continue
    if (hasCondition(boss, 'stunned') || hasCondition(boss, 'asleep') || hasCondition(boss, 'frozen') || hasCondition(boss, 'turned') || hasCondition(boss, 'surprised')) continue
    const attacks = (boss.abilities || []).map((id) => ABILITIES[id]).filter((a): a is Ability => Boolean(a && a.kind === 'attack' && !a.uses && a.target === 'enemy'))
    let pick: { ab: Ability; target: Entity } | null = null
    for (const ab of attacks) {
      for (const h of party(state).filter((p) => p.hp > 0).sort((a, b) => chebyshev(a, boss) - chebyshev(b, boss))) {
        if (!isWithinAbilityRange(boss, h, ab)) continue
        if (state.scene && checkAttackTerrain(boss, h, state.scene, (ab.range || 1) <= 1).blocked) continue
        if (!pick || rollAverageDice(ab.dice) > rollAverageDice(pick.ab.dice)) pick = { ab, target: h }
        break
      }
    }
    if (!pick) continue
    boss.legendaryActions = (boss.legendaryActions ?? 1) - 1
    pushCombatLog(state, events, `👑 Legendary Action: ${boss.name} strikes out of turn at ${pick.target.name}!`)
    events.actionAnims.push({ entityId: boss.id, actionType: (pick.ab.range || 1) > 1 ? 'cast' : 'attack', targetX: pick.target.x, targetZ: pick.target.z })
    const outcome = resolveAbility(boss, pick.ab, [pick.target], {
      others: Object.values(state.entities),
      scene: state.scene || undefined,
      combatantResources: state.combat?.combatantResources,
      center: { x: pick.target.x, z: pick.target.z },
    })
    applyOutcomeWithFeedback(state, boss, pick.ab, { x: pick.target.x, z: pick.target.z }, [pick.target], outcome, events)
  }
}

function rollAverageDice(expr?: string): number {
  const m = (expr || '').match(/(\d*)d(\d+)([+-]\d+)?/)
  if (!m) return 0
  return parseInt(m[1] || '1', 10) * (parseInt(m[2], 10) + 1) / 2 + (m[3] ? parseInt(m[3], 10) : 0)
}

function executeEnemyTurnSync(state: GameState, enemyId: string, events: EventSink) {
  const enemy = state.entities[enemyId]
  if (!enemy || enemy.hp <= 0) return
  if (enemy.summonerId) {
    executeSummonTurn(state, enemy, events)
    return
  }
  if (releaseTelegraph(state, enemy, events)) return
  if (enemy.faction !== 'enemy' && enemy.disposition !== 'hostile') return

  const livingParty = party(state).filter((p) => p.hp > 0)
  if (livingParty.length === 0) return
  // Turned undead can only flee from the holy power until it wears off or they are hurt.
  if (hasCondition(enemy, 'turned')) {
    fleeFromParty(state, enemy, events)
    events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'TURNED', color: '#fde68a' })
    pushCombatLog(state, events, `✨ ${enemy.name} is Turned and flees from the holy light.`)
    return
  }
  // A badly hurt foe with a Healing Draught drinks it (a bonus action) before acting.
  if ((enemy.potions || 0) > 0 && enemy.hp <= Math.ceil(enemy.maxHp * 0.35)) {
    enemy.potions = (enemy.potions || 0) - 1
    const amt = Math.floor(Math.random() * 4) + 1 + Math.floor(Math.random() * 4) + 1 + 2 + (enemy.level || 1)
    applyEffect(state, { type: 'heal', targetId: enemy.id, amount: amt })
    addSfx(events, 'SFX_HealChime')
    events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: `+${amt} HP`, color: '#2ecc71' })
    pushCombatLog(state, events, `🧪 ${enemy.name} gulps down a Healing Draught and recovers ${amt} HP.`)
  }

  if (checkEnemyMorale(state, enemy, events)) return
  if (callForHelp(state, enemy, events)) return

  // Regeneration: trolls, vampire spawn and treants knit their wounds each turn unless burned (or seared) since.
  const regen = monsterRegeneration(enemy)
  if (regen && enemy.hp > 0 && enemy.hp < enemy.maxHp) {
    if (enemy.regenBlocked) {
      pushCombatLog(state, events, `🔥 ${enemy.name}'s wounds smoulder and do not close (${regen.stoppedBy.join(' or ')} stops its regeneration).`)
    } else if ((enemy.regenSpent || 0) >= Math.ceil(enemy.maxHp / 2)) {
      if ((enemy.regenSpent || 0) < enemy.maxHp) {
        enemy.regenSpent = enemy.maxHp // log once
        pushCombatLog(state, events, `${enemy.name}'s flesh no longer knits: its regeneration is exhausted.`)
      }
    } else {
      const healed = Math.min(regen.amount, enemy.maxHp - enemy.hp, Math.ceil(enemy.maxHp / 2) - (enemy.regenSpent || 0))
      enemy.regenSpent = (enemy.regenSpent || 0) + healed
      enemy.hp += healed
      events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: `+${healed} REGEN`, color: '#22c55e' })
      pushCombatLog(state, events, `🩹 ${enemy.name} regenerates ${healed} HP. ${regen.stoppedBy.map((d) => d[0].toUpperCase() + d.slice(1)).join(' or ')} damage would stop it.`)
    }
  }
  if (regen) enemy.regenBlocked = false
  if (enemy.displacementBroken) enemy.displacementBroken = false
  if (enemy.parryUsed) enemy.parryUsed = false
  const turnStart = { x: enemy.x, z: enemy.z } // for Pounce
  // Stench: heroes beside a reeking creature retch (Resilience save DC 10 or Poisoned); one who saves gets used to it.
  if (enemy.template && STENCH.has(enemy.template)) {
    for (const p of party(state).filter((h) => h.hp > 0 && chebyshev(h, enemy) <= 1 && !hasCondition(h, 'poisoned') && !(h.stenchImmune || []).includes(enemy.id))) {
      const save = rollSavingThrow(p, 'resilience', 10, 'Stench', 'none', Math.random, Object.values(state.entities))
      events.rolls.push(save)
      if (save.success) {
        p.stenchImmune = [...(p.stenchImmune || []), enemy.id]
      } else {
        applyEffect(state, { type: 'condition', targetId: p.id, condition: { id: 'poisoned', name: 'Retching', turns: 1 } })
        pushCombatLog(state, events, `🤢 ${p.name} retches at ${enemy.name}'s stench (Poisoned).`)
      }
    }
  }
  // Recharge 5-6: each spent breath weapon or big blast comes back on a d6 roll of 5 or 6.
  if (enemy.recharging?.length) {
    const back: string[] = []
    enemy.recharging = enemy.recharging.filter((id) => {
      const d6 = Math.floor(Math.random() * 6) + 1
      if (d6 >= 5) back.push(ABILITIES[id]?.name || id)
      return d6 < 5
    })
    if (back.length) pushCombatLog(state, events, `⚡ ${enemy.name}'s ${back.join(' and ')} recharges!`)
  }
  // One Legendary Action a round against low-level parties, two from party level 5.
  if (enemy.isBoss || enemy.tier === 'boss') enemy.legendaryActions = Math.max(1, ...party(state).map((p) => p.level || 1)) >= 5 ? 2 : 1

  // Bloodied: the first time a boss falls to half HP it roars back, steeling itself for the rest of the fight.
  if ((enemy.isBoss || enemy.tier === 'boss') && !enemy.bloodied && enemy.hp <= Math.ceil(enemy.maxHp / 2)) {
    enemy.bloodied = true
    const temp = Math.max(4, Math.round(enemy.maxHp * 0.15))
    applyEffect(state, { type: 'temp_hp', targetId: enemy.id, amount: temp })
    applyEffect(state, { type: 'condition', targetId: enemy.id, condition: { id: 'blessed', name: 'Bloodied Fury', turns: 3 } })
    for (const p of livingParty.filter((h) => chebyshev(h, enemy) <= 3)) {
      const save = rollSavingThrow(p, 'presence', 10 + Math.floor((enemy.level || 1) / 2), 'Resist the roar', 'none', Math.random, Object.values(state.entities))
      events.rolls.push(save)
      if (!save.success) applyEffect(state, { type: 'condition', targetId: p.id, condition: { id: 'viciously_mocked', name: 'Shaken', turns: 1 } })
    }
    addSfx(events, 'SFX_SpellImpact')
    events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'BLOODIED FURY!', color: '#dc2626' })
    pushCombatLog(state, events, `🩸 ${enemy.name} is bloodied and roars in fury: +${temp} temporary HP and +2 to attacks and saves for 3 turns. Heroes close by may be shaken.`)
  }

  // Frightful Presence: the first time a dragon or boss acts, heroes within 6 make an Awareness save or are Frightened.
  if (!enemy.frightfulUsed && hasFrightfulPresence(enemy)) {
    enemy.frightfulUsed = true
    const near = livingParty.filter((h) => chebyshev(h, enemy) <= 6)
    if (near.length) {
      const dc = saveDC(enemy, 'presence')
      const scared: string[] = []
      for (const p of near) {
        const save = rollSavingThrow(p, 'awareness', dc, `Resist ${enemy.name}'s Frightful Presence${p.race === 'halfling' ? ' [Brave]' : ''}`, p.race === 'halfling' ? 'advantage' : 'none', Math.random, Object.values(state.entities))
        events.rolls.push(save)
        if (!save.success) {
          applyEffect(state, { type: 'condition', targetId: p.id, condition: { id: 'frightened', name: 'Frightened', turns: 2, sourceId: enemy.id } })
          scared.push(p.name)
        }
      }
      pushCombatLog(state, events, `😱 ${enemy.name}'s Frightful Presence washes over the party${scared.length ? `: ${scared.join(', ')} ${scared.length > 1 ? 'are' : 'is'} Frightened (disadvantage on attacks, cannot move closer)` : ', but everyone holds their nerve'}.`)
    }
  }

  livingParty.sort((a, b) => chebyshev(a, enemy) - chebyshev(b, enemy))
  const tacticalPlan = chooseTacticalEnemyPlan(enemy, state)

  // Leadership: a commander's first act is a rallying cry. Its allies within 6 attack with +2 for 3 turns.
  if (enemy.template && LEADERSHIP.has(enemy.template) && !enemy.leadershipUsed) {
    const troops = Object.values(state.entities).filter((a) => a.id !== enemy.id && a.hp > 0 && a.faction === enemy.faction && chebyshev(a, enemy) <= 6)
    if (troops.length >= 1) {
      enemy.leadershipUsed = true
      for (const t of troops) applyEffect(state, { type: 'condition', targetId: t.id, condition: { id: 'blessed', name: 'Rallied', turns: 3 } })
      events.actionAnims.push({ entityId: enemy.id, actionType: 'cast', targetX: enemy.x, targetZ: enemy.z })
      events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'RALLY!', color: '#f59e0b' })
      pushCombatLog(state, events, `📯 ${enemy.name} bellows a rallying cry: ${troops.map((t) => t.name).join(', ')} fight with +2 for 3 turns (Leadership). It uses its bonus action; its attack follows.`)
    }
  }

  // Support casters keep their side standing: heal the most badly hurt ally in reach before fighting.
  const mend = (enemy.abilities || []).map((id) => ABILITIES[id]).find((a): a is Ability => Boolean(a && a.kind === 'heal' && a.target === 'ally'
    && (!a.uses || (enemy.abilityUses?.[a.id] ?? a.uses) > 0)))
  if (mend && !hasCondition(enemy, 'grappled')) {
    const hurt = hostiles(state)
      .filter((a) => a.hp > 0 && a.hp <= a.maxHp * 0.5 && chebyshev(a, enemy) <= (mend.range || 1) && a.faction === enemy.faction)
      .sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0]
    if (hurt) {
      if (mend.uses) {
        if (!enemy.abilityUses) enemy.abilityUses = initialUses(enemy.abilities || [])
        enemy.abilityUses[mend.id] = Math.max(0, (enemy.abilityUses[mend.id] ?? mend.uses) - 1)
      }
      events.actionAnims.push({ entityId: enemy.id, actionType: 'cast', targetX: hurt.x, targetZ: hurt.z })
      const outcome = resolveAbility(enemy, mend, [hurt], { others: Object.values(state.entities), scene: state.scene || undefined })
      applyOutcomeWithFeedback(state, enemy, mend, { x: hurt.x, z: hurt.z }, [hurt], outcome, events)
      return
    }
  }

  // A held archer or caster spends its action wrenching free before it does anything else.
  const hold = enemy.conditions.find((c) => c.id === 'grappled')
  if (hold && tacticalPlan?.role === 'ranged') {
    const g = hold.sourceId ? state.entities[hold.sourceId] : undefined
    const dc = g ? saveDC(g, 'might') : 10
    const best = attrMod(enemy.attributes?.agility ?? 10) > attrMod(enemy.attributes?.might ?? 10) ? 'agility' : 'might'
    const r = rollSavingThrow(enemy, best, dc, `${enemy.name} escapes the grapple`)
    if (r.success) {
      enemy.conditions = enemy.conditions.filter((c) => c.id !== 'grappled')
      pushCombatLog(state, events, `🔓 ${enemy.name} wrenches free of ${g?.name ?? 'the grapple'}!`)
    } else {
      pushCombatLog(state, events, `${enemy.name} struggles against ${g?.name ?? 'the grapple'} and stays held.`)
    }
    return
  }

  // Nimble Escape: gnarlkin slip away as a bonus action. An archer caught in melee disengages before repositioning.
  if (NIMBLE_ESCAPE.has(enemy.template || '') && tacticalPlan?.role === 'ranged' && livingParty.some((p) => chebyshev(p, enemy) <= 1)
    && !hasCondition(enemy, 'disengaged')) {
    enemy.conditions.push({ id: 'disengaged', name: 'Disengaged', turns: 1 })
    pushCombatLog(state, events, `💨 ${enemy.name} nimbly slips out of reach (Nimble Escape).`)
  }

  if (tacticalPlan && tacticalPlan.kind === 'shoot_barrel') {
    events.actionAnims.push({
      entityId: enemy.id,
      actionType: 'cast',
      targetX: tacticalPlan.targetPoint.x,
      targetZ: tacticalPlan.targetPoint.z,
    })
    addSfx(events, 'SFX_SpellCast')
    pushCombatLog(state, events, `${enemy.name} shoots the volatile barrel at (${tacticalPlan.targetPoint.x}, ${tacticalPlan.targetPoint.z})!`)
    runEnvironmentalAbility(state, enemy, tacticalPlan.ability, tacticalPlan.targetPoint, events)
    return
  }

  if (tacticalPlan && tacticalPlan.kind === 'cliff_shove' && tacticalPlan.targetEntityId) {
    const shoveTarget = state.entities[tacticalPlan.targetEntityId]
    if (shoveTarget && shoveTarget.hp > 0) {
      events.actionAnims.push({
        entityId: enemy.id,
        actionType: 'attack',
        targetX: shoveTarget.x,
        targetZ: shoveTarget.z,
      })
      addSfx(events, 'SFX_SwordSwing')
      const outcome = resolveAbility(enemy, ABILITIES['shove'], [shoveTarget], {
        others: Object.values(state.entities),
        scene: state.scene || undefined,
        center: { x: shoveTarget.x, z: shoveTarget.z },
      })
      applyOutcomeWithFeedback(state, enemy, ABILITIES['shove'], { x: shoveTarget.x, z: shoveTarget.z }, [shoveTarget], outcome, events)
      return
    }
  }

  const target = (tacticalPlan?.targetEntityId && state.entities[tacticalPlan.targetEntityId]) || livingParty[0]
  const availableAbilities = (enemy.abilities || [])
    .map((id) => ABILITIES[id])
    .filter((a): a is Ability => {
      if (!a) return false
      if (a.cost === 'reaction') return false
      if (a.uses && enemy.abilityUses && enemy.abilityUses[a.id] !== undefined && enemy.abilityUses[a.id] <= 0) return false
      if (enemy.recharging?.includes(a.id)) return false
      if (a.kind === 'heal' && a.target === 'ally') return false // ally heals are cast by the support step
      return true
    })

  // A self-buff that costs only a bonus action goes up first, and the foe still gets its main attack.
  const bonusBuffIdx = availableAbilities.findIndex((a) => a.cost === 'bonus' && a.target === 'self' && a.kind === 'buff' && a.applies && !hasCondition(enemy, a.applies.id))
  if (bonusBuffIdx >= 0 && availableAbilities.some((a, i) => i !== bonusBuffIdx && a.target !== 'self')) {
    const buff = availableAbilities.splice(bonusBuffIdx, 1)[0]
    events.actionAnims.push({ entityId: enemy.id, actionType: 'cast', targetX: enemy.x, targetZ: enemy.z })
    const bo = resolveAbility(enemy, buff, [enemy], { others: Object.values(state.entities), scene: state.scene || undefined })
    applyOutcomeWithFeedback(state, enemy, buff, { x: enemy.x, z: enemy.z }, [enemy], bo, events)
    if (buff.uses) {
      if (!enemy.abilityUses) enemy.abilityUses = initialUses(enemy.abilities || [])
      enemy.abilityUses[buff.id] = Math.max(0, (enemy.abilityUses[buff.id] ?? buff.uses) - 1)
    }
  }

  // Use the same sight rule for planning and firing as for party ranged attacks.
  const sightGrid = state.scene ? buildGrid(state.scene) : null
  const canHitFrom = (cell: GridPoint, victim: Entity, skill: Ability) =>
    isWithinAbilityRange(cell, victim, skill) &&
    (!sightGrid || skill.target === 'self' || (skill.range || 1) <= 1 || lineOfSight(sightGrid, cell, victim))

  const pickBestEnemyAbility = (fromPos: GridPoint, primaryTarget: Entity): Ability => {
    if (availableAbilities.length === 0) return ABILITIES['rusty_scimitar'] || ABILITIES['cleaving_strike']
    const dToTarget = chebyshev(fromPos, primaryTarget)
    let bestAb = availableAbilities[0]
    let bestScore = -Infinity
    for (const cand of availableAbilities) {
      const isSelfBuff = cand.target === 'self' && (cand.kind === 'buff' || cand.kind === 'heal')
      const inReach = isSelfBuff || canHitFrom(fromPos, primaryTarget, cand)
      const clusterCount = cand.radius
        ? livingParty.filter((p) => chebyshev(primaryTarget, p) <= (cand.radius || 0)).length
        : 1
      let score = 0
      if (inReach) score += 25
      if (isSelfBuff && (!cand.applies || !hasCondition(enemy, cand.applies.id))) score += 16
      if (cand.kind === 'heal' && enemy.hp < enemy.maxHp * 0.65) score += 22
      if (cand.radius && clusterCount >= 2) score += clusterCount * 14
      // Friendly fire: blasting packmates is costly, so area spells are aimed away from them.
      if (cand.radius && areaHitsAllies(cand) && !hasSculptSpells(enemy)) {
        const packmates = Object.values(state.entities).filter((o) => o.hp > 0 && o.faction === 'enemy' && chebyshev(primaryTarget, o) <= (cand.radius || 0)).length
        score -= packmates * 20
      }
      if (cand.uses) score += 8
      if (cand.applies) score += 6
      if ((cand.range || 1) > 1 && dToTarget > 2) score += 10
      if (score > bestScore) {
        bestScore = score
        bestAb = cand
      }
    }
    return bestAb
  }

  let ab = tacticalPlan?.ability || pickBestEnemyAbility(enemy, target)
  const maxRange = Math.max(1, ab.range || 1)
  let curX = enemy.x
  let curZ = enemy.z
  const dist = chebyshev(target, { x: curX, z: curZ })
  const needsReposition = Boolean(
    tacticalPlan?.preferredMoveCell &&
    (tacticalPlan.preferredMoveCell.x !== curX || tacticalPlan.preferredMoveCell.z !== curZ) &&
    (dist > maxRange || tacticalPlan.role === 'ranged' || tacticalPlan.role === 'caster')
  )

  if (ab.target !== 'self' && (dist > maxRange || needsReposition || !canHitFrom(enemy, target, ab)) && state.scene) {
    // Foes may move through each other's spaces (as in 5e), just never stop on one: a pack in a corridor no longer jams.
    const packmates = Object.values(state.entities).filter((o) => o.id !== enemyId && o.hp > 0 && o.faction === enemy.faction).map((o) => o.id)
    const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [enemyId], passThrough: packmates })
    const field = flood(grid, { x: curX, z: curZ }, 100)
    let bestCell: GridPoint | null = tacticalPlan?.preferredMoveCell ?? null
    if (bestCell && grid.noStop?.has(idx(grid, bestCell.x, bestCell.z))) bestCell = null
    // The plan only looks one move ahead. When nothing in reach is that close it picks the cell
    // nearest as the crow flies, which inside a building can be the foe's own square: it would then
    // stand there forever while the party is a wall away. Walk the real route toward reach instead.
    if (bestCell && !canHitFrom(bestCell, target, ab)) bestCell = null
    let bestScore = Infinity
    let foundInRange = false

    if (!bestCell) {
      for (let cz = 0; cz < grid.d; cz++) {
        for (let cx = 0; cx < grid.w; cx++) {
          const ci = idx(grid, cx, cz)
          const walkDist = field.dist[ci]
          if (!Number.isFinite(walkDist) || grid.noStop?.has(ci)) continue
          const dTarget = chebyshev({ x: cx, z: cz }, target)
          const inRange = dTarget <= maxRange && canHitFrom({ x: cx, z: cz }, target, ab)
          if (inRange) {
            if (!foundInRange || walkDist < bestScore) {
              foundInRange = true
              bestScore = walkDist
              bestCell = { x: cx, z: cz }
            }
          } else if (!foundInRange && dTarget < bestScore) {
            bestScore = dTarget
            bestCell = { x: cx, z: cz }
          }
        }
      }
    }

    if (bestCell && (bestCell.x !== curX || bestCell.z !== curZ)) {
      const fullPath = pathTo(grid, field, bestCell)
      if (fullPath && fullPath.length > 0) {
        const maxSpeed = state.combat.combatantResources?.[enemyId]?.movementLeft ?? effectiveSpeed(enemy, state.combat.round, true)
        const stepPath = fullPath.slice(0, maxSpeed)
        // Out of movement on a packmate's square: stop short instead.
        while (stepPath.length && grid.noStop?.has(idx(grid, stepPath[stepPath.length - 1].x, stepPath[stepPath.length - 1].z))) stepPath.pop()
        let currentPt = { x: curX, z: curZ }
        const walkedEnemyPath: GridPoint[] = [{ ...currentPt }]
        let enemyInterrupted = false
        for (const nextPt of stepPath) {
          if (canProvokeOpportunityAttack(enemy)) {
            for (const hero of party(state).filter((p) => p.hp > 0)) {
              const heroRes = ensureCombatantResource(state, hero)
              if (isLeavingMeleeReach(hero, currentPt, nextPt) && canReactorOpportunityAttack(hero, heroRes)) {
                heroRes.reactionAvailable = false
                const oppRes = resolveOpportunityAttack(hero, enemy, { scene: state.scene || undefined })
                for (const fx of oppRes.outcome.effects) {
                  logConcentration(state, events, applyEffect(state, fx))
                  if (fx.type === 'damage') {
                    events.actionAnims.push({ entityId: hero.id, actionType: 'attack', targetX: currentPt.x, targetZ: currentPt.z })
                    events.actionAnims.push({ entityId: enemyId, actionType: enemy.hp <= 0 ? 'death' : 'hit', targetX: hero.x, targetZ: hero.z })
                    events.floatingTexts.push({ x: currentPt.x, z: currentPt.z, text: `OPP ATK -${fx.amount}`, color: '#ef4444' })
                    addSfx(events, 'SFX_SwordSwing')
                  }
                }
                for (const l of oppRes.outcome.lines) pushCombatLog(state, events, l, oppRes.outcome.rolls[0])
                if (oppRes.moverFell) {
                  enemyInterrupted = true
                  events.floatingTexts.push({ x: currentPt.x, z: currentPt.z, text: 'DEFEATED!', color: '#ef4444' })
                  processSlainEnemies(state, hero, [enemy], events)
                  break
                }
                // Sentinel: a foe hit by the opportunity attack stops where it stands.
                if (hero.feats?.includes('sentinel') && oppRes.outcome.rolls[0]?.success) {
                  enemyInterrupted = true
                  events.floatingTexts.push({ x: currentPt.x, z: currentPt.z, text: 'HALTED!', color: '#facc15' })
                  pushCombatLog(state, events, `🗿 Sentinel: ${hero.name} stops ${enemy.name} in its tracks!`)
                  break
                }
              }
            }
          }
          if (enemyInterrupted) break
          currentPt = nextPt
          walkedEnemyPath.push(nextPt)
          enemy.x = currentPt.x
          enemy.z = currentPt.z
          if (processPuzzleStepTriggers(state, enemy, currentPt, events)) {
            enemyInterrupted = true
            break
          }
        }
        if (walkedEnemyPath.length > 1) {
          events.walkedPaths[enemyId] = walkedEnemyPath
        }
        curX = currentPt.x
        curZ = currentPt.z
        if (enemyInterrupted || enemy.hp <= 0) return
      }
    }
  }

  const livingNow = party(state).filter((p) => p.hp > 0)
  livingNow.sort((a, b) => chebyshev(a, { x: curX, z: curZ }) - chebyshev(b, { x: curX, z: curZ }))
  // Keep to the planned target (wounded, flanked, or the one the pack is on) when it is in reach;
  // otherwise take the most wounded hero in reach, and only then the nearest.
  const here = { x: curX, z: curZ }
  const reachable = (h: Entity) => canHitFrom(here, h, pickBestEnemyAbility(here, h))
  const planned = livingNow.find((h) => h.id === target.id && reachable(h))
  const wounded = [...livingNow].filter(reachable).sort((a, b) => a.hp / Math.max(1, a.maxHp) - b.hp / Math.max(1, b.maxHp))[0]
  const attackTarget = planned || wounded || livingNow[0]
  if (attackTarget) {
    ab = pickBestEnemyAbility({ x: curX, z: curZ }, attackTarget)
  }

  const canCastSelf = ab.target === 'self'
  const inRange = attackTarget ? (canCastSelf || canHitFrom({ x: curX, z: curZ }, attackTarget, ab)) : false
  if (attackTarget && inRange) {
    const chosenTarget = canCastSelf ? enemy : attackTarget
    const targetPos = { x: chosenTarget.x, z: chosenTarget.z }
    const isSpellOrHeal = ab.kind === 'heal' || ab.kind === 'buff' || (ab.range || 1) > 1
    events.actionAnims.push({
      entityId: enemy.id,
      actionType: ab.kind === 'heal' ? 'heal' : isSpellOrHeal ? 'cast' : 'attack',
      targetX: targetPos.x,
      targetZ: targetPos.z,
    })
    addSfx(events, ab.kind === 'heal' ? 'SFX_HealChime' : isSpellOrHeal ? 'SFX_SpellCast' : 'SFX_SwordSwing')

    // Boss wind-up: a boss's signature area attack is marked on the ground first and lands on its next
    // turn, harder for the wait. Heroes who get clear take nothing.
    if ((enemy.isBoss || enemy.tier === 'boss') && !canCastSelf && (ab.uses || isRechargeAbility(ab)) && (ab.radius || 0) >= 2 && (ab.kind === 'attack' || ab.kind === 'save')
      && !(state.combat.telegraphs || []).some((t) => t.casterId === enemy.id)) {
      if (!state.combat.telegraphs) state.combat.telegraphs = []
      // Gathered power spreads one cell wider than the ordinary blast.
      state.combat.telegraphs.push({ casterId: enemy.id, abilityId: ab.id, x: targetPos.x, z: targetPos.z, radius: (ab.radius || 2) + 1 })
      events.floatingTexts.push({ x: targetPos.x, z: targetPos.z, text: `${ab.name.toUpperCase()} INCOMING`, color: '#ef4444' })
      pushCombatLog(state, events, `⚠️ ${enemy.name} gathers power for ${ab.name}! It will strike the marked area on its next turn, harder for the wait. Get clear!`)
      // Gathering power is a bonus action: it still makes an ordinary attack this turn if one reaches.
      const fallback = availableAbilities.find((a) => a.id !== ab.id && a.target !== 'self' && !(a.radius && a.radius >= 2) && !isRechargeAbility(a)
        && a.kind === 'attack' && canHitFrom({ x: curX, z: curZ }, attackTarget, a))
      if (!fallback) return
      ab = fallback
    }

    const affectedTargets = canCastSelf
      ? (ab.radius && ab.radius > 0 && ab.kind !== 'buff' && ab.kind !== 'heal'
        ? livingNow.filter((p) => chebyshev(enemy, p) <= (ab.radius || 0))
        : [enemy])
      : ab.radius && ab.radius > 0
        ? (ab.kind === 'buff' || ab.kind === 'heal'
          ? livingNow
          : [...notDead(party(state)), ...(areaHitsAllies(ab) && !hasSculptSpells(enemy) ? Object.values(state.entities).filter((o) => o.hp > 0 && o.faction === 'enemy') : [])]
        ).filter((p) => chebyshev(targetPos, p) <= (ab.radius || 0))
        : [attackTarget]

    // Spend a Recharge 5-6 ability, if the foe has a fallback attack to use meanwhile.
    if (isRechargeAbility(ab) && (enemy.abilities || []).some((id) => id !== ab.id && ABILITIES[id]?.kind === 'attack' && !isRechargeAbility(ABILITIES[id]))) {
      enemy.recharging = [...(enemy.recharging || []).filter((id) => id !== ab.id), ab.id]
    }
    if (ab.uses) {
      if (!enemy.abilityUses) enemy.abilityUses = initialUses(enemy.abilities || [])
      const curUses = enemy.abilityUses[ab.id] !== undefined ? enemy.abilityUses[ab.id] : ab.uses
      enemy.abilityUses[ab.id] = Math.max(0, curUses - 1)
    }

    // Counterspell: an Arcanist with a reaction left unravels a foe's big spell (one with limited uses) in the casting.
    const isBigSpell = Boolean(ab.uses) && ['intellect', 'awareness', 'presence'].includes(ab.attribute) && ab.kind !== 'heal' && ab.kind !== 'buff'
    if (isBigSpell) {
      const counter = party(state).find((p) => p.hp > 0 && p.abilities?.includes('counterspell') && reactionOn(p, 'counterspell') && (p.abilityUses?.counterspell ?? 1) > 0
        && chebyshev(p, enemy) <= 12 && (state.combat.combatantResources?.[p.id]?.reactionAvailable ?? true)
        && !hasCondition(p, 'stunned') && !hasCondition(p, 'asleep') && !hasCondition(p, 'frozen') && !hasCondition(p, 'surprised'))
      if (counter) {
        if (!counter.abilityUses) counter.abilityUses = initialUses(counter.abilities || [])
        counter.abilityUses.counterspell = (counter.abilityUses.counterspell ?? 1) - 1
        ensureCombatantResource(state, counter).reactionAvailable = false
        events.actionAnims.push({ entityId: counter.id, actionType: 'cast', targetX: enemy.x, targetZ: enemy.z })
        events.floatingTexts.push({ x: enemy.x, z: enemy.z, text: 'COUNTERSPELLED', color: '#a78bfa' })
        pushCombatLog(state, events, `🚫 REACTION: ${counter.name} casts Counterspell! ${enemy.name}'s ${ab.name} unravels before it takes shape.`)
        return
      }
    }

    const outcome = resolveAbility(enemy, ab, affectedTargets, {
      others: Object.values(state.entities),
      scene: state.scene || undefined,
      combatantResources: state.combat?.combatantResources,
      center: targetPos,
    })
    applyOutcomeWithFeedback(state, enemy, ab, targetPos, affectedTargets, outcome, events)
    if (!canCastSelf && attackTarget.hp > 0) state.combat.focusTargetId = attackTarget.id
    // Pounce: a beast that charges at least 4 cells and lands its bite can bowl its prey over (Might save or prone).
    const landed = outcome.rolls.some((r) => r.kind === 'attack' && r.success)
    if (enemy.template && POUNCE.has(enemy.template) && landed && (ab.range || 1) <= 1 && attackTarget.faction === 'party' && attackTarget.hp > 0 && chebyshev(turnStart, enemy) >= 4 && !hasCondition(attackTarget, 'prone')) {
      const save = rollSavingThrow(attackTarget, 'might', saveDC(enemy, 'might'), 'Keep your feet', 'none', Math.random, Object.values(state.entities))
      events.rolls.push(save)
      if (!save.success) {
        applyEffect(state, { type: 'condition', targetId: attackTarget.id, condition: { id: 'prone', name: 'Prone', turns: 1 } })
        pushCombatLog(state, events, `🐾 Pounce! ${enemy.name} slams into ${attackTarget.name} at a run and knocks them prone.`)
      } else {
        pushCombatLog(state, events, `🐾 ${enemy.name} pounces, but ${attackTarget.name} keeps their feet.`)
      }
    }
    // Rampage: when a gnoll or dire beast drops a hero, it lunges at another one beside it (Bonus Action).
    if (enemy.template && RAMPAGE.has(enemy.template) && enemy.hp > 0 && affectedTargets.some((t) => t.faction === 'party' && t.hp <= 0)) {
      const next = party(state).find((p) => p.hp > 0 && chebyshev(p, enemy) <= 1)
      const bite = (enemy.abilities || []).map((id) => ABILITIES[id]).find((a): a is Ability => Boolean(a && a.kind === 'attack' && (a.range || 1) <= 1 && !a.uses))
      if (next && bite) {
        pushCombatLog(state, events, `🐺 Rampage! ${enemy.name} smells blood and lunges at ${next.name}.`)
        events.actionAnims.push({ entityId: enemy.id, actionType: 'attack', targetX: next.x, targetZ: next.z })
        const rampage = resolveAbility(enemy, bite, [next], { others: Object.values(state.entities), scene: state.scene || undefined, combatantResources: state.combat?.combatantResources })
        applyOutcomeWithFeedback(state, enemy, bite, { x: next.x, z: next.z }, [next], rampage, events)
      }
    }
  } else {
    pushCombatLog(state, events, `${enemy.name} advances into tactical position.`)
  }
}

/** Can `from` get within its best attack range of any of `targets`, with a clear line for ranged attacks? */
function canEngage(state: GameState, from: Entity, targets: Entity[]): boolean {
  if (!state.scene || !targets.length) return false
  const range = Math.max(1, ...(from.abilities || []).map((id) => ABILITIES[id]).filter((a) => a && a.kind === 'attack').map((a) => a!.range || 1))
  const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [from.id, ...targets.map((t) => t.id)] })
  const field = flood(grid, { x: from.x, z: from.z }, 200)
  for (let i = 0; i < field.dist.length; i++) {
    if (!Number.isFinite(field.dist[i])) continue
    const cell = { x: i % grid.w, z: (i / grid.w) | 0 }
    for (const t of targets) {
      const d = chebyshev(cell, t)
      if (d <= range && (d <= 1 || lineOfSight(grid, cell, t))) return true
    }
  }
  return false
}

/** Neither side can reach the other (a chasm, a sealed door, a ledge): the fight cannot go anywhere. */
function isCombatStalemate(state: GameState): boolean {
  const foes = hostiles(state).filter((e) => e.hp > 0)
  const heroes = party(state).filter((p) => p.hp > 0)
  if (!foes.length || !heroes.length) return false
  return !foes.some((f) => canEngage(state, f, heroes)) && !heroes.some((h) => canEngage(state, h, foes))
}

function activateTurnLoop(state: GameState, startIdx: number, startRound: number, events: EventSink) {
  let targetIdx = startIdx
  let targetRound = startRound

  let checkedRound = state.combat.round

  for (let iter = 0; iter < 24; iter++) {
    const aliveEnemies = Object.values(state.entities).filter((e) => e.faction === 'enemy' && e.hp > 0)
    if (aliveEnemies.length === 0) {
      state.combat.active = false
      pushCombatLog(state, events, 'Victory! All hostile creatures have been defeated.')
      grantPartyXp(state, 120, 'Chamber Cleared Encounter Bonus', events)
      return
    }

    releaseBrokenGrapples(state, events)
    // Nobody left standing (down, dying or stable all count): the fight is lost.
    if (!party(state).some((p) => p.hp > 0)) {
      state.combat.active = false
      state.defeated = true
      pushCombatLog(state, events, 'Defeat! The entire party has fallen in battle.')
      return
    }

    if (!state.combat.order.length) return
    // At the top of each new round, break off a fight neither side can carry to the other.
    if (targetRound > checkedRound) {
      checkedRound = targetRound
      if (isCombatStalemate(state)) {
        state.combat.active = false
        pushCombatLog(state, events, 'Neither side can reach the other. The fight breaks off.')
        return
      }
      lairAction(state, targetRound, events)
      arriveReinforcements(state, targetRound, events)
      weatherTick(state, events)
    }
    let curIdx = targetIdx % state.combat.order.length
    let curRound = targetRound
    let livingActor: Entity | null = null

    for (let attempts = 0; attempts < state.combat.order.length; attempts++) {
      const candidateId = state.combat.order[curIdx]
      const candidate = state.entities[candidateId]
      if (candidate && (candidate.hp > 0 || (candidate.faction === 'party' && !candidate.deathSaves?.dead))) {
        livingActor = candidate
        break
      }
      curIdx = (curIdx + 1) % state.combat.order.length
      if (curIdx === 0) {
        curRound += 1
        for (const [cid, res] of Object.entries(state.combat.combatantResources || {})) {
          const cent = state.entities[cid]
          res.reactionAvailable = cent ? !hasCondition(cent, 'slowed') : true
        }
      }
    }

    if (!livingActor) return

    // Downed Party Member: 5e Death Saving Throw
    if (livingActor.faction === 'party' && livingActor.hp <= 0) {
      state.combat.round = curRound
      state.combat.turnIndex = curIdx
      const ds = livingActor.deathSaves || { successes: 0, failures: 0, stabilized: false, dead: false }
      if (ds.stabilized) {
        pushCombatLog(state, events, `${livingActor.name} is stabilized and unconscious (skipping turn).`)
        events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'STABILIZED', color: '#38bdf8' })
      } else {
        const saveRes = resolveDeathSaveSafe(livingActor)
        livingActor.deathSaves = saveRes.newDeathSaves
        pushCombatLog(state, events, saveRes.summary, saveRes.roll)
        if (saveRes.revived) {
          livingActor.hp = 1
          livingActor.conditions = livingActor.conditions.filter((c) => c.id !== 'prone')
          events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'NAT 20! REVIVED!', color: '#fbbf24' })
          // Continue to let revived hero take their turn!
        } else if (saveRes.dead) {
          events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'PERISHED', color: '#ef4444' })
        } else if (saveRes.stabilized) {
          events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'STABILIZED!', color: '#38bdf8' })
        } else {
          events.floatingTexts.push({
            x: livingActor.x,
            z: livingActor.z,
            text: saveRes.roll.success
              ? `DEATH SAVE (${saveRes.newDeathSaves.successes}/3)`
              : `SAVE FAIL (${saveRes.newDeathSaves.failures}/3)`,
            color: saveRes.roll.success ? '#10b981' : '#ef4444',
          })
        }
        if (!saveRes.revived) {
          targetIdx = curIdx + 1
          targetRound = curRound + (targetIdx >= state.combat.order.length ? 1 : 0)
          continue
        }
      }
      if (ds.stabilized) {
        targetIdx = curIdx + 1
        targetRound = curRound + (targetIdx >= state.combat.order.length ? 1 : 0)
        continue
      }
    }

    state.combat.round = curRound
    state.combat.turnIndex = curIdx
    if (!state.combat.combatantResources) state.combat.combatantResources = {}

    if (livingActor.faction === 'party') {
      const block = getActiveSharedBlock(state)
      for (const id of block) {
        const p = state.entities[id]
        if (p && p.hp > 0) {
          state.combat.combatantResources[id] = {
            actionAvailable: true,
            extraActionAvailable: hasCondition(p, 'hasted'),
            bonusAvailable: !hasCondition(p, 'slowed'),
            reactionAvailable: !hasCondition(p, 'slowed'),
            movementLeft: effectiveSpeed(p, curRound, aliveEnemies.length > 0),
            turnEnded: false,
          }
        }
      }

      for (const id of block) {
        const ent = state.entities[id]
        if (!ent || ent.hp <= 0) continue
        if (hasCondition(ent, 'burning')) {
          const burnDmg = Math.floor(Math.random() * 4) + 1
          applyEffect(state, { type: 'damage', targetId: ent.id, amount: burnDmg, damageType: 'fire' })
          pushCombatLog(state, events, `${ent.name} takes ${burnDmg} fire damage from Burning.`)
          events.floatingTexts.push({ x: ent.x, z: ent.z, text: `-${burnDmg} Fire`, mark: 'scorch', color: '#f97316' })
        }
        if (ent.hp > 0) tickBleeding(state, ent, events)
        if (ent.hp > 0 && hasCondition(ent, 'sanctified') && ent.hp < ent.maxHp) {
          applyEffect(state, { type: 'heal', targetId: ent.id, amount: 3 })
          pushCombatLog(state, events, `${ent.name} regenerates +3 HP from Sanctified aura.`)
          events.floatingTexts.push({ x: ent.x, z: ent.z, text: '+3 HP', color: '#34d399' })
        }
        if (ent.hp > 0 && hasCondition(ent, 'surprised')) {
          ent.conditions = ent.conditions.filter((c) => c.id !== 'surprised')
          state.combat.combatantResources[id].actionAvailable = false
          state.combat.combatantResources[id].extraActionAvailable = false
          state.combat.combatantResources[id].movementLeft = 0
          state.combat.combatantResources[id].turnEnded = true
          pushCombatLog(state, events, `${ent.name} is Surprised and cannot act this turn!`)
          events.floatingTexts.push({ x: ent.x, z: ent.z, text: 'SURPRISED', color: '#eab308' })
        }
        if (ent.hp > 0 && (hasCondition(ent, 'stunned') || hasCondition(ent, 'asleep'))) {
          ent.conditions = ent.conditions.filter((c) => c.id !== 'stunned' && c.id !== 'asleep')
          state.combat.combatantResources[id].actionAvailable = false
          state.combat.combatantResources[id].extraActionAvailable = false
          state.combat.combatantResources[id].movementLeft = 0
          state.combat.combatantResources[id].turnEnded = true
          pushCombatLog(state, events, `${ent.name} is Stunned and misses their turn!`)
          events.floatingTexts.push({ x: ent.x, z: ent.z, text: 'STUNNED', color: '#eab308' })
        }
        ent.conditions = ent.conditions
          .map((c) => ({ ...c, turns: c.turns > 0 ? c.turns - 1 : c.turns }))
          .filter((c) => c.turns !== 0)
      }

      const activeHero = block.map((id) => state.entities[id]).find((e) => e && e.hp > 0 && !state.combat.combatantResources?.[e.id]?.turnEnded)
      if (!activeHero) {
        const lastBlockIdx = block.reduce((acc, id) => Math.max(acc, state.combat.order.indexOf(id)), curIdx)
        targetIdx = lastBlockIdx + 1
        targetRound = curRound + (targetIdx >= state.combat.order.length ? 1 : 0)
        continue
      }

      events.selectedEntityId = activeHero.id
      syncTopLevelCombatResources(state, activeHero.id)
      state.combat.turnIndex = state.combat.order.indexOf(activeHero.id)
      const blockNames = block.map((id) => state.entities[id]?.name).filter(Boolean).join(' & ')
      pushCombatLog(state, events, block.length > 1 ? `Party Shared Turn: ${blockNames} (Round ${curRound})` : `Turn of ${activeHero.name} (Round ${curRound})`)
      return
    } else {
      // Enemy Turn
      const actorId = livingActor.id
      state.combat.combatantResources[actorId] = {
        actionAvailable: true,
        extraActionAvailable: hasCondition(livingActor, 'hasted'),
        bonusAvailable: !hasCondition(livingActor, 'slowed'),
        reactionAvailable: !hasCondition(livingActor, 'slowed'),
        movementLeft: effectiveSpeed(livingActor, curRound, true),
        turnEnded: false,
      }
      syncTopLevelCombatResources(state, actorId)

      let skipTurn = false
      if (hasCondition(livingActor, 'burning')) {
        const burnDmg = Math.floor(Math.random() * 4) + 1
        applyEffect(state, { type: 'damage', targetId: livingActor.id, amount: burnDmg, damageType: 'fire' })
        pushCombatLog(state, events, `${livingActor.name} takes ${burnDmg} fire damage from Burning.`)
        events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: `-${burnDmg} Fire`, mark: 'scorch', color: '#f97316' })
        if (livingActor.hp <= 0) {
          pushCombatLog(state, events, `${livingActor.name} succumbs to fire damage!`)
          processSlainEnemies(state, undefined, [livingActor], events)
          skipTurn = true
        }
      }
      if (!skipTurn && livingActor.hp > 0 && tickBleeding(state, livingActor, events)) {
        processSlainEnemies(state, undefined, [livingActor], events)
        skipTurn = true
      }
      if (!skipTurn && livingActor.hp > 0 && hasCondition(livingActor, 'sanctified') && livingActor.hp < livingActor.maxHp) {
        applyEffect(state, { type: 'heal', targetId: livingActor.id, amount: 3 })
        pushCombatLog(state, events, `${livingActor.name} regenerates +3 HP from Sanctified aura.`)
      }
      if (!skipTurn && hasCondition(livingActor, 'surprised')) {
        livingActor.conditions = livingActor.conditions.filter((c) => c.id !== 'surprised')
        pushCombatLog(state, events, `${livingActor.name} is Surprised and misses their turn!`)
        events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'SURPRISED', color: '#eab308' })
        skipTurn = true
      }
      if (!skipTurn && hasCondition(livingActor, 'asleep')) {
        pushCombatLog(state, events, `${livingActor.name} is fast asleep.`)
        events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'ASLEEP', color: '#93c5fd' })
        skipTurn = true
      }
      if (!skipTurn && hasCondition(livingActor, 'stunned')) {
        livingActor.conditions = livingActor.conditions.filter((c) => c.id !== 'stunned')
        pushCombatLog(state, events, `${livingActor.name} is Stunned and misses their turn!`)
        events.floatingTexts.push({ x: livingActor.x, z: livingActor.z, text: 'STUNNED', color: '#eab308' })
        skipTurn = true
      }
      livingActor.conditions = livingActor.conditions
        .map((c) => ({ ...c, turns: c.turns > 0 ? c.turns - 1 : c.turns }))
        .filter((c) => c.turns !== 0)

      if (!skipTurn) {
        pushCombatLog(state, events, `Turn of ${livingActor.name} (Round ${curRound})`)
        executeEnemyTurnSync(state, actorId, events)
      }

      targetIdx = curIdx + 1
      targetRound = curRound + (targetIdx >= state.combat.order.length ? 1 : 0)
    }
  }
}

function resolveDeathSaveSafe(actor: Entity) {
  return rollDeathSave(actor)
}

function startCombat(
  state: GameState,
  events: EventSink,
  firstAttackerId?: string,
  actionCostSpent?: 'action' | 'bonus' | 'reaction',
  spotterInfo?: { enemyName: string; heroName: string },
  options?: { allowProvocationFallback?: boolean }
) {
  const partyMembers = party(state).filter((p) => p.hp > 0)
  let enemies = hostiles(state).filter((e) => e.hp > 0)

  if (enemies.length === 0 && options?.allowProvocationFallback) {
    const lastPlayerMsg = [...state.log].reverse().find((l) => l.kind === 'player')?.text || ''
    const lastDmMsg = [...state.log].reverse().find((l) => l.kind === 'dm')?.text || ''
    const provokedNpc = detectProvokedExistingNpc(
      { kind: 'action', message: lastPlayerMsg, actorId: state.leaderId, state },
      lastDmMsg
    )
    if (provokedNpc && state.entities[provokedNpc.id]) {
      const targetNpc = state.entities[provokedNpc.id]
      targetNpc.faction = 'enemy'
      targetNpc.disposition = 'hostile'
      targetNpc.isNpc = true
      if (state.scene?.npcs) {
        const scNpc = state.scene.npcs.find((n) => n.id === targetNpc.id)
        if (scNpc) scNpc.disposition = 'hostile'
      }
      pushCombatLog(state, events, `Aggression! ${targetNpc.name} turns hostile and joins the battle!`)
      events.floatingTexts.push({ x: targetNpc.x, z: targetNpc.z, text: 'HOSTILE!', color: '#ef4444' })
      enemies = [targetNpc]
    }
  }

  if (enemies.length === 0) {
    state.combat.active = false
    pushSystemLog(state, events, 'No hostile enemies are currently present to engage in combat.')
    return
  }

  const combatants = [...partyMembers, ...enemies]
  if (combatants.length === 0) return

  const rolls: { id: string; roll: number; name: string }[] = []
  for (const m of combatants) {
    const init = rollCheck(m, 'agility', 10, 'Initiative')
    const bonus = (m.id === firstAttackerId ? 999 : 0) + initiativeBonus(m)
    rolls.push({ id: m.id, roll: (init.dice[0] ?? 10) + bonus, name: m.name })
  }
  rolls.sort((a, b) => b.roll - a.roll)
  const order = rolls.map((r) => r.id)

  const combatantResources: NonNullable<GameState['combat']['combatantResources']> = {}
  for (const c of combatants) {
    const isAttacker = c.id === firstAttackerId
    combatantResources[c.id] = {
      actionAvailable: isAttacker && actionCostSpent === 'action' ? false : true,
      extraActionAvailable: hasCondition(c, 'hasted'),
      bonusAvailable: isAttacker && actionCostSpent === 'bonus' ? false : !hasCondition(c, 'slowed'),
      reactionAvailable: isAttacker && actionCostSpent === 'reaction' ? false : !hasCondition(c, 'slowed'),
      movementLeft: effectiveSpeed(c, 1, enemies.length > 0),
      turnEnded: false,
    }
  }

  state.combat = {
    active: true,
    round: 1,
    order,
    turnIndex: 0,
    actionAvailable: combatantResources[order[0]]?.actionAvailable ?? true,
    bonusAvailable: combatantResources[order[0]]?.bonusAvailable ?? true,
    reactionAvailable: combatantResources[order[0]]?.reactionAvailable ?? true,
    movementLeft: combatantResources[order[0]]?.movementLeft ?? 6,
    combatantResources,
  }
  lockSceneLogChoices(state, state.scene?.id)

  const encRating = calculateEncounterRating(partyMembers, enemies)
  const alertText = spotterInfo
    ? `Hostile Spotted You! ${spotterInfo.enemyName} caught sight of ${spotterInfo.heroName}! Threat: ${encRating.difficultyLabel.toUpperCase()} (${encRating.encounterCr}, +${encRating.rawXp} XP).`
    : `Initiative Rolled! Threat: ${encRating.difficultyLabel.toUpperCase()} (${encRating.encounterCr}, +${encRating.rawXp} XP). Order: ${order.map((id) => state.entities[id]?.name).join(' -> ')}`
  pushCombatLog(state, events, alertText)
  const wNote = weatherNote(state.scene?.ambient?.weather)
  if (wNote) pushCombatLog(state, events, `🌦️ ${wNote}`)
  events.combatAlert = `${encRating.difficultyLabel.toUpperCase()} ENCOUNTER · ${encRating.encounterCr} (+${encRating.rawXp} XP)`
  addSfx(events, 'SFX_SwordSwing')

  // If firstAttackerId acted and spent their primary action, keep it spent during initial turn setup
  activateTurnLoop(state, 0, 1, events)
  if (firstAttackerId && actionCostSpent && state.combat.active && state.combat.combatantResources?.[firstAttackerId]) {
    consumeCombatResource(state.combat.combatantResources[firstAttackerId], actionCostSpent)
    syncTopLevelCombatResources(state, firstAttackerId)
  }
}

function resolveHeroAbility(actor: Entity, requestedAbilityId?: string): Ability {
  // The "Cast" hotkey (G) asks for the hero's ranged spell: their first ranged attack cast with a mental attribute.
  if (requestedAbilityId === 'arcane_bolt' && !ABILITIES.arcane_bolt) {
    const spell = (actor.abilities || []).map((id) => ABILITIES[id]).find((a) => a && a.kind === 'attack' && a.target === 'enemy' && (a.range || 1) >= 4 && ['intellect', 'awareness', 'presence'].includes(a.attribute))
      || (actor.abilities || []).map((id) => ABILITIES[id]).find((a) => a && a.kind === 'attack' && a.target === 'enemy' && (a.range || 1) >= 4)
    if (spell) return spell
  }
  if (requestedAbilityId && requestedAbilityId !== 'basic_attack' && ABILITIES[requestedAbilityId]) {
    return ABILITIES[requestedAbilityId]
  }
  const normalized = (requestedAbilityId || '').toLowerCase().trim()
  if (normalized && normalized !== 'basic_attack') {
    const match = Object.values(ABILITIES).find(
      (a) => a.id.toLowerCase() === normalized || a.name.toLowerCase() === normalized
    )
    if (match) return match
  }
  for (const abId of actor.abilities || []) {
    const ab = ABILITIES[abId]
    if (ab && ab.kind === 'attack' && ab.target === 'enemy') return ab
  }
  return ABILITIES['cleaving_strike'] || ABILITIES['longsword'] || Object.values(ABILITIES)[0]
}

function moveActorWithPath(
  state: GameState,
  actor: Entity,
  dest: GridPoint,
  events: EventSink,
  opts: { allowCombatAutoAdvance?: boolean; maxStepsOverride?: number } = {}
): { moved: boolean; interrupted: boolean; spotterInfo?: { enemyName: string; heroName: string } } {
  if (!state.scene) return { moved: false, interrupted: false }
  if (actor.x === dest.x && actor.z === dest.z) return { moved: true, interrupted: false }

  const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [actor.id], passThrough: alliesOf(state, actor) })
  const startPos: GridPoint = { x: actor.x, z: actor.z }
  if (grid.noStop?.has(idx(grid, dest.x, dest.z))) {
    pushSystemLog(state, events, `${state.entities[grid.occupant[idx(grid, dest.x, dest.z)]]?.name || 'Someone'} is standing there.`)
    return { moved: false, interrupted: false }
  }

  if (!state.combat.active) {
    const field = flood(grid, startPos, 100)
    const path = pathTo(grid, field, dest)
    if (!path || path.length === 0) {
      pushSystemLog(state, events, `No walkable path to (${dest.x}, ${dest.z}).`)
      return { moved: false, interrupted: false }
    }
    addSfx(events, 'SFX_Footstep')

    const enemies = hostiles(state)
    const isHidden = hasCondition(actor, 'hidden')
    const lights = computeLightMap(state)
    const carriesTorch = baseLight(state.scene) === DARK && torchbearerOf(state)?.id === actor.id
    let spottedStep = -1
    let spotterEnemy: Entity | null = null
    for (let i = 0; i < path.length; i++) {
      const pt = path[i]
      for (const en of enemies) {
        if (en.hp <= 0) continue
        const lightHere = carriesTorch ? BRIGHT : lightAt(lights, state.scene, pt.x, pt.z)
        if (inVision(en, pt, isHidden, lightHere) && lineOfSight(grid, { x: en.x, z: en.z }, pt)) {
          spottedStep = i
          spotterEnemy = en
          break
        }
      }
      if (spotterEnemy) break
    }

    if (spotterEnemy) {
      const truncated = backOffAllies(grid, [startPos, ...path.slice(0, spottedStep + 1)]).slice(1)
      const finalPt = truncated.length > 0 ? truncated[truncated.length - 1] : startPos
      actor.x = finalPt.x
      actor.z = finalPt.z
      events.walkedPaths[actor.id] = [startPos, ...truncated]
      events.floatingTexts.push({ x: spotterEnemy.x, z: spotterEnemy.z, text: 'ALERT!', color: '#ef4444' })
      moveFollowersBehind(state, actor, [startPos, ...truncated], finalPt, events)
      return {
        moved: true,
        interrupted: true,
        spotterInfo: { enemyName: spotterEnemy.name, heroName: actor.name },
      }
    }

    let finalPt = path[path.length - 1]
    let walkedExplore: GridPoint[] = [startPos]
    for (const stepPt of path) {
      walkedExplore.push(stepPt)
      actor.x = stepPt.x
      actor.z = stepPt.z
      if (processPuzzleStepTriggers(state, actor, stepPt, events)) {
        finalPt = stepPt
        break
      }
    }
    // A trap can stop the walk while squeezing past a friend: step back to the last free cell.
    walkedExplore = backOffAllies(grid, walkedExplore)
    finalPt = walkedExplore[walkedExplore.length - 1]
    actor.x = finalPt.x
    actor.z = finalPt.z
    events.walkedPaths[actor.id] = walkedExplore
    moveFollowersBehind(state, actor, walkedExplore, finalPt, events)

    const surf = state.scene.surfaces?.find((s) => s.x === finalPt.x && s.z === finalPt.z)
    if (surf) {
      const outcome = resolveSurfaceEffect(actor, surf.type)
      applyOutcomeWithFeedback(state, actor, ABILITIES['cleaving_strike'], finalPt, [actor], outcome, events)
    }
    advanceSentries(state)
    return { moved: true, interrupted: false }
  }

  // Combat movement
  if (!isEntityInActiveBlock(state, actor.id)) {
    pushSystemLog(state, events, `Wait for ${actor.name}'s turn in initiative to move!`)
    return { moved: false, interrupted: false }
  }
  const res = ensureCombatantResource(state, actor)
  if (res.turnEnded) {
    pushSystemLog(state, events, `${actor.name}'s turn has already ended!`)
    return { moved: false, interrupted: false }
  }
  const budget = opts.maxStepsOverride ?? res.movementLeft
  if (budget <= 0) {
    pushSystemLog(state, events, `${actor.name} has exhausted movement for this turn. Click End Turn to pass.`)
    return { moved: false, interrupted: false }
  }

  const field = flood(grid, startPos, budget)
  const path = pathTo(grid, field, dest)
  if (!path || path.length === 0) {
    pushSystemLog(state, events, `Target (${dest.x}, ${dest.z}) is unreachable with ${budget * 5} ft movement remaining.`)
    return { moved: false, interrupted: false }
  }

  addSfx(events, 'SFX_Footstep')
  let currentPt = { ...startPos }
  const walkedCombat: GridPoint[] = [{ ...startPos }]
  let stepsTaken = 0
  let interrupted = false

  for (const nextPt of path) {
    if (canProvokeOpportunityAttack(actor)) {
      const livingFoes = Object.values(state.entities).filter((e) => areEntitiesHostile(e, actor) && e.hp > 0)
      for (const foe of livingFoes) {
        const foeRes = ensureCombatantResource(state, foe)
        if (isLeavingMeleeReach(foe, currentPt, nextPt) && canReactorOpportunityAttack(foe, foeRes)) {
          foeRes.reactionAvailable = false
          const oppRes = resolveOpportunityAttack(foe, actor, { scene: state.scene || undefined })
          for (const fx of oppRes.outcome.effects) {
            logConcentration(state, events, applyEffect(state, fx))
            if (fx.type === 'damage') {
              events.actionAnims.push({ entityId: foe.id, actionType: 'attack', targetX: currentPt.x, targetZ: currentPt.z })
              events.actionAnims.push({ entityId: actor.id, actionType: actor.hp <= 0 ? 'death' : 'hit', targetX: foe.x, targetZ: foe.z })
              events.floatingTexts.push({ x: currentPt.x, z: currentPt.z, text: `OPP ATK -${fx.amount}`, color: '#ef4444' })
              addSfx(events, 'SFX_SwordSwing')
            }
          }
          for (const l of oppRes.outcome.lines) pushCombatLog(state, events, l, oppRes.outcome.rolls[0])
          if (oppRes.moverFell) {
            interrupted = true
            events.floatingTexts.push({ x: currentPt.x, z: currentPt.z, text: 'DOWNED!', color: '#ef4444' })
            pushCombatLog(state, events, `Movement Interrupted! ${actor.name} collapses at (${currentPt.x}, ${currentPt.z})!`)
            break
          }
        }
      }
    }
    if (interrupted) break
    currentPt = nextPt
    walkedCombat.push(nextPt)
    stepsTaken++
    actor.x = currentPt.x
    actor.z = currentPt.z
    if (processPuzzleStepTriggers(state, actor, currentPt, events)) {
      interrupted = true
      break
    }
  }
  const settled = backOffAllies(grid, walkedCombat)
  actor.x = settled[settled.length - 1].x
  actor.z = settled[settled.length - 1].z
  if (settled.length > 1) {
    events.walkedPaths[actor.id] = settled
  }

  res.movementLeft = interrupted ? 0 : Math.max(0, res.movementLeft - stepsTaken)
  syncTopLevelCombatResources(state, actor.id)

  if (!interrupted) {
    const surf = state.scene.surfaces?.find((s) => s.x === actor.x && s.z === actor.z)
    if (surf) {
      const outcome = resolveSurfaceEffect(actor, surf.type)
      applyOutcomeWithFeedback(state, actor, ABILITIES['cleaving_strike'], { x: actor.x, z: actor.z }, [actor], outcome, events)
    }
  }

  return { moved: true, interrupted }
}

/** "Vulnerable to fire: double damage", plus what the foe resists, for the hover card. */
function affinityNote(target: Entity, damageType?: string): string {
  const a = damageAffinity(target)
  const parts: string[] = []
  const adj = adjustForAffinity(target, 10, damageType)
  if (adj.tag === 'immune') parts.push(`Immune to ${damageType}!`)
  else if (adj.tag === 'vulnerable') parts.push(`Vulnerable to ${damageType}: double damage`)
  else if (adj.tag === 'resisted') parts.push(`Resists ${damageType}: half damage`)
  const known = [
    a.vulnerable?.length ? `Weak: ${a.vulnerable.join(', ')}` : '',
    a.resist?.length ? `Resists: ${a.resist.join(', ')}` : '',
    a.immune?.length ? `Immune: ${a.immune.join(', ')}` : '',
  ].filter(Boolean)
  if (known.length) parts.push(known.join(' · '))
  const regen = monsterRegeneration(target)
  if (regen) parts.push(`Regenerates ${regen.amount} HP a turn; ${regen.stoppedBy.join(' or ')} stops it`)
  if (target.template && PACK_TACTICS.has(target.template)) parts.push('Pack Tactics: advantage when an ally is beside you')
  if (hasMagicResistance(target)) parts.push('Magic Resistance: advantage on saves against spells')
  if (hasUndeadFortitude(target)) parts.push('Undead Fortitude: may get back up unless the blow is radiant')
  if (target.recharging?.length) parts.push(`Recharging (5-6 on a d6 each turn): ${target.recharging.map((id) => ABILITIES[id]?.name || id).join(', ')}`)
  if (target.template && LEADERSHIP.has(target.template)) parts.push(target.leadershipUsed ? 'Leadership: rallying cry used' : 'Leadership: rallies nearby allies (+2) on its first turn')
  if (target.template && FOE_SHIELD.has(target.template)) parts.push(`Shield: +5 Defense against one hit a round (${target.shieldsLeft ?? 2} left)`)
  if (target.isBoss) parts.push('Lair actions: each round its lair erupts around one hero (Agility save)')
  if (target.template && DEATH_BURST[target.template]) parts.push(`Death Burst: explodes as it falls (${DEATH_BURST[target.template]!.dice} ${DEATH_BURST[target.template]!.damageType}, ${DEATH_BURST[target.template]!.radius} cell${DEATH_BURST[target.template]!.radius > 1 ? 's' : ''})`)
  if (target.template && FOE_COUNTERSPELL.has(target.template)) parts.push(target.counterspellUsed ? 'Counterspell: spent this fight' : 'Counterspell: will snuff out one of your big spells (once a fight)')
  if (target.template && CALLS_FOR_HELP[target.template]) parts.push(target.calledForHelp ? 'Has already called for help' : 'Calls for help when badly hurt (reinforcements arrive a round later)')
  if ((target.isBoss || target.tier === 'boss') && target.faction !== 'party') parts.push('Winds up its big area attacks a turn ahead: get out of the red area')
  if (target.template && POUNCE.has(target.template)) parts.push('Pounce: after a 4-cell charge, its bite can knock a hero prone')
  if (target.champion) parts.push(CHAMPION_AFFIXES[target.champion].note)
  if (target.template && STENCH.has(target.template)) parts.push('Stench: heroes beside it may be Poisoned (Resilience save)')
  if (hasSunlightSensitivity(target)) parts.push('Sunlight Sensitivity: attacks at disadvantage while standing in bright light')
  if (target.template && RAMPAGE.has(target.template)) parts.push('Rampage: when it drops a hero, it lunges at another beside it')
  if (target.template && PARRY.has(target.template)) parts.push(target.parryUsed ? 'Parry spent until its turn' : 'Parry: +2 Defense against one melee hit a round')
  if (target.template === 'displacer_beast') parts.push(target.displacementBroken ? 'Displacement broken: seen plainly until its turn' : 'Displacement: attacks have disadvantage until it is hit')
  if (target.template && NIMBLE_ESCAPE.has(target.template)) parts.push('Nimble Escape: archers slip out of melee without opportunity attacks')
  if ((target.isBoss || target.tier === 'boss') && target.faction !== 'party') parts.push(`Legendary Resistance: ${target.legendaryResistances ?? 3} left`)
  return parts.join('\n')
}

/** Bleeding: 1d4 slashing at the start of the turn. Returns true if it was fatal. */
function tickBleeding(state: GameState, ent: Entity, events: EventSink): boolean {
  if (!hasCondition(ent, 'bleeding')) return false
  const raw = Math.floor(Math.random() * 4) + 1
  const dmg = adjustForAffinity(ent, raw, 'slashing').amount
  applyEffect(state, { type: 'damage', targetId: ent.id, amount: dmg, damageType: 'slashing', affinityDone: true })
  pushCombatLog(state, events, `🩸 ${ent.name} bleeds for ${dmg} damage.`)
  events.floatingTexts.push({ x: ent.x, z: ent.z, text: `-${dmg} Bleed`, color: '#dc2626' })
  return ent.hp <= 0
}

/** Party members still in the fight or dying on the ground: blasts catch the fallen too. */
function notDead(members: Entity[]): Entity[] {
  return members.filter((p) => p.hp > 0 || (p.deathSaves && !p.deathSaves.dead))
}

/**
 * Pickpocket an NPC: Sleight of Hand (Agility) against DC 10 + their Awareness, with advantage while hidden.
 * One try per NPC. Success lifts coin (merchants carry more) and sometimes a trinket; failure gets the hero
 * caught: the NPC cools on the party, and a merchant stops trading with them.
 */
function pickpocket(state: GameState, actorId: string | undefined, npcId: string, events: EventSink): void {
  const hero = currentActor(state, actorId)
  const npc = state.entities[npcId]
  if (!hero || hero.faction !== 'party' || hero.hp <= 0) return pushSystemLog(state, events, 'Pick a conscious hero to do the stealing.')
  if (!npc || npc.hp <= 0 || npc.faction === 'party' || npc.faction === 'enemy' || npc.disposition === 'hostile') return pushSystemLog(state, events, 'There is no purse there to lift.')
  if (state.combat.active) return pushSystemLog(state, events, "There's no picking pockets in the middle of a fight.")
  if (npc.pickpocketed) return pushSystemLog(state, events, `${npc.name} is keeping a hand on their purse now.`)
  if (chebyshev(hero, npc) > 1) return pushSystemLog(state, events, `${hero.name} needs to be right beside ${npc.name}.`)
  const dc = 10 + attrMod(npc.attributes?.awareness ?? 10)
  const roll = rollCheck(hero, 'agility', dc, 'Sleight of Hand', hasCondition(hero, 'hidden') ? 'advantage' : 'none')
  events.rolls.push(roll)
  npc.pickpocketed = true
  const lvl = Math.max(1, ...party(state).map((p) => p.level || 1))
  if (roll.success) {
    const merchant = isMerchant(npc)
    const gold = Math.round((4 + Math.random() * 12) * lvl * (merchant ? 2 : 1))
    applyEffect(state, { type: 'give_gold', amount: gold, reason: `Lifted from ${npc.name}` })
    events.floatingTexts.push({ x: npc.x, z: npc.z, text: `+${gold} gp`, color: '#fbbf24' })
    const extra = Math.random() < 0.35 ? rollProceduralLoot(lvl, false) : undefined
    if (extra) applyEffect(state, { type: 'give_item', item: extra })
    addSfx(events, 'SFX_DiceSuccess')
    pushSystemLog(state, events, `🤏 ${hero.name} lifts ${gold} gp${extra ? ` and ${extra.name}` : ''} from ${npc.name} unnoticed (Rolled ${roll.total} vs DC ${dc}).`)
  } else {
    npc.caughtThief = true
    if (npc.disposition === 'friendly') npc.disposition = 'neutral'
    addSfx(events, 'SFX_DiceFail')
    events.floatingTexts.push({ x: npc.x, z: npc.z, text: 'THIEF!', color: '#ef4444' })
    const shopNote = isMerchant(npc) ? ' They will not trade with the party now.' : ''
    pushSystemLog(state, events, `🚨 ${npc.name} catches ${hero.name}'s hand in their purse! (Rolled ${roll.total} vs DC ${dc})${shopNote}`)
  }
}

/** Who can see the hero right now, and how lit their square is: what a Hide attempt is up against. */
function hideContext(state: GameState, actor: Entity): { watchers: Entity[]; lightHere: 0 | 1 | 2 } {
  if (!state.scene) return { watchers: [], lightHere: 2 }
  const lights = computeLightMap(state)
  const carriesTorch = baseLight(state.scene) === DARK && torchbearerOf(state)?.id === actor.id
  const lightHere = (carriesTorch ? BRIGHT : lightAt(lights, state.scene, actor.x, actor.z)) as 0 | 1 | 2
  const g = buildGrid(state.scene)
  const watchers = hostiles(state).filter((en) => en.hp > 0 && !hasCondition(en, 'blinded') && inVision(en, actor, false, lightHere) && lineOfSight(g, { x: en.x, z: en.z }, { x: actor.x, z: actor.z }))
  return { watchers, lightHere }
}

function hasLockpicks(state: GameState): boolean {
  return (state.inventory || []).some((i) => /lockpick|thieves.? tools/i.test(i.name) && (i.quantity || 1) > 0)
}

/** Concentration saves and breaks show in the combat log (other effect lines are already narrated). */
function logConcentration(state: GameState, events: EventSink, lines: string[]): void {
  for (const l of lines) if (l.startsWith('🔮')) pushCombatLog(state, events, l)
}

/** Chests and packs often hold food: a chance of Rations on top of the found item. */
function withProvisions(loot: Item[]): Item[] {
  if (Math.random() < 0.35) loot.push({ name: 'Rations', quantity: 1 + Math.floor(Math.random() * 2), kind: 'misc', description: RATIONS_DESC })
  return loot
}

/** Creatures a hero may move through (5e: any non-hostile creature's space): the party and friendly NPCs. */
function alliesOf(state: GameState, actor: Entity): string[] {
  if (actor.faction !== 'party') return []
  return Object.values(state.entities)
    .filter((e) => e.id !== actor.id && e.hp > 0 && (e.faction === 'party' || (e.faction === 'npc' && e.disposition !== 'hostile')))
    .map((e) => e.id)
}

function moveFollowersBehind(
  state: GameState,
  leader: Entity,
  walkedPath: GridPoint[],
  finalPoint: GridPoint,
  events: EventSink
) {
  if (!state.scene) return
  const followers = getGroupFollowers(state, leader.id)
  if (followers.length === 0) return

  const compGrid = buildGrid(state.scene, {
    entities: Object.values(state.entities),
    ignore: followers.map((f) => f.id),
  })
  const taken = new Set<number>()
  taken.add(idx(compGrid, finalPoint.x, finalPoint.z))
  for (const ent of Object.values(state.entities)) {
    if (ent.id !== leader.id && !followers.some((f) => f.id === ent.id) && ent.hp > 0) {
      taken.add(idx(compGrid, ent.x, ent.z))
    }
  }

  followers.forEach((comp, fIdx) => {
    const compStart = { x: comp.x, z: comp.z }
    let compTarget: GridPoint | null = null
    const trailStep = walkedPath.length - 2 - fIdx
    if (trailStep >= 0 && trailStep < walkedPath.length) {
      const cand = walkedPath[trailStep]
      if (isWalkable(compGrid, cand.x, cand.z) && !taken.has(idx(compGrid, cand.x, cand.z))) {
        compTarget = cand
      }
    }
    if (!compTarget) compTarget = nearestFree(compGrid, finalPoint.x, finalPoint.z, taken)
    if (!compTarget) compTarget = compStart
    // A follower already beside its spot stays put, so its own cell is the one to reserve (unless someone took it).
    if (Math.hypot(compStart.x - compTarget.x, compStart.z - compTarget.z) <= 1.0 && !taken.has(idx(compGrid, compStart.x, compStart.z))) {
      compTarget = compStart
    }
    taken.add(idx(compGrid, compTarget.x, compTarget.z))

    if (compTarget !== compStart) {
      const compField = flood(compGrid, compStart)
      let compPath = pathTo(compGrid, compField, compTarget)
      if (!compPath || compPath.length === 0) {
        taken.delete(idx(compGrid, compTarget.x, compTarget.z))
        const adj = adjacentReachable(compGrid, compField, compTarget, 2).filter((p) => !taken.has(idx(compGrid, p.x, p.z)))
        if (adj.length > 0) compPath = pathTo(compGrid, compField, adj[0])
        taken.add(idx(compGrid, (compPath?.length ? compPath[compPath.length - 1] : compStart).x, (compPath?.length ? compPath[compPath.length - 1] : compStart).z))
      }
      if (!compPath || compPath.length === 0) {
        taken.delete(idx(compGrid, compTarget.x, compTarget.z))
        taken.add(idx(compGrid, compStart.x, compStart.z))
      }
      if (compPath && compPath.length > 0) {
        events.walkedPaths[comp.id] = [compStart, ...compPath]
        const compFinal = compPath[compPath.length - 1]
        comp.x = compFinal.x
        comp.z = compFinal.z
        processPuzzleStepTriggers(state, comp, compFinal, events)
      }
    }
  })
}

function throwItem(state: GameState, actor: Entity, ab: Ability, targetId: string | undefined, targetX: number | undefined, targetZ: number | undefined, itemName: string | undefined, events: EventSink) {
  const aimed = targetId ? state.entities[targetId] : undefined
  const dest = aimed ? { x: aimed.x, z: aimed.z } : targetX !== undefined && targetZ !== undefined ? { x: targetX, z: targetZ } : null
  if (!dest) {
    pushSystemLog(state, events, 'Pick a spot to throw at.')
    return
  }
  const reach = (ab.range || 6) + Math.max(0, attrMod(actor.attributes.might))
  if (chebyshev(actor, dest) > reach) {
    pushSystemLog(state, events, `That's too far to throw: ${actor.name} can reach ${reach} squares.`)
    return
  }
  const throwables = listPartyThrowables(state.inventory)
  const chosen = itemName
    ? throwables.find((t) => t.name.toLowerCase() === itemName.toLowerCase())
    : throwables.find((t) => t.spec.key !== 'improvised_stone' && t.spec.key !== 'healing_draught') || throwables[throwables.length - 1]
  if (!chosen) {
    pushSystemLog(state, events, `The party has no ${itemName} to throw.`)
    return
  }
  const wasInCombat = state.combat.active
  const result = resolveThrowItem(actor, chosen.name, dest, state.scene, state.entities)
  if (result.consumedItem) applyEffect(state, { type: 'remove_item', itemName: chosen.name, quantity: 1 })
  if (wasInCombat) {
    const res = ensureCombatantResource(state, actor)
    consumeCombatResource(res, 'action')
    syncTopLevelCombatResources(state, actor.id)
  }
  events.actionAnims.push({ entityId: actor.id, actionType: 'attack', targetX: dest.x, targetZ: dest.z })
  for (const r of result.rolls) events.rolls.push(r)
  applyOutcomeWithFeedback(state, actor, { ...ab, radius: result.spec.radius }, dest, [], { effects: result.effects, rolls: [], lines: result.lines } as any, events)
  const hit = [...new Set(result.effects.filter((fx) => fx.type === 'damage').map((fx) => (fx as any).targetId as string))]
    .map((id) => state.entities[id]).filter(Boolean)
  processSlainEnemies(state, actor, hit, events)
  const hostileHit = hit.find((e) => e.faction === 'enemy' || e.disposition === 'hostile')
  if (!wasInCombat && hostileHit && Object.values(state.entities).some((e) => (e.faction === 'enemy' || e.disposition === 'hostile') && e.hp > 0)) {
    pushCombatLog(state, events, `${hostileHit.name} and their allies are alerted by the attack!`)
    startCombat(state, events, actor.id, 'action')
  }
}

/** A special arrow: a normal bow shot at whoever stands there, plus the arrow's element, and its surface where it lands. */
function shootSpecialArrow(state: GameState, actor: Entity, targetId: string | undefined, targetX: number | undefined, targetZ: number | undefined, itemName: string | undefined, events: EventSink) {
  const bow = heroBowAbility(actor)
  if (!bow) {
    pushSystemLog(state, events, `${actor.name} needs a bow to loose special arrows.`)
    return
  }
  const arrows = state.inventory.filter((i) => i.quantity > 0 && specialArrowSpec(i.name))
  const item = itemName ? arrows.find((i) => i.name.toLowerCase() === itemName.toLowerCase()) : arrows[0]
  const spec = item && specialArrowSpec(item.name)
  if (!item || !spec) {
    pushSystemLog(state, events, itemName ? `The party has no ${itemName} left.` : 'The party has no special arrows. Merchants who sell arms stock them.')
    return
  }
  const aimed = targetId ? state.entities[targetId] : undefined
  const dest = aimed ? { x: aimed.x, z: aimed.z } : targetX !== undefined && targetZ !== undefined ? { x: targetX, z: targetZ } : null
  if (!dest) {
    pushSystemLog(state, events, 'Pick a spot or a creature to shoot at.')
    return
  }
  const reach = (bow.range || 12) + (actor.rangeBonus?.[bow.id] || 0)
  if (chebyshev(actor, dest) > reach) {
    pushSystemLog(state, events, `Out of range: ${actor.name}'s ${bow.name} reaches ${reach} squares.`)
    return
  }
  const target = aimed || Object.values(state.entities).find((e) => e.hp > 0 && e.id !== actor.id && e.x === dest.x && e.z === dest.z)
  const wasInCombat = state.combat.active
  applyEffect(state, { type: 'remove_item', itemName: item.name, quantity: 1 })
  if (wasInCombat) {
    const res = ensureCombatantResource(state, actor)
    consumeCombatResource(res, 'action')
    syncTopLevelCombatResources(state, actor.id)
  }
  const shot: Ability = { ...bow, name: `${bow.name} (${spec.name})` }
  const outcome = target
    ? resolveAbility(actor, shot, [target], { others: Object.values(state.entities), scene: state.scene || undefined, combatantResources: state.combat?.combatantResources })
    : { effects: [], rolls: [], lines: [`🏹 ${actor.name} looses ${spec.name} at (${dest.x}, ${dest.z}).`] } as any
  const landed = Boolean(target && outcome.rolls.some((r: RollRecord) => r.kind === 'attack' && r.success))
  if (target && landed) {
    const extra = rollDice(spec.dice)
    outcome.effects.push({ type: 'damage', targetId: target.id, amount: extra.total, damageType: spec.damageType })
    outcome.lines.push(`✨ ${spec.name} bursts on ${target.name} for ${extra.total} ${spec.damageType === 'poison' ? 'acid' : spec.damageType} damage!`)
    if (spec.condition) outcome.effects.push({ type: 'condition', targetId: target.id, condition: makeCondition(spec.condition, 2) })
    if (spec.push && state.scene && !target.isBoss) {
      const g = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [target.id] })
      const sx = Math.sign(target.x - actor.x), sz = Math.sign(target.z - actor.z)
      let to = { x: target.x, z: target.z }
      for (let i = 0; i < spec.push; i++) {
        const nx = to.x + sx, nz = to.z + sz
        if (!isWalkable(g, nx, nz)) break
        to = { x: nx, z: nz }
      }
      if (to.x !== target.x || to.z !== target.z) {
        outcome.effects.push({ type: 'move', targetId: target.id, x: to.x, z: to.z })
        outcome.lines.push(`💨 The thunderclap hurls ${target.name} back!`)
      }
    }
  }
  events.actionAnims.push({ entityId: actor.id, actionType: 'attack', targetX: dest.x, targetZ: dest.z })
  for (const r of outcome.rolls) events.rolls.push(r)
  // A missed arrow still bursts where it lands.
  const burst = landed && target ? { x: target.x, z: target.z } : dest
  if (spec.surface && state.scene) {
    const alchemy = resolveSurfaceAlchemy(state.scene, burst.x, burst.z, spec.surface, 1, state.entities)
    for (const dmg of alchemy.chainDamage) {
      outcome.effects.push({ type: 'damage', targetId: dmg.targetId, amount: dmg.amount, damageType: dmg.damageType })
      if (dmg.condition) outcome.effects.push({ type: 'condition', targetId: dmg.targetId, condition: dmg.condition })
    }
    outcome.lines.push(...alchemy.messages)
  }
  applyOutcomeWithFeedback(state, actor, shot, dest, target ? [target] : [], { ...outcome, rolls: [] }, events)
  const hit = target ? [target] : []
  processSlainEnemies(state, actor, hit, events)
  if (!wasInCombat && target && (target.faction === 'enemy' || target.disposition === 'hostile')
    && Object.values(state.entities).some((e) => (e.faction === 'enemy' || e.disposition === 'hostile') && e.hp > 0)) {
    pushCombatLog(state, events, `${target.name} and their allies are alerted by the shot!`)
    startCombat(state, events, actor.id, 'action')
  }
}

function executeAbilityAction(
  state: GameState,
  actorId: string | undefined,
  abilityId: string | undefined,
  targetId: string | undefined,
  targetX: number | undefined,
  targetZ: number | undefined,
  events: EventSink,
  itemName?: string,
) {
  const actor = currentActor(state, actorId)
  if (!actor || actor.faction !== 'party') {
    pushSystemLog(state, events, 'No active party hero selected.')
    return
  }
  if (actor.hp <= 0) {
    pushSystemLog(state, events, `${actor.name} is Downed & Incapacitated!`)
    return
  }

  const ab = resolveHeroAbility(actor, abilityId)
  // Read Scroll: cast the spell written on a scroll from the pack (anyone can, as in BG3). The scroll is
  // used up only if the spell went off; the reader's own uses of that spell aren't touched.
  if (ab.id === 'read_scroll') {
    const scrolls = state.inventory.filter((i) => i.quantity > 0 && scrollSpellId(i.name))
    const scroll = itemName ? scrolls.find((i) => i.name.toLowerCase() === itemName.toLowerCase()) : scrolls[0]
    const spellId = scroll && scrollSpellId(scroll.name)
    if (!scroll || !spellId || !ABILITIES[spellId]) {
      pushSystemLog(state, events, itemName ? `The party has no ${itemName}.` : 'The party has no spell scrolls to read.')
      return
    }
    const hadUses = actor.abilityUses ? actor.abilityUses[spellId] : undefined
    if (!actor.abilityUses) actor.abilityUses = {}
    actor.abilityUses[spellId] = 1
    const before = events.rolls.length + events.floatingTexts.length + events.actionAnims.length
    executeAbilityAction(state, actor.id, spellId, targetId, targetX, targetZ, events)
    if (hadUses === undefined) delete actor.abilityUses[spellId]
    else actor.abilityUses[spellId] = hadUses
    if (events.rolls.length + events.floatingTexts.length + events.actionAnims.length > before) {
      applyEffect(state, { type: 'remove_item', itemName: scroll.name, quantity: 1 })
      pushCombatLog(state, events, `📜 ${actor.name} reads ${scroll.name}; it crumbles to dust.`)
    }
    return
  }
  if (ab.cost === 'reaction') {
    pushSystemLog(state, events, `${ab.name} is a Reaction ability that triggers automatically when provoked.`)
    return
  }
  if (ab.uses !== undefined) {
    const curUses = actor.abilityUses?.[ab.id] !== undefined ? actor.abilityUses[ab.id] : ab.uses
    if (curUses <= 0) {
      const recharge = ab.recharge === 'short_rest' ? 'Short Rest' : 'Long Rest'
      pushSystemLog(state, events, `${actor.name} has no uses of ${ab.name} left! Requires a ${recharge}.`)
      return
    }
  }

  if (state.combat.active) {
    if (!isEntityInActiveBlock(state, actor.id)) {
      pushSystemLog(state, events, `It is not ${actor.name}'s turn in initiative!`)
      return
    }
    const res = ensureCombatantResource(state, actor)
    if (res.turnEnded) {
      pushSystemLog(state, events, `${actor.name}'s turn has already ended!`)
      return
    }
    if (ab.cost === 'action' && !res.actionAvailable && !res.extraActionAvailable && !(res.extraAttackReady && isExtraAttackWeapon(ab))) {
      pushSystemLog(state, events, res.extraAttackReady
        ? `${actor.name}'s Extra Attack can only be a plain weapon attack.`
        : `${actor.name} has already spent their Action this turn! Click End Turn to pass.`)
      return
    }
    if (ab.cost === 'bonus' && !res.bonusAvailable && ab.id !== 'action_surge') {
      pushSystemLog(state, events, `${actor.name} has already spent their Bonus Action this turn!`)
      return
    }
  }

  // Dash utility
  if (ab.id === 'dash') {
    if (state.combat.active) {
      const res = ensureCombatantResource(state, actor)
      consumeCombatResource(res, 'action')
      res.movementLeft += actor.speed || 6
      syncTopLevelCombatResources(state, actor.id)
    }
    events.actionAnims.push({ entityId: actor.id, actionType: 'cast', targetX: actor.x, targetZ: actor.z })
    events.floatingTexts.push({ x: actor.x, z: actor.z, text: 'DASH!', color: '#38bdf8' })
    pushCombatLog(state, events, `${actor.name} uses Dash, doubling movement this turn!`)
    addSfx(events, 'SFX_SpellCast')
    return
  }

  // Throw: hurl a flask, a potion or a stone at a spot (BG3). The flask breaks there, hitting everyone around it.
  if (ab.id === 'throw_item') {
    throwItem(state, actor, ab, targetId, targetX, targetZ, itemName, events)
    return
  }
  if (ab.id === 'special_arrow') {
    shootSpecialArrow(state, actor, targetId, targetX, targetZ, itemName, events)
    return
  }

  // Tile-targeted movement abilities (Jump, Fey Step, Shadow Step)
  if (isTileMovementAbility(ab) && targetX !== undefined && targetZ !== undefined) {
    const dest = { x: targetX, z: targetZ }
    const destCheck = validateTileMovementDestination(actor, dest, ab, state.scene, Object.values(state.entities))
    if (!destCheck.ok) {
      pushSystemLog(state, events, destCheck.message || `Destination (${targetX}, ${targetZ}) is invalid for ${ab.name}.`)
      return
    }
    if (ab.id === 'jump') {
      events.walkedPaths[actor.id] = [{ x: actor.x, z: actor.z }, { ...dest, jump: true }]
    }
    actor.x = dest.x
    actor.z = dest.z
    if (ab.applies) applyEffect(state, { type: 'condition', targetId: actor.id, condition: { ...ab.applies } })
    if (ab.uses) {
      if (!actor.abilityUses) actor.abilityUses = initialUses(actor.abilities || [])
      actor.abilityUses[ab.id] = Math.max(0, (actor.abilityUses[ab.id] ?? ab.uses) - 1)
    }
    if (state.combat.active) {
      const res = ensureCombatantResource(state, actor)
      consumeCombatResource(res, ab.cost)
      if (ab.id === 'jump') res.movementLeft = Math.max(0, res.movementLeft - 2)
      syncTopLevelCombatResources(state, actor.id)
    }
    if (ab.id !== 'jump') events.actionAnims.push({ entityId: actor.id, actionType: 'cast', targetX: dest.x, targetZ: dest.z })
    events.floatingTexts.push({ x: dest.x, z: dest.z, text: ab.name.toUpperCase(), color: '#38bdf8' })
    pushCombatLog(state, events, `${actor.name} uses ${ab.name} to reach (${dest.x}, ${dest.z})!`)
    processPuzzleStepTriggers(state, actor, dest, events)
    addSfx(events, ab.id === 'jump' ? 'SFX_Footstep' : 'SFX_SpellCast')
    return
  }

  // Resolve target entity
  let target: Entity | undefined = targetId ? state.entities[targetId] : undefined
  const aimingAtGround = targetX !== undefined && targetZ !== undefined
  // A single-target attack aimed at a barrel, crate or similar prop strikes the prop.
  // A hanging chandelier can be shot down too (BG3-style): its chain is the target.
  const aimedFixture =
    aimingAtGround && !target && (ab.kind === 'attack' || ab.kind === 'save')
      ? state.scene?.interactables.find((i) => i.type === 'hanging_chandelier' && i.state !== 'used' && !i.hidden && i.x === targetX && i.z === targetZ)
      : undefined
  const aimedProp =
    aimingAtGround && !target && (ab.kind === 'attack' || ab.kind === 'save')
      ? state.scene?.obstacles.find((o) => isBreakableProp(o.type) && o.x === targetX && o.z === targetZ) ||
        (aimedFixture ? { type: 'chandelier chain', x: aimedFixture.x, z: aimedFixture.z } : undefined)
      : undefined
  if (aimedProp) {
    target = {
      ...actor,
      id: '__prop__',
      name: aimedFixture ? `${aimedFixture.name || 'the chandelier'}'s chain` : `the ${aimedProp.type.replace(/_/g, ' ')}`,
      faction: 'enemy',
      disposition: 'hostile',
      conditions: [],
      x: aimedProp.x,
      z: aimedProp.z,
    }
  }
  if (aimingAtGround && !target && (!ab.radius || ab.radius <= 0)) {
    pushSystemLog(state, events, 'Choose a character for ' + ab.name + '.')
    return
  }
  if (!aimingAtGround && !target && (ab.target === 'self' || ab.kind === 'heal' || ab.kind === 'buff')) {
    target = actor
  }
  if (!aimingAtGround && !target && (ab.target === 'enemy' || ab.kind === 'attack')) {
    const foes = hostiles(state).filter((e) => e.hp > 0)
    foes.sort((a, b) => chebyshev(a, actor) - chebyshev(b, actor))
    target = foes[0]
  }
  if (!target && targetX !== undefined && targetZ !== undefined && ab.radius && ab.radius > 0) {
    target = {
      ...actor,
      id: '__ground_tile__',
      name: `Ground (${targetX}, ${targetZ})`,
      faction: ab.kind === 'heal' || ab.kind === 'buff' ? 'party' : 'enemy',
      disposition: ab.kind === 'heal' || ab.kind === 'buff' ? 'friendly' : 'hostile',
      x: targetX,
      z: targetZ,
    }
  }

  if (!target) {
    pushSystemLog(state, events, `No valid target found for ${ab.name}.`)
    return
  }
  // The dead are past harm: no attacks on a fallen foe or bystander (downed allies can still be helped).
  if (target.hp <= 0 && target.faction !== 'party' && state.entities[target.id] && (ab.kind === 'attack' || ab.kind === 'save' || ab.target === 'enemy')) {
    pushSystemLog(state, events, `${target.name} is already dead.`)
    return
  }

  // Provoking neutral NPC turns them hostile
  if ((ab.target === 'enemy' || ab.kind === 'attack') && target.faction === 'npc' && target.id !== '__ground_tile__') {
    target.faction = 'enemy'
    target.disposition = 'hostile'
    target.isNpc = true
    if (state.scene?.npcs) {
      const scNpc = state.scene.npcs.find((n) => n.id === target!.id)
      if (scNpc) scNpc.disposition = 'hostile'
    }
    pushCombatLog(state, events, `Aggression! ${actor.name} attacks ${target.name} — ${target.name} turns hostile!`)
    events.floatingTexts.push({ x: target.x, z: target.z, text: 'HOSTILE!', color: '#ef4444' })
    if (state.combat.active && !state.combat.order.includes(target.id)) {
      state.combat.order.push(target.id)
      ensureCombatantResource(state, target)
    }
  }

  // Auto-approach target if melee/ability is out of range!
  const targetPos = { x: target.x, z: target.z }
  if (ab.target !== 'self' && target.id !== actor.id && !isWithinAbilityRange(actor, targetPos, ab)) {
    if (!state.scene) {
      pushSystemLog(state, events, `${target.name} is out of range!`)
      return
    }
    const maxR = Math.max(1, ab.range || 1)
    const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [actor.id], passThrough: alliesOf(state, actor) })
    const field = flood(grid, { x: actor.x, z: actor.z }, 100)
    const reachableAdj = adjacentReachable(grid, field, targetPos, maxR)
    if (reachableAdj.length === 0) {
      pushSystemLog(state, events, `${actor.name} cannot reach ${target.name} through obstacles.`)
      return
    }
    const approachDest = reachableAdj[0]
    const approachPath = pathTo(grid, field, approachDest)
    const neededSteps = approachPath ? approachPath.length : 999
    if (state.combat.active) {
      const availMove = state.combat.combatantResources?.[actor.id]?.movementLeft ?? 0
      if (availMove < neededSteps) {
        pushSystemLog(
          state,
          events,
          `Out of range (${chebyshev(actor, targetPos) * 5} ft > ${maxR * 5} ft). Needed ${neededSteps * 5} ft movement, have ${availMove * 5} ft!`
        )
        return
      }
    }
    const moveRes = moveActorWithPath(state, actor, approachDest, events, { allowCombatAutoAdvance: true })
    if (!moveRes.moved || moveRes.interrupted || actor.hp <= 0) {
      if (moveRes.spotterInfo && !state.combat.active) {
        startCombat(state, events, undefined, undefined, moveRes.spotterInfo)
      }
      return
    }
  }

  // Line of sight / terrain check for attacks
  if ((target.faction === 'enemy' || target.faction === 'npc') && target.id !== actor.id) {
    const isMelee = (ab.range || 1) <= 1
    const terrainMod = checkAttackTerrain(actor, target, state.scene || undefined, isMelee)
    if (terrainMod.blocked) {
      events.floatingTexts.push({ x: target.x, z: target.z, text: 'BLOCKED!', color: '#ef4444' })
      pushSystemLog(state, events, `Line of sight blocked! Cannot hit ${target.name} through solid walls.`)
      return
    }
  }

  const isSpellOrHeal = ab.kind === 'heal' || ab.kind === 'buff' || (ab.range || 1) > 1
  events.actionAnims.push({
    entityId: actor.id,
    actionType: ab.kind === 'heal' ? 'heal' : isSpellOrHeal ? 'cast' : 'attack',
    targetX: target.x,
    targetZ: target.z,
  })
  addSfx(events, ab.kind === 'heal' ? 'SFX_HealChime' : isSpellOrHeal ? 'SFX_SpellCast' : 'SFX_SwordSwing')

  const wasInCombat = state.combat.active
  if (SUMMONS[ab.id]) {
    if (!wasInCombat) {
      pushSystemLog(state, events, `${ab.name} only answers in a fight.`)
      return
    }
    summonAlly(state, actor, ab.id, events)
    if (!actor.abilityUses) actor.abilityUses = initialUses(actor.abilities || [])
    actor.abilityUses[ab.id] = Math.max(0, (actor.abilityUses[ab.id] ?? 1) - 1)
    const res = ensureCombatantResource(state, actor)
    spendActionWithExtraAttack(state, actor, res, ab, events)
    syncTopLevelCombatResources(state, actor.id)
    return
  }
  if (target.id === '__prop__') {
    // Striking a prop: no attack roll against a creature; the environment reacts.
    if (state.scene && (ab.range || 1) > 1 && !lineOfSight(buildGrid(state.scene), actor, target)) {
      events.floatingTexts.push({ x: target.x, z: target.z, text: 'BLOCKED!', color: '#ef4444' })
      pushSystemLog(state, events, `No clear shot at ${target.name}.`)
      return
    }
    runEnvironmentalAbility(state, actor, ab, { x: target.x, z: target.z }, events)
    if (ab.uses) {
      if (!actor.abilityUses) actor.abilityUses = initialUses(actor.abilities || [])
      actor.abilityUses[ab.id] = Math.max(0, (actor.abilityUses[ab.id] ?? ab.uses) - 1)
    }
    if (wasInCombat && state.combat.active) {
      const res = ensureCombatantResource(state, actor)
      spendActionWithExtraAttack(state, actor, res, ab, events)
      syncTopLevelCombatResources(state, actor.id)
    }
    processSlainEnemies(state, actor, Object.values(state.entities), events)
    return
  }
  // Enemy Counterspell: a lich, hag or inquisitor within 12 cells can snuff out one of a hero's big spells,
  // once a fight. The spell slot and the action are still spent.
  const isBigSpell = actor.faction === 'party' && ab.uses && (ab.kind === 'attack' || ab.kind === 'save' || ab.kind === 'heal') && ['intellect', 'awareness', 'presence'].includes(ab.attribute)
  const counterer = wasInCombat && isBigSpell
    ? Object.values(state.entities).find((e) => e.faction === 'enemy' && e.hp > 0 && e.template && FOE_COUNTERSPELL.has(e.template) && !e.counterspellUsed
      && chebyshev(e, actor) <= 12 && !hasCondition(e, 'stunned') && !hasCondition(e, 'asleep') && !hasCondition(e, 'frozen') && !hasCondition(e, 'surprised'))
    : undefined
  if (counterer) {
    counterer.counterspellUsed = true
    events.actionAnims.push({ entityId: counterer.id, actionType: 'cast', targetX: actor.x, targetZ: actor.z })
    events.floatingTexts.push({ x: actor.x, z: actor.z, text: 'COUNTERSPELLED', color: '#a78bfa' })
    pushCombatLog(state, events, `🚫 REACTION: ${counterer.name} casts Counterspell! ${actor.name}'s ${ab.name} unravels before it takes shape.`)
    if (!actor.abilityUses) actor.abilityUses = initialUses(actor.abilities || [])
    actor.abilityUses[ab.id] = Math.max(0, (actor.abilityUses[ab.id] ?? ab.uses!) - 1)
    const res = ensureCombatantResource(state, actor)
    spendActionWithExtraAttack(state, actor, res, ab, events)
    syncTopLevelCombatResources(state, actor.id)
    return
  }
  const aoeTargets = gatherAoETargets(state, actor, ab, target)
  const outcome = resolveAbility(actor, ab, aoeTargets, {
    others: Object.values(state.entities),
    scene: state.scene || undefined,
    combatantResources: state.combat?.combatantResources,
    center: { x: target.x, z: target.z },
    ...(ab.id === 'hide' ? hideContext(state, actor) : {}),
  })

  applyOutcomeWithFeedback(state, actor, ab, { x: target.x, z: target.z }, aoeTargets, outcome, events)
  runEnvironmentalAbility(state, actor, ab, { x: target.x, z: target.z }, events)

  if (ab.uses) {
    if (!actor.abilityUses) actor.abilityUses = initialUses(actor.abilities || [])
    actor.abilityUses[ab.id] = Math.max(0, (actor.abilityUses[ab.id] ?? ab.uses) - 1)
  }

  if (wasInCombat && state.combat.active) {
    const res = ensureCombatantResource(state, actor)
    spendActionWithExtraAttack(state, actor, res, ab, events)
    syncTopLevelCombatResources(state, actor.id)
  }

  processSlainEnemies(state, actor, aoeTargets, events)

  const aliveEnemies = Object.values(state.entities).filter(
    (e) => (e.faction === 'enemy' || (e.faction === 'npc' && e.disposition === 'hostile')) && e.hp > 0
  )

  if (!wasInCombat && (target.faction === 'enemy' || target.disposition === 'hostile')) {
    if (aliveEnemies.length === 0) {
      pushCombatLog(state, events, `Silent Ambush! ${target.name} was eliminated before the chamber was alerted.`)
      return
    }
    for (const en of aliveEnemies) {
      if (en.id !== target.id && !hasCondition(en, 'surprised') && !en.feats?.includes('alert') && en.elixir?.id !== 'vigilance') {
        en.conditions.push({ id: 'surprised', name: 'Surprised', turns: 1 })
        events.floatingTexts.push({ x: en.x, z: en.z, text: 'SURPRISED!', color: '#eab308' })
      }
    }
    pushCombatLog(state, events, 'Ambush Strike! Surviving enemies are Surprised and will skip their first turn!')
    startCombat(state, events, actor.id, ab.cost)
    return
  }

  if (state.combat.active && aliveEnemies.length === 0) {
    state.combat.active = false
    pushCombatLog(state, events, 'Victory! All enemies in the chamber have fallen.')
    grantPartyXp(state, 120, 'Chamber Cleared Encounter Bonus', events)
  }
}

export function extractChoicesFromNarration(narration?: string): string[] {
  if (!narration) return []
  const out: string[] = []
  const lines = narration.split('\n')
  for (const line of lines) {
    const trimmed = line.trim()
    const m = trimmed.match(/^(?:[-*]|\d+\.)\s+\*\*\[([^\]]+)\]\*\*\s*(.+)$/) || trimmed.match(/^(?:[-*]|\d+\.)\s+\[([^\]]+)\]\s*(.+)$/)
    if (m) {
      const tag = m[1].trim()
      const desc = m[2].replace(/[*_]/g, '').trim()
      const full = `[${tag}] ${desc}`
      if (full.length > 4 && out.length < 4) out.push(full)
    }
  }
  return out
}

function addBanter(state: GameState, events: EventSink, trigger: BanterTrigger) {
  const comment = pickCompanionBanter(state, trigger)
  if (!comment) return
  const line = comment.speakerName + ' — ' + comment.line
  if (!state.log.slice(-12).some(entry => entry.text === line)) pushSystemLog(state, events, line)
}

function rememberAction(state: GameState, message?: string, actorId?: string) {
  if (!message?.trim()) return
  lockSceneLogChoices(state, state.scene?.id)
  state.log.push(makeLog('player', message.trim(), {
    speaker: state.entities[actorId || state.leaderId]?.name, ...sceneLogMeta(state),
  }))
}

export function spendNarrativeAction(state: GameState, actorId?: string): boolean {
  if (!state.combat.active) return true
  const actor = currentActor(state, actorId)
  if (!actor || actor.hp <= 0 || actor.faction !== 'party' || (actorId && actorId !== actor.id)) return false
  const resources = ensureCombatantResource(state, actor)
  if (resources.turnEnded || (!resources.actionAvailable && !resources.extraActionAvailable)) return false
  consumeCombatResource(resources, 'action')
  syncTopLevelCombatResources(state, actor.id)
  return true
}

function partyFallen(state: GameState): boolean {
  const heroes = party(state)
  if (!state.defeated && (!heroes.length || heroes.some(hero => hero.hp > 0))) return false
  state.defeated = true
  state.combat.active = false
  return true
}

function gameOver(state: GameState): GameEngineResponse {
  return { ok: true, state, systemMessages: ['Game over. Load a save to continue.'],
    combatLines: [], rolls: [], floatingTexts: [], actionAnims: [], sfxCues: [] }
}

export function applyDMResponseToState(
  rawState: GameState | undefined,
  dmResp: DMResponse,
  reqMeta: { kind?: DMRequest['kind']; message?: string; actorId?: string },
  extraEvents?: EventSink
): GameEngineResponse {
  const state = clone(rawState && rawState.scene ? rawState : createStarterGameState())
  const events = extraEvents || makeEventSink()
  if (partyFallen(state)) return gameOver(state)
  if (reqMeta.kind === 'action') rememberAction(state, reqMeta.message, reqMeta.actorId)

  if (dmResp.rolls && dmResp.rolls.length > 0) {
    for (const r of dmResp.rolls) {
      const d20 = r.dice?.[0] ?? r.total
      const mod = r.modifier || 0
      const modStr = mod >= 0 ? `+ ${mod}` : `- ${Math.abs(mod)}`
      const text = `Roll ${r.label}: ${d20} ${modStr} = ${r.total} vs DC ${r.dc} (${r.success ? 'Success' : 'Failure'})`
      state.log.push(makeLog('roll', text, { speaker: 'Dungeon Master', roll: r, ...sceneLogMeta(state) }))
      events.rolls.push(r)
      if (r.critical) {
        state.inspiration = Math.min(4, (state.inspiration ?? 1) + 1)
        pushSystemLog(state, events, `Heroic Inspiration Gained! Critical success (${state.inspiration}/4).`)
      }
    }
  }

  let cleanNarration = ''
  const effectsListRaw: any[] = Array.isArray(dmResp.effects) ? [...dmResp.effects] : []

  if (dmResp.narration) {
    const sanitized = extractJsonAndSanitizeNarration(dmResp.narration)
    cleanNarration = sanitized.cleanText

    if (!effectsListRaw.some((e) => e.type === 'award_xp')) {
      const xpCall = sanitized.extractedCalls.find((c) => c.name === 'award_xp')
      const xpAmt =
        (xpCall ? Number(xpCall.args?.amount) || 0 : 0) ||
        detectXpFromNarration(cleanNarration)
      if (xpAmt > 0) effectsListRaw.push({ type: 'award_xp', amount: xpAmt })
    }

    if (!effectsListRaw.some((e) => e.type === 'recruit_npc')) {
      const recruitFx = detectRecruitmentFromNarration(cleanNarration, {
        kind: reqMeta.kind || 'action',
        message: reqMeta.message || '',
        actorId: reqMeta.actorId || state.leaderId,
        state,
      })
      if (recruitFx) effectsListRaw.push(recruitFx)
    }

    if (!effectsListRaw.some((e) => e.type === 'damage')) {
      for (const td of detectCombatDamageFromText(cleanNarration, state)) {
        if (!effectsListRaw.some((e) => e.type === 'damage' && e.targetId === td.targetId)) {
          effectsListRaw.push({
            type: 'damage',
            targetId: td.targetId,
            amount: td.amount,
            damageType: td.damageType,
          })
        }
      }
    }
  }

  let pendingStartCombat: { fromDm?: boolean; spotterInfo?: { enemyName: string; heroName: string } } | null = null

  const applySingle = (fx: any) => {
    if (!fx || typeof fx !== 'object') return
    if (fx.type === 'start_combat') {
      if (!state.combat.active || (state.combat.order || []).length === 0) {
        pendingStartCombat = { fromDm: true }
      }
      return
    }
    // grantPartyXp updates the roster as well as generating feedback.
    if (fx.type === 'award_xp') {
      const amount = Math.round(Number(fx.amount))
      if (Number.isFinite(amount) && amount > 0) grantPartyXp(state, amount, 'Dungeon Master Reward', events)
      return
    }
    const prevIds = fx.type === 'spawn_npc' || fx.type === 'spawn_enemy' ? new Set(Object.keys(state.entities)) : null
    const fxLines = applyEffect(state, fx)
    if (fx.type === 'spawn_npc' || fx.type === 'spawn_enemy') {
      const added = prevIds ? Object.values(state.entities).filter((e) => !prevIds.has(e.id)) : []
      for (const ent of added) {
        events.floatingTexts.push({ x: ent.x, z: ent.z, text: ent.name, color: ent.faction === 'enemy' ? '#ef4444' : '#10b981' })
      }
    } else if (fx.type === 'damage') {
      const t = findEntity(state, fx.targetId) || state.entities[fx.targetId]
      if (t) {
        events.floatingTexts.push({ x: t.x, z: t.z, text: `-${fx.amount}`, mark: impactMark(fx.amount, fx.damageType), color: '#ef4444' })
        addSfx(events, 'SFX_HitImpact')
      }
      for (const l of fxLines) pushSystemLog(state, events, l)
    } else if (fx.type === 'heal') {
      const t = findEntity(state, fx.targetId) || state.entities[fx.targetId]
      if (t) {
        events.floatingTexts.push({ x: t.x, z: t.z, text: `+${fx.amount} HP`, color: '#2ecc71' })
        addSfx(events, 'SFX_HealChime')
      }
      for (const l of fxLines) pushSystemLog(state, events, l)
    } else if (fx.type === 'give_gold') {
      const leader = state.entities[state.leaderId]
      if (leader) events.floatingTexts.push({ x: leader.x, z: leader.z, text: `+${fx.amount} gp`, color: '#fbbf24' })
      for (const l of fxLines) pushSystemLog(state, events, l)
    } else if (fx.type === 'end_combat') {
      pendingStartCombat = null
      state.combat.active = false
    } else if (fx.type === 'new_scene') {
      pendingStartCombat = null
    } else {
      for (const l of fxLines) pushSystemLog(state, events, l)
    }
  }

  const travelReply = /transitioning to the new location/i.test(reqMeta.message || '')
  const leaving = travelReply && state.pendingTravel?.fromSceneId === state.scene?.id && !!state.pendingTravel
  let keptNewScene = false
  const filteredEffects = effectsListRaw.filter((fx) => {
    if (fx?.type === 'new_scene') {
      if (leaving && (fx.scene?.id === state.scene?.id || fx.scene?.name?.trim().toLowerCase() === state.scene?.name.trim().toLowerCase())) return false
      if (keptNewScene) return false
      keptNewScene = true
      return true
    }
    return true
  })

  const lastNewSceneIdx = filteredEffects.reduce((acc, fx, i) => (fx?.type === 'new_scene' ? i : acc), -1)
  if (lastNewSceneIdx >= 0) {
    for (const fx of orderEffectsForExecution(filteredEffects.slice(0, lastNewSceneIdx + 1))) applySingle(fx)
    if (cleanNarration.trim()) {
      lockSceneLogChoices(state, state.scene?.id)
      state.log.push(makeLog('dm', cleanNarration, { speaker: 'Dungeon Master', xpApplied: true, ...sceneLogMeta(state) }))
    }
    for (const fx of orderEffectsForExecution(filteredEffects.slice(lastNewSceneIdx + 1))) applySingle(fx)
  } else {
    if (cleanNarration.trim()) {
      lockSceneLogChoices(state, state.scene?.id)
      state.log.push(makeLog('dm', cleanNarration, { speaker: 'Dungeon Master', xpApplied: true, ...sceneLogMeta(state) }))
    }
    for (const fx of orderEffectsForExecution(filteredEffects)) applySingle(fx)
  }

  // A walk through an exit always arrives somewhere. If the DM narrated the journey but sent no new
  // scene, build the destination named on the exit so the party is not left standing where it was.
  const travel = state.pendingTravel
  if (travelReply && travel && state.scene && travel.fromSceneId === state.scene.id && rawState?.scene?.id === state.scene.id && !dmResp.error && !state.combat.active) {
    const requested = (travel.destination || 'The Way Onward').trim()
    const dest = [state.scene.name, state.scene.id].some(n => n.trim().toLowerCase() === requested.toLowerCase())
      ? 'Beyond ' + state.scene.name : requested
    const known = Object.values(state.scenes || {}).find((s) => !s.isCamp && s.id !== state.scene!.id && s.name.toLowerCase().trim() === dest.toLowerCase())
    const partyLevel = Math.max(1, ...party(state).map((p) => p.level || 1))
    const next = known || generateScene(
      defaultSpec(state.scene.theme, dest, cleanNarration.slice(0, 240) || `Beyond ${state.scene.name}.`, 'medium', partyLevel, `${state.scene.id}|${dest}`),
    )
    enterScene(state, next)
  }

  if (state.combat.active && hostiles(state).length === 0) {
    state.combat.active = false
    pushCombatLog(state, events, 'Victory! All hostile creatures have been defeated.')
  }

  if (!state.combat.active && !pendingStartCombat && state.scene && !state.scene.isCamp) {
    const livingEnemies = hostiles(state)
    const heroes = party(state)
    const g = buildGrid(state.scene, { entities: Object.values(state.entities) })
    const lights = computeLightMap(state)
    for (const en of livingEnemies) {
      if (en.hp <= 0) continue
      for (const h of heroes) {
        if (h.hp <= 0) continue
        if (inVision(en, h, hasCondition(h, 'hidden'), lightAt(lights, state.scene, h.x, h.z)) && lineOfSight(g, { x: en.x, z: en.z }, { x: h.x, z: h.z })) {
          events.floatingTexts.push({ x: en.x, z: en.z, text: 'ALERT!', color: '#ef4444' })
          pendingStartCombat = { spotterInfo: { enemyName: en.name, heroName: h.name } }
          break
        }
      }
      if (pendingStartCombat) break
    }
  }

  if (!dmResp.error) {
    state.pendingWorldEvents = []
  }

  tagLogsWithCurrentScene(state)
  updateZoneSummary(state, state.scene)

  if (pendingStartCombat) {
    startCombat(state, events, undefined, undefined, pendingStartCombat.spotterInfo, {
      allowProvocationFallback: Boolean(pendingStartCombat.fromDm),
    })
  }

  // The DM moved the party but said nothing: describe the arrival rather than leave the player in silence.
  let arrivalNote = ''
  if (!cleanNarration.trim() && !dmResp.error && state.scene && state.scene.id !== rawState?.scene?.id) {
    arrivalNote = buildZoneArrivalMessage(state, state.scene, { mode: 'travel' })
    state.log.push(makeLog('dm', arrivalNote, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
  }
  if (partyFallen(state)) return gameOver(state)
  if (state.scene?.id !== rawState?.scene?.id && !state.combat.active) addBanter(state, events, 'scene_enter')
  ensurePersonalQuests(state)
  const levelUpReadyIds = party(state).filter((m) => canEntityLevelUp(m)).map((m) => m.id)

  return {
    ok: !dmResp.error,
    state,
    narration: cleanNarration || arrivalNote || (dmResp.error ? `AI DM Notice: ${dmResp.error}` : ''),
    systemMessages: events.systemMessages,
    combatLines: events.combatLines,
    choices: extractChoicesFromNarration(cleanNarration || arrivalNote),
    rolls: events.rolls,
    floatingTexts: events.floatingTexts,
    actionAnims: events.actionAnims,
    sfxCues: events.sfxCues,
    selectedEntityId: events.selectedEntityId,
    combatAlert: events.combatAlert,
    xpGained: events.xpGained > 0 ? events.xpGained : undefined,
    levelUpReadyIds,
    error: dmResp.error,
  }
}

export interface GameActionPayload {
  action: string
  state?: GameState
  actorId?: string
  targetId?: string
  targetX?: number
  targetZ?: number
  abilityId?: string
  itemName?: string
  npcId?: string
  interactableId?: string
  interactMode?: 'lockpick' | 'force' | 'disarm' | 'loot' | 'fire_ballista' | 'inspect' | 'speak_with_dead'
  skill?: string
  actionTemplate?: string
  destination?: 'camp' | 'previous_scene'
  rollModifier?: number
  rollDc?: number
  rollLabel?: string
  rollKind?: string
  choices?: any
  slot?: string
  memberId?: string
  campId?: string
  sceneId?: string
  exitId?: string
  label?: string
  leadsTo?: string
  group?: string
}

function returnPartyFromCamp(state: GameState, events: EventSink): string {
  const targetScene =
    (state.preCampSceneId && state.scenes?.[state.preCampSceneId]) ||
    Object.values(state.scenes || {}).find((s) => !s.isCamp)
  if (!targetScene) {
    pushSystemLog(state, events, 'No previous realm recorded to return to.')
    return ''
  }
  enterScene(state, targetScene)
  if (state.preCampPositions) {
    for (const [pid, pos] of Object.entries(state.preCampPositions)) {
      if (state.entities[pid] && pos) {
        state.entities[pid].x = pos.x
        state.entities[pid].z = pos.z
      }
    }
    // The area's creatures are back at their posts; a hero whose old spot is taken steps beside it.
    for (const pid of Object.keys(state.preCampPositions)) if (state.entities[pid]) standClear(state, state.entities[pid])
  }
  delete state.preCampSceneId
  delete state.preCampPositions
  addSfx(events, 'SFX_SpellCast')
  const narration = buildZoneArrivalMessage(state, targetScene, { mode: 'leave_camp' })
  state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
  return narration
}

/** Classes that can cast Speak with Dead on a body. */
const SPEAK_WITH_DEAD_CLASSES = ['warden', 'arcanist', 'warlock']

export function executeGameAction(payload: GameActionPayload): GameEngineResponse {
  const state = clone(payload.state && payload.state.scene ? payload.state : createStarterGameState())
  const events = makeEventSink()
  const action = (payload.action || '').toLowerCase().trim()
  if (partyFallen(state)) return gameOver(state)
  // As in the original, a companion that somehow joined twice is folded back into one.
  removeDuplicateCompanyMembers(state)
  let narration = ''
  let needsDmFollowUp = false
  let dmFollowUpPrompt = ''
  let fleeAssessment: FleeAssessmentPayload | undefined
  let levelUpOptions: LevelUpOptionsPayload | undefined
  let shop: Record<string, unknown> | undefined

  if (action === 'skill_check' && !spendNarrativeAction(state, payload.actorId)) {
    pushSystemLog(state, events, 'Select a conscious hero with an available action this turn.')
  } else if (action === 'move') {
    const actor = currentActor(state, payload.actorId)
    if (!actor || actor.faction !== 'party' || actor.hp <= 0) {
      pushSystemLog(state, events, 'No conscious party champion selected to move.')
    } else if (payload.targetX !== undefined && payload.targetZ !== undefined && frightenedBlocksMove(state, actor, { x: payload.targetX, z: payload.targetZ })) {
      pushSystemLog(state, events, `${actor.name} is too frightened of ${state.entities[actor.conditions.find((c) => c.id === 'frightened')?.sourceId || '']?.name ?? 'the terror'} to move any closer.`)
    } else if (payload.targetX !== undefined && payload.targetZ !== undefined) {
      const moveRes = moveActorWithPath(state, actor, { x: payload.targetX, z: payload.targetZ }, events)
      if (moveRes.spotterInfo && !state.combat.active) {
        startCombat(state, events, undefined, undefined, moveRes.spotterInfo)
      }
      // Out of combat there are no turns, so each walk order counts as one: a bear trap's Pinned, a burn or a
      // daze wears off instead of lasting until the next fight. Sneaking (Hidden) is left alone.
      if (!state.combat.active) {
        for (const p of party(state)) {
          p.conditions = (p.conditions || []).map((c) => ({ ...c, turns: c.turns > 0 && c.id !== 'hidden' ? c.turns - 1 : c.turns })).filter((c) => c.turns !== 0)
        }
      }
    }
  } else if (action === 'ability' || action === 'attack') {
    executeAbilityAction(state, payload.actorId, payload.abilityId || 'basic_attack', payload.targetId, payload.targetX, payload.targetZ, events, payload.itemName)
  } else if (action === 'end_turn') {
    if (state.combat.active) {
      const actor = currentActor(state, payload.actorId)
      if (actor) {
        const res = ensureCombatantResource(state, actor)
        res.turnEnded = true
        res.movementLeft = 0
        if (actor.faction === 'party') legendaryActions(state, events)
      }
      const block = getActiveSharedBlock(state)
      const remaining = block.filter((id) => !state.combat.combatantResources?.[id]?.turnEnded && (state.entities[id]?.hp ?? 0) > 0)
      if (remaining.length > 0) {
        const nextId = remaining[0]
        events.selectedEntityId = nextId
        syncTopLevelCombatResources(state, nextId)
        state.combat.turnIndex = state.combat.order.indexOf(nextId)
        pushCombatLog(state, events, `Switching control to ${state.entities[nextId]?.name}.`)
      } else {
        const lastBlockIdx = block.reduce((acc, id) => Math.max(acc, state.combat.order.indexOf(id)), state.combat.turnIndex)
        const nextIdx = (lastBlockIdx + 1) % Math.max(1, state.combat.order.length)
        const nextRound = state.combat.round + (lastBlockIdx + 1 >= state.combat.order.length ? 1 : 0)
        activateTurnLoop(state, nextIdx, nextRound, events)
      }
    }
  } else if (action === 'toggle_reaction') {
    // BG3-style reaction switches: a hero can stop Shield, Counterspell, opportunity attacks and the like
    // from firing on their own (to save a spell slot, or to let a fleeing foe go).
    const hero = state.entities[payload.actorId || state.leaderId || '']
    const id = payload.abilityId || ''
    if (hero && hero.faction === 'party' && TOGGLEABLE_REACTIONS[id]) {
      const off = new Set(hero.reactionsOff || [])
      if (off.has(id)) off.delete(id)
      else off.add(id)
      hero.reactionsOff = [...off]
      pushSystemLog(state, events, `${hero.name}: ${TOGGLEABLE_REACTIONS[id]} reaction ${off.has(id) ? 'off' : 'on'}.`)
    }
  } else if (action === 'toggle_turn_based') {
    if (state.combat.active) {
      if (hostiles(state).length > 0 && !isCombatStalemate(state)) {
        pushSystemLog(state, events, 'Cannot exit Turn-Based Mode while hostile enemies remain!')
      } else {
        state.combat.active = false
        pushSystemLog(state, events, 'Exited Turn-Based Mode. Returning to Free Exploration.')
      }
    } else {
      startCombat(state, events)
    }
  } else if (action === 'short_rest') {
    if (state.combat.active) {
      pushSystemLog(state, events, 'Cannot take a Short Rest while in active combat!')
    } else {
      const res = performShortRest(state)
      if (!res.success) {
        pushSystemLog(state, events, res.message)
      } else {
        addSfx(events, 'SFX_RestCampfire')
        for (const [mid, amt] of Object.entries(res.healed)) {
          const ent = state.entities[mid]
          if (ent && amt > 0) events.floatingTexts.push({ x: ent.x, z: ent.z, text: `+${amt} HP (Rest)`, color: '#38bdf8' })
        }
        advanceClock(state, 1)
        pushSystemLog(state, events, res.message || 'The party finishes a Short Rest, recovering health and abilities.')
      }
    }
  } else if (action === 'long_rest') {
    if (state.combat.active) {
      pushSystemLog(state, events, 'Cannot take a Long Rest while in active combat!')
    } else if (!state.scene?.isCamp) {
      pushSystemLog(state, events, 'A full Long Rest requires the safety of Camp Sanctuary. Enter Camp first!')
    } else {
      const res = performLongRest(state)
      if (!res.success) {
        pushSystemLog(state, events, res.message)
      } else {
        addSfx(events, 'SFX_RestCampfire')
        sleepUntilMorning(state)
        for (const pid of state.partyIds) {
          const ent = state.entities[pid]
          if (ent) events.floatingTexts.push({ x: ent.x, z: ent.z, text: res.partial ? `+${res.healed[pid] || 0} HP (hungry)` : 'FULL HP RESTORED', color: res.partial ? '#f59e0b' : '#c084fc' })
        }
        narration = res.partial
          ? 'The fire burns low and bellies stay empty. A hungry night: half your wounds mend, but the deeper powers stay spent until you can eat properly.'
          : 'Long Rest (8 Hours) complete. All Hit Points, spell slots, and tactical abilities are fully replenished!'
        state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
        // BG3 camp nights: a companion with something new to say seeks the party out by the fire.
        const talk = res.partial ? null : pickCampfireTalk(state)
        if (talk) {
          pushSystemLog(state, events, talk.line)
          needsDmFollowUp = true
          dmFollowUpPrompt = talk.prompt
        }
      }
    }
  } else if (action === 'enter_camp') {
    if (state.combat.active) {
      pushSystemLog(state, events, 'Use Flee to Camp to retreat from active combat.')
    } else if (!state.scene?.isCamp) {
      const prevSceneName = state.scene?.name || 'the dungeon'
      const originTheme = (state.scene?.theme || 'forest') as any
      state.preCampSceneId = state.scene?.id
      const prePos: Record<string, { x: number; z: number }> = {}
      for (const pid of state.partyIds) {
        const ent = state.entities[pid]
        if (ent) prePos[pid] = { x: ent.x, z: ent.z }
      }
      state.preCampPositions = prePos
      const campScene = buildCampBlueprint(originTheme)
      enterScene(state, campScene)
      addSfx(events, 'SFX_RestCampfire')
      const hearth = campScene.interactables?.find((i) => i.id === 'camp_campfire')?.name || 'the central hearth'
      narration = buildZoneArrivalMessage(state, campScene, { mode: 'camp', fromSceneName: prevSceneName, hearthLabel: hearth })
      state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
    }
  } else if (action === 'leave_camp') {
    if (state.scene?.isCamp) {
      narration = returnPartyFromCamp(state, events)
    }
  } else if (action === 'return_to_zone') {
    const target = payload.sceneId ? state.scenes?.[payload.sceneId] : undefined
    if (state.combat.active || state.scene?.isCamp) {
      pushSystemLog(state, events, 'Finish combat or leave camp before travelling.')
    } else if (!target || target.id !== payload.sceneId || target.isCamp || target.id === state.scene?.id ||
      !state.visited.some(name => name.trim().toLowerCase() === target.name.trim().toLowerCase())) {
      pushSystemLog(state, events, 'Choose a previously explored destination.')
    } else {
      enterScene(state, target)
      addSfx(events, 'SFX_SpellCast')
      narration = buildZoneArrivalMessage(state, target, { mode: 'travel' })
      state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
    }
  } else if (action === 'travel_exit') {
    const actor = currentActor(state, payload.actorId) || state.entities[state.leaderId]
    const exits = state.scene?.exits || []
    const matchedExit =
      (payload.exitId && exits.find((e) => e.id === payload.exitId)) ||
      (payload.targetX !== undefined && payload.targetZ !== undefined
        ? exits.find((e) => e.x === payload.targetX && e.z === payload.targetZ)
        : undefined) ||
      (payload.label
        ? exits.find((e) => e.label.toLowerCase() === payload.label!.toLowerCase())
        : undefined)
    const exitLabel = matchedExit?.label || payload.label || 'Passage'
    const requested = (matchedExit?.leadsTo || payload.leadsTo || '').trim()
    const leadsToRaw = [state.scene?.id, state.scene?.name].some(n => n?.trim().toLowerCase() === requested.toLowerCase()) ? '' : requested

    if (!matchedExit || !actor || actor.hp <= 0 || actor.faction !== 'party') {
      pushSystemLog(state, events, 'Select a conscious hero and a valid exit.')
    } else if (state.combat.active) {
      pushSystemLog(state, events, 'Finish combat or flee before using an exit.')
    } else if (matchedExit.locked) {
      pushSystemLog(state, events, matchedExit.lockReason || 'The passage is sealed.')
    } else if (!party(state).some((p) => p.hp > 0 && Math.max(Math.abs(p.x - matchedExit.x), Math.abs(p.z - matchedExit.z)) <= 1)) {
      // The party travels together, so anyone standing at the exit will do.
      pushSystemLog(state, events, 'Move next to the exit before travelling.')
    } else if (state.scene?.isCamp) {
      narration = returnPartyFromCamp(state, events)
    } else {
      // Remember which exit was used so the destination gets a linked way back at the matching edge.
      const kind = matchedExit.kind || inferExitKind(matchedExit.label, matchedExit.leadsTo, state.scene?.theme)
      if (state.scene) {
        state.pendingTravel = {
          fromSceneId: state.scene.id,
          fromSceneName: state.scene.name,
          exitId: matchedExit.id,
          side: exitSideOf(matchedExit, state.scene.width, state.scene.depth),
          kind,
          destination: leadsToRaw && !isPlaceholderSceneName(leadsToRaw) ? leadsToRaw : exitLabel,
        }
      }
      const normLeadsTo = leadsToRaw.toLowerCase()
      const isBackPlaceholder = /^(?:back\s+the\s+way\s+the\s+party\s+came|the\s+way\s+you\s+came|previous_location)$/i.test(leadsToRaw)
      const linked = matchedExit.linkedSceneId ? state.scenes?.[matchedExit.linkedSceneId] : undefined
      const retained = linked && !linked.isCamp && linked.id !== state.scene?.id
        ? linked
        : isBackPlaceholder
          ? Object.values(state.scenes || {}).find((s) => !s.isCamp && s.id !== state.scene?.id)
          : leadsToRaw && !isPlaceholderSceneName(leadsToRaw)
        ? state.scenes?.[leadsToRaw] ||
          state.scenes?.[normLeadsTo] ||
          Object.values(state.scenes || {}).find(
            (s) => !s.isCamp && (s.id.toLowerCase() === normLeadsTo || s.name.toLowerCase().trim() === normLeadsTo)
          )
        : undefined
      if (retained && retained.id !== state.scene?.id && !retained.isCamp) {
        enterScene(state, retained)
        addSfx(events, 'SFX_SpellCast')
        narration = buildZoneArrivalMessage(state, retained, { mode: 'travel' })
        state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
      } else {
        addSfx(events, 'SFX_SpellCast')
        const destDisplay = leadsToRaw && !isPlaceholderSceneName(leadsToRaw) ? leadsToRaw : 'somewhere new'
        const how =
          kind === 'door' ? 'through the door' : kind === 'stairs' ? 'down/up the stairs' : kind === 'portal' ? 'through the portal' : 'along the path'
        needsDmFollowUp = true
        dmFollowUpPrompt = `${actor?.name || 'The party'} leads the party ${how} '${exitLabel}' toward ${destDisplay}, transitioning to the new location. The new area should connect believably to this ${kind} (a way back to ${state.scene?.name || 'the previous area'} will appear where they arrive).`
      }
    }
  } else if (action === 'flee') {
    const actor = currentActor(state, payload.actorId)
    if (state.combat.active && actor) {
      const assessment = assessCombatEscape(state, actor.id)
      if (!assessment.canFlee) {
        pushSystemLog(state, events, assessment.reason || 'Cannot flee right now.')
      } else {
        const attempt = attemptCombatEscape(state, actor.id, { scene: state.scene || undefined })
        if (attempt.roll) events.rolls.push(attempt.roll)
        for (const l of attempt.opportunity.lines) pushCombatLog(state, events, l)
        if (attempt.escaped) {
          state.combat.active = false
          const originTheme = (state.scene?.theme || 'forest') as any
          if (payload.destination === 'camp' || !payload.destination) {
            state.preCampSceneId = state.scene?.id
            const campScene = buildCampBlueprint(originTheme)
            enterScene(state, campScene)
            narration = `Tactical Retreat! ${actor.name} disengages and leads the party back to the safety of Camp Sanctuary.`
            state.log.push(makeLog('dm', narration, { speaker: 'Dungeon Master', ...sceneLogMeta(state) }))
          }
          addSfx(events, 'SFX_RestCampfire')
        } else {
          pushCombatLog(state, events, attempt.reason || `${actor.name} failed to break away cleanly! Combat continues.`)
          addSfx(events, 'SFX_DiceFail')
        }
      }
    }
  } else if (action === 'use_item' && payload.itemName) {
    // In a fight, drinking a potion takes a bonus action and reading a scroll an action, on your own turn.
    const pick = state.inventory.find((i) => i.name.toLowerCase() === payload.itemName!.toLowerCase())
    const use = pick ? itemUse(pick) : undefined
    const user = payload.actorId ? state.entities[payload.actorId] : undefined
    const costly = state.combat.active && use && use.cost !== 'none' && use.kind !== 'throw'
    // Drinking your own potion is a bonus action; pouring one into an ally's mouth takes your action, as in 5e.
    if (costly && user && payload.targetId && payload.targetId !== user.id && use!.cost === 'bonus') use!.cost = 'action'
    let blocked = ''
    if (costly && user) {
      const cres = ensureCombatantResource(state, user)
      if (!isEntityInActiveBlock(state, user.id)) blocked = `Wait for ${user.name}'s turn to use ${pick!.name}.`
      else if (use!.cost === 'bonus' && !cres.bonusAvailable) blocked = `${user.name} has already used their bonus action this turn.`
      else if (use!.cost === 'action' && !cres.actionAvailable) blocked = `${user.name} has already used their action this turn.`
    }
    const res = blocked ? { success: false, message: blocked } as ReturnType<typeof useInventoryItem> : useInventoryItem(state, payload.itemName, payload.targetId, payload.actorId)
    if (res.success && costly && user) {
      const cres = ensureCombatantResource(state, user)
      if (use!.cost === 'bonus') cres.bonusAvailable = false
      else cres.actionAvailable = false
      syncTopLevelCombatResources(state, user.id)
    }
    if (!res.success) {
      pushSystemLog(state, events, res.message)
    } else {
      addSfx(events, 'SFX_HealChime')
      if (res.target && res.amount && res.amount > 0) {
        events.floatingTexts.push({ x: res.target.x, z: res.target.z, text: `+${res.amount} HP`, color: '#2ecc71' })
      }
      pushSystemLog(state, events, res.message)
    }
  } else if (action === 'assess_flee') {
    const actor = currentActor(state, payload.actorId) || state.entities[state.leaderId]
    if (actor) {
      const a = assessCombatEscape(state, actor.id)
      fleeAssessment = {
        canFlee: a.canFlee,
        isActorsTurn: a.isActorsTurn,
        hasAction: a.hasAction,
        isDisengaged: a.isDisengaged,
        standingOnExit: a.standingOnExit,
        adjacentFoeCount: a.adjacentFoes.length,
        livingFoeCount: a.livingFoes.length,
        escapeDc: a.escapeDc,
        hasAdvantage: a.escapeAdvantage === 'advantage',
        dcBreakdown: a.dcBreakdown,
        previousSceneName: a.previousSceneName,
        reason: a.reason,
      }
    }
  } else if (action === 'reroll_inspiration') {
    const actor = currentActor(state, payload.actorId) || state.entities[state.leaderId]
    const curInsp = state.inspiration ?? 1
    if (curInsp <= 0 || !actor) {
      pushSystemLog(state, events, 'No Heroic Inspiration remaining to reroll.')
    } else {
      state.inspiration = Math.max(0, curInsp - 1)
      const mod = Number(payload.rollModifier ?? 0)
      const dc = Number(payload.rollDc ?? 12)
      const d1 = Math.floor(Math.random() * 20) + 1
      const d2 = Math.floor(Math.random() * 20) + 1
      const bestDie = Math.max(d1, d2)
      const total = bestDie + mod
      const crit = bestDie === 20
      const success = crit || (bestDie !== 1 && (dc > 0 ? total >= dc : true))
      const baseLabel = (payload.rollLabel || 'Inspired Check').replace(/\s*\[Inspired\]/g, '')
      const label = `${baseLabel} [Inspired]`
      const rerolled: RollRecord = {
        kind: (payload.rollKind as any) || 'check',
        label,
        actorName: actor.name,
        dice: [bestDie],
        sides: 20,
        modifier: mod,
        total,
        dc: dc > 0 ? dc : undefined,
        success,
        critical: crit,
      }
      events.rolls.push(rerolled)
      needsDmFollowUp = true
      dmFollowUpPrompt = [actor.name, 'spent Heroic Inspiration. Use this final result for', label,
        'instead of the previous roll:', total, 'vs DC', dc, success ? 'SUCCESS.' : 'FAILURE.',
        'Narrate the outcome once.'].join(' ')
      const modStr = mod >= 0 ? `+ ${mod}` : `- ${Math.abs(mod)}`
      const msg = `${actor.name} spent Heroic Inspiration (${d1}, ${d2} -> kept ${bestDie}) ${modStr} = ${total}${dc > 0 ? ` vs DC ${dc}` : ''} (${success ? 'Success' : 'Failure'})`
      state.log.push(makeLog('roll', msg, { speaker: actor.name, roll: rerolled, ...sceneLogMeta(state) }))
      events.systemMessages.push(msg)
      events.floatingTexts.push({ x: actor.x, z: actor.z, text: success ? 'INSPIRED!' : 'REROLLED', color: '#fbbf24' })
      if (crit) {
        state.inspiration = Math.min(4, (state.inspiration ?? 0) + 1)
      }
      addSfx(events, success ? 'SFX_DiceSuccess' : 'SFX_DiceFail')
    }
  } else if (action === 'interact' && payload.interactableId && state.scene) {
    const actor = currentActor(state, payload.actorId) || state.entities[state.leaderId]
    const it = state.scene.interactables.find((i) => i.id === payload.interactableId)
    // A plain click on a locked chest picks the lock if the party has lockpicks, else forces it.
    const mode = payload.interactMode || (it?.type === 'chest' && it.state === 'locked' ? (hasLockpicks(state) ? 'lockpick' : 'force') : undefined)
    if (!actor || !it) {
      pushSystemLog(state, events, 'Target object is no longer reachable.')
    } else if (mode === 'speak_with_dead') {
      // BG3-style Speak with Dead: a Warden, Arcanist or Warlock lends a body its voice for a few questions.
      const caster = SPEAK_WITH_DEAD_CLASSES.includes(String(actor.archetype)) ? actor
        : party(state).find((p) => p.hp > 0 && SPEAK_WITH_DEAD_CLASSES.includes(String(p.archetype)))
      if (it.type !== 'corpse') {
        pushSystemLog(state, events, 'Only the dead can be spoken with.')
      } else if (!caster) {
        pushSystemLog(state, events, 'Nobody in the party knows Speak with Dead (a Warden, Arcanist or Warlock does).')
      } else if (it.spokenWith) {
        pushSystemLog(state, events, `${it.name} has already answered. The dead speak only once.`)
      } else {
        it.spokenWith = true
        events.actionAnims.push({ entityId: caster.id, actionType: 'cast', targetX: it.x, targetZ: it.z })
        events.floatingTexts.push({ x: it.x, z: it.z, text: 'SPEAK WITH DEAD', color: '#a5b4fc' })
        addSfx(events, 'SFX_SpellCast')
        pushSystemLog(state, events, `🕯️ ${caster.name} casts Speak with Dead on ${it.name}. The jaw stirs.`)
        needsDmFollowUp = true
        dmFollowUpPrompt = `SPEAK WITH DEAD: ${caster.name} casts Speak with Dead on the body of ${it.name} (${it.description || 'a corpse'}). Start a conversation in which the corpse itself is the speaker: answer in its own dry, halting voice, in first person, knowing only what it knew in life (how it died here, who it saw, what it carried or feared). It can answer at most five questions, then falls silent for good. Offer 2-3 questions the party might ask as choices.`
      }
    } else if (mode === 'fire_ballista' || it.type === 'siege_ballista') {
      const foes = hostiles(state).filter((e) => e.hp > 0)
      foes.sort((a, b) => chebyshev(a, it) - chebyshev(b, it))
      const bTarget = foes[0]
      if (!bTarget) {
        pushSystemLog(state, events, 'No hostile target within the siege ballista arc.')
      } else {
        const bRes = fireSiegeBallista(state.scene, actor, it.id, bTarget)
        if (bRes.roll) events.rolls.push(bRes.roll)
        events.actionAnims.push({ entityId: actor.id, actionType: 'attack', targetX: bTarget.x, targetZ: bTarget.z })
        if (bRes.hit && bRes.damage > 0) {
          applyEffect(state, { type: 'damage', targetId: bTarget.id, amount: bRes.damage, damageType: 'piercing' })
          events.floatingTexts.push({ x: bTarget.x, z: bTarget.z, text: `-${bRes.damage} BALLISTA`, color: '#f97316' })
          addSfx(events, 'SFX_HitImpact')
          processSlainEnemies(state, actor, [bTarget], events)
        } else {
          events.floatingTexts.push({ x: bTarget.x, z: bTarget.z, text: 'MISS!', color: '#94a3b8' })
          addSfx(events, 'SFX_DiceFail')
        }
        pushCombatLog(state, events, bRes.message, bRes.roll)
      }
    } else if ((mode === 'lockpick' || mode === 'force') && it.type === 'chest' && it.state === 'locked' && mode === 'lockpick' && !hasLockpicks(state)) {
      pushSystemLog(state, events, `Nobody has lockpicks. Buy a set from a curio dealer, or force ${it.name} open with brute strength.`)
    } else if ((mode === 'lockpick' || mode === 'force') && it.type === 'chest' && it.state === 'locked') {
      // Picking is quiet and nimble (Agility DC 13; a failure may snap a pick). Forcing is loud (Might DC 15).
      const forcing = mode === 'force'
      const roll = forcing ? rollCheck(actor, 'might', 15, 'Force open (Athletics)') : rollCheck(actor, 'agility', 13, 'Lockpick (Sleight of Hand)')
      events.rolls.push(roll)
      if (forcing) {
        events.actionAnims.push({ entityId: actor.id, actionType: 'attack', targetX: it.x, targetZ: it.z })
        addSfx(events, 'SFX_HitImpact')
        const listeners = hostiles(state).filter((e) => e.hp > 0 && chebyshev(e, it) <= 8)
        if (listeners.length && !state.combat.active) {
          pushCombatLog(state, events, `The crash of splintering wood echoes. ${listeners[0].name} heard it!`)
          for (const l of listeners) events.floatingTexts.push({ x: l.x, z: l.z, text: 'HEARD!', color: '#ef4444' })
          startCombat(state, events, undefined, undefined, { enemyName: listeners[0].name, heroName: actor.name })
        }
      } else if (!roll.success && Math.random() < 0.5) {
        const pick = state.inventory.find((i) => /lockpick|thieves.? tools/i.test(i.name))
        if (pick) {
          applyEffect(state, { type: 'remove_item', itemName: pick.name, quantity: 1 })
          pushSystemLog(state, events, `A pick snaps in the lock.${hasLockpicks(state) ? '' : ' That was the last one.'}`)
        }
      }
      if (roll.success) {
        it.state = 'open'
        addSfx(events, 'SFX_DiceSuccess')
        const partyLvl = Math.max(1, ...party(state).map((p) => p.level || 1))
        const gold = it.lootGold ?? Math.floor(12 + Math.random() * (partyLvl * 12))
        if (gold > 0) {
          applyEffect(state, { type: 'give_gold', amount: gold, reason: `Lockpicked ${it.name}` })
          events.floatingTexts.push({ x: it.x, z: it.z, text: `+${gold} gp`, color: '#fbbf24' })
        }
        const loot = it.loot?.length ? it.loot : withProvisions([rollProceduralLoot(partyLvl, false)])
        for (const item of loot) {
          applyEffect(state, { type: 'give_item', item })
          events.floatingTexts.push({ x: it.x, z: it.z, text: item.name, color: '#fbbf24' })
        }
        pushSystemLog(state, events, `${actor.name} ${forcing ? 'smashes open' : 'picks the lock on'} ${it.name} (Rolled ${roll.total} vs DC ${forcing ? 15 : 13}) and recovers ${gold} gp + ${loot.map((l) => l.name).join(', ')}!`)
      } else {
        addSfx(events, 'SFX_DiceFail')
        events.floatingTexts.push({ x: it.x, z: it.z, text: 'LOCKED!', color: '#ef4444' })
        pushSystemLog(state, events, `${actor.name} fails to ${forcing ? 'force' : 'pick the lock on'} ${it.name} (Rolled ${roll.total} vs DC ${forcing ? 15 : 13}).`)
      }
    } else if (mode === 'disarm' || (it.trapDC && !it.triggered && it.state !== 'used')) {
      const disarmRes = disarmTrap(state.scene, actor, it.id)
      if (disarmRes.roll) events.rolls.push(disarmRes.roll)
      if (disarmRes.damageTaken > 0) {
        applyEffect(state, { type: 'damage', targetId: actor.id, amount: disarmRes.damageTaken, damageType: 'piercing' })
        events.floatingTexts.push({ x: it.x, z: it.z, text: `-${disarmRes.damageTaken}`, color: '#ef4444' })
      }
      pushCombatLog(state, events, disarmRes.message, disarmRes.roll)
    } else if ((mode === 'loot' || !mode) && it.type === 'chest' && it.state !== 'open' && it.state !== 'used' && it.state !== 'locked') {
      it.state = 'open'
      addSfx(events, 'SFX_UiClick')
      const partyLvl = Math.max(1, ...party(state).map((p) => p.level || 1))
      const gold = it.lootGold ?? Math.floor(8 + Math.random() * (partyLvl * 10))
      if (gold > 0) {
        applyEffect(state, { type: 'give_gold', amount: gold, reason: `Opened ${it.name}` })
        events.floatingTexts.push({ x: it.x, z: it.z, text: `+${gold} gp`, color: '#fbbf24' })
      }
      const loot = it.loot?.length ? it.loot : withProvisions([rollProceduralLoot(partyLvl, false)])
      for (const item of loot) {
        applyEffect(state, { type: 'give_item', item })
        events.floatingTexts.push({ x: it.x, z: it.z, text: item.name, color: '#fbbf24' })
      }
      pushSystemLog(state, events, `${actor.name} opens ${it.name} and recovers ${gold} gp + ${loot.map((l) => l.name).join(', ')}!`)
    } else if (it.type === 'corpse' && it.state !== 'used') {
      // Search the body (BG3-style): a few coins and whatever they carried, once. The DM describes it.
      it.state = 'used'
      events.actionAnims.push({ entityId: actor.id, actionType: 'interact', targetX: it.x, targetZ: it.z })
      addSfx(events, 'SFX_UiClick')
      const partyLvl = Math.max(1, ...party(state).map((p) => p.level || 1))
      const gold = it.lootGold ?? Math.floor(2 + Math.random() * (partyLvl * 4))
      if (gold > 0) {
        applyEffect(state, { type: 'give_gold', amount: gold, reason: `Searched ${it.name}` })
        events.floatingTexts.push({ x: it.x, z: it.z, text: `+${gold} gp`, color: '#fbbf24' })
      }
      const loot = it.loot?.length ? it.loot : Math.random() < 0.5 ? [rollProceduralLoot(partyLvl, false)] : []
      for (const item of loot) {
        applyEffect(state, { type: 'give_item', item })
        events.floatingTexts.push({ x: it.x, z: it.z, text: item.name, color: '#fbbf24' })
      }
      pushSystemLog(state, events, `${actor.name} searches ${it.name}: ${gold} gp${loot.length ? ' and ' + loot.map((l) => l.name).join(', ') : ''}.`)
      needsDmFollowUp = true
      dmFollowUpPrompt = `${actor.name} searches the body of ${it.name || 'the fallen'} (${it.description || 'a corpse'}) and finds ${gold} gp${loot.length ? ', ' + loot.map((l) => l.name).join(', ') : ''}. Describe in a sentence or two what else the body tells them: a wound, a note, a clue about what happened here.`
    } else {
      const puzRes = interactPuzzleNode(state.scene, state.entities, actor, it.id, state.inventory)
      if (puzRes.handled) {
        events.actionAnims.push({ entityId: actor.id, actionType: 'interact', targetX: it.x, targetZ: it.z })
        addSfx(events, 'SFX_UiClick')
        pushSystemLog(state, events, puzRes.message)
        if (puzRes.evaluation && (puzRes.evaluation.changed || puzRes.evaluation.solvedIds.length > 0)) {
          const rewardLines: string[] = []
          applyPuzzleEvalRewards(state, puzRes.evaluation, rewardLines)
          for (const l of rewardLines) pushSystemLog(state, events, l)
        }
      } else {
        needsDmFollowUp = true
        dmFollowUpPrompt = `${actor.name} inspects and interacts with ${it.name || it.type} at (${it.x}, ${it.z}).`
      }
    }
  } else if (action === 'skill_check') {
    const actor = currentActor(state, payload.actorId) || state.entities[state.leaderId]
    if (actor) {
      const skillMap: Record<string, Attribute> = {
        athletics: 'might', might: 'might',
        acrobatics: 'agility', stealth: 'agility', sleight_of_hand: 'agility', agility: 'agility',
        resilience: 'resilience',
        arcana: 'intellect', history: 'intellect', investigation: 'intellect', religion: 'intellect', intellect: 'intellect',
        nature: 'awareness', perception: 'awareness', insight: 'awareness', medicine: 'awareness', survival: 'awareness', awareness: 'awareness',
        persuasion: 'presence', deception: 'presence', intimidation: 'presence', performance: 'presence', presence: 'presence',
      }
      const key = (payload.skill || 'perception').toLowerCase().replace(/\s+/g, '_')
      const attr: Attribute = skillMap[key] || 'awareness'
      const lastDm = [...state.log].reverse().find((l) => l.kind === 'dm')?.text || ''
      const dcMatch = lastDm.match(/\bDC\s*(\d{1,2})\b/i)
      const dc = payload.rollDc ?? (dcMatch ? parseInt(dcMatch[1], 10) : 12)
      const label = payload.rollLabel || `${(payload.skill || attr).replace(/_/g, ' ')} Check`
      rememberAction(state, payload.actionTemplate, actor.id)
      const roll = rollCheck(actor, attr, dc, label)
      events.rolls.push(roll)
      const modStr = roll.modifier >= 0 ? `+ ${roll.modifier}` : `- ${Math.abs(roll.modifier)}`
      const logLine = `${actor.name} rolled ${label}: ${roll.dice[0] ?? roll.total} ${modStr} = ${roll.total} vs DC ${roll.dc} (${roll.success ? 'Success' : 'Failure'})`
      state.log.push(makeLog('roll', logLine, { speaker: actor.name, roll, ...sceneLogMeta(state) }))
      events.systemMessages.push(logLine)
      if (roll.critical) {
        state.inspiration = Math.min(4, (state.inspiration ?? 1) + 1)
      }
      addSfx(events, roll.success ? 'SFX_DiceSuccess' : 'SFX_DiceFail')
      needsDmFollowUp = true
      dmFollowUpPrompt = `[Action: Context: "${payload.actionTemplate || label}". ${actor.name} rolled ${roll.total} on ${label} (d20: ${roll.dice[0] ?? roll.total} ${signed(roll.modifier)}, DC ${roll.dc} -> ${roll.success ? 'SUCCESS' : 'FAILURE'}). Narrate the outcome${roll.success ? ' and award_xp if earned' : ''}.]`
    }
  } else if (action === 'pickpocket' && payload.npcId) {
    pickpocket(state, payload.actorId, payload.npcId, events)
  } else if ((action === 'get_shop' || action === 'buy' || action === 'sell') && payload.npcId) {
    const npc = state.entities[payload.npcId]
    if (!isMerchant(npc)) {
      pushSystemLog(state, events, `${npc?.name || 'They'} ${npc ? 'is' : 'are'} not trading.`)
    } else {
      if (action !== 'get_shop' && payload.itemName) {
        const res = action === 'buy' ? buyFromMerchant(state, npc.id, payload.itemName) : sellToMerchant(state, npc.id, payload.itemName)
        addSfx(events, res.ok ? 'SFX_UiClick' : 'SFX_DiceFail')
        pushSystemLog(state, events, res.message)
      }
      annotateGear(state)
      for (const m of Object.values(state.entities)) { syncWeaponAction(m); ensureCommonTactics(m) }
      ensureFacings(state)
      const stock = ensureShopStock(state, npc)
      shop = {
        npcId: npc.id,
        npcName: npc.name,
        kind: merchantKind(npc),
        gold: state.gold ?? 0,
        stock: stock.map((it) => ({ ...it, price: buyPriceFor(state, npc, it) })),
        sellPrices: Object.fromEntries(state.inventory.map((it) => [it.name, isSellable(it) ? sellPriceFor(state, npc, it) : 0])),
        haggle: (() => { const h = haggleRate(state, npc); return h.rate === 0 ? '' : `${h.face}'s ${h.rate > 0 ? 'charm' : 'manner'}: prices ${Math.round(Math.abs(h.rate) * 100)}% ${h.rate > 0 ? 'better' : 'worse'}` })(),
      }
    }
  } else if (action === 'set_karmic_dice') {
    state.karmicDice = Boolean((payload as any).on)
    pushSystemLog(state, events, state.karmicDice
      ? '🎲 Karmic Dice on: after two misses in a row, a hero gets one reroll on a missed attack.'
      : '🎲 Karmic Dice off: every roll stands as it falls.')
  } else if (action === 'set_difficulty') {
    const mode = String((payload as any).mode || '').toLowerCase()
    if (mode === 'explorer' || mode === 'balanced' || mode === 'tactician') {
      state.difficulty = mode
      const blurb = mode === 'explorer' ? 'foes are softer and miss more' : mode === 'tactician' ? 'foes are tougher, hit harder and carry more potions' : 'the standard challenge'
      pushSystemLog(state, events, `⚖️ Difficulty set to ${mode[0].toUpperCase() + mode.slice(1)}: ${blurb}. It applies to foes met from now on.`)
    }
  } else if (action === 'get_level_up_options') {
    const heroId = payload.actorId || state.leaderId
    const hero = (heroId && state.entities[heroId]) || currentActor(state, payload.actorId)
    if (hero && hero.faction === 'party' && hero.archetype) {
      const nextLevel = hero.level + 1
      const arch = ARCHETYPES[hero.archetype]
      const availableSubclasses = arch ? getSubclassesForArchetype(arch.id) : []
      const needsSubclass = availableSubclasses.length > 0 && !hero.subclass
      const availableFeats = getAvailableFeats(hero)
      const classUnlock = arch ? CLASS_LEVEL_UNLOCKS[arch.id]?.[nextLevel] : undefined
      const baseNextMaxHp = arch ? maxHpFor({ ...arch, attributes: hero.attributes }, nextLevel) : hero.maxHp + 6

      levelUpOptions = {
        heroId: hero.id,
        heroName: hero.name,
        archetype: arch?.name || hero.archetype,
        currentLevel: hero.level,
        nextLevel,
        currentMaxHp: hero.maxHp,
        baseNextMaxHp,
        needsSubclass,
        currentSubclassId: hero.subclass,
        currentSubclassName: hero.subclassName,
        subclasses: availableSubclasses.map((sc) => {
          const nextUn = sc.unlocksByLevel[nextLevel]
          return {
            id: sc.id,
            name: sc.name,
            tagline: sc.tagline,
            passiveName: sc.passiveName,
            passiveDesc: sc.passiveDesc,
            nextUnlockTitle: nextUn?.title,
            nextUnlockDesc: nextUn?.description,
            nextUnlockAbilityId: nextUn?.abilityId,
          }
        }),
        feats: availableFeats.map((f) => ({
          id: f.id,
          name: f.name,
          effectSummary: f.effectSummary,
          description: f.description,
        })),
        classUnlockTitle: classUnlock?.title,
        classUnlockDesc: classUnlock?.description,
        classUnlockAbilityId: classUnlock?.abilityId,
      }
      addSfx(events, 'SFX_UiClick')
    } else {
      pushSystemLog(state, events, 'No eligible party hero found to inspect level-up options.')
    }
  } else if (action === 'level_up') {
    const heroId = payload.actorId || state.leaderId
    const hero = heroId ? state.entities[heroId] : undefined
    if (hero) {
      if (!canEntityLevelUp(hero)) {
        const needed = XP_THRESHOLDS[hero.level] ?? hero.level * 100
        pushSystemLog(state, events, `${hero.name} needs ${needed} XP to reach Level ${hero.level + 1}.`)
      } else {
        const res = applyLevelUp(state, heroId, payload.choices || {})
        if (res.success) {
          addSfx(events, 'SFX_LevelUp')
          addSfx(events, 'SFX_DiceSuccess')
          const h = state.entities[heroId]
          events.floatingTexts.push({ x: h.x, z: h.z, text: `LEVEL ${res.newLevel}!`, color: '#fbbf24' })
          const extras: string[] = []
          if (res.subclassName) extras.push(`Subclass: ${res.subclassName}`)
          if (res.featName) extras.push(`Feat: ${res.featName}`)
          if (res.abilityName) extras.push(`Unlocked: ${res.abilityName}`)
          pushSystemLog(
            state,
            events,
            `${h.name} reached Level ${res.newLevel}! (Max HP: ${res.newMaxHp}${extras.length ? ' · ' + extras.join(' · ') : ''})`
          )
        } else {
          pushSystemLog(state, events, `${hero.name} could not complete level up.`)
        }
      }
    }
  } else if (action === 'equip' && payload.itemName) {
    const hero = (payload.actorId && state.entities[payload.actorId]) || currentActor(state, payload.actorId)
    const invItem = state.inventory.find((i) => i.name.toLowerCase() === payload.itemName!.toLowerCase())
    if (hero && invItem) {
      if (!isItemEquipable(invItem)) {
        pushSystemLog(state, events, `${invItem.name} cannot be equipped in a gear slot.`)
      } else {
        const targetSlot = (payload.slot as any) || inferItemSlot(invItem)
        const eqRes = equipItemToEntity(hero, invItem, targetSlot, state.inventory)
        state.entities[hero.id] = eqRes.updatedEntity
        state.inventory = eqRes.updatedInventory
        addSfx(events, 'SFX_UiClick')
        events.floatingTexts.push({ x: hero.x, z: hero.z, text: `+EQUIP ${invItem.name}`, color: '#fbbf24' })
        const swapNote = eqRes.unequippedItem ? ` (returned ${eqRes.unequippedItem.name} to pack)` : ''
        pushSystemLog(state, events, `${hero.name} equipped ${invItem.name} in ${targetSlot}${swapNote}.`)
      }
    } else if (hero) {
      pushSystemLog(state, events, `Could not find ${payload.itemName} in party inventory.`)
    }
  } else if (action === 'unequip' && payload.slot) {
    const hero = (payload.actorId && state.entities[payload.actorId]) || currentActor(state, payload.actorId)
    if (hero) {
      const eqRes = unequipItemFromEntity(hero, payload.slot as any, state.inventory)
      state.entities[hero.id] = eqRes.updatedEntity
      state.inventory = eqRes.updatedInventory
      addSfx(events, 'SFX_UiClick')
      if (eqRes.unequippedItem) {
        pushSystemLog(state, events, `${hero.name} unequipped ${eqRes.unequippedItem.name} from ${payload.slot}.`)
      } else {
        pushSystemLog(state, events, `${hero.name} has nothing equipped in ${payload.slot}.`)
      }
    }
  } else if (action === 'swap_camp_companion') {
    if (!state.scene?.isCamp) {
      addSfx(events, 'SFX_DiceFail')
      pushSystemLog(state, events, 'Return to Camp Sanctuary to swap party companions.')
    } else {
      const res = swapPartyAndCampMember(state, payload.memberId || '', payload.campId || '')
      addSfx(events, res.success ? 'SFX_UiClick' : 'SFX_DiceFail')
      pushSystemLog(state, events, res.message)
    }
  } else if (action === 'send_to_camp') {
    if (!state.scene?.isCamp) {
      addSfx(events, 'SFX_DiceFail')
      pushSystemLog(state, events, 'Return to Camp Sanctuary to send companions back to camp.')
    } else {
      const res = sendActiveMemberToCamp(state, payload.memberId || '')
      addSfx(events, res.success ? 'SFX_UiClick' : 'SFX_DiceFail')
      pushSystemLog(state, events, res.message)
      if (res.success && payload.memberId === state.leaderId) {
        events.selectedEntityId = state.partyIds[0]
      }
    }
  } else if (action === 'bring_to_party') {
    if (!state.scene?.isCamp) {
      addSfx(events, 'SFX_DiceFail')
      pushSystemLog(state, events, 'Return to Camp Sanctuary to bring companions into the active party.')
    } else {
      const res = bringCampCompanionToActive(state, payload.campId || payload.memberId || '')
      addSfx(events, res.success ? 'SFX_UiClick' : 'SFX_DiceFail')
      pushSystemLog(state, events, res.message)
    }
  } else if (action === 'dismiss_companion') {
    const res = dismissCompanion(state, payload.memberId || payload.campId || '')
    addSfx(events, res.success ? 'SFX_UiClick' : 'SFX_DiceFail')
    pushSystemLog(state, events, res.message)
  } else if (action === 'set_party_group') {
    if (payload.group === 'toggle_all') {
      const nowGrouped = togglePartyGroupAll(state)
      addSfx(events, 'SFX_UiClick')
      pushSystemLog(state, events, nowGrouped ? 'All active companions linked into Group 1.' : 'All active companions set to Solo movement.')
    } else if (payload.memberId && state.entities[payload.memberId]) {
      const grp = payload.group || getPartyMemberGroup(state, payload.memberId) || 'group1'
      setPartyMemberGroup(state, payload.memberId, grp)
      addSfx(events, 'SFX_UiClick')
      pushSystemLog(state, events, `${state.entities[payload.memberId].name} assigned to ${grp === 'solo' ? 'Solo' : grp === 'group2' ? 'Group 2' : 'Group 1'}.`)
    }
  }

  // The last foe can fall outside the turn loop (to Burning or a lair blast at the top of a round): end the fight then too.
  if (state.combat.active && !Object.values(state.entities).some((e) => e.faction === 'enemy' && e.hp > 0) && party(state).some((p) => p.hp > 0)) {
    state.combat.active = false
    pushCombatLog(state, events, 'Victory! All hostile creatures have been defeated.')
    grantPartyXp(state, 120, 'Chamber Cleared Encounter Bonus', events)
  }
  if (action === 'short_rest' || action === 'long_rest') {
    if (!state.combat.active) addBanter(state, events, 'rest')
  } else if (payload.state?.combat.active && !state.combat.active && action !== 'flee' &&
    !hostiles(state).some(enemy => enemy.hp > 0) && party(state).some(hero => hero.hp > 0)) {
    addBanter(state, events, 'combat_victory')
    needsDmFollowUp = true
    // As in the original: the aftermath prompt names the fallen foes, the wounded, what is left to search and the ways on.
    dmFollowUpPrompt = `${buildPostCombatNarrationPrompt(state, 'victory')} Do not distribute rewards again.`
  } else if (payload.state && state.scene?.id !== payload.state.scene?.id && !state.combat.active) {
    addBanter(state, events, 'scene_enter')
  }
  releaseBrokenGrapples(state, events)
  cleanupSummons(state, events)
  passivePerception(state, events)
  // However the last hero fell (a trap, a fall, their own blast, a parting blow as the last foe dies),
  // a party with nobody standing has lost, in or out of combat.
  if (partyFallen(state)) {
    needsDmFollowUp = false
    if (!events.combatLines.some(line => line.startsWith('Defeat!'))) pushCombatLog(state, events, 'Defeat! The entire party has fallen.')
  }
  tagLogsWithCurrentScene(state)
  updateZoneSummary(state, state.scene)
  annotateGear(state)
  for (const m of Object.values(state.entities)) {
    syncWeaponAction(m); ensureCommonTactics(m)
    if (m.faction === 'party') m.karmicOff = state.karmicDice === false ? true : undefined
  }
  ensurePersonalQuests(state)
  ensureFacings(state)
  const levelUpReadyIds = party(state).filter((m) => canEntityLevelUp(m)).map((m) => m.id)

  return {
    ok: true,
    state,
    narration: narration || undefined,
    systemMessages: events.systemMessages,
    combatLines: events.combatLines,
    rolls: events.rolls,
    floatingTexts: events.floatingTexts,
    actionAnims: events.actionAnims,
    walkedPaths: Object.keys(events.walkedPaths).length > 0 ? events.walkedPaths : undefined,
    sfxCues: events.sfxCues,
    selectedEntityId: events.selectedEntityId,
    combatAlert: events.combatAlert,
    xpGained: events.xpGained > 0 ? events.xpGained : undefined,
    levelUpReadyIds,
    levelUpOptions,
    shop,
    fleeAssessment,
    needsDmFollowUp,
    dmFollowUpPrompt: dmFollowUpPrompt || undefined,
  }
}

export function runTacticalQuery(payload: {
  state?: GameState
  actorId?: string
  cellX: number
  cellZ: number
  abilityId?: string
}) {
  const state = payload.state && payload.state.scene ? payload.state : createStarterGameState()
  const actor = currentActor(state, payload.actorId)
  if (!state.scene || !actor) {
    return {
      ok: false,
      reachableCells: [] as GridPoint[],
      path: [] as GridPoint[],
      rangeCells: [] as GridPoint[],
      aoeCells: [] as GridPoint[],
      distFt: 0,
      surfaceWarning: '',
    }
  }

  const grid = buildGrid(state.scene, { entities: Object.values(state.entities), ignore: [actor.id] })
  const budget = state.combat.active ? (state.combat.combatantResources?.[actor.id]?.movementLeft ?? state.combat.movementLeft ?? 6) : 100
  const field = flood(grid, { x: actor.x, z: actor.z }, budget)
  const path = (!payload.abilityId && isWalkable(grid, payload.cellX, payload.cellZ))
    ? (pathTo(grid, field, { x: payload.cellX, z: payload.cellZ }) || [])
    : []

  const reachableCells: GridPoint[] = []
  if (state.combat.active && !payload.abilityId) {
    for (let z = 0; z < grid.d; z++) {
      for (let x = 0; x < grid.w; x++) {
        if (Number.isFinite(field.dist[idx(grid, x, z)])) reachableCells.push({ x, z })
      }
    }
  }

  const armedAb = payload.abilityId ? resolveHeroAbility(actor, payload.abilityId) : undefined
  const rangeCells: GridPoint[] = []
  const aoeCells: GridPoint[] = []
  if (armedAb) {
    const rng = Math.max(1, armedAb.range || 1)
    for (let z = 0; z < state.scene.depth; z++) {
      for (let x = 0; x < state.scene.width; x++) {
        if (Math.max(Math.abs(x - actor.x), Math.abs(z - actor.z)) <= rng) {
          rangeCells.push({ x, z })
        }
      }
    }
    if (armedAb.radius && armedAb.radius > 0) {
      for (let z = 0; z < state.scene.depth; z++) {
        for (let x = 0; x < state.scene.width; x++) {
          if (Math.max(Math.abs(x - payload.cellX), Math.abs(z - payload.cellZ)) <= armedAb.radius) {
            aoeCells.push({ x, z })
          }
        }
      }
    }
  }

  const surf = state.scene.surfaces?.find((s) => s.x === payload.cellX && s.z === payload.cellZ)
  const hazardSet = new Set(['fire', 'lava', 'acid', 'poison', 'electrified_water', 'oil', 'ice'])
  const surfaceWarning = surf && hazardSet.has(surf.type) ? `${surf.type.replace(/_/g, ' ').toUpperCase()} SURFACE` : ''

  const hoveredEnt = Object.values(state.entities).find((e) => e.hp > 0 && e.x === payload.cellX && e.z === payload.cellZ)
  let hoverPreview: any = undefined
  const isEnemyHover = hoveredEnt && (hoveredEnt.faction === 'enemy' || hoveredEnt.disposition === 'hostile')
  if (hoveredEnt && hoveredEnt.id !== actor.id && (armedAb || isEnemyHover)) {
    const ab = armedAb || resolveHeroAbility(actor, 'basic_attack')
    const p = computeTacticalHitPreview(actor, hoveredEnt, ab, state.scene, Object.values(state.entities))
    hoverPreview = {
      targetEntityId: hoveredEnt.id,
      targetName: hoveredEnt.name,
      abilityName: ab.name,
      hitChancePct: p.hitChancePct,
      estimatedDamage: p.estimatedDamage,
      mode: p.mode,
      inRange: p.inRange,
      blocked: p.blocked,
      blockedReason: p.blockedReason || '',
      tags: p.tags || [],
      affinity: affinityNote(hoveredEnt, ab.damageType),
    }
  }

  return {
    ok: true,
    reachableCells,
    path,
    rangeCells,
    aoeCells,
    distFt: hoveredEnt ? chebyshev(actor, hoveredEnt) * 5 : path.length * 5,
    surfaceWarning,
    hoverPreview,
  }
}
