-- tests/data_driven_test.lua
-- Proves that gameplay mechanics dynamically read values from data/*.json instead of hardcoding.
local DataLoader   = require('core.data_loader')
local Deck         = require('core.deck')
local Scoring      = require('core.scoring')
local RNG          = require('core.rng')
local Battle       = require('core.battle')
local EnemyAI      = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')
local Run          = require('core.run')

local function assertEq(actual, expected, msg)
  if actual ~= expected then
    error(string.format("FAILED: %s (expected %s, got %s)", msg or "assertEq", tostring(expected), tostring(actual)), 2)
  end
end

local function assertTrue(cond, msg)
  if not cond then
    error(string.format("FAILED: %s", msg or "assertTrue"), 2)
  end
end

print("=== Running Data-Driven Un-hardcoding Tests ===")

-- 1. Test Golden Ticket onStandCoins dynamically driven by data
do
  local data = DataLoader.get()
  local origCoins = data.cardsById["golden_ticket"].onStandCoins
  data.cardsById["golden_ticket"].onStandCoins = 99

  local rng = RNG.new(1)
  local deck = Deck.new({"golden_ticket", "n10"}, rng)
  local battle = Battle.new({
    deck = deck,
    rng = rng,
    playerCoins = 0
  })
  battle.deck:resetForBattle()
  battle:hit()
  battle:hit()
  battle:stand()

  assertEq(battle.player.coins, 99, "Golden Ticket coins must dynamically change to 99")
  data.cardsById["golden_ticket"].onStandCoins = origCoins
  print("  [PASS] Golden Ticket onStandCoins data-driven test")
end

-- 2. Test Glass shatterChance dynamically driven by data
do
  local data = DataLoader.get()
  local origShatter = data.cardsById["glass"].shatterChance
  -- Set shatterChance to 0.60
  data.cardsById["glass"].shatterChance = 0.60

  local glassCard = Deck.createInstance("glass")
  local deck = Deck.new({glassCard}, RNG.new(1))
  local battle = Battle.new({
    deck = deck,
    rng = { random = function() return 0.50 end } -- 0.50 would survive default 0.25, but shatters under 0.60
  })
  battle.deck:resetForBattle()
  table.insert(battle.table, glassCard)
  battle:cleanUp()

  assertEq(#deck.allCards, 0, "Glass must shatter with roll 0.50 when shatterChance is 0.60")
  data.cardsById["glass"].shatterChance = origShatter
  print("  [PASS] Glass shatterChance data-driven test")
end

-- 3. Test Relic effect amount (Pair Power chips) dynamically driven by data
do
  local data = DataLoader.get()
  local origAmount = data.relicsById["pair_power"].effect.amount
  data.relicsById["pair_power"].effect.amount = 77

  local t = { Deck.createInstance("n8"), Deck.createInstance("n8") }
  local score = Scoring.compute(t, {"pair_power"})
  -- baseChips = 8+8 = 16, plus 77 bonusChips = 93
  assertEq(score.chips, 16 + 77, "Pair Power chips bonus must reflect modified data value (77)")
  data.relicsById["pair_power"].effect.amount = origAmount
  print("  [PASS] Relic Pair Power amount data-driven test")
end

-- 4. Test Player maxHp dynamically driven by data
do
  local data = DataLoader.get()
  local origMaxHp = data.config.player.maxHp
  data.config.player.maxHp = 150

  local run = Run.new(123)
  assertEq(run.maxHp, 150, "Run maxHp must reflect modified config value (150)")
  assertEq(run.hp, 150, "Run hp must start at modified config value (150)")

  data.config.player.maxHp = origMaxHp
  print("  [PASS] Player initial maxHp data-driven test")
end

-- Reset DataLoader to pristine state
DataLoader.reset()
DataLoader.load("data")
print("All Data-Driven tests passed successfully!\n")
