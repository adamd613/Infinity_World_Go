// Trading with merchants: who sells, what they stock, and what things cost.
import type { Entity, GameState, Item } from './types.js'
import { seededRng } from './sceneTransitions.js'
import { addItem } from './state.js'

const MERCHANT_WORDS =
  /\b(merchant|trader|peddler|vendor|shop ?keep(er)?|store ?keeper|smith|blacksmith|armou?rer|weaponsmith|alchemist|apothecary|herbalist|innkeeper|barkeep|tavern ?keeper|quartermaster|fence|tinker|outfitter|fletcher|bowyer|jeweler|pawnbroker|chandler|sutler|trader)\b/i

export type MerchantKind = 'arms' | 'potions' | 'provisions' | 'curios' | 'general'

function aboutText(e: Entity): string {
  return [e.name, e.role, e.description, e.template].filter(Boolean).join(' ')
}

/** A living, non-hostile, non-party NPC whose name, role or description says they trade. */
export function isMerchant(e: Entity | undefined): boolean {
  if (!e || e.faction === 'party' || e.faction === 'enemy' || e.disposition === 'hostile' || e.hp <= 0) return false
  return MERCHANT_WORDS.test(aboutText(e))
}

export function merchantKind(e: Entity): MerchantKind {
  const t = aboutText(e).toLowerCase()
  if (/smith|armou?rer|weapon|fletcher|bowyer|quartermaster/.test(t)) return 'arms'
  if (/alchemist|apothecary|herbalist/.test(t)) return 'potions'
  if (/innkeeper|barkeep|tavern|chandler|sutler/.test(t)) return 'provisions'
  if (/fence|jeweler|pawn|curio/.test(t)) return 'curios'
  return 'general'
}

const RARITY_MULT: Record<string, number> = { common: 1, uncommon: 2.5, rare: 6, epic: 15, legendary: 40 }

/** What a merchant charges for one of this item. The party sells for 40% of it. */
export function itemPrice(item: Item): number {
  const n = item.name.toLowerCase()
  let base = 15
  if (item.kind === 'potion') base = /greater|superior/.test(n) ? 60 : 25
  else if (item.kind === 'scroll') base = 45
  else if (item.kind === 'weapon') base = 30
  else if (item.kind === 'armor') base = item.slot === 'armor' ? 55 : item.slot === 'head' ? 30 : 40
  else if (item.kind === 'treasure') base = /gem|jewel|pearl/.test(n) ? 50 : /coin/.test(n) ? 1 : 35
  else if (item.kind === 'key') base = 5
  else if (/ration|food|water|torch|rope/.test(n)) base = 2
  return Math.max(1, Math.round(base * (RARITY_MULT[item.rarity || 'common'] ?? 1)))
}

/** Coins are money already, and keys open things: neither is sold. */
export function isSellable(item: Item): boolean {
  return item.kind !== 'key' && !/\b(gold|silver|copper)?\s*coins?\b/i.test(item.name)
}

export function sellPrice(item: Item): number {
  return Math.max(1, Math.floor(itemPrice(item) * 0.4))
}

type Ware = Omit<Item, 'quantity'> & { qty?: number; minLevel?: number }

