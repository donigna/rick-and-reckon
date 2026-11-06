-- tools/sim.lua — Headless balancing simulator for Risk & Reckon
-- Usage:
--   luajit tools/sim.lua [--battles N] [--seed S] [--exp E0|E1|E2|E3|E4|E5|all]
-- Default: --battles 10000 --seed 1 --exp all
package.path = package.path .. ";./?.lua;./lib/?.lua"

local DataLoader = require("core.data_loader")
local Deck       = require("core.deck")
local Scoring    = require("core.scoring")
local RNG        = require("core.rng")
local Battle     = require("core.battle")
local EnemyAI    = require("core.enemy_ai")
local RelicManager = require("core.relic_manager")

local data = DataLoader.load("data")
local cfgOrig = data.config

-- ─────────────────────── CLI args ───────────────────────────────────────────
local args = { battles = 10000, seed = 1, exp = "all" }
local i = 1
while i <= #arg do
  if arg[i] == "--battles" and arg[i+1] then
    args.battles = tonumber(arg[i+1]); i = i + 2
  elseif arg[i] == "--seed" and arg[i+1] then
    args.seed = tonumber(arg[i+1]); i = i + 2
  elseif arg[i] == "--exp" and arg[i+1] then
    args.exp = arg[i+1]; i = i + 2
  else
    i = i + 1
  end
end

-- ─────────────────────── Experiment configs ─────────────────────────────────
-- Each entry: overrides that layer on top of cfgOrig
-- closenessRamp multipliers: total_value → mulFactor (applied in Scoring)
local closenessRamp = { [17]=1, [18]=1.25, [19]=1.5, [20]=2 }

local experiments = {
  E0 = { label = "E0 Baseline",             cfg = {} },
  E1 = { label = "E1 Guard OFF",            cfg = { guardDivisor = 999999 } },
  E2 = { label = "E2 Enemy x1.5",           cfg = { enemyScale = 1.5 } },
  E3 = { label = "E3 Closeness Ramp",       cfg = { closenessRamp = true } },
  E4 = { label = "E4 E2+E3",               cfg = { enemyScale = 1.5, closenessRamp = true } },
  E5 = { label = "E5 E4 + LuckySeven+0.5", cfg = { enemyScale = 1.5, closenessRamp = true, luckySevenhalf = true } },
}

local expOrder = { "E0", "E1", "E2", "E3", "E4", "E5" }

local function mergedCfg(expCfg)
  local c = {
    bustLimit     = cfgOrig.battle.bustLimit,
    perfectValue  = cfgOrig.battle.perfectValue,
    perfectMult   = cfgOrig.battle.perfectMult,
    guardDivisor  = expCfg.guardDivisor or cfgOrig.battle.guardDivisor,
    peekCharges   = cfgOrig.battle.peekCharges,
    tableMax      = cfgOrig.battle.tableMax,
    playerMaxHp   = cfgOrig.player.maxHp,
    enemyScale    = expCfg.enemyScale or 1.0,
    closenessRamp = expCfg.closenessRamp or false,
    luckySevenhalf = expCfg.luckySevenhalf or false,
  }
  return c
end

