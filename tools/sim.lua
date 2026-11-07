-- tools/sim.lua — Headless balancing simulator for Risk & Reckon
-- Usage:
--   luajit tools/sim.lua [--battles N] [--seed S] [--exp E0|E1|E2|E3|E4|E5|all|S1|S2|S3]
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
    args.exp = arg[i+1]:upper(); i = i + 2
  else
    i = i + 1
  end
end

-- ─────────────────────── Experiment Configs ─────────────────────────────────
local experiments = {
  E0 = { label = "E0 Baseline",         cfg = {} },
  E1 = { label = "E1 Guard OFF",        cfg = { guardDivisor = 999999 } },
  E2 = { label = "E2 Enemy x1.5",       cfg = { enemyScale = 1.5 } },
  E3 = { label = "E3 Closeness Ramp",   cfg = { closenessRamp = "R2" } },
  E4 = { label = "E4 E2+E3",            cfg = { enemyScale = 1.5, closenessRamp = "R2" } },
  E5 = { label = "E5 E4 + LS+0.5",      cfg = { enemyScale = 1.5, closenessRamp = "R2", luckySevenhalf = true } },
  -- S1: threshold sweep (no relic, fixed deck)
  S1 = { label = "S1 Threshold Sweep",  cfg = { mode = "threshold_sweep" } },
  -- S2: reward curve variants
  S2 = { label = "S2 Reward Curves",    cfg = { mode = "reward_curves" } },
  -- S3: difficulty calibration
  S3 = { label = "S3 Difficulty Cal",   cfg = { mode = "difficulty_cal" } },
}

local expOrder = { "E0", "E1", "E2", "E3", "E4", "E5" }

-- Closeness Ramp definitions (from data/config or inline)
local RAMP_DEFS = {
  R1 = { label="R1 Ringan",   mult={ [18]=1.2,  [19]=1.4,  [20]=1.8, [21]=3 } },
  R2 = { label="R2 Sedang",   mult={ [18]=1.25, [19]=1.5,  [20]=2.0, [21]=3 } },
  R3 = { label="R3 Curam",    mult={ [18]=1.5,  [19]=2.0,  [20]=3.0, [21]=4 } },
}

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
    closenessRamp = expCfg.closenessRamp or false,  -- "R1"/"R2"/"R3" or false
    luckySevenhalf = expCfg.luckySevenhalf or false,
    mode          = expCfg.mode or nil,
  }
  return c
end

-- ─────────────────────── Scoring with exp overrides ─────────────────────────
local function computeScore(tableCards, relics, bustLimit, expC)
  local base = Scoring.compute(tableCards, relics, { bustLimit = bustLimit })
  local rampApplied = false
  local lsHalfApplied = false

  -- Closeness Ramp (E3/E4/E5/S2)
  if expC.closenessRamp and RAMP_DEFS[expC.closenessRamp] then
    local tv = base.totalValue
    local rampDef = RAMP_DEFS[expC.closenessRamp]
    local rampMult = rampDef.mult[tv]
    if rampMult and not base.perfect then
      -- check underdog: if underdog already applied its mul we skip ramp
      local relicSet = {}
      for _, r in ipairs(relics) do relicSet[type(r)=="string" and r or r.id] = true end
      local underdogActive = relicSet["underdog_badge"] and tv <= 15
      if not underdogActive then
        local newMulMult = base.mulMult * rampMult
        base.damage = math.floor(base.chips * base.addMult * newMulMult + 1e-9)
        base.mulMult = newMulMult
        rampApplied = true
      end
    end
  end

  -- Lucky Seven +0.5 extra (E5)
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
        local newAddMult = base.addMult + 0.5
        base.damage = math.floor(base.chips * newAddMult * base.mulMult + 1e-9)
        base.addMult = newAddMult
        lsHalfApplied = true
      end
    end
  end

  -- Recalc block if guardDivisor overridden
  base.block = math.floor(base.totalValue / expC.guardDivisor)

  return base, rampApplied, lsHalfApplied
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
    if battle:canPeek() and not battle.peeked then return "peek" end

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
      threshold = 0.50
    elseif battle.enemy and battle.enemy.hp <= 20 then
      threshold = 0.28
    end
    if bc >= threshold and battle:canStand() then return "stand" end
    if battle:canHit() then return "hit" end
    return "stand"

  elseif policy and type(policy) == "number" then
    -- Threshold bot: stand if total >= T
    if total >= policy and battle:canStand() then return "stand" end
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
      if intent.damage then intent.damage = math.ceil(intent.damage * expC.enemyScale) end
    end
    if enemy.def.phases then
      for _, phase in ipairs(enemy.def.phases) do
        for _, intent in ipairs(phase.pattern or {}) do
          if intent.damage then intent.damage = math.ceil(intent.damage * expC.enemyScale) end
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
  local hpLost        = 0
  local rampTriggers  = 0
  local lsHalfTriggers = 0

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
          local rawScore = battle:stand()
          if rawScore then
            -- Compute experiment score
            local score, rampOn, lsOn = computeScore(battle.table, battle.relics, battle.bustLimit, expC)
            if rampOn then rampTriggers = rampTriggers + 1 end
            if lsOn then lsHalfTriggers = lsHalfTriggers + 1 end

            -- CRITICAL FIX: Apply experiment damage to enemy HP
            -- battle:stand() already reduced enemy HP by rawScore.damage
            -- We need to adjust: add back rawScore.damage, subtract score.damage
            local dmgDiff = score.damage - rawScore.damage
            if dmgDiff ~= 0 then
              battle.enemy.hp = math.max(0, battle.enemy.hp - dmgDiff)
              if battle.enemy.hp <= 0 then
                battle.state = "won"
                battle.events:emit("onBattleEnd", "win", battle)
              end
            end

            -- Override block for next enemy turn
            battle.player.block = score.block

            totalDamage  = totalDamage  + score.damage
            standCount   = standCount   + 1
            if rawScore.perfect then perfectCount = perfectCount + 1 end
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
    won            = (battle.state == "won"),
    turns          = turns,
    damage         = totalDamage,
    standCount     = standCount,
    bustCount      = bustCount,
    playerTurns    = playerTurns,
    perfectCount   = perfectCount,
    hpLost         = hpLost,
    endHp          = battle.player.hp,
    endDeck        = rngDeck.allCards,
    rampTriggers   = rampTriggers,
    lsHalfTriggers = lsHalfTriggers,
  }