const WARES: Record<MerchantKind, Ware[]> = {
  arms: [
    { name: 'Steel Longsword', kind: 'weapon', slot: 'mainHand', bonuses: { might: 1 }, rarity: 'common', description: 'A well-balanced blade from the forge.' },
    { name: 'Hunting Shortbow', kind: 'weapon', slot: 'mainHand', bonuses: { agility: 1 }, rarity: 'common', description: 'Light yew bow with a waxed string.' },
    { name: 'Arrow of Fire', kind: 'misc', qty: 3, rarity: 'common', description: 'A bow shot that bursts into flame: +2d4 fire and a fire surface where it lands.' },
    { name: 'Arrow of Ice', kind: 'misc', qty: 3, rarity: 'common', description: 'A bow shot that freezes the ground: +1d6 cold and an ice surface where it lands.' },
    { name: 'Arrow of Acid', kind: 'misc', qty: 2, rarity: 'uncommon', description: 'A bow shot that splashes acid: +2d4 acid and a toxic surface.', minLevel: 2 },
    { name: 'Arrow of Roaring Thunder', kind: 'misc', qty: 2, rarity: 'uncommon', description: 'A bow shot that booms: +2d6 force and knocks the target back 2 squares.', minLevel: 2 },
    { name: 'Kite Shield', kind: 'armor', slot: 'offHand', bonuses: { defense: 2 }, rarity: 'common', description: 'Banded oak shield.' },
    { name: 'Chain Hauberk', kind: 'armor', slot: 'armor', bonuses: { defense: 2 }, rarity: 'common', description: 'Riveted mail shirt.' },
    { name: 'Iron Helm', kind: 'armor', slot: 'head', bonuses: { defense: 1 }, rarity: 'common', description: 'A plain open-faced helm.' },
    { name: 'Tempered Greataxe of Sundering', kind: 'weapon', slot: 'mainHand', bonuses: { might: 2 }, rarity: 'uncommon', description: 'Its edge bites through mail.', minLevel: 2 },
    { name: 'Breastplate of the Vanguard', kind: 'armor', slot: 'armor', bonuses: { defense: 3, resilience: 1 }, rarity: 'rare', description: 'Polished plate etched with a warding sigil.', minLevel: 3 },
    { name: 'Gloves of Swift Draw', kind: 'armor', slot: 'accessory', bonuses: { agility: 1, speed: 1 }, rarity: 'uncommon', description: 'Supple leather, quick hands.', minLevel: 2 },
  ],
  potions: [
    { name: 'Healing Draught', kind: 'potion', qty: 4, rarity: 'common', description: 'Restores 2d4+2 HP.' },
    { name: 'Greater Healing Draught', kind: 'potion', qty: 2, rarity: 'uncommon', description: 'Restores 4d4+4 HP.', minLevel: 2 },
    { name: "Alchemist's Fire", kind: 'misc', qty: 3, rarity: 'common', description: 'Throw to ignite a fire surface.' },
    { name: 'Oil Flask', kind: 'misc', qty: 3, rarity: 'common', description: 'Spreads slick, flammable oil.' },
    { name: 'Antitoxin', kind: 'potion', qty: 2, rarity: 'common', description: 'Cures poison.' },
    { name: 'Elixir of Hill Giant Strength', kind: 'potion', qty: 1, rarity: 'rare', description: 'Might becomes 21 until your next long rest.', minLevel: 2 },
    { name: 'Elixir of Fire Resistance', kind: 'potion', qty: 1, rarity: 'uncommon', description: 'Resist fire damage until your next long rest.' },
    { name: 'Elixir of Vigilance', kind: 'potion', qty: 1, rarity: 'uncommon', description: '+5 initiative and cannot be surprised until your next long rest.' },
    { name: 'Scroll of Shield', kind: 'scroll', qty: 1, rarity: 'uncommon', description: 'A ward of force for one turn.' },
    { name: 'Scroll of Revivify', kind: 'scroll', qty: 1, rarity: 'rare', description: 'Brings a fallen companion back to life with 1 HP.', minLevel: 2 },
    { name: 'Amulet of Clear Breath', kind: 'armor', slot: 'accessory', bonuses: { resilience: 1 }, rarity: 'uncommon', description: 'Smells faintly of mint.', minLevel: 2 },
  ],
  provisions: [
    { name: 'Rations', kind: 'misc', qty: 6, rarity: 'common', description: 'Dried meat, hard bread. Supplies for a long rest.' },
    { name: 'Water Jug', kind: 'misc', qty: 3, rarity: 'common', description: 'Clean water.' },
    { name: 'Torch', kind: 'misc', qty: 4, rarity: 'common', description: 'Burns for an hour.' },
    { name: 'Healing Draught', kind: 'potion', qty: 2, rarity: 'common', description: 'Restores 2d4+2 HP.' },
    { name: 'Traveler\'s Cloak', kind: 'armor', slot: 'accessory', bonuses: { resilience: 1 }, rarity: 'common', description: 'Waxed wool against the rain.' },
  ],
  curios: [
    { name: 'Ring of Quiet Steps', kind: 'treasure', slot: 'accessory', bonuses: { agility: 1 }, rarity: 'uncommon', description: 'Muffles footfalls.' },
    { name: 'Circlet of Insight', kind: 'armor', slot: 'head', bonuses: { awareness: 2 }, rarity: 'rare', description: 'A thin silver band that sharpens the senses.', minLevel: 3 },
    { name: 'Lockpicks', kind: 'misc', qty: 1, rarity: 'common', description: 'Fine tools for stubborn locks.' },
    { name: 'Polished Garnet', kind: 'treasure', qty: 2, rarity: 'common', description: 'A deep red gem.' },
    { name: 'Scroll of Misty Step', kind: 'scroll', qty: 1, rarity: 'uncommon', description: 'Teleport a short distance.' },
    { name: 'Scroll of Healing Word', kind: 'scroll', qty: 2, rarity: 'common', description: 'Anyone can read it: heals an ally 2d6 at range, as a bonus action.' },
    { name: 'Scroll of Searing Light', kind: 'scroll', qty: 1, rarity: 'common', description: 'Anyone can read it: radiance falls on a foe (1d10).' },
    { name: 'Scroll of Fireball', kind: 'scroll', qty: 1, rarity: 'rare', description: 'Anyone can read it: a 4d6 fireball, radius 2.', minLevel: 3 },
    { name: 'Scroll of Chain Lightning', kind: 'scroll', qty: 1, rarity: 'rare', description: 'Anyone can read it: lightning that arcs between foes.', minLevel: 4 },
    { name: 'Pendant of the Silver Tongue', kind: 'treasure', slot: 'accessory', bonuses: { presence: 2 }, rarity: 'rare', description: 'People lean in when you speak.', minLevel: 2 },
  ],
  general: [
    { name: 'Healing Draught', kind: 'potion', qty: 3, rarity: 'common', description: 'Restores 2d4+2 HP.' },
    { name: 'Rations', kind: 'misc', qty: 4, rarity: 'common', description: 'Supplies for a long rest.' },
    { name: 'Rope (50 ft)', kind: 'misc', qty: 1, rarity: 'common', description: 'Hempen rope.' },
    { name: 'Dagger', kind: 'weapon', slot: 'mainHand', bonuses: { agility: 1 }, rarity: 'common', description: 'Light and easily hidden.' },
    { name: 'Leather Jerkin', kind: 'armor', slot: 'armor', bonuses: { defense: 1 }, rarity: 'common', description: 'Boiled leather.' },
    { name: 'Oil Flask', kind: 'misc', qty: 2, rarity: 'common', description: 'Slick and flammable.' },
    { name: 'Scroll of Shield', kind: 'scroll', qty: 1, rarity: 'uncommon', description: 'A ward of force for one turn.', minLevel: 2 },
  ],
}