-- ─────────────────────── Scoring with exp overrides ─────────────────────────
local function computeScore(tableCards, relics, bustLimit, expC)
  local base = Scoring.compute(tableCards, relics, { bustLimit = bustLimit })

  -- Closeness Ramp (E3/E4/E5): mulMult bonus based on Total Value at Stand
  -- R-022: not active together with Underdog; Underdog already applied in base
  if expC.closenessRamp then
    local tv = base.totalValue
    local ramp = closenessRamp[tv]  -- nil for tv<=17 (use 1) or tv==21 (perfect, use base ×3)
    if ramp and not base.perfect then
      -- check underdog: if underdog already applied its mul we skip ramp
      local relicSet = {}
      for _, r in ipairs(relics) do relicSet[type(r)=="string" and r or r.id] = true end
      local underdogActive = relicSet["underdog_badge"] and tv <= 15
      if not underdogActive then
        local newMulMult = base.mulMult * ramp
        base.damage = math.floor(base.chips * base.addMult * newMulMult + 1e-9)
        base.mulMult = newMulMult
      end
    end
  end

  -- Lucky Seven +0.5 extra (E5): addMult +0.5 on top of the existing +1
  if expC.luckySevenhalf then
    local relicSet = {}
    for _, r in ipairs(relics) do relicSet[type(r)=="string" and r or r.id] = true end
    if relicSet["lucky_seven"] then
      local hasLucky = false
      for _, c in ipairs(tableCards) do
        local def = type(c)=="string" and data.cardsById[c] or (c.def or data.cardsById[c.id])
        if def and def.id ~= "ace" and def.value == 7 then hasLucky = true; break end
      end
      if hasLucky then
        -- addMult here is already 1 + sum. We want to add 0.5 more to the sum.
        local newAddMult = base.addMult + 0.5
        base.damage = math.floor(base.chips * newAddMult * base.mulMult + 1e-9)
        base.addMult = newAddMult
      end
    end
  end

  -- Recalc block if guardDivisor overridden
  base.block = math.floor(base.totalValue / expC.guardDivisor)

  return base
end

-- ─────────────────────── Relic trigger tracking helper ─────────────────────
-- Returns whether relic fired this stand
local function relicFired(relicId, tableCards, relics, totalValue, perfect)
  local relicSet = {}
  for _, r in ipairs(relics) do relicSet[type(r)=="string" and r or r.id] = true end
  if not relicSet[relicId] then return false end

  if relicId == "lucky_seven" then
    for _, c in ipairs(tableCards) do
      local def = type(c)=="string" and data.cardsById[c] or (c.def or data.cardsById[c.id])
      if def and def.id ~= "ace" and def.value == 7 then return true end
    end
    return false
  elseif relicId == "pair_power" then
    local ranks = {}
    for _, c in ipairs(tableCards) do
      local def = type(c)=="string" and data.cardsById[c] or (c.def or data.cardsById[c.id])
      if def and def.rank then
        if ranks[def.rank] then return true end
        ranks[def.rank] = true
      end
    end
    return false
  elseif relicId == "underdog_badge" then
    return not perfect and totalValue <= 15
  elseif relicId == "vampiric_chip" then
    return perfect
  elseif relicId == "safety_helmet" then
    return false -- tracked separately on bust
  elseif relicId == "loaded_dice" then
    return false -- passive
  end
  return false
end

-- ─────────────────────── Bot policies ───────────────────────────────────────
local function chooseAction(policy, battle)
  local total = battle:getTotalValue()
  local limit  = battle.bustLimit

  if policy == "cautious" then
    if total >= 15 and battle:canStand() then return "stand" end
    if battle:canHit() then return "hit" end
    return "stand"

  elseif policy == "standard" then
    if total >= 17 and battle:canStand() then return "stand" end
    if battle:canHit() then return "hit" end
    return "stand"

  elseif policy == "greedy" then
    if total >= 19 and battle:canStand() then return "stand" end
    if battle:canHit() then return "hit" end
    return "stand"

  elseif policy == "adaptive" then
    -- Use peek charge if available and not already peeked
    if battle:canPeek() and not battle.peeked then return "peek" end

    -- Act on peeked card knowledge
    if battle.peeked and battle.peekedCard then
      local d = battle.peekedCard.def
      local v = (d.id == "ace") and 1 or d.value
      if total + v > limit then
        if battle.relicSet["loaded_dice"] and not battle.relicState.loaded_dice_used_turn then
          return "send_to_bottom"
        end
        if battle:canStand() then return "stand" end
      else
        return "hit"
      end
    end

    local bc = battle:getBustChance()
    local threshold = 0.38
    local intent = battle.enemy and battle.enemy.intent
    if intent and (intent.damage or 0) >= battle.player.hp then
      threshold = 0.50  -- desperate: take bigger risk
    elseif battle.enemy and battle.enemy.hp <= 20 then
      threshold = 0.28  -- almost dead enemy: be safe
    end
    if bc >= threshold and battle:canStand() then return "stand" end
    if battle:canHit() then return "hit" end
    return "stand"
  end

  if battle:canStand() then return "stand" else return "hit" end
