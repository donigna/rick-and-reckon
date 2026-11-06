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

print(string.format("Tests finished: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