function partyLevel(state: GameState): number {
  const heroes = (state.partyIds || []).map((id) => state.entities[id]).filter(Boolean)
  return heroes.length ? Math.max(1, Math.round(heroes.reduce((s, h) => s + (h.level || 1), 0) / heroes.length)) : 1
}

/** The merchant's stock, created once from who they are and the party's level, then kept. */
export function ensureShopStock(state: GameState, npc: Entity): Item[] {
  if (npc.shopStock) return npc.shopStock
  const lvl = partyLevel(state)
  const rng = seededRng(`${npc.id}:${npc.name}`)
  const pool = WARES[merchantKind(npc)].filter((w) => (w.minLevel || 1) <= lvl + 1)
  const picked = pool.filter((w, i) => i < 3 || rng() < 0.75)
  npc.shopStock = picked.map(({ qty, minLevel: _m, ...w }) => ({ ...w, quantity: qty ?? 1 }))
  return npc.shopStock
}

export interface TradeResult {
  ok: boolean
  message: string
}

function takeOne(list: Item[], name: string): Item | undefined {
  const idx = list.findIndex((i) => i.name.toLowerCase() === name.toLowerCase())
  if (idx < 0) return undefined
  const it = list[idx]
  it.quantity = (it.quantity || 1) - 1
  if (it.quantity <= 0) list.splice(idx, 1)
  return { ...it, quantity: 1 }
}

