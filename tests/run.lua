-- Test runner for Risk & Reckon
package.path = package.path .. ";./?.lua;./lib/?.lua"

local json = require("lib.json")
local DataLoader = require("core.data_loader")
local RNG = require("core.rng")

local passed = 0
local failed = 0

local function assert_eq(desc, actual, expected)
  if actual == expected then
    passed = passed + 1
  else
    failed = failed + 1
    print(string.format("FAIL [%s]: expected %s, got %s", desc, tostring(expected), tostring(actual)))
  end
end

local function assert_true(desc, condition)
  if condition then
    passed = passed + 1
  else
    failed = failed + 1
    print(string.format("FAIL [%s]: condition not true", desc))
  end
end

print("=== Running T01 Tests: Setup, DataLoader, RNG ===")

-- 1. DataLoader test
local data = DataLoader.load("data")
assert_true("cards loaded", #data.cards > 0)
assert_true("cardsById n10 exists", data.cardsById["n10"] ~= nil)
assert_true("relics loaded", #data.relics > 0)
assert_true("relicsById lucky_seven exists", data.relicsById["lucky_seven"] ~= nil)
assert_true("enemies loaded", #data.enemies > 0)
assert_true("config loaded", data.config.battle.bustLimit == 21)

-- 2. RNG deterministic sequence test
local rng1 = RNG.new(42)
local seq1 = {}
for i = 1, 10 do
  table.insert(seq1, rng1:random(1, 100))
end

local rng2 = RNG.new(42)
local seq2 = {}
for i = 1, 10 do
  table.insert(seq2, rng2:random(1, 100))
end

for i = 1, 10 do
  assert_eq("RNG deterministic at " .. i, seq1[i], seq2[i])
end

-- 3. RNG float bounds
local rng3 = RNG.new(12345)
for i = 1, 50 do
  local r = rng3:random()
  assert_true("RNG float in [0, 1)", r >= 0 and r < 1)
end

-- 4. RNG shuffle preserves items
local list1 = {1, 2, 3, 4, 5, 6, 7, 8}
local list2 = {1, 2, 3, 4, 5, 6, 7, 8}
rng1:shuffle(list1)
rng2:shuffle(list2)
for i = 1, #list1 do
  assert_eq("Shuffle deterministic at " .. i, list1[i], list2[i])
end

print("=== Running T02 Tests: Deck ===")
local Deck = require("core.deck")
Deck.resetUid()

local startingDeck = data.config.startingDeck
local deck = Deck.new(startingDeck, RNG.new(100))
assert_eq("Starting deck size", #deck.allCards, 12)

-- Reset for battle
deck:resetForBattle()
assert_eq("Draw pile initialized", #deck.drawPile, 12)
assert_eq("Discard pile empty", #deck.discardPile, 0)
assert_eq("Exhaust pile empty", #deck.exhaustPile, 0)

-- Draw until empty
local drawnCards = {}
while deck:canDraw() do
  local c = deck:draw()
  table.insert(drawnCards, c)
end
assert_eq("Drawn all cards", #drawnCards, 12)
assert_eq("Draw pile empty now", #deck.drawPile, 0)
assert_true("Draw from empty returns nil", deck:draw() == nil)

-- Discard half, simulate Table keeping the other half
local tableCards = {}
for i = 1, 6 do
  table.insert(tableCards, drawnCards[i])
end
for i = 7, 12 do
  deck:discard(drawnCards[i])
end
assert_eq("Discard pile has 6", #deck.discardPile, 6)

-- Drawing should reshuffle ONLY discard pile (6 cards), Table cards (6) must NOT be included
local reshuffledDrawn = {}
while deck:canDraw() do
  table.insert(reshuffledDrawn, deck:draw())
end
assert_eq("Reshuffled draw count", #reshuffledDrawn, 6)
assert_eq("Discard pile empty after reshuffle", #deck.discardPile, 0)
assert_eq("Table cards still untouched", #tableCards, 6)

print("=== Running T03 Tests: Scoring ===")
local Scoring = require("core.scoring")

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then error("Could not open " .. path) end
  local content = f:read("*a")
  f:close()
  return content
end

local scoringJson = json.decode(readFile("tests/scoring_cases.json"))

for _, case in ipairs(scoringJson.cases) do
  local ctx = {}
  if case.bustLimit then
    ctx.bustLimit = case.bustLimit
  end
  local result = Scoring.compute(case.table, case.relics or {}, ctx)
  for k, expectedVal in pairs(case.expect) do
    local actualVal = result[k]
    if type(expectedVal) == "number" and type(actualVal) == "number" then
      assert_true(string.format("%s: %s", case.name, k), math.abs(actualVal - expectedVal) < 1e-6)
    else
      assert_eq(string.format("%s: %s", case.name, k), actualVal, expectedVal)
    end
  end
end

print("=== Running T04 Tests: Battle Flow & Bust Chance ===")
local Battle = require("core.battle")

-- 1. Bust Chance Cases
for _, case in ipairs(scoringJson.bustChanceCases or {}) do
  local battle = Battle.new()
  battle.bustLimit = case.bustLimit
  -- Setup table with cards matching tableValue
  -- If tableValue is 15, we can use n10 + n5
  battle.table = { Deck.createInstance("n10"), Deck.createInstance("n5") }
  assert_eq(case.name .. " table value", battle:getTotalValue(), case.tableValue)

  battle.deck.drawPile = {}
  for _, cid in ipairs(case.drawPile) do
    table.insert(battle.deck.drawPile, Deck.createInstance(cid))
  end

  local bc = battle:getBustChance()
  assert_true(case.name .. " bust chance", math.abs(bc - case.expectBustChance) < 1e-6)
end

-- 2. Battle Flow Cases
for _, case in ipairs(scoringJson.battleFlowCases or {}) do
  local battle = Battle.new({ relics = case.relics or {} })
  battle.deck.drawPile = {}
  local lastScore = nil

  for _, step in ipairs(case.script) do
    if step:sub(1, 5) == "draw " then
      local cid = step:sub(6)
      battle:hit(Deck.createInstance(cid))
    elseif step == "stand" then
      lastScore = battle:stand()
    end
  end

  local exp = case.expect
  if exp.tableAtStand then
    local ids = {}
    for _, c in ipairs(battle.table) do
      table.insert(ids, c.def.id)
    end
    assert_eq(case.name .. " table size", #ids, #exp.tableAtStand)
    for i, wantId in ipairs(exp.tableAtStand) do
      assert_eq(case.name .. " table card " .. i, ids[i], wantId)
    end
  end

  if exp.tableAfter then
    local ids = {}
    for _, c in ipairs(battle.table) do
      table.insert(ids, c.def.id)
    end
    assert_eq(case.name .. " tableAfter size", #ids, #exp.tableAfter)
    for i, wantId in ipairs(exp.tableAfter) do
      assert_eq(case.name .. " tableAfter card " .. i, ids[i], wantId)
    end
  end

  if exp.totalValue ~= nil then
    assert_eq(case.name .. " totalValue", battle:getTotalValue(), exp.totalValue)
  end

  if exp.damage ~= nil then
    local dmg = lastScore and lastScore.damage or 0
    assert_eq(case.name .. " damage", dmg, exp.damage)
  end

  if exp.block ~= nil then
    local blk = lastScore and lastScore.block or 0
    assert_eq(case.name .. " block", blk, exp.block)
  end

  if exp.busted ~= nil then
    assert_eq(case.name .. " busted", battle.busted, exp.busted)
  end

  if exp.turnEnds ~= nil then
    assert_eq(case.name .. " turnEnds", battle.turnEnds, exp.turnEnds)
  end

  if exp.discardContains ~= nil then
    local found = false
    for _, c in ipairs(battle.deck.discardPile) do
      if c.def.id == exp.discardContains then
        found = true
        break
      end
    end
    assert_true(case.name .. " discardContains " .. exp.discardContains, found)
  end
end

print("=== Running T05 Tests: Relic Manager & 6 MVP Relics ===")
local RelicManager = require("core.relic_manager")

-- 1. MVP pool check (R-060: mvp:false must not appear in MVP pool)
local mvpPool = RelicManager.getMvpPool()
assert_eq("MVP pool size", #mvpPool, 6)
local mvpSet = {}
for _, id in ipairs(mvpPool) do mvpSet[id] = true end
assert_true("lucky_seven in MVP", mvpSet["lucky_seven"])
assert_true("pair_power in MVP", mvpSet["pair_power"])
assert_true("underdog_badge in MVP", mvpSet["underdog_badge"])
assert_true("safety_helmet in MVP", mvpSet["safety_helmet"])
assert_true("loaded_dice in MVP", mvpSet["loaded_dice"])
assert_true("vampiric_chip in MVP", mvpSet["vampiric_chip"])
assert_true("extended_limit NOT in MVP", not mvpSet["extended_limit"])
assert_true("vip_pass NOT in MVP", not mvpSet["vip_pass"])

-- 2. Test Lucky Seven
local bLucky = Battle.new({ relics = { "lucky_seven" } })
bLucky.table = { Deck.createInstance("n7") }
local scLucky = Scoring.compute(bLucky.table, bLucky.relics)
assert_eq("Lucky Seven adds +1 addMult", scLucky.addMult, 2)

-- 3. Test Pair Power
local bPair = Battle.new({ relics = { "pair_power" } })
bPair.table = { Deck.createInstance("n5"), Deck.createInstance("n5") }
local scPair = Scoring.compute(bPair.table, bPair.relics)
assert_eq("Pair Power adds 15 chips", scPair.chips, 25) -- 5 + 5 + 15 = 25

-- 4. Test Underdog Badge
local bUnderdog = Battle.new({ relics = { "underdog_badge" } })
bUnderdog.table = { Deck.createInstance("n10"), Deck.createInstance("n5") }
local scUnderdog = Scoring.compute(bUnderdog.table, bUnderdog.relics)
assert_eq("Underdog Badge mulMult 2.5", scUnderdog.mulMult, 2.5)

-- 5. Test Safety Helmet
local bHelmet = Battle.new({ relics = { "safety_helmet" } })
bHelmet:hit(Deck.createInstance("n10"))
bHelmet:hit(Deck.createInstance("n10"))
local cardBust, statusBust = bHelmet:hit(Deck.createInstance("n5"))
assert_eq("Safety Helmet cancels bust status", statusBust, "bust_canceled")
assert_eq("Safety Helmet table size", #bHelmet.table, 2)
assert_eq("Safety Helmet turn not ended", bHelmet.turnEnds, false)

-- Second bust in same battle must NOT be canceled
local cardBust2, statusBust2 = bHelmet:hit(Deck.createInstance("n5"))
assert_eq("Second bust in battle NOT canceled", statusBust2, "busted")
assert_eq("Bust ends turn", bHelmet.turnEnds, true)

-- 6. Test Loaded Dice
local bDice = Battle.new({ relics = { "loaded_dice" } })
assert_eq("Loaded Dice adds +2 peek charges", bDice.peekCharges, 4)
bDice.deck.drawPile = { Deck.createInstance("n10"), Deck.createInstance("n2") }
local peeked = bDice:peek()
assert_eq("Peeked top card", peeked.def.id, "n10")
local okSend = bDice:sendPeekToBottom()
assert_true("sendPeekToBottom success", okSend)
assert_eq("New top card is n2", bDice.deck.drawPile[1].def.id, "n2")
assert_eq("Bottom card is n10", bDice.deck.drawPile[2].def.id, "n10")
-- Second send in same turn should fail
local okSend2 = bDice:sendPeekToBottom()
assert_true("Cannot send twice in same turn", not okSend2)

-- 7. Test Vampiric Chip
local bVamp = Battle.new({ relics = { "vampiric_chip" }, playerHp = 50, playerMaxHp = 70 })
bVamp.table = { Deck.createInstance("n10"), Deck.createInstance("ace") } -- 10 + 11 = 21 (Perfect)
bVamp:stand()
assert_eq("Vampiric Chip heals 5 HP on Perfect", bVamp.player.hp, 55)

print("=== Running T06 Tests: Special Cards ===")

-- 1. Feather Exhaust
local deckFeather = Deck.new({"feather", "n5", "n10"}, RNG.new(1))
local bFeather = Battle.new({ deck = deckFeather, rng = RNG.new(1) })
bFeather.deck.drawPile = {}
bFeather:hit(deckFeather.allCards[1]) -- feather
bFeather:hit(deckFeather.allCards[2]) -- n5
bFeather:stand()
bFeather:cleanUp()
assert_eq("Feather in exhaust pile", #bFeather.deck.exhaustPile, 1)
assert_eq("Exhaust card is feather", bFeather.deck.exhaustPile[1].def.id, "feather")
assert_eq("n5 in discard pile", #bFeather.deck.discardPile, 1)

-- Next battle: feather returns to draw pile
bFeather.deck:resetForBattle()
assert_eq("Next battle draw pile size", #bFeather.deck.drawPile, 3)
assert_eq("Exhaust pile cleared", #bFeather.deck.exhaustPile, 0)

-- 2. Golden Ticket Coins
local bTicket = Battle.new({ playerCoins = 0 })
bTicket.deck.drawPile = {}
bTicket:hit(Deck.createInstance("golden_ticket"))
bTicket:hit(Deck.createInstance("n10"))
bTicket:stand()
assert_eq("Golden Ticket awarded 12 coins on stand", bTicket.player.coins, 12)

-- Golden Ticket on Bust awards 0 coins
local bTicketBust = Battle.new({ playerCoins = 0 })
bTicketBust.deck.drawPile = {}
bTicketBust:hit(Deck.createInstance("golden_ticket"))
bTicketBust:hit(Deck.createInstance("n10"))
bTicketBust:hit(Deck.createInstance("n10")) -- 5 + 10 + 10 = 25 (Bust!)
assert_eq("Golden ticket on bust awarded 0 coins", bTicketBust.player.coins, 0)

-- 3. Glass Card shatter on Stand and on Bust
-- Mock RNG that returns 0.1 (< 0.25 -> shatter)
local mockShatterRNG = { random = function() return 0.1 end }
local deckGlass1 = Deck.new({"glass", "n10"})
local bGlassStand = Battle.new({ deck = deckGlass1, rng = mockShatterRNG })
bGlassStand.deck.drawPile = {}
local glassInst1 = deckGlass1.allCards[1]
bGlassStand:hit(glassInst1)
bGlassStand:stand()
bGlassStand:cleanUp()
assert_eq("Shattered glass removed from deck on Stand", #deckGlass1.allCards, 1)

-- Shatter on Bust
local deckGlass2 = Deck.new({"glass", "n10", "n10"})
local bGlassBust = Battle.new({ deck = deckGlass2, rng = mockShatterRNG })
bGlassBust.deck.drawPile = {}
local glassInst2 = deckGlass2.allCards[1]
bGlassBust:hit(glassInst2)
bGlassBust:hit(deckGlass2.allCards[2])
bGlassBust:hit(deckGlass2.allCards[3]) -- 4 + 10 + 10 = 24 (Bust!)
assert_true("Bust registered", bGlassBust.busted)
bGlassBust:cleanUp()
assert_eq("Shattered glass removed from deck on Bust", #deckGlass2.allCards, 2)

-- Mock RNG that returns 0.9 (> 0.25 -> survive)
local mockSurviveRNG = { random = function() return 0.9 end }
local deckGlass3 = Deck.new({"glass", "n10"})
local bGlassSurvive = Battle.new({ deck = deckGlass3, rng = mockSurviveRNG })
bGlassSurvive.deck.drawPile = {}
bGlassSurvive:hit(deckGlass3.allCards[1])
bGlassSurvive:stand()
bGlassSurvive:cleanUp()
assert_eq("Surviving glass card stays in deck", #deckGlass3.allCards, 2)
assert_eq("Surviving glass card in discard pile", #deckGlass3.discardPile, 1)

-- 4. Eraser
local bEraser = Battle.new()
bEraser.deck.drawPile = {}
bEraser:hit(Deck.createInstance("n5"))
bEraser:hit(Deck.createInstance("eraser"))
assert_eq("Eraser removed n5 from table", #bEraser.table, 1)
assert_eq("Table contains eraser only", bEraser.table[1].def.id, "eraser")
assert_eq("Discard contains n5", bEraser.deck.discardPile[1].def.id, "n5")

-- Eraser drawn as first card does not error and leaves eraser
local bEraserFirst = Battle.new()
bEraserFirst.deck.drawPile = {}
bEraserFirst:hit(Deck.createInstance("eraser"))
assert_eq("Eraser as first card stays on table", #bEraserFirst.table, 1)
assert_eq("Discard empty", #bEraserFirst.deck.discardPile, 0)

-- 5. Dud (Curse) cannot form pair
local bDud = Battle.new({ relics = { "pair_power" } })
bDud.table = { Deck.createInstance("dud"), Deck.createInstance("dud") }
local scDud = Scoring.compute(bDud.table, bDud.relics)
assert_eq("Dud cards do not form pair", scDud.chips, 0)

-- 6. Card Upgrade
local deckUp = Deck.new({"n5"})
local cardToUp = deckUp.allCards[1]
assert_true("Can upgrade once", deckUp:canUpgrade(cardToUp))
assert_true("Upgrade succeeds", deckUp:upgradeCard(cardToUp))
assert_eq("Chip bonus is 6", cardToUp.chipBonus, 6)
assert_true("Cannot upgrade twice", not deckUp:canUpgrade(cardToUp))

print("=== Running T07 Tests: Enemy AI & Boss Phase ===")
local EnemyAI = require("core.enemy_ai")

-- 1. Rookie Gambler loop
local rookie = EnemyAI.new("rookie_gambler")
assert_eq("Rookie intent 1", rookie.intent.type, "attack")
assert_eq("Rookie damage 1", rookie.intent.damage, 5)
rookie:advanceIntent()
assert_eq("Rookie intent 2", rookie.intent.type, "attack")
assert_eq("Rookie damage 2", rookie.intent.damage, 7)
rookie:advanceIntent()
assert_eq("Rookie loop back to intent 1", rookie.intent.damage, 5)

-- 2. Croupier 3-step loop
local croupier = EnemyAI.new("croupier")
assert_eq("Croupier step 1", croupier.intent.damage, 7)
croupier:advanceIntent()
assert_eq("Croupier step 2", croupier.intent.damage, 7)
croupier:advanceIntent()
assert_eq("Croupier step 3", croupier.intent.type, "heavy_attack")
assert_eq("Croupier heavy damage", croupier.intent.damage, 14)
croupier:advanceIntent()
assert_eq("Croupier loops to step 1", croupier.intent.damage, 7)

-- 3. Loan Shark Squeeze in Battle
local loanShark = EnemyAI.new("loan_shark")
local bShark = Battle.new({ enemy = loanShark })
assert_eq("Loan shark start intent", bShark.enemy.intent.type, "attack")
-- Advance to squeeze
bShark.enemy:advanceIntent()
assert_eq("Loan shark second intent", bShark.enemy.intent.type, "squeeze")
bShark.state = "enemy_turn"
bShark:executeEnemyTurn()
assert_eq("Player bust limit reduced to 19 after Squeeze", bShark.bustLimit, 19)

-- 4. Shill Curse in Battle
local shill = EnemyAI.new("shill")
local bShill = Battle.new({ enemy = shill, rng = RNG.new(42) })
local initialDrawCount = #bShill.deck.drawPile
bShill.enemy:advanceIntent() -- advances to curse
assert_eq("Shill intent is curse", bShill.enemy.intent.type, "curse")
bShill.state = "enemy_turn"
bShill:executeEnemyTurn()
assert_eq("Draw pile increased by 1 Dud card", #bShill.deck.drawPile, initialDrawCount + 1)
local hasDud = false
for _, c in ipairs(bShill.deck.drawPile) do
  if c.def.id == "dud" then hasDud = true break end
end
assert_true("Draw pile contains Dud", hasDud)

-- 5. Boss THE HOUSE phase change & pattern reset
local boss = EnemyAI.new("the_house")
assert_eq("Boss max HP", boss.maxHp, 180)
assert_eq("Boss initial intent", boss.intent.type, "attack")
assert_eq("Boss initial damage", boss.intent.damage, 10)

boss:advanceIntent()
assert_eq("Boss step 2 intent", boss.intent.type, "squeeze")

-- Now damage boss to <= 50% HP (90 HP or less)
boss.hp = 90
boss:advanceIntent()
-- On phase change, pattern resets to index 1 of Phase 2
assert_eq("Boss phase 2 currentPhaseIndex", boss.currentPhaseIndex, 2)
assert_eq("Boss phase 2 step 1 intent", boss.intent.type, "attack")
assert_eq("Boss phase 2 step 1 damage", boss.intent.damage, 14)

boss:advanceIntent()
assert_eq("Boss phase 2 step 2 intent", boss.intent.type, "curse")

boss:advanceIntent()
assert_eq("Boss phase 2 step 3 intent", boss.intent.type, "curse")

boss:advanceIntent()
assert_eq("Boss phase 2 loops to step 1", boss.intent.damage, 14)

print("=== Running T08 Tests: Map Generation ===")
local MapGen = require("core.map_gen")

-- 1. Deterministic generation from same seed
local map1 = MapGen.generate(12345)
local map2 = MapGen.generate(12345)
assert_eq("Same seed produces same node count", #map1.nodes, #map2.nodes)
for id, node in pairs(map1.nodes) do
    local n2 = map2.nodeById[id]
    assert_true("Node " .. id .. " same type", n2 and n2.type == node.type)
    assert_true("Node " .. id .. " same floor", n2 and n2.floor == node.floor)
    assert_true("Node " .. id .. " same lane", n2 and n2.lane == node.lane)
end

-- 2. All nodes reachable from some start
local reachable = {}
local function markReachable(nodeId)
    if reachable[nodeId] then return end
    reachable[nodeId] = true
    local node = map1.nodeById[nodeId]
    for _, connId in ipairs(node.connections) do
        markReachable(connId)
    end
end
for _, startId in ipairs(map1.startNodes) do
    markReachable(startId)
end
for id, _ in pairs(map1.nodes) do
    assert_true("Node " .. id .. " is reachable", reachable[id])
end

-- 3. Floor structure verification
local floorCounts = {}
for _, node in pairs(map1.nodes) do
    floorCounts[node.floor] = (floorCounts[node.floor] or 0) + 1
end
assert_true("Floor 1 has 3 fight nodes", floorCounts[1] == 3)
assert_true("Floor 7 has rest nodes", floorCounts[7] >= 1)
assert_true("Floor 8 has 1 boss node", floorCounts[8] == 1)

-- 4. Check fixed floor types
for _, startId in ipairs(map1.startNodes) do
    local node = map1.nodeById[startId]
    assert_eq("Start node is fight", node.type, "fight")
end
local boss = map1.nodeById[map1.bossNode]
assert_eq("Boss node type", boss.type, "boss")
assert_eq("Boss node floor", boss.floor, 8)
assert_eq("Boss node lane", boss.lane, 3)

-- 5. Floor 7 all rest
for _, node in pairs(map1.nodes) do
    if node.floor == 7 then
        assert_eq("Floor 7 node is rest", node.type, "rest")
    end
end

-- 6. Connections only to same/adjacent lane and next floor
for _, node in pairs(map1.nodes) do
    for _, connId in ipairs(node.connections) do
        local target = map1.nodeById[connId]
        assert_true("Connection to next floor", target.floor == node.floor + 1)
        assert_true("Connection to same/adjacent lane", math.abs(target.lane - node.lane) <= 1)
    end
end

-- 7. No crossing lines (connections from different source nodes must not cross)
local function checkCrossing(floor)
    local conns = {}
    for _, node in pairs(map1.nodes) do
        if node.floor == floor then
            for _, connId in ipairs(node.connections) do
                local target = map1.nodeById[connId]
                table.insert(conns, {from = node.lane, to = target.lane, fromId = node.id})
            end
        end
    end
    -- Sort by from lane, then by to lane (so same-source connections are ordered)
    table.sort(conns, function(a, b)
        if a.from ~= b.from then return a.from < b.from end
        return a.to < b.to
    end)
    -- Check crossing only between connections from DIFFERENT source nodes
    for i = 1, #conns - 1 do
        if conns[i].from ~= conns[i+1].from then
            assert_true("No crossing at floor " .. floor, conns[i].to <= conns[i+1].to)
        end
    end
end
for f = 1, 7 do
    checkCrossing(f)
end

-- 8. Each path has >= 3 fights (floors 1-6)
local function countFightsOnPath(nodeId, fightCount)
    local node = map1.nodeById[nodeId]
    if node.type == "fight" then fightCount = fightCount + 1 end
    if node.type == "boss" then return fightCount >= 3 end
    for _, connId in ipairs(node.connections) do
        if not countFightsOnPath(connId, fightCount) then return false end
    end
    return true
end
for _, startId in ipairs(map1.startNodes) do
    assert_true("Path from " .. startId .. " has >= 3 fights", countFightsOnPath(startId, 0))
end

-- 9. At least 1 shop and 1 rest reachable
local hasShop, hasRest = false, false
for _, node in pairs(map1.nodes) do
    if node.type == "shop" then hasShop = true end
    if node.type == "rest" then hasRest = true end
end
assert_true("At least 1 shop reachable", hasShop)
assert_true("At least 1 rest reachable", hasRest)

-- 10. No consecutive elite/shop/rest on any path
local function checkConsecutive(nodeId, prevType)
    local node = map1.nodeById[nodeId]
    if (node.type == "elite" or node.type == "shop" or node.type == "rest") and node.type == prevType then
        return false
    end
    for _, connId in ipairs(node.connections) do
        if not checkConsecutive(connId, node.type) then return false end
    end
    return true
end
for _, startId in ipairs(map1.startNodes) do
    assert_true("No consecutive blocked types from " .. startId, checkConsecutive(startId, nil))
end

-- 11. Elite nodes have enemyPool = "elite"
for _, node in pairs(map1.nodes) do
    if node.type == "elite" then
        assert_eq("Elite node has elite pool", node.enemyPool, "elite")
    elseif node.type == "fight" then
        assert_eq("Fight node has normal pool", node.enemyPool, "normal")
    elseif node.type == "boss" then
        assert_eq("Boss node has boss pool", node.enemyPool, "boss")
    end
end

-- 12. Test 1000 random seeds all pass constraints
for seed = 1, 1000 do
    local m = MapGen.generate(seed)
    -- Basic structure checks
    assert_true("Seed " .. seed .. " has start nodes", #m.startNodes == 3)
    assert_true("Seed " .. seed .. " has boss", m.nodeById[m.bossNode] ~= nil)
    -- Reachability
    local r = {}
    local function mr(nid)
        if r[nid] then return end
        r[nid] = true
        for _, cid in ipairs(m.nodeById[nid].connections) do mr(cid) end
    end
    for _, sid in ipairs(m.startNodes) do mr(sid) end
    for id, _ in pairs(m.nodes) do assert_true("Seed " .. seed .. " node " .. id .. " reachable", r[id]) end
end

print("=== Running T09 Tests: Elite Battle & Rewards ===")
local Battle = require("core.battle")
local Deck = require("core.deck")
local Scoring = require("core.scoring")
local EnemyAI = require("core.enemy_ai")
local RelicManager = require("core.relic_manager")

-- 1. Elite enemies exist in data
local data = DataLoader.get()
local eliteCount = 0
for _, e in ipairs(data.enemies) do
    if e.pool == "elite" then eliteCount = eliteCount + 1 end
end
assert_eq("Two elite enemies in data", eliteCount, 2)

-- 2. High Roller has ~1.5x HP of normal (Croupier 50 -> ~75, High Roller 66 close)
local hr = data.enemiesById["high_roller"]
assert_true("High Roller is elite", hr.pool == "elite")
assert_true("High Roller HP >= 60", hr.hp >= 60)

-- 3. Card Sharp has ~1.5x HP
local cs = data.enemiesById["card_sharp"]
assert_true("Card Sharp is elite", cs.pool == "elite")
assert_true("Card Sharp HP >= 55", cs.hp >= 55)

-- 4. Elite battle works with EnemyAI
local hrAI = EnemyAI.new("high_roller")
assert_eq("High Roller intent type", hrAI.intent.type, "heavy_attack")

-- 5. Elite reward: coins 30-45 + 3 relic choices (simulated)
local config = data.config.mapGen.eliteRewards
assert_eq("Elite coin range min", config.coins[1], 30)
assert_eq("Elite coin range max", config.coins[2], 45)
assert_eq("Elite relic choices", config.relicChoices, 3)
assert_eq("Elite relic pool", config.relicPool, "mvp")
assert_true("Elite relic must be unowned", config.relicMustBeUnowned)

-- 6. MVP pool has 6 relics for elite rewards
local mvpPool = RelicManager.getMvpPool()
assert_eq("MVP pool size for elite rewards", #mvpPool, 6)

print("=== Running T16b Tests: Settings Logic ===")
local Settings = require("states.settings")

-- 1. Default settings definition
assert_eq("Default width is 1280", Settings.DEFAULT.width, 1280)
assert_eq("Default height is 720", Settings.DEFAULT.height, 720)
assert_eq("Default fullscreen is false", Settings.DEFAULT.fullscreen, false)

-- 2. Preset filtering against desktop dimensions
local presets1080 = Settings.filterPresets(1920, 1080)
assert_eq("1920x1080 desktop yields 3 presets", #presets1080, 3)
assert_eq("First preset is 1280x720", presets1080[1].label, "1280x720")
assert_eq("Second preset is 1600x900", presets1080[2].label, "1600x900")
assert_eq("Third preset is 1920x1080", presets1080[3].label, "1920x1080")

local presets720 = Settings.filterPresets(1280, 720)
assert_eq("1280x720 desktop yields 1 preset", #presets720, 1)
assert_eq("Single preset is 1280x720", presets720[1].label, "1280x720")

local presets1440 = Settings.filterPresets(2560, 1440)
assert_eq("2560x1440 desktop yields all 4 presets", #presets1440, 4)

local presetsSmall = Settings.filterPresets(800, 600)
assert_eq("Very small desktop yields fallback preset", #presetsSmall, 1)
assert_eq("Fallback preset is 1280x720", presetsSmall[1].label, "1280x720")

-- 3. Settings parsing and validation
-- Valid JSON
local parsedValid = Settings.validateAndParse('{"width":1600,"height":900,"fullscreen":true}', 1920, 1080)
assert_eq("Valid parse width", parsedValid.width, 1600)
assert_eq("Valid parse height", parsedValid.height, 900)
assert_eq("Valid parse fullscreen", parsedValid.fullscreen, true)

-- Corrupted JSON
local parsedCorrupt = Settings.validateAndParse('this is not json { [', 1920, 1080)
assert_eq("Corrupt JSON fallback width", parsedCorrupt.width, 1280)
assert_eq("Corrupt JSON fallback height", parsedCorrupt.height, 720)
assert_eq("Corrupt JSON fallback fullscreen", parsedCorrupt.fullscreen, false)

-- Empty / nil input
local parsedNil = Settings.validateAndParse(nil, 1920, 1080)
assert_eq("Nil input fallback width", parsedNil.width, 1280)
local parsedEmpty = Settings.validateAndParse("", 1920, 1080)
assert_eq("Empty input fallback width", parsedEmpty.width, 1280)

-- Exceeding desktop dimensions (e.g. moved monitor to smaller display)
local parsedOversized = Settings.validateAndParse('{"width":9999,"height":9999,"fullscreen":false}', 1920, 1080)
assert_eq("Oversized resolution fallback width", parsedOversized.width, 1280)
assert_eq("Oversized resolution fallback height", parsedOversized.height, 720)

-- Negative or zero resolution
local parsedInvalidNums = Settings.validateAndParse('{"width":-100,"height":0,"fullscreen":false}', 1920, 1080)
assert_eq("Invalid numbers fallback width", parsedInvalidNums.width, 1280)
assert_eq("Invalid numbers fallback height", parsedInvalidNums.height, 720)

-- 4. Serialization and round-trip
local encoded = Settings.serialize({ width = 1600, height = 900, fullscreen = false })
local roundTrip = Settings.validateAndParse(encoded, 1920, 1080)
assert_eq("Round-trip width matches", roundTrip.width, 1600)
assert_eq("Round-trip height matches", roundTrip.height, 900)
assert_eq("Round-trip fullscreen matches", roundTrip.fullscreen, false)

print("=== Running Map Layout & UI Layout Tests ===")
local mapLayoutTest = require("tests.map_layout_test")
mapLayoutTest.run(assert_eq, assert_true)

local layoutTest = require("tests.layout_test")
layoutTest.run(assert_eq, assert_true)

print(string.format("Result: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end