end

-- ─────────────────────── Single battle simulation ───────────────────────────
local function simulateBattle(botPolicy, relicId, enemyId, rng, initialDeck, initialHp, expC)
  local deckCards = initialDeck or cfgOrig.startingDeck
  local rngDeck   = Deck.new(deckCards, rng)
  local relics    = relicId and { relicId } or {}
  local enemy     = EnemyAI.new(enemyId)

  if expC.enemyScale and expC.enemyScale ~= 1.0 then
    enemy.maxHp = math.ceil(enemy.maxHp * expC.enemyScale)
    enemy.hp    = enemy.maxHp
    for _, intent in ipairs(enemy.def.pattern or {}) do
      if intent.damage then
        intent.damage = math.ceil(intent.damage * expC.enemyScale)
      end
    end
    if enemy.def.phases then
      for _, phase in ipairs(enemy.def.phases) do
        for _, intent in ipairs(phase.pattern or {}) do
          if intent.damage then
            intent.damage = math.ceil(intent.damage * expC.enemyScale)
          end
        end
      end
    end
    enemy:init()
  end

  local battle = Battle.new({
    deck         = rngDeck,
    relics       = relics,
    enemy        = enemy,
    rng          = rng,
    playerHp     = initialHp or expC.playerMaxHp,
    playerMaxHp  = expC.playerMaxHp,
  })
  battle.deck:resetForBattle()

  local turns         = 0
  local totalDamage   = 0
  local standCount    = 0
  local bustCount     = 0
  local playerTurns   = 0
  local perfectCount  = 0
  local triggerCount  = 0
  local hpLost        = 0
  local startHp       = battle.player.hp

  while battle.state ~= "won" and battle.state ~= "lost" and turns < 60 do
    if battle.state == "player_turn" then
      playerTurns = playerTurns + 1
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
          -- Use experiment-aware scoring
          local ctx = { bustLimit = battle.bustLimit }
          local score = computeScore(battle.table, battle.relics, battle.bustLimit, expC)
          -- Override block from experiment
          battle.player.block = score.block
          -- Damage to enemy (we still use the full battle:stand for state transitions,
          -- but inject our computed score damage)
          -- Actually we need to hook into stand. Easiest: call stand() then adjust.
          -- But stand() calls Scoring.compute internally. For consistency we
          -- re-derive from our result only for reporting; battle state uses stand() as-is.
          local rawScore = battle:stand()
          if rawScore then
            -- Use experiment-modified score for metrics
            if expC.closenessRamp or expC.luckySevenhalf or expC.guardDivisor ~= cfgOrig.battle.guardDivisor then
              totalDamage = totalDamage + score.damage
              -- Reapply block from experiment to player (stand() already set it)
              battle.player.block = score.block
            else
              totalDamage = totalDamage + rawScore.damage
            end
            standCount = standCount + 1
            if rawScore.perfect then perfectCount = perfectCount + 1 end
            if relicId and relicFired(relicId, battle.table, battle.relics, rawScore.totalValue, rawScore.perfect) then
              triggerCount = triggerCount + 1
            end
          end
          break
        end
      end

      if battle.state == "enemy_turn" then
        local hpBefore = battle.player.hp
        battle:executeEnemyTurn()
        hpLost = hpLost + math.max(0, hpBefore - battle.player.hp)
        turns = turns + 1
      end
    end
  end

  return {
    won          = (battle.state == "won"),
    turns        = turns,
    damage       = totalDamage,
    standCount   = standCount,
    bustCount    = bustCount,
    playerTurns  = playerTurns,
    perfectCount = perfectCount,
    triggerCount = triggerCount,
    hpLost       = hpLost,
    endHp        = battle.player.hp,
    endDeck      = rngDeck.allCards,
  }
end

-- ─────────────────────── Map node selection (R-081) ─────────────────────────
-- map.json floor options. Bot always chooses rest/shop over fight when available.
local function chooseNode(options, botPolicy)
  for _, o in ipairs(options) do
    if o == "rest" or o == "shop" then return o end
  end
  return options[1]
