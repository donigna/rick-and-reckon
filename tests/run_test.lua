-- tests/run_test.lua: Unit tests for core/run.lua
local DataLoader   = require('core.data_loader')
local Deck         = require('core.deck')
local RNG          = require('core.rng')
local Battle       = require('core.battle')
local EnemyAI      = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')
local MapGen       = require('core.map_gen')
local Run          = require('core.run')

local data = DataLoader.load('data')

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

local passedCount = 0
local function test(name, fn)
  fn()
  passedCount = passedCount + 1
end

print("=== Running core/run.lua Tests ===")

-- a. koin dari Golden Ticket yang didapat di battle masuk ke run.coins setelah battle selesai
test("Golden Ticket coins transfer to run.coins", function()
  local run = Run.new(12345)
  local initialCoins = run.coins

  local deck = Deck.new({"golden_ticket", "n10"}, run.rng)
  local enemy = EnemyAI.new("rookie_gambler")
  local battle = Battle.new({
    deck = deck,
    relics = {},
    enemy = enemy,
    rng = run.rng,
    playerHp = run.hp,
    playerMaxHp = run.maxHp
  })
  battle.deck:resetForBattle()

  -- Hit twice to get golden ticket and n10 (total 7+10=17)
  battle:hit()
  battle:hit()
  battle:stand() -- Golden ticket triggers +12 coins in battle.player.coins

  assertEq(battle.player.coins, 12, "Battle coins from golden ticket should be 12")
  run:applyBattleResult(battle)
  assertEq(run.coins, initialCoins + 12, "Run coins should increase by 12 after applyBattleResult")
end)

