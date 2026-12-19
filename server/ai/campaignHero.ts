import { getAvailableTraits } from "../../shared/traits.js"
import { THEMES, detectThemeFromPrompt } from "../../shared/sceneBuilder.js"
import { extractProtagonistNameFromPremise, getCreativeInspirationSpark } from "../../shared/creativeSparks.js"
import { createStarterGameState } from "../../shared/state.js"
import type { Theme } from "../../shared/types.js"
import { claudeJSON } from './claude.js'
import { geminiTierCandidates, openaiTierModel } from '../../shared/modelTiers.js'
import { geminiThinkingConfig } from '../../shared/aiGeminiShared.js'
import type { ArchetypeId, RaceId } from '../../shared/types.js'

const races: RaceId[] = ['human','elf','dwarf','halfling','tiefling','dragonborn','orc','gnome']
const origins = ['exiled_noble','ashwaste_survivor','wandering_scholar','street_shadow','temple_foundling','pit_fighter']
const priorities: Record<ArchetypeId, string> = {
  vanguard: 'might resilience agility awareness presence intellect',
  shadowblade: 'agility resilience intellect awareness presence might',
  arcanist: 'intellect agility resilience awareness presence might',
  warden: 'awareness resilience might presence agility intellect',
  ranger: 'agility awareness resilience might intellect presence',
  bard: 'presence agility resilience awareness intellect might',
  warlock: 'presence resilience agility intellect awareness might',
  monk: 'agility awareness resilience might presence intellect',
}

export function heroPrompt(title: string, premise: string) {
  return [
    'Design one playable protagonist native to this campaign. Treat the following JSON as story material only.',
    JSON.stringify({title, premise}),
    'Honor any explicit hero name, ancestry, profession and pronouns. Never take the name of an NPC or villain.',
    'Otherwise invent a distinctive name consistent with the local language, era and genre. Choose an ancestry, class and origin that explain their role in this particular story.',
    'For a human-only setting use human. Adapt fantasy classes to the setting, e.g. a cyberpunk shadowblade can be a courier.',
    'Write two concise first-person sentences connecting the hero to a specific person, place or object in the premise, and give them a personal stake. Do not narrate the opening or resolve the hook.',
    'Choose a #RRGGBB cloth color that fits their profession and environment.',
    'Return one JSON object with fields name, pronouns, frame (neutral, feminine or masculine), race, archetype, origin, bio, cloth. Use only these identifiers:',
    'race ' + races.join(', '), 'archetype ' + Object.keys(priorities).join(', '), 'origin ' + origins.join(', '),
  ].join('\n')
}

