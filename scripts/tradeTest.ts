// Trading: merchants are recognized, stock suits them, gold and items move correctly.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { buyFromMerchant, buyPriceFor, ensureShopStock, isMerchant, merchantKind, sellPriceFor, sellToMerchant } from '../shared/trade.js'
import { executeGameAction } from '../server/gameEngine.js'

function withMerchant(role = 'Blacksmith') {
  const state: any = createStarterGameState()
  state.entities.npc_smith = { id: 'npc_smith', name: 'Hollis Brandt', role, faction: 'npc', disposition: 'neutral', hp: 10, maxHp: 10, x: 3, z: 3,
    defense: 10, speed: 6, attributes: { might: 10, agility: 10, resilience: 10, intellect: 10, awareness: 10, presence: 10 } }
  state.gold = 200
  return state
}

test('merchants are recognized by role; hostiles and plain folk are not', () => {
  const s = withMerchant()
  assert.ok(isMerchant(s.entities.npc_smith))
  assert.equal(merchantKind(s.entities.npc_smith), 'arms')
  assert.equal(isMerchant({ ...s.entities.npc_smith, disposition: 'hostile' }), false)
  assert.equal(isMerchant({ ...s.entities.npc_smith, role: 'Farmer' }), false)
})

test('stock is stable, and buying and selling move gold and items', () => {
  const s = withMerchant()
  const stock = ensureShopStock(s, s.entities.npc_smith)
  assert.ok(stock.length >= 3)
  assert.deepEqual(ensureShopStock(s, s.entities.npc_smith).map((i) => i.name), stock.map((i) => i.name))
  const ware = stock[0]
  const price = buyPriceFor(s, s.entities.npc_smith, ware)
  const res = buyFromMerchant(s, 'npc_smith', ware.name)
  assert.ok(res.ok, res.message)
  assert.equal(s.gold, 200 - price)
  assert.ok(s.inventory.some((i: any) => i.name === ware.name))
  const back = sellToMerchant(s, 'npc_smith', ware.name)
  assert.ok(back.ok)
  assert.equal(s.gold, 200 - price + sellPriceFor(s, s.entities.npc_smith, ware))
  s.inventory.push({ name: 'Gold Coins', quantity: 50, kind: 'treasure' })
  assert.equal(sellToMerchant(s, 'npc_smith', 'Gold Coins').ok, false, 'coins are not sold')
  s.gold = 0
  assert.equal(buyFromMerchant(s, 'npc_smith', stock[0].name).ok, false)
})

test('the get_shop action returns prices and sell offers', () => {
  const s = withMerchant('Traveling Alchemist')
  const out: any = executeGameAction({ action: 'get_shop', npcId: 'npc_smith', state: s } as any)
  assert.equal(out.shop.kind, 'potions')
  assert.ok(out.shop.stock.every((i: any) => i.price > 0))
  assert.ok(typeof out.shop.sellPrices === 'object')
})
