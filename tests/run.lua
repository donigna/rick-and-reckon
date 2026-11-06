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

print(string.format("Tests finished: %d passed, %d failed", passed, failed))
if failed > 0 then
  os.exit(1)
end
