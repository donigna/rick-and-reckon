package.path = package.path .. ";./?.lua;./lib/?.lua"

local DataLoader = require("core.data_loader")
local Deck = require("core.deck")
local Scoring = require("core.scoring")
local RNG = require("core.rng")
local Battle = require("core.battle")
local EnemyAI = require("core.enemy_ai")
local RelicManager = require("core.relic_manager")

local data = DataLoader.load("data")
local cfg = data.config

-- Parse CLI arguments
local args = {
  battles = 10000,
  bot = "standard",
  seed = 1
}

local i = 1
while i <= #arg do
  if arg[i] == "--battles" and arg[i+1] then
    args.battles = tonumber(arg[i+1])
    i = i + 2
  elseif arg[i] == "--bot" and arg[i+1] then
    args.bot = arg[i+1]
    i = i + 2
  elseif arg[i] == "--seed" and arg[i+1] then
    args.seed = tonumber(arg[i+1])
    i = i + 2
  else
    i = i + 1
  end
end

local normalEnemies = {}
for _, e in ipairs(data.enemies) do
  if e.pool == "normal" then
    table.insert(normalEnemies, e.id)
  end
end

-- Bot decision logic
local function chooseAction(policy, battle)
  local total = battle:getTotalValue()
  local limit = battle.bustLimit

  if policy == "cautious" then
    if total >= 15 and battle:canStand() then
      return "stand"
    elseif battle:canHit() then
      return "hit"
    else
      return "stand"
    end

  elseif policy == "standard" then
    if total >= 17 and battle:canStand() then
      return "stand"
    elseif battle:canHit() then
      return "hit"
    else
      return "stand"
    end

  elseif policy == "greedy" then
    if total >= 19 and battle:canStand() then
      return "stand"
    elseif battle:canHit() then
      return "hit"
    else
      return "stand"
    end

  elseif policy == "adaptive" then
    if battle:canPeek() and not battle.peeked then
      return "peek"
    end

    if battle.peeked and battle.peekedCard then
      local d = battle.peekedCard.def
      local v = (d.id == "ace") and 1 or d.value
      if total + v > limit then
        if battle.relicSet["loaded_dice"] and not battle.relicState.loaded_dice_used_turn then
          return "send_to_bottom"
        elseif battle:canStand() then
          return "stand"
        end
      else
        return "hit"
      end
    end

    local bc = battle:getBustChance()
    local threshold = 0.38
    local enemyIntent = battle.enemy.intent
    if enemyIntent and (enemyIntent.damage or 0) >= battle.player.hp then
      threshold = 0.48
    elseif battle.enemy.hp <= 15 then
      threshold = 0.30
    end

    if bc >= threshold and battle:canStand() then
      return "stand"
    elseif battle:canHit() then
      return "hit"
    else
      return "stand"
    end
  end

  if battle:canStand() then return "stand" else return "hit" end
end

local function simulateBattle(botPolicy, relicId, enemyId, rng, initialDeck, initialHp)
  local deckCards = initialDeck or cfg.startingDeck
  local rngDeck = Deck.new(deckCards, rng)
  local relics = relicId and { relicId } or {}
  local enemy = EnemyAI.new(enemyId)

  local battle = Battle.new({
    deck = rngDeck,
    relics = relics,
    enemy = enemy,
    rng = rng,
    playerHp = initialHp or cfg.player.maxHp
  })

  battle.deck:resetForBattle()

  local turns = 0
  local totalDamage = 0
  local standCount = 0
  local bustCount = 0
  local playerTurnCount = 0
  local perfectCount = 0

  while battle.state ~= "won" and battle.state ~= "lost" and turns < 50 do
    if battle.state == "player_turn" then
      playerTurnCount = playerTurnCount + 1
      while battle.state == "player_turn" do
        local action = chooseAction(botPolicy, battle)
        if action == "peek" then
          battle:peek()
        elseif action == "send_to_bottom" then
          battle:sendPeekToBottom()
        elseif action == "hit" then
          local _, res = battle:hit()
          if res == "busted" then
            bustCount = bustCount + 1
            break
          end
        elseif action == "stand" then
          local score = battle:stand()
          if score then
            totalDamage = totalDamage + score.damage
            standCount = standCount + 1
            if score.perfect then
              perfectCount = perfectCount + 1
            end
          end
          break
        end
      end

      if battle.state == "enemy_turn" then
        battle:executeEnemyTurn()
        turns = turns + 1
      end
    end
  end

  return {
    won = (battle.state == "won"),
    turns = turns,
    damage = totalDamage,
    standCount = standCount,
    bustCount = bustCount,
    playerTurns = playerTurnCount,
    perfectCount = perfectCount,
    endHp = battle.player.hp,
    endDeck = rngDeck.allCards
  }
