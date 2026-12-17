// Pickpocketing: one try per NPC; success pays, getting caught closes the shop.
import assert from 'node:assert/strict'
import { test } from 'node:test'
import { createStarterGameState } from '../shared/state.js'
import { executeGameAction } from '../server/gameEngine.js'
import { buyFromMerchant } from '../shared/trade.js'

function withMerchant(awareness: number): any {
  const s: any = createStarterGameState()
  const hero = s.entities[s.partyIds[0]]
  s.entities.m = { id: 'm', name: 'Odo the Peddler', role: 'merchant', faction: 'npc', disposition: 'friendly', hp: 8, maxHp: 8, x: hero.x + 1, z: hero.z, conditions: [], abilities: [], attributes: { awareness } }
  return s
}

test('a clumsy thief is caught, and the merchant stops trading', () => {
  let caught = false
  for (let i = 0; i < 40 && !caught; i++) {
    const s = withMerchant(30) // DC 20
    const out = executeGameAction({ action: 'pickpocket', state: s, actorId: s.partyIds[0], npcId: 'm' } as any)
    const m = out.state.entities.m
    assert.equal(m.pickpocketed, true)
    if (m.caughtThief) {
      caught = true
      assert.equal(m.disposition, 'neutral')
      assert.equal(buyFromMerchant(out.state, 'm', 'Healing Draught').ok, false)
    }
  }
  assert.ok(caught)
})

test('a deft thief gets paid, once', () => {
  let paid = false
  for (let i = 0; i < 40 && !paid; i++) {
    const s = withMerchant(1) // DC 5
    const gold = s.gold ?? 0
    const out = executeGameAction({ action: 'pickpocket', state: s, actorId: s.partyIds[0], npcId: 'm' } as any)
    if ((out.state.gold ?? 0) > gold) {
      paid = true
      const again = executeGameAction({ action: 'pickpocket', state: out.state, actorId: s.partyIds[0], npcId: 'm' } as any)
      assert.equal(again.state.gold, out.state.gold)
    }
  }
  assert.ok(paid)
})

test('a charming face gets better prices', async () => {
  const { buyPriceFor, sellPriceFor, itemPrice, sellPrice } = await import('../shared/trade.js')
  const s = withMerchant(10)
  const m = s.entities.m
  for (const id of s.partyIds) s.entities[id].attributes.presence = 10
  m.disposition = 'neutral'
  const ware: any = { name: 'Healing Draught', kind: 'potion', quantity: 1, rarity: 'common' }
  assert.equal(buyPriceFor(s, m, ware), itemPrice(ware))
  s.entities[s.partyIds[0]].attributes.presence = 18
  assert.ok(buyPriceFor(s, m, ware) < itemPrice(ware))
  assert.ok(sellPriceFor(s, m, ware) >= sellPrice(ware))
})