end

-- ─────────────────────── Map node selection (R-081) ─────────────────────────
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
  local totalRampTrig = 0
  local totalLsTrig  = 0

  for floorNum, floor in ipairs(floors) do
    local options = floor.options
    local node = chooseNode(options, botPolicy)

    if node == "fight" or node == "boss" then
      local enemyId
      if node == "boss" then
        enemyId = "the_house"
      else
        local pool = {}
        for _, e in ipairs(data.enemies) do
          if e.pool == "normal" then table.insert(pool, e.id) end
        end
        enemyId = pool[rng:random(1, #pool)]
        normalFights = normalFights + 1
      end

      DataLoader.reset(); DataLoader.load("data")

      local res = simulateBattle(botPolicy, relicId, enemyId, rng, deck, hp, expC)
      totalTurns      = totalTurns      + res.turns
      totalBusts      = totalBusts      + res.bustCount
      totalPT         = totalPT         + res.playerTurns
      totalDamage     = totalDamage     + res.damage
      totalStands     = totalStands     + res.standCount
      totalHpLost     = totalHpLost     + res.hpLost
      totalRampTrig   = totalRampTrig   + (res.rampTriggers or 0)
      totalLsTrig     = totalLsTrig     + (res.lsHalfTriggers or 0)
      hp              = res.endHp
      deck            = res.endDeck

      if not res.won then
        return { won = false, floorReached = floorNum,
          turns = totalTurns, bustCount = totalBusts, playerTurns = totalPT,
          totalDamage = totalDamage, standCount = totalStands, hpLost = totalHpLost,
          normalFights = normalFights, rampTriggers = totalRampTrig, lsHalfTriggers = totalLsTrig }
      end

    elseif node == "rest" then
      local heal = math.floor(maxHp * cfgOrig.rest.healPctMaxHp)
      hp = math.min(maxHp, hp + heal)
    end
  end

  return { won = true, floorReached = 8,
    turns = totalTurns, bustCount = totalBusts, playerTurns = totalPT,
    totalDamage = totalDamage, standCount = totalStands, hpLost = totalHpLost,
    normalFights = normalFights, rampTriggers = totalRampTrig, lsHalfTriggers = totalLsTrig }
end

-- ─────────────────────── Run suites ─────────────────────────────────────────
local ALL_BOTS = { "cautious", "standard", "greedy", "adaptive" }
local SEEDS    = { 1, 2, 3 }

local function runBattleSuite(expC, N, seed)
  local pool = {}
  for _, e in ipairs(data.enemies) do
    if e.pool == "normal" then table.insert(pool, e.id) end
  end

  local results = {}
  for _, bot in ipairs(ALL_BOTS) do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0
    local hp_lost=0; local rampTrig=0; local lsTrig=0
    local mvp = RelicManager.getMvpPool()
    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      DataLoader.reset(); DataLoader.load("data")
      local eId = pool[rng:random(1, #pool)]
      local res  = simulateBattle(bot, relicId, eId, rng, nil, expC.playerMaxHp, expC)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount
      hp_lost=hp_lost+res.hpLost
      rampTrig=rampTrig+(res.rampTriggers or 0)
      lsTrig=lsTrig+(res.lsHalfTriggers or 0)
    end
    results[bot] = {
      battleWinRate = wins / N,
      bustRate      = pt > 0 and (busts / pt) or 0,
      avgDmg        = stands > 0 and (dmg / stands) or 0,
      avgHpLost     = N > 0 and (hp_lost / N) or 0,
      rampTriggers  = rampTrig,
      lsTriggers    = lsTrig,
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
    local hpLost=0; local normalFights=0; local rampTrig=0; local lsTrig=0
    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      local res = simulateRun(bot, relicId, rng, expC)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      turns=turns+res.turns; hpLost=hpLost+res.hpLost
      normalFights=normalFights+(res.normalFights or 0)
      rampTrig=rampTrig+(res.rampTriggers or 0)
      lsTrig=lsTrig+(res.lsHalfTriggers or 0)
    end
    local nf = math.max(1, normalFights)
    results[bot] = {
      runWinRate     = wins / N,
      bustRate       = pt > 0 and (busts / pt) or 0,
      turnsPerFight  = nf > 0 and (turns / nf) or 0,
      avgHpLostPerFight = nf > 0 and (hpLost / nf) or 0,
      rampTriggers   = rampTrig,
      lsTriggers     = lsTrig,
    }
  end
  return results
end

-- ─────────────────────── Threshold Sweep (S1) ───────────────────────────────
local function runThresholdSweep(expC, N, seed)
  local pool = {}
  for _, e in ipairs(data.enemies) do
    if e.pool == "normal" then table.insert(pool, e.id) end
  end

  print("\n=== S1 Threshold Sweep (T=12..21, no relic, starting deck) ===")
  print(string.format("%-4s | %-8s | %-8s | %-8s | %-8s | %-8s", "T", "BustRate", "EDPT", "BatWinR", "HPLost/F", "Turns/F"))

  local bestEDPT = -1
  local bestT = -1
  local results = {}

  for T = 12, 21 do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local turns=0; local hpLost=0
    for b = 1, N do
      DataLoader.reset(); DataLoader.load("data")
      local eId = pool[rng:random(1, #pool)]
      local res = simulateBattle(T, nil, eId, rng, nil, expC.playerMaxHp, expC)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount
      turns=turns+res.turns; hpLost=hpLost+res.hpLost
    end
    local bustRate = pt > 0 and (busts / pt) or 0
    local batWinR  = wins / N
    local edpt     = pt > 0 and (dmg / pt) or 0  -- Expected Damage Per Turn (includes 0 on bust)
    local hpLostF  = N > 0 and (hpLost / N) or 0
    local turnsF   = N > 0 and (turns / N) or 0
    results[T] = { bustRate=bustRate, edpt=edpt, batWinR=batWinR, hpLostF=hpLostF, turnsF=turnsF }
    print(string.format("%-4d | %s | %s | %s | %s | %s", T,
      string.format("%6.2f%%", bustRate*100),
      string.format("%8.2f", edpt),
      string.format("%7.2f%%", batWinR*100),
      string.format("%8.1f", hpLostF),
      string.format("%7.2f", turnsF)))
    if edpt > bestEDPT then bestEDPT = edpt; bestT = T end
  end

  -- Hill criteria check
  local peak = bestEDPT
  local edpt15 = results[15] and results[15].edpt or 0
  local edpt21 = results[21] and results[21].edpt or 0
  local ratio15 = peak > 0 and (edpt15 / peak) or 0
  local ratio21 = peak > 0 and (edpt21 / peak) or 0

  print(string.format("\nPeak EDPT at T*=%d (%.2f)", bestT, bestEDPT))
  print(string.format("EDPT(15)/Peak = %.1f%%  (≤90%%? %s)", ratio15*100, ratio15 <= 0.9 and "YES" or "NO"))
  print(string.format("EDPT(21)/Peak = %.1f%%  (≤90%%? %s)", ratio21*100, ratio21 <= 0.9 and "NO"))

  return results
end

-- ─────────────────────── Reward Curves (S2) ─────────────────────────────────
local function runRewardCurves(expC, N, seed)
  local rampNames = { "R1", "R2", "R3" }
  print("\n=== S2 Reward Curve Variants (bot=standard, no relic) ===")

  for _, rName in ipairs(rampNames) do
    local expCopy = { closenessRamp = rName, enemyScale = 1.0, guardDivisor = cfgOrig.battle.guardDivisor, playerMaxHp = cfgOrig.player.maxHp }
    local pool = {}
    for _, e in ipairs(data.enemies) do if e.pool == "normal" then table.insert(pool, e.id) end end

    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local hpLost=0; local rampTrig=0
    for b = 1, N do
      DataLoader.reset(); DataLoader.load("data")
      local eId = pool[rng:random(1, #pool)]
      local res = simulateBattle("standard", nil, eId, rng, nil, expC.playerMaxHp, expCopy)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount
      hpLost=hpLost+res.hpLost
      rampTrig=rampTrig+(res.rampTriggers or 0)
    end
    local bustRate = pt > 0 and (busts / pt) or 0
    local batWinR  = wins / N
    local avgDmg   = stands > 0 and (dmg / stands) or 0
    local hpLostF  = N > 0 and (hpLost / N) or 0
    print(string.format("  %-12s: BustRate=%s  BatWinR=%s  DmgStand=%.2f  HPLost/F=%.1f  RampTrig=%d",
      RAMP_DEFS[rName].label,
      string.format("%6.2f%%", bustRate*100),
      string.format("%7.2f%%", batWinR*100),
      avgDmg, hpLostF, rampTrig))
  end
end

-- ─────────────────────── Difficulty Calibration (S3) ────────────────────────
local function runDifficultyCal(expC, N, seed)
  print("\n=== S3 Difficulty Calibration (best ramp from S2) ===")
  local scales = { 1.0, 1.1, 1.2, 1.3 }
  local bestRamp = "R2" -- will be determined from S2
  local pool = {}
  for _, e in ipairs(data.enemies) do if e.pool == "normal" then table.insert(pool, e.id) end end

  for _, s in ipairs(scales) do
    local expCopy = { closenessRamp = bestRamp, enemyScale = s, guardDivisor = cfgOrig.battle.guardDivisor, playerMaxHp = cfgOrig.player.maxHp }
    print(string.format("\n  --- Enemy Scale %.1fx ---", s))
    for _, bot in ipairs(ALL_BOTS) do
      local rng = RNG.new(seed)
      local wins=0; local busts=0; local pt=0; local hpLost=0
      local mvp = RelicManager.getMvpPool()
      for b = 1, N do
        local relicId = mvp[rng:random(1, #mvp)]
        DataLoader.reset(); DataLoader.load("data")
        local eId = pool[rng:random(1, #pool)]
        local res = simulateBattle(bot, relicId, eId, rng, nil, expC.playerMaxHp, expCopy)
        if res.won then wins = wins + 1 end
        busts=busts+res.bustCount; pt=pt+res.playerTurns
        hpLost=hpLost+res.hpLost
      end
      local bustRate = pt > 0 and (busts / pt) or 0
      local batWinR  = wins / N
      local hpLostF  = N > 0 and (hpLost / N) or 0
      print(string.format("    %-10s: BatWinR=%s  BustRate=%s  HPLost/F=%.1f", bot,
        string.format("%6.2f%%", batWinR*100), string.format("%6.2f%%", bustRate*100), hpLostF))
    end

    -- Run win rate
    for _, bot in ipairs(ALL_BOTS) do
      local rng = RNG.new(seed)
      local wins=0; local hpLost=0; local nf=0
      local mvp = RelicManager.getMvpPool()
      for b = 1, N do
        local relicId = mvp[rng:random(1, #mvp)]
        local res = simulateRun(bot, relicId, rng, expCopy)
        if res.won then wins = wins + 1 end
        hpLost=hpLost+res.hpLost; nf=nf+(res.normalFights or 0)
      end
      local runWR = wins / N
      local hpLostF = nf > 0 and (hpLost / nf) or 0
      print(string.format("    RunWinR %-10s: %.1f%%  HPLost/F=%.1f", bot, runWR*100, hpLostF))
    end
  end
end

-- ─────────────────────── Formatting helpers ─────────────────────────────────
local function pct(v)  return string.format("%6.2f%%", (v or 0) * 100) end
local function f2(v)   return string.format("%7.2f",  v or 0) end
local function f1(v)   return string.format("%6.1f",  v or 0) end

local function printSep(w) print(string.rep("-", w or 100)) end

-- ─────────────────────── Main experiment runner ──────────────────────────────
local function runExperiment(expKey, expC, N, seeds)
  io.write(string.format("\n[%s] Running %d battles per bot × %d seeds ...\n",
    experiments[expKey].label, N, #seeds))
  io.flush()

  local battleAcc = {}
  local runAcc    = {}
  for _, bot in ipairs(ALL_BOTS) do
    battleAcc[bot] = { battleWinRate=0, bustRate=0, avgDmg=0, avgHpLost=0, rampTriggers=0, lsTriggers=0 }
    runAcc[bot]    = { runWinRate=0, bustRate=0, turnsPerFight=0, avgHpLostPerFight=0, rampTriggers=0, lsTriggers=0 }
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
      battleAcc[bot].rampTriggers  = battleAcc[bot].rampTriggers  + (b.rampTriggers  or 0)
      battleAcc[bot].lsTriggers    = battleAcc[bot].lsTriggers    + (b.lsTriggers    or 0)
      runAcc[bot].runWinRate          = runAcc[bot].runWinRate          + (r.runWinRate          or 0)
      runAcc[bot].bustRate            = runAcc[bot].bustRate            + (r.bustRate            or 0)
      runAcc[bot].turnsPerFight       = runAcc[bot].turnsPerFight       + (r.turnsPerFight       or 0)
      runAcc[bot].avgHpLostPerFight   = runAcc[bot].avgHpLostPerFight   + (r.avgHpLostPerFight   or 0)
      runAcc[bot].rampTriggers        = runAcc[bot].rampTriggers        + (r.rampTriggers        or 0)
      runAcc[bot].lsTriggers          = runAcc[bot].lsTriggers          + (r.lsTriggers          or 0)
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
      rampTriggers     = math.floor(battleAcc[bot].rampTriggers / ns),
      lsTriggers       = math.floor(battleAcc[bot].lsTriggers / ns),
    }
  end

  print(string.format("\n%s  (avg over seeds %s)", experiments[expKey].label, table.concat(seeds, ",")))
  printSep(110)
  print(string.format("%-12s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s",
    "Bot","BustRate","BatWinR","RunWinR","Turns/F","DmgStand","HpLost/F","RampTrig"))
  printSep(110)
  for _, bot in ipairs(ALL_BOTS) do
    local r = merged[bot]
    print(string.format("%-12s | %s | %s | %s | %s | %s | %s | %s",
      bot,
      pct(r.bustRate), pct(r.battleWinRate), pct(r.runWinRate),
      f2(r.turnsPerFight), f2(r.avgDmg), f1(r.avgHpLostPerFight),
      tostring(r.rampTriggers)))
  end
  printSep(110)

  return merged
end

-- ─────────────────────── Summary table builder ──────────────────────────────
local function printSummaryTable(allResults)
  print("\n\n╔═══════════════════════════════════════════════════════════════════════════════════════════════════╗")
  print("║                      RINGKASAN EKSPERIMEN — Run Win Rate per Bot (avg seed 1-3)                 ║")
  print("╠══════════════════════╦═════════════╦═════════════╦═════════════╦═════════════╦══════════════════════════╣")
  print("║ Eksperimen           ║ cautious    ║ standard    ║ greedy      ║ adaptive    ║ Notes                    ║")
  print("╠══════════════════════╬═════════════╬═════════════╬═════════════╬═════════════╬══════════════════════════╣")
  local labels = { E0="E0 Baseline",E1="E1 Guard OFF",E2="E2 Enemy×1.5",E3="E3 Ramp R2",E4="E4 E2+R2",E5="E5 E4+LS+0.5" }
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
  print("╚══════════════════════╩═════════════╩═════════════╩═════════════╩═════════════╩══════════════════════════╝")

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
  if args.exp == "ALL" then
    toRun = expOrder
  elseif args.exp == "S1" then
    local expC = mergedCfg({})
    runThresholdSweep(expC, N, seeds[1])
    return
  elseif args.exp == "S2" then
    local expC = mergedCfg({})
    runRewardCurves(expC, N, seeds[1])
    return
  elseif args.exp == "S3" then
    local expC = mergedCfg({})
    runDifficultyCal(expC, N, seeds[1])
    return
  else
    toRun = { args.exp }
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