-- b. kartu Dud sementara TIDAK ada di run.deck setelah battle dengan Shill (ukuran dek sama)
test("Dud curse card does not persist in run.deck", function()
  local run = Run.new(12345)
  local initialDeckSize = #run.deck

  local deck = Deck.new(run.deck, run.rng)
  local enemy = EnemyAI.new("shill")
  local battle = Battle.new({
    deck = deck,
    relics = {},
    enemy = enemy,
    rng = run.rng,
    playerHp = run.hp,
    playerMaxHp = run.maxHp
  })
  battle.deck:resetForBattle()

  -- Shill pattern: Turn 1 attack, Turn 2 curse (adds 1 Dud to draw pile)
  battle:hit()
  battle:stand() -- End turn 1
  battle:executeEnemyTurn() -- Shill does attack, advances to Turn 2 (curse)

  battle:hit()
  battle:stand() -- End turn 2
  battle:executeEnemyTurn() -- Shill does curse!

  -- Verify draw pile now has Dud
  local foundDudInDraw = false
  for _, c in ipairs(battle.deck.drawPile) do
    if c.def.id == "dud" then foundDudInDraw = true break end
  end
  assertTrue(foundDudInDraw, "Battle draw pile should have temporary dud")

  -- Apply battle result to run
  run:applyBattleResult(battle)
  assertEq(#run.deck, initialDeckSize, "Run deck size must remain unchanged")
  for _, c in ipairs(run.deck) do
    assertTrue(c.def.id ~= "dud", "Run deck must NOT contain dud")
  end
end)

-- c. Glass yang hancur (termasuk saat Bust) hilang permanen dari run.deck
test("Glass card breaks permanently remove from run.deck", function()
  local run = Run.new(12345)
  local glassCard = Deck.createInstance("glass")
  table.insert(run.deck, glassCard)
  local deckSizeWithGlass = #run.deck

  local deck = Deck.new(run.deck, run.rng)
  local enemy = EnemyAI.new("rookie_gambler")
  local battle = Battle.new({
    deck = deck,
    relics = {},
    enemy = enemy,
    rng = run.rng,
    playerHp = run.hp,
    playerMaxHp = run.maxHp
  })
  battle.deck:resetForBattle()

  -- Put glass on table
  table.insert(battle.table, glassCard)
  -- Mock RNG so glass break roll (<0.25) succeeds
  battle.rng = { random = function() return 0.1 end }
  battle:cleanUp()

  run:applyBattleResult(battle)
  assertEq(#run.deck, deckSizeWithGlass - 1, "Run deck must have lost the broken glass card")
  for _, c in ipairs(run.deck) do
    assertTrue(c.uid ~= glassCard.uid, "Broken glass card UID must not exist in run deck")
  end
end)

-- d. kartu exhaust (Feather) kembali ke dek di battle berikutnya
test("Exhausted cards (Feather) return to deck in subsequent battles", function()
  local run = Run.new(12345)
  local featherCard = Deck.createInstance("feather")
  table.insert(run.deck, featherCard)
  local totalDeckSize = #run.deck

  local deck = Deck.new(run.deck, run.rng)
  local enemy = EnemyAI.new("rookie_gambler")
  local battle1 = Battle.new({
    deck = deck,
    relics = {},
    enemy = enemy,
    rng = run.rng,
    playerHp = run.hp,
    playerMaxHp = run.maxHp
  })
  battle1.deck:resetForBattle()

  -- Put feather on table and clean up -> feather goes to exhaustPile
  table.insert(battle1.table, featherCard)
  battle1:cleanUp()

  assertEq(#battle1.deck.exhaustPile, 1, "Feather should be in exhaust pile during battle")
  run:applyBattleResult(battle1)

  assertEq(#run.deck, totalDeckSize, "Feather must remain in run deck after battle")

  -- Start second battle from run.deck
  local deck2 = Deck.new(run.deck, run.rng)
  deck2:resetForBattle()
  local foundInDraw = false
  for _, c in ipairs(deck2.drawPile) do
    if c.def.id == "feather" then foundInDraw = true break end
  end
  assertTrue(foundInDraw, "Feather must be present in draw pile in subsequent battle")
end)

-- e. harga Remove Card naik +25 per pemakaian dan di-reset saat run baru
test("Remove card price scaling and reset", function()
  local run1 = Run.new(12345)
  run1.coins = 500
  assertEq(run1:getRemoveCost(), 50, "Initial remove cost must be 50")

  local ok, removed = run1:removeCard(1)
  assertTrue(ok, "First remove should succeed")
  assertEq(run1:getRemoveCost(), 75, "Cost after 1 remove must be 75")
  assertEq(run1.coins, 450, "Coins must decrease by 50")

  run1:removeCard(1)
  assertEq(run1:getRemoveCost(), 100, "Cost after 2 removes must be 100")

  -- New run resets cost
  local run2 = Run.new(67890)
  assertEq(run2:getRemoveCost(), 50, "New run remove cost must be reset to 50")
end)

-- f. heal Rest tidak melebihi maxHp, upgrade hanya 1x per kartu
test("Rest heal capped at maxHp and upgrade strictly 1x per card", function()
  local run = Run.new(12345)
  run.hp = 65
  run.maxHp = 70
  -- 30% of 70 = 21 heal, 65 + 21 = 86 -> capped at 70
  local healed = run:restHeal()
  assertEq(healed, 21, "Calculated heal amount is 21")
  assertEq(run.hp, 70, "HP must not exceed maxHp (70)")

  -- Upgrade card index 1
  local card = run.deck[1]
  local initialBonus = card.chipBonus or 0
  local ok1 = run:restUpgrade(1)
  assertTrue(ok1, "First upgrade must succeed")
  assertEq(card.chipBonus, initialBonus + 6, "Card chipBonus must increase by 6")

  local ok2, err = run:restUpgrade(1)
  assertTrue(not ok2, "Second upgrade on same card must fail")
  assertEq(err, "already_upgraded", "Error must be already_upgraded")
  assertEq(card.chipBonus, initialBonus + 6, "Card chipBonus must remain 6")
end)

-- g. seed sama menghasilkan peta, urutan musuh, dan isi reward yang sama
test("Deterministic seed produces identical map, enemies, and rewards", function()
  local seed = 987654

  local runA = Run.new(seed)
  local runB = Run.new(seed)

  -- Compare generated map nodes
  assertEq(#runA.map.startNodes, #runB.map.startNodes, "Start nodes count must match")
  for id, nodeA in pairs(runA.map.nodes) do
    local nodeB = runB.map.nodes[id]
    assertTrue(nodeB ~= nil, "Node " .. id .. " must exist in both maps")
    assertEq(nodeA.type, nodeB.type, "Node " .. id .. " type must match")
  end

  -- Compare enemy RNG generation
  local pool = {"rookie_gambler", "shill", "card_sharp", "the_house"}
  local enemyA = pool[runA.rng:random(1, #pool)]
  local enemyB = pool[runB.rng:random(1, #pool)]
  assertEq(enemyA, enemyB, "Enemy selection with same seed must match")

  -- Compare reward coin roll
  local rewardA = runA:applyReward('fight_coins')
  local rewardB = runB:applyReward('fight_coins')
  assertEq(rewardA, rewardB, "Fight coin roll with same seed must match")
  assertEq(runA.coins, runB.coins, "Run coins after identical rewards must match")
end)

print(string.format("All %d tests in core/run.lua passed successfully!\n", passedCount))