end

local function simulateRun(botPolicy, relicId, rng)
  local hp = cfg.player.maxHp
  local deck = {}
  for _, id in ipairs(cfg.startingDeck) do
    table.insert(deck, Deck.createInstance(id))
  end

  local floors = {
    "normal", "normal", "normal", "rest", "normal", "rest", "rest", "boss"
  }

  local totalTurns = 0
  local totalBusts = 0
  local totalPlayerTurns = 0
  local totalDamage = 0
  local totalStands = 0

  for floorNum, nodeType in ipairs(floors) do
    if nodeType == "normal" or nodeType == "boss" then
      local enemyId
      if nodeType == "boss" then
        enemyId = "the_house"
      else
        enemyId = normalEnemies[rng:random(1, #normalEnemies)]
      end

      local res = simulateBattle(botPolicy, relicId, enemyId, rng, deck, hp)
      totalTurns = totalTurns + res.turns
      totalBusts = totalBusts + res.bustCount
      totalPlayerTurns = totalPlayerTurns + res.playerTurns
      totalDamage = totalDamage + res.damage
      totalStands = totalStands + res.standCount
      hp = res.endHp
      deck = res.endDeck

      if not res.won then
        return {
          won = false,
          floorReached = floorNum,
          turns = totalTurns,
          bustCount = totalBusts,
          playerTurns = totalPlayerTurns,
          totalDamage = totalDamage,
          standCount = totalStands
        }
      end

    elseif nodeType == "rest" then
      -- Heal 30% Max HP
      hp = math.min(cfg.player.maxHp, hp + math.floor(cfg.player.maxHp * cfg.rest.healPctMaxHp))
    end
  end

  return {
    won = true,
    floorReached = 8,
    turns = totalTurns,
    bustCount = totalBusts,
    playerTurns = totalPlayerTurns,
    totalDamage = totalDamage,
    standCount = totalStands
  }
end

-- Run simulation
print(string.format("=== Simulator: Running %d battles/runs (Seed: %d) ===", args.battles, args.seed))

local botsToTest = {}
if args.bot == "all" then
  botsToTest = { "cautious", "standard", "greedy", "adaptive" }
else
  botsToTest = { args.bot }
end

local botStats = {}

for _, bot in ipairs(botsToTest) do
  local rng = RNG.new(args.seed)
  local totalWins = 0
  local totalBusts = 0
  local totalPlayerTurns = 0
  local totalTurns = 0
  local totalDamage = 0
  local totalStands = 0

  for b = 1, args.battles do
    -- Simulate Act 1 run with random MVP relic
    local mvpPool = RelicManager.getMvpPool()
    local chosenRelic = mvpPool[rng:random(1, #mvpPool)]
    local runRes = simulateRun(bot, chosenRelic, rng)

    if runRes.won then
      totalWins = totalWins + 1
    end
    totalBusts = totalBusts + runRes.bustCount
    totalPlayerTurns = totalPlayerTurns + runRes.playerTurns
    totalTurns = totalTurns + runRes.turns
    totalDamage = totalDamage + runRes.totalDamage
    totalStands = totalStands + runRes.standCount
  end

  local bustRate = totalPlayerTurns > 0 and (totalBusts / totalPlayerTurns) or 0
  local winRate = totalWins / args.battles
  local turnsPerFight = totalTurns / (args.battles * 5) -- avg 5 fights per run
  local avgDamagePerStand = totalStands > 0 and (totalDamage / totalStands) or 0

  botStats[bot] = {
    bustRate = bustRate,
    winRate = winRate,
    turnsPerFight = turnsPerFight,
    avgDamage = avgDamagePerStand
  }
end

-- If testing standard, also test cautious & greedy to check winRateGap
if not botStats["cautious"] or not botStats["greedy"] then
  for _, bName in ipairs({ "cautious", "greedy" }) do
    if not botStats[bName] then
      local rng = RNG.new(args.seed + 100)
      local wins = 0
      local busts = 0
      local playerTurns = 0
      local turns = 0
      local count = math.min(args.battles, 5000)
      for b = 1, count do
        local mvpPool = RelicManager.getMvpPool()
        local chosenRelic = mvpPool[rng:random(1, #mvpPool)]
        local res = simulateRun(bName, chosenRelic, rng)
        if res.won then wins = wins + 1 end
        busts = busts + res.bustCount
        playerTurns = playerTurns + res.playerTurns
        turns = turns + res.turns
      end
      botStats[bName] = {
        bustRate = playerTurns > 0 and (busts / playerTurns) or 0,
        winRate = wins / count,
        turnsPerFight = turns / (count * 5)
      }
    end
  end
end

-- Relic damage lift test
local relicLiftStats = {}
local baseDmgTotal = 0
local baseStands = 0
local rngRelic = RNG.new(args.seed + 500)
local testBattles = math.min(args.battles, 5000)

for b = 1, testBattles do
  local eId = normalEnemies[rngRelic:random(1, #normalEnemies)]
  local res = simulateBattle("standard", nil, eId, rngRelic)
  baseDmgTotal = baseDmgTotal + res.damage
  baseStands = baseStands + res.standCount
end
local baselineAvgDmg = baseStands > 0 and (baseDmgTotal / baseStands) or 1

local mvpPool = RelicManager.getMvpPool()
for _, rId in ipairs(mvpPool) do
  local rngR = RNG.new(args.seed + 500)
  local rDmgTotal = 0
  local rStands = 0
  for b = 1, testBattles do
    local eId = normalEnemies[rngR:random(1, #normalEnemies)]
    local res = simulateBattle("standard", rId, eId, rngR)
    rDmgTotal = rDmgTotal + res.damage
    rStands = rStands + res.standCount
  end
  local rAvg = rStands > 0 and (rDmgTotal / rStands) or 0
  local lift = (rAvg - baselineAvgDmg) / baselineAvgDmg
  relicLiftStats[rId] = { avgDamage = rAvg, lift = lift }
end

-- Report
print("\n=======================================================")
print("             SIMULATION RESULTS & TARGET AUDIT          ")
print("=======================================================")

local std = botStats["standard"] or {}
local cautious = botStats["cautious"] or {}
local greedy = botStats["greedy"] or {}
local winRateGap = math.abs((cautious.winRate or 0) - (greedy.winRate or 0))

local function statusStr(val, minT, maxT)
  if val >= minT and val <= maxT then
    return "[OK]"
  else
    return "[DEVIATION]"
  end
end

print(string.format("1. Standard Bot Bust Rate:     %.1f%%  (Target: %.1f%% - %.1f%%)  %s",
  (std.bustRate or 0) * 100, cfg.simTargets.standardBotBustRate[1] * 100, cfg.simTargets.standardBotBustRate[2] * 100,
  statusStr(std.bustRate or 0, cfg.simTargets.standardBotBustRate[1], cfg.simTargets.standardBotBustRate[2])))

print(string.format("2. Turns Per Fight:            %.2f   (Target: %.1f - %.1f)          %s",
  std.turnsPerFight or 0, cfg.simTargets.turnsPerFight[1], cfg.simTargets.turnsPerFight[2],
  statusStr(std.turnsPerFight or 0, cfg.simTargets.turnsPerFight[1], cfg.simTargets.turnsPerFight[2])))

print(string.format("3. Standard Bot Win Rate:      %.1f%%  (Target: %.1f%% - %.1f%%)  %s",
  (std.winRate or 0) * 100, cfg.simTargets.standardBotWinRate[1] * 100, cfg.simTargets.standardBotWinRate[2] * 100,
  statusStr(std.winRate or 0, cfg.simTargets.standardBotWinRate[1], cfg.simTargets.standardBotWinRate[2])))

print(string.format("4. Cautious vs Greedy Win Gap: %.1f%%  (Target: <= %.1f%%)         %s",
  winRateGap * 100, cfg.simTargets.cautiousVsGreedyWinRateGapMax * 100,
  (winRateGap <= cfg.simTargets.cautiousVsGreedyWinRateGapMax) and "[OK]" or "[DEVIATION]"))

print("\nBot Comparison:")
for bName, s in pairs(botStats) do
  print(string.format("  - %-10s: Win Rate: %5.1f%% | Bust Rate: %5.1f%% | Turns/Fight: %.2f",
    bName, (s.winRate or 0) * 100, (s.bustRate or 0) * 100, s.turnsPerFight or 0))
end

print("\nRelic Damage Lift (Baseline: " .. string.format("%.2f", baselineAvgDmg) .. " dmg/stand):")
for rId, st in pairs(relicLiftStats) do
  local liftPct = st.lift * 100
  print(string.format("  - %-15s: Avg Dmg: %5.2f | Lift: %+5.1f%%",
    rId, st.avgDamage, liftPct))
end
print("=======================================================\n")