/**
 * Haggling: the party's most charming conscious hero (best Presence) sets the terms. Each point of Presence
 * modifier is 4% off what you buy and 4% more for what you sell; a friendly merchant adds 5%. Capped at 25%.
 */
export function haggleRate(state: GameState, npc?: Entity): { rate: number; face?: string } {
  const heroes = (state.partyIds || []).map((id) => state.entities[id]).filter((h) => h && h.hp > 0)
  const face = heroes.sort((a, b) => (b.attributes?.presence ?? 10) - (a.attributes?.presence ?? 10))[0]
  const mod = face ? Math.floor(((face.attributes?.presence ?? 10) - 10) / 2) : 0
  const rate = Math.max(-0.15, Math.min(0.25, mod * 0.04 + (npc?.disposition === 'friendly' ? 0.05 : 0)))
  return { rate, face: face?.name }
}

export function buyPriceFor(state: GameState, npc: Entity | undefined, item: Item): number {
  return Math.max(1, Math.round(itemPrice(item) * (1 - haggleRate(state, npc).rate)))
}

export function sellPriceFor(state: GameState, npc: Entity | undefined, item: Item): number {
  return Math.max(1, Math.floor(sellPrice(item) * (1 + haggleRate(state, npc).rate)))
}

export function buyFromMerchant(state: GameState, npcId: string, itemName: string): TradeResult {
  const npc = state.entities[npcId]
  if (npc?.caughtThief) return { ok: false, message: `${npc.name} won't deal with thieves.` }
  if (!isMerchant(npc)) return { ok: false, message: 'They are not trading.' }
  const stock = ensureShopStock(state, npc)
  const ware = stock.find((i) => i.name.toLowerCase() === itemName.toLowerCase())
  if (!ware) return { ok: false, message: `${npc.name} has no ${itemName} left.` }
  const price = buyPriceFor(state, npc, ware)
  if ((state.gold ?? 0) < price) return { ok: false, message: `${ware.name} costs ${price} gp; you have ${state.gold ?? 0}.` }
  const bought = takeOne(stock, ware.name)!
  state.gold = (state.gold ?? 0) - price
  addItem(state.inventory, bought)
  return { ok: true, message: `💰 Bought ${bought.name} from ${npc.name} for ${price} gp.` }
}

export function sellToMerchant(state: GameState, npcId: string, itemName: string): TradeResult {
  const npc = state.entities[npcId]
  if (npc?.caughtThief) return { ok: false, message: `${npc.name} won't deal with thieves.` }
  if (!isMerchant(npc)) return { ok: false, message: 'They are not trading.' }
  const stock = ensureShopStock(state, npc)
  const own = state.inventory.find((i) => i.name.toLowerCase() === itemName.toLowerCase())
  if (!own) return { ok: false, message: `You have no ${itemName}.` }
  if (!isSellable(own)) return { ok: false, message: `${npc.name} won't buy ${own.name}.` }
  const price = sellPriceFor(state, npc, own)
  const sold = takeOne(state.inventory, own.name)!
  state.gold = (state.gold ?? 0) + price
  const back = stock.find((i) => i.name.toLowerCase() === sold.name.toLowerCase())
  if (back) back.quantity += 1
  else stock.push(sold)
  return { ok: true, message: `💰 Sold ${sold.name} to ${npc.name} for ${price} gp.` }
}
