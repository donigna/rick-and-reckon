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

print(string.format("Tests finished: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