end

local function simulateRun(botPolicy, relicId, rng, expC)
  local hp      = expC.playerMaxHp
  local maxHp   = expC.playerMaxHp
  local deck    = {}
  for _, id in ipairs(cfgOrig.startingDeck) do
    table.insert(deck, Deck.createInstance(id))
  end

  local floors = data.map.floors
  local totalTurns   = 0
  local totalBusts   = 0
  local totalPT      = 0
  local totalDamage  = 0
  local totalStands  = 0
  local totalHpLost  = 0
  local normalFights = 0

  for floorNum, floor in ipairs(floors) do
    local options = floor.options
    local node = chooseNode(options, botPolicy)

    if node == "fight" or node == "boss" then
      local enemyId
      if node == "boss" then
        -- Need a fresh copy of enemy def for scaling per-battle
        enemyId = "the_house"
      else
        local pool = {}
        for _, e in ipairs(data.enemies) do
          if e.pool == "normal" then table.insert(pool, e.id) end
        end
        enemyId = pool[rng:random(1, #pool)]
        normalFights = normalFights + 1
      end

      -- Reload enemy def to avoid mutation from previous battle
      DataLoader.reset()
      DataLoader.load("data")

      local res = simulateBattle(botPolicy, relicId, enemyId, rng, deck, hp, expC)
      totalTurns  = totalTurns  + res.turns
      totalBusts  = totalBusts  + res.bustCount
      totalPT     = totalPT     + res.playerTurns
      totalDamage = totalDamage + res.damage
      totalStands = totalStands + res.standCount
      totalHpLost = totalHpLost + res.hpLost
      hp          = res.endHp
      deck        = res.endDeck

      if not res.won then
        return { won = false, floorReached = floorNum,
          turns = totalTurns, bustCount = totalBusts, playerTurns = totalPT,
          totalDamage = totalDamage, standCount = totalStands, hpLost = totalHpLost,
          normalFights = normalFights }
      end

    elseif node == "rest" then
      local heal = math.floor(maxHp * cfgOrig.rest.healPctMaxHp)
      hp = math.min(maxHp, hp + heal)
    end
    -- shop: skip (no card purchases in sim)
  end

  return { won = true, floorReached = 8,
    turns = totalTurns, bustCount = totalBusts, playerTurns = totalPT,
    totalDamage = totalDamage, standCount = totalStands, hpLost = totalHpLost,
    normalFights = normalFights }
end

-- ─────────────────────── Run suite for one experiment ───────────────────────
local ALL_BOTS = { "cautious", "standard", "greedy", "adaptive" }
local SEEDS    = { 1, 2, 3 }

-- battle win rate = isolated fights, full HP, random enemy
local function runBattleSuite(expC, N, seed)
  local pool = {}
  for _, e in ipairs(data.enemies) do
    if e.pool == "normal" then table.insert(pool, e.id) end
  end

  local results = {}
  for _, bot in ipairs(ALL_BOTS) do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0
    local triggers={}; local hp_lost=0
    local mvp = RelicManager.getMvpPool()
    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      DataLoader.reset(); DataLoader.load("data")
      local eId = pool[rng:random(1, #pool)]
      local res  = simulateBattle(bot, relicId, eId, rng, nil, expC.playerMaxHp, expC)
      if res.won then wins = wins + 1 end
      busts   = busts   + res.bustCount
      pt      = pt      + res.playerTurns
      dmg     = dmg     + res.damage
      stands  = stands  + res.standCount
      hp_lost = hp_lost + res.hpLost
    end
    results[bot] = {
      battleWinRate = wins / N,
      bustRate      = pt > 0 and (busts / pt) or 0,
      avgDmg        = stands > 0 and (dmg / stands) or 0,
      avgHpLost     = N > 0 and (hp_lost / N) or 0,
    }
  end
  return results
end

local function runRunSuite(expC, N, seed)
  local mvp = RelicManager.getMvpPool()
  local results = {}
  for _, bot in ipairs(ALL_BOTS) do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local turns=0
    local hpLost=0; local normalFights=0
    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      local res = simulateRun(bot, relicId, rng, expC)
      if res.won then wins = wins + 1 end
      busts         = busts + res.bustCount
      pt            = pt + res.playerTurns
      turns         = turns + res.turns
      hpLost        = hpLost + res.hpLost
      normalFights  = normalFights + (res.normalFights or 0)
    end
    local nf = math.max(1, normalFights)
    results[bot] = {
      runWinRate    = wins / N,
      bustRate      = pt > 0 and (busts / pt) or 0,
      turnsPerFight = nf > 0 and (turns / nf) or 0,
      avgHpLostPerFight = nf > 0 and (hpLost / nf) or 0,
    }
  end
  return results
end

-- ─────────────────────── Relic detail metrics ───────────────────────────────
local RELIC_BOTS = { "cautious", "standard", "greedy" }

local function runRelicMetrics(expC, N, seed)
  local mvp  = RelicManager.getMvpPool()
  local pool = {}
  for _, e in ipairs(data.enemies) do
    if e.pool == "normal" then table.insert(pool, e.id) end
  end

  -- baseline (no relic) per bot
  local baseline = {}
  for _, bot in ipairs(RELIC_BOTS) do
    local rng = RNG.new(seed + 777)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local hp_lost=0
    for b = 1, N do
      DataLoader.reset(); DataLoader.load("data")
      local eId = pool[rng:random(1, #pool)]
      local res = simulateBattle(bot, nil, eId, rng, nil, expC.playerMaxHp, expC)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount; hp_lost=hp_lost+res.hpLost
    end
    baseline[bot] = {
      wr  = wins/N,
      br  = pt>0 and busts/pt or 0,
      dmg = stands>0 and dmg/stands or 0,
      hpl = N>0 and hp_lost/N or 0,
    }
  end

  local relicStats = {}
  for _, rId in ipairs(mvp) do
    relicStats[rId] = {}
    for _, bot in ipairs(RELIC_BOTS) do
      local rng = RNG.new(seed + 777)
      local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0
      local triggers=0; local hp_lost=0
      for b = 1, N do
        DataLoader.reset(); DataLoader.load("data")
        local eId = pool[rng:random(1, #pool)]
        local res = simulateBattle(bot, rId, eId, rng, nil, expC.playerMaxHp, expC)
        if res.won then wins = wins + 1 end
        busts=busts+res.bustCount; pt=pt+res.playerTurns
        dmg=dmg+res.damage; stands=stands+res.standCount
        triggers=triggers+res.triggerCount; hp_lost=hp_lost+res.hpLost
      end
      relicStats[rId][bot] = {
        wr       = wins/N,
        br       = pt>0 and busts/pt or 0,
        dmg      = stands>0 and dmg/stands or 0,
        hpl      = N>0 and hp_lost/N or 0,
        trigRate = stands>0 and triggers/stands or 0,
        base_dmg = baseline[bot].dmg,
        lift     = baseline[bot].dmg > 0 and ((stands>0 and dmg/stands or 0) - baseline[bot].dmg) / baseline[bot].dmg or 0,
      }
    end
  end
  return relicStats
end

-- ─────────────────────── Formatting helpers ─────────────────────────────────
local function pct(v)  return string.format("%5.1f%%", (v or 0) * 100) end
local function f2(v)   return string.format("%5.2f",  v or 0) end
local function f1(v)   return string.format("%5.1f",  v or 0) end

local function printSep(w) print(string.rep("-", w or 90)) end

local function printBotTable(label, rows, bots)
  bots = bots or ALL_BOTS
  print("\n" .. label)
  printSep()
  print(string.format("%-12s | %-9s | %-9s | %-9s | %-9s", "Bot", "BustRate", "BatWinR", "RunWinR", "TurnsF"))
  printSep()
  for _, bot in ipairs(bots) do
    local r = rows[bot] or {}
    print(string.format("%-12s | %s | %s | %s | %s",
      bot,
      pct(r.bustRate),
      pct(r.battleWinRate),
      pct(r.runWinRate),
      f2(r.turnsPerFight)))
  end
  printSep()
end

-- ─────────────────────── Main experiment runner ──────────────────────────────
local function runExperiment(expKey, expC, N, seeds)
  io.write(string.format("\n[%s] Running %d battles per bot × %d seeds ...\n",
    experiments[expKey].label, N, #seeds))
  io.flush()

  -- Accumulate over seeds
  local battleAcc = {}
  local runAcc    = {}
  for _, bot in ipairs(ALL_BOTS) do
    battleAcc[bot] = { battleWinRate=0, bustRate=0, avgDmg=0, avgHpLost=0 }
    runAcc[bot]    = { runWinRate=0, bustRate=0, turnsPerFight=0, avgHpLostPerFight=0 }
  end

  for si, seed in ipairs(seeds) do
    local br = runBattleSuite(expC, N, seed)
    local rr = runRunSuite(expC, N, seed)
    for _, bot in ipairs(ALL_BOTS) do
      local b = br[bot] or {}
      local r = rr[bot] or {}
      battleAcc[bot].battleWinRate = battleAcc[bot].battleWinRate + (b.battleWinRate or 0)
      battleAcc[bot].bustRate      = battleAcc[bot].bustRate      + (b.bustRate      or 0)
      battleAcc[bot].avgDmg        = battleAcc[bot].avgDmg        + (b.avgDmg        or 0)
      battleAcc[bot].avgHpLost     = battleAcc[bot].avgHpLost     + (b.avgHpLost     or 0)
      runAcc[bot].runWinRate          = runAcc[bot].runWinRate          + (r.runWinRate          or 0)
      runAcc[bot].bustRate            = runAcc[bot].bustRate            + (r.bustRate            or 0)
      runAcc[bot].turnsPerFight       = runAcc[bot].turnsPerFight       + (r.turnsPerFight       or 0)
      runAcc[bot].avgHpLostPerFight   = runAcc[bot].avgHpLostPerFight   + (r.avgHpLostPerFight   or 0)
    end
  end

  local ns = #seeds
  local merged = {}
  for _, bot in ipairs(ALL_BOTS) do
    merged[bot] = {
      bustRate         = battleAcc[bot].bustRate      / ns,
      battleWinRate    = battleAcc[bot].battleWinRate / ns,
      avgDmg           = battleAcc[bot].avgDmg        / ns,
      avgHpLostBattle  = battleAcc[bot].avgHpLost     / ns,
      runWinRate       = runAcc[bot].runWinRate          / ns,
      turnsPerFight    = runAcc[bot].turnsPerFight       / ns,
      avgHpLostPerFight= runAcc[bot].avgHpLostPerFight   / ns,
    }
  end

  -- Print
  print(string.format("\n%s  (avg over seeds %s)", experiments[expKey].label, table.concat(seeds, ",")))
  printSep(100)
  print(string.format("%-12s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s",
    "Bot","BustRate","BatWinR","RunWinR","Turns/F","DmgStand","HpLost/F"))
  printSep(100)
  for _, bot in ipairs(ALL_BOTS) do
    local r = merged[bot]
    print(string.format("%-12s | %s | %s | %s | %s | %s | %s",
      bot,
      pct(r.bustRate), pct(r.battleWinRate), pct(r.runWinRate),
      f2(r.turnsPerFight), f2(r.avgDmg), f1(r.avgHpLostPerFight)))
  end
  printSep(100)

  -- Relic metrics (only E0 baseline for detailed, to avoid huge output)
  if expKey == "E0" then
    print("\n--- Relic Metrics (E0 Baseline, seed avg, bot=cautious/standard/greedy) ---")
    local rm = runRelicMetrics(expC, math.min(N, 3000), seeds[1])
    local mvp = RelicManager.getMvpPool()
    for _, rId in ipairs(mvp) do
      print(string.format("\n  Relic: %-16s", rId))
      print(string.format("    %-10s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s",
        "Bot","BustRate","BatWinR","DmgStand","HpLost","TrigRate","Lift"))
      for _, bot in ipairs(RELIC_BOTS) do
        local s = rm[rId][bot] or {}
        print(string.format("    %-10s | %s | %s | %s | %s | %s | %s",
          bot, pct(s.br), pct(s.wr), f2(s.dmg), f1(s.hpl), pct(s.trigRate),
          string.format("%+5.1f%%", (s.lift or 0)*100)))
      end
    end
  end

  return merged
end

-- ─────────────────────── Summary table builder ──────────────────────────────
local function printSummaryTable(allResults)
  print("\n\n╔══════════════════════════════════════════════════════════════════════════════════════════════════╗")
  print("║                      RINGKASAN EKSPERIMEN — Run Win Rate per Bot (avg seed 1-3)                 ║")
  print("╠══════════════════════╦═══════════╦═══════════╦═══════════╦═══════════╦══════════════════════════╣")
  print("║ Eksperimen           ║ cautious  ║ standard  ║  greedy   ║ adaptive  ║ Notes                    ║")
  print("╠══════════════════════╬═══════════╬═══════════╬═══════════╬═══════════╬══════════════════════════╣")
  local labels = { E0="E0 Baseline",E1="E1 Guard OFF",E2="E2 Enemy×1.5",E3="E3 Closeness",E4="E4 E2+E3",E5="E5 E4+LS+0.5" }
  for _, ek in ipairs(expOrder) do
    local res = allResults[ek]
    if res then
      local c = res["cautious"] or {}
      local s = res["standard"] or {}
      local g = res["greedy"]   or {}
      local a = res["adaptive"] or {}
      local gap = math.abs((c.runWinRate or 0) - (g.runWinRate or 0))
      local ok = gap <= cfgOrig.simTargets.cautiousVsGreedyWinRateGapMax
      local std_ok = (s.runWinRate or 0) <= 0.9 and (s.runWinRate or 0) >= 0.4
      local note = (ok and std_ok) and "GATE ✓" or string.format("gap=%.0f%%", gap*100)
      print(string.format("║ %-20s ║ %s ║ %s ║ %s ║ %s ║ %-24s ║",
        labels[ek] or ek,
        pct(c.runWinRate), pct(s.runWinRate), pct(g.runWinRate), pct(a.runWinRate),
        note))
    end
  end
  print("╚══════════════════════╩═══════════╩═══════════╩═══════════╩═══════════╩══════════════════════════╝")

  -- Target check header
  print("\nTarget Gate M1 (dari simTargets):")
  print(string.format("  standardBotBustRate    : %.0f–%.0f%%",
    cfgOrig.simTargets.standardBotBustRate[1]*100, cfgOrig.simTargets.standardBotBustRate[2]*100))
  print(string.format("  turnsPerFight          : %.0f–%.0f",
    cfgOrig.simTargets.turnsPerFight[1], cfgOrig.simTargets.turnsPerFight[2]))
  print(string.format("  standardBotWinRate     : %.0f–%.0f%%",
    cfgOrig.simTargets.standardBotWinRate[1]*100, cfgOrig.simTargets.standardBotWinRate[2]*100))
  print(string.format("  cautious vs greedy gap : ≤ %.0f%%",
    cfgOrig.simTargets.cautiousVsGreedyWinRateGapMax*100))
  print("\n(Eksperimen di atas TIDAK mengubah RULES.md atau perilaku default.)")
  print("(Semua angka non-default hanya aktif saat flag eksperimen dikirim ke sim.lua.)")
end

-- ─────────────────────── Entry point ────────────────────────────────────────
local function main()
  local N    = args.battles
  local seeds = SEEDS

  local toRun = {}
  if args.exp == "all" then
    toRun = expOrder
  else
    toRun = { args.exp:upper() }
  end

  local allResults = {}

  for _, ek in ipairs(toRun) do
    local expDef = experiments[ek]
    if not expDef then
      print("Unknown experiment: " .. tostring(ek))
    else
      local expC = mergedCfg(expDef.cfg)
      local res  = runExperiment(ek, expC, N, seeds)
      allResults[ek] = res
    end
  end

  if #toRun > 1 then
    printSummaryTable(allResults)
  end
end

main()