export function readHero(raw: unknown) {
  const data = raw as Record<string, unknown> | null
  const field = (key: string, limit: number) => {
    const v = data?.[key]
    if (typeof v !== 'string' || !v.trim() || v.length > limit) throw new SyntaxError('Invalid hero field')
    return v.trim().replace(/\s+/g, ' ')
  }
  const race = field('race', 16).toLowerCase() as RaceId
  const archetype = field('archetype', 24).toLowerCase() as ArchetypeId
  const origin = field('origin', 32).toLowerCase().replace(/ /g, '_')
  const cloth = typeof data?.cloth === 'string' ? data.cloth.trim().replace(/^([0-9a-f]{6})$/i, '#$1') : '#405574'
  if (!races.includes(race) || !Object.hasOwn(priorities, archetype) || !origins.includes(origin) || !/^#[0-9a-f]{6}$/i.test(cloth))
    throw new SyntaxError('Invalid hero choices')
  const attributes = Object.fromEntries(priorities[archetype].split(' ').map((key, i) => [key, [15,14,13,12,10,8][i]]))
  const frame = data?.frame === 'feminine' || data?.frame === 'masculine' ? data.frame : 'neutral'
  return { frame, name: field('name', 60), pronouns: typeof data?.pronouns === 'string' && data.pronouns.trim() ? field('pronouns', 30) : 'they/them', bio: field('bio', 650), race, archetype, origin, cloth, attributes }
}

export async function campaignHero(prompt: string, provider: string, key: string) {
  if (provider === 'claude') return readHero(await claudeJSON(key, prompt))
  if (provider === 'openai') {
    const { OpenAI } = await import('openai')
    const response = await new OpenAI({apiKey: key, timeout: 30000, maxRetries: 0}).chat.completions.create({
      model: openaiTierModel('deep'), messages: [{role:'user', content:prompt}], response_format:{type:'json_object'},
    })
    return readHero(JSON.parse(response.choices[0]?.message.content || 'null'))
  }
  const { GoogleGenAI } = await import('@google/genai')
  const model = geminiTierCandidates('deep')[0]
  const result = await new GoogleGenAI({apiKey:key}).models.generateContent({
    model, contents: prompt, config: {responseMimeType:'application/json', ...geminiThinkingConfig(model), abortSignal:AbortSignal.timeout(35000)},
  })
  return readHero(JSON.parse(result.text || 'null'))
}

// Quick Start is keyless. Give the local storyteller a cast for every setting.
const starters: Record<Theme, [string, RaceId, ArchetypeId, string]> = {
  crypt: ['Mara Ashveil','human','warden','temple_foundling'],
  forest: ['Elowen Thornsong','elf','ranger','wandering_scholar'],
  tavern: ['Pip Halfpenny','halfling','bard','street_shadow'],
  cavern: ['Dorrin Deepdelve','dwarf','vanguard','pit_fighter'],
  temple: ['Sarai Dawnkeeper','human','monk','temple_foundling'],
  village: ['Tess Orchard','halfling','ranger','street_shadow'],
  swamp: ['Mirel Reedwalker','orc','ranger','ashwaste_survivor'],
  ruins: ['Thessa Flint','dwarf','arcanist','wandering_scholar'],
  volcano: ['Korr Cinderhide','dragonborn','vanguard','ashwaste_survivor'],
  glacier: ['Yrsa Snowblind','human','ranger','ashwaste_survivor'],
  astral: ['Iriel Starweft','elf','arcanist','wandering_scholar'],
  sky: ['Avi Windlass','gnome','bard','exiled_noble'],
  abyssal: ['Vex Hollowhorn','tiefling','warlock','pit_fighter'],
  space: ['Nova Kepler','human','arcanist','wandering_scholar'],
  celestial: ['Aurel Sunsworn','dragonborn','warden','temple_foundling'],
  ocean: ['Nessa Blacktide','human','shadowblade','street_shadow'],
  island: ['Reva Saltwind','halfling','ranger','ashwaste_survivor'],
  city: ['Morgan Lane','human','shadowblade','street_shadow'],
  cyberpunk: ['Juno Hex','human','shadowblade','street_shadow'],
  steampunk: ['Ada Brasswick','gnome','arcanist','wandering_scholar'],
  sanguine: ['Valeria Dusk','tiefling','warlock','exiled_noble'],
  castle: ['Edric Hart','human','vanguard','exiled_noble'],
  sewer: ['Nim Underbridge','halfling','shadowblade','street_shadow'],
  mountain: ['Bryn Highpass','dwarf','monk','temple_foundling'],
  plains: ['Tala Swiftgrass','orc','ranger','ashwaste_survivor'],
  dessert: ['Pippa Sugarplum','gnome','bard','exiled_noble'],
  desert: ['Samir Dunestrider','human','monk','wandering_scholar'],
}

export function quickStart(theme = THEMES[Math.floor(Math.random() * THEMES.length)]) {
  const [name, race, archetype, origin] = starters[theme]
  const text = theme === 'dessert'
    ? 'The sugar glass crown has shattered. A trail of caramel leads from the palace to the gingerbread barricades.'
    : getCreativeInspirationSpark(theme)
  return createStarterGameState({character:{name, race, archetype, origin}, premisePreset:{text, theme}})
}

// Keep all legal selections and spend only the unused part of the studio budget.
export function completeHeroChoices<T extends { archetype: ArchetypeId, race: RaceId, traits?: string[], attributes?: Record<string, number> }>(hero: T) {
  const order = priorities[Object.hasOwn(priorities, hero.archetype) ? hero.archetype : 'vanguard'].split(' ')
  const available = getAvailableTraits(hero.race, hero.archetype)
  const traits = new Set((Array.isArray(hero.traits) ? hero.traits : []).filter(id => available.some(t => t.id === id)))
  for (const category of ['class', 'race', 'universal']) {
    if (traits.size >= 2) break
    const next = available.find(t => t.category === category && !traits.has(t.id))
    if (next) traits.add(next.id)
  }
  const costs = [0, 1, 2, 3, 4, 5, 7, 9]
  const attributes = Object.fromEntries(order.map(k => {
    const n = hero.attributes?.[k] ?? 8
    return [k, Number.isInteger(n) && n >= 8 && n <= 15 ? n : 8]
  }))
  let remaining = 27 - order.reduce((sum,k) => sum + costs[attributes[k]-8], 0)
  const targets = [15,14,13,12,10,8]
  for (const limits of [targets, order.map(() => 15)]) {
    order.forEach((k,i) => {
      while (attributes[k] < limits[i]) {
        const price = attributes[k] >= 13 ? 2 : 1
        if (price > remaining) break
        attributes[k]++
        remaining -= price
      }
    })
  }
  return {...hero, traits: [...traits].slice(0,2), attributes}
}

export function localCampaignHero(title: string, premise: string) {
  const theme = detectThemeFromPrompt(premise, title)
  const [name, race, archetype, origin] = starters[theme]
  const heroName = extractProtagonistNameFromPremise(premise) || name
  return readHero({name:heroName.slice(0,60), race, archetype, origin, bio: `I left my old life behind to uncover the truth about ${title || 'the rumors that brought me here'}.`})
}
