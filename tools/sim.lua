-- tools/sim.lua - Headless balancing simulator for Risk & Reckon v1.2 / v1.3
-- Usage: luajit tools/sim.lua [--battles N] [--seed S] [--bot B]
-- Default: --battles 10000 --seed 1
package.path = package.path .. ';./?.lua;./lib/?.lua'

local DataLoader   = require('core.data_loader')
local Deck         = require('core.deck')
local Scoring      = require('core.scoring')
local RNG          = require('core.rng')
local Battle       = require('core.battle')
local EnemyAI      = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')
local MapGen       = require('core.map_gen')

local data = DataLoader.load('data')
local cfgOrig = data.config
local cfg = cfgOrig.battle
local rampCfg = cfgOrig.closenessRamp or {}
local enemyScale = cfgOrig.enemyScale or { hp = 1.3, damage = 1.3 }
local simTargets = cfgOrig.simTargets or {}

-- Parse CLI arguments
local args = { battles = 10000, seed = 1, bot = nil }
local i = 1
while i <= #arg do
  if arg[i] == '--battles' and arg[i+1] then
    args.battles = tonumber(arg[i+1]); i = i + 2
  elseif arg[i] == '--seed' and arg[i+1] then
    args.seed = tonumber(arg[i+1]); i = i + 2
  elseif arg[i] == '--bot' and arg[i+1] then
    args.bot = arg[i+1]; i = i + 2
  else
    i = i + 1
  end
end

local normalEnemies = {}
local eliteEnemies = {}
for _, e in ipairs(data.enemies) do
  if e.pool == 'normal' then
    table.insert(normalEnemies, e.id)
  elseif e.pool == 'elite' then
    table.insert(eliteEnemies, e.id)
  end
end

-- Bot decision logic
local function chooseAction(policy, battle)
  local total = battle:getTotalValue()
  local limit = battle.bustLimit

  if policy == 'cautious' then
    if total >= 15 and battle:canStand() then return 'stand' end
    if battle:canHit() then return 'hit' end
    return 'stand'

  elseif policy == 'standard' then
    if total >= 17 and battle:canStand() then return 'stand' end
    if battle:canHit() then return 'hit' end
    return 'stand'

  elseif policy == 'greedy' then
    if total >= 19 and battle:canStand() then return 'stand' end
    if battle:canHit() then return 'hit' end
    return 'stand'

  elseif policy == 'adaptive' then
    if battle:canPeek() and not battle.peeked then return 'peek' end

    if battle.peeked and battle.peekedCard then
      local peekVal = battle.peekedCard.def.value or 0
      if battle.peekedCard.def.id == 'ace' then peekVal = 1 end
      if total + peekVal > limit then
        if battle.relicSet['loaded_dice'] and not battle.relicState.loaded_dice_used_turn then
          return 'send_to_bottom'
        end
        if battle:canStand() then return 'stand' end
      else
        return 'hit'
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
    if bc >= threshold and battle:canStand() then return 'stand' end
    if battle:canHit() then return 'hit' end
    return 'stand'

  elseif policy and type(policy) == 'number' then
    if total >= policy and battle:canStand() then return 'stand' end
    if battle:canHit() then return 'hit' end
    return 'stand'

  else
    if battle:canStand() then return 'stand' else return 'hit' end
  end
end

-- Single battle simulation
local function simulateBattle(botPolicy, relicId, enemyId, rng, initialDeck, initialHp)
  local deckCards = initialDeck or cfgOrig.startingDeck
  local rngDeck   = Deck.new(deckCards, rng)
  local relics    = relicId and { relicId } or {}
  local enemy     = EnemyAI.new(enemyId)

  local battle = Battle.new({
    deck         = rngDeck,
    relics       = relics,
    enemy        = enemy,
    rng          = rng,
    playerHp     = initialHp or cfgOrig.player.maxHp,
    playerMaxHp  = cfgOrig.player.maxHp,
  })
  battle.deck:resetForBattle()

  local enemyTurns    = 0
  local totalDamage   = 0
  local standCount    = 0
  local bustCount     = 0
  local playerTurns   = 0
  local perfectCount  = 0
  local hpLost        = 0
  local hitCount      = 0

  while battle.state ~= 'won' and battle.state ~= 'lost' and enemyTurns < 60 do
    if battle.state == 'player_turn' then
      playerTurns = playerTurns + 1
      while battle.state == 'player_turn' do
        local action = chooseAction(botPolicy, battle)
        if action == 'peek' then
          battle:peek()
        elseif action == 'send_to_bottom' then
          battle:sendPeekToBottom()
        elseif action == 'hit' then
          hitCount = hitCount + 1
          local _, res = battle:hit()
          if res == 'busted' then
            bustCount = bustCount + 1
            break
          end
        elseif action == 'stand' then
          local score = battle:stand()
          if score then
            totalDamage = totalDamage + score.damage
            standCount = standCount + 1
            if score.perfect then perfectCount = perfectCount + 1 end
          end
          break
        end
      end

      if battle.state == 'enemy_turn' then
        local hpBefore = battle.player.hp
        battle:executeEnemyTurn()
        hpLost = hpLost + math.max(0, hpBefore - battle.player.hp)
        enemyTurns = enemyTurns + 1
      end
    end
  end

  local resolutions = standCount + bustCount

  return {
    won          = (battle.state == 'won'),
    enemyTurns   = enemyTurns,
    damage       = totalDamage,
    standCount   = standCount,
    bustCount    = bustCount,
    resolutions  = resolutions,
    playerTurns  = playerTurns,
    hitCount     = hitCount,
    perfectCount = perfectCount,
    hpLost       = hpLost,
    endHp        = battle.player.hp,
    endDeck      = rngDeck.allCards,
  }
end

-- Bot node choice on map
local function chooseMapNode(availableIds, mapData, botPolicy, currentHp, maxHp)
  local nodes = {}
  for _, id in ipairs(availableIds) do
    table.insert(nodes, mapData.nodeById[id])
  end

  -- Rest priority if low HP (<50%)
  if (currentHp / maxHp) < 0.5 then
    for _, n in ipairs(nodes) do
      if n.type == 'rest' then return n end
    end
  end
  -- Shop priority
  for _, n in ipairs(nodes) do
    if n.type == 'shop' then return n end
  end
  -- Rest if available
  for _, n in ipairs(nodes) do
    if n.type == 'rest' then return n end
  end
  -- Normal fight over elite if HP low
  if (currentHp / maxHp) < 0.6 then
    for _, n in ipairs(nodes) do
      if n.type == 'fight' then return n end
    end
  end
  -- Default to first
  return nodes[1]
end

-- Simulate an entire 8-floor run on procedural map
local function simulateRun(botPolicy, relicId, rng, runSeed)
  local hp      = cfgOrig.player.maxHp
  local maxHp   = cfgOrig.player.maxHp
  local deck    = {}
  for _, id in ipairs(cfgOrig.startingDeck) do
    table.insert(deck, Deck.createInstance(id))
  end

  local mapData = MapGen.generate(runSeed or rng:random(1, 1000000))
  local totalEnemyTurns = 0
  local totalBusts      = 0
  local totalPT         = 0
  local totalResolutions = 0
  local totalHitCount   = 0
  local totalDamage     = 0
  local totalStands     = 0
  local totalHpLost     = 0
  local fightsCount     = 0

  local eliteFights     = 0
  local eliteWins       = 0
  local bossFights      = 0
  local bossWins        = 0

  local currentNode = nil
  local startNodes = mapData.startNodes
  local startChosen = chooseMapNode(startNodes, mapData, botPolicy, hp, maxHp)
  currentNode = startChosen

  for floor = 1, 8 do
    local nType = currentNode.type

    if nType == 'fight' or nType == 'elite' or nType == 'boss' then
      local enemyId
      if nType == 'boss' then
        enemyId = 'the_house'
        bossFights = bossFights + 1
      elseif nType == 'elite' then
        enemyId = eliteEnemies[rng:random(1, #eliteEnemies)]
        eliteFights = eliteFights + 1
      else
        enemyId = normalEnemies[rng:random(1, #normalEnemies)]
      end
      fightsCount = fightsCount + 1

      -- DataLoader already loaded once at startup

      local res = simulateBattle(botPolicy, relicId, enemyId, rng, deck, hp)
      totalEnemyTurns   = totalEnemyTurns   + res.enemyTurns
      totalBusts        = totalBusts        + res.bustCount
      totalPT           = totalPT           + res.playerTurns
      totalResolutions  = totalResolutions  + res.resolutions
      totalHitCount     = totalHitCount     + res.hitCount
      totalDamage       = totalDamage       + res.damage
      totalStands       = totalStands       + res.standCount
      totalHpLost       = totalHpLost       + res.hpLost
      hp                = res.endHp
      deck              = res.endDeck

      if res.won then
        if nType == 'elite' then eliteWins = eliteWins + 1 end
        if nType == 'boss' then bossWins = bossWins + 1 end
      else
        return {
          won              = false,
          floorReached     = floor,
          enemyTurns       = totalEnemyTurns,
          bustCount        = totalBusts,
          playerTurns      = totalPT,
          resolutions      = totalResolutions,
          hitCount         = totalHitCount,
          totalDamage      = totalDamage,
          standCount       = totalStands,
          hpLost           = totalHpLost,
          fightsCount      = fightsCount,
          eliteFights      = eliteFights,
          eliteWins        = eliteWins,
          bossFights       = bossFights,
          bossWins         = bossWins,
        }
      end

    elseif nType == 'rest' then
      local heal = math.floor(maxHp * cfgOrig.rest.healPctMaxHp)
      hp = math.min(maxHp, hp + heal)
    end

    if floor < 8 then
      local conns = currentNode.connections
      if not conns or #conns == 0 then
        break
      end
      currentNode = chooseMapNode(conns, mapData, botPolicy, hp, maxHp)
    end
  end

  return {
    won              = true,
    floorReached     = 8,
    enemyTurns       = totalEnemyTurns,
    bustCount        = totalBusts,
    playerTurns      = totalPT,
    resolutions      = totalResolutions,
    hitCount         = totalHitCount,
    totalDamage      = totalDamage,
    standCount       = totalStands,
    hpLost           = totalHpLost,
    fightsCount      = fightsCount,
    eliteFights      = eliteFights,
    eliteWins        = eliteWins,
    bossFights       = bossFights,
    bossWins         = bossWins,
  }
end

-- Run suites
local ALL_BOTS = { 'cautious', 'standard', 'greedy', 'adaptive' }
local SEEDS    = { 1, 2, 3 }

local function runBattleSuite(N, seed)
  local pool = {}
  for _, e in ipairs(data.enemies) do
    if e.pool == 'normal' then table.insert(pool, e.id) end
  end

  local results = {}
  for _, bot in ipairs(ALL_BOTS) do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local hp_lost=0
    local resolutions=0; local hitCount=0
    local mvp = RelicManager.getMvpPool()
    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      -- DataLoader already loaded once at startup
      local eId = pool[rng:random(1, #pool)]
      local res  = simulateBattle(bot, relicId, eId, rng, nil, cfgOrig.player.maxHp)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount
      hp_lost=hp_lost+res.hpLost
      resolutions=resolutions+res.resolutions
      hitCount=hitCount+res.hitCount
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

local function runRunSuite(N, seed)
  local mvp = RelicManager.getMvpPool()
  local results = {}
  for _, bot in ipairs(ALL_BOTS) do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local enemyTurns=0
    local hpLost=0; local fights=0; local stands=0
    local resolutions=0; local hitCount=0
    local eliteF=0; local eliteW=0
    local bossF=0; local bossW=0
    local floorHisto = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0, [7]=0, [8]=0 }

    for b = 1, N do
      local relicId = mvp[rng:random(1, #mvp)]
      local runSeed = rng:random(1, 10000000)
      local res = simulateRun(bot, relicId, rng, runSeed)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      enemyTurns=enemyTurns+res.enemyTurns; hpLost=hpLost+res.hpLost
      fights=fights+res.fightsCount
      resolutions=resolutions+res.resolutions
      hitCount=hitCount+res.hitCount
      stands=stands+res.standCount
      eliteF=eliteF+res.eliteFights
      eliteW=eliteW+res.eliteWins
      bossF=bossF+res.bossFights
      bossW=bossW+res.bossWins

      local fl = res.floorReached or 8
      floorHisto[fl] = (floorHisto[fl] or 0) + 1
    end
    local nf = math.max(1, fights)
    results[bot] = {
      runWinRate          = wins / N,
      bustRate            = pt > 0 and (busts / pt) or 0,
      playerTurnsPerFight = nf > 0 and (resolutions / nf) or 0,
      standsPerFight      = nf > 0 and (stands / nf) or 0,
      bustsPerFight       = nf > 0 and (busts / nf) or 0,
      enemyTurnsPerFight  = nf > 0 and (enemyTurns / nf) or 0,
      hitPerFight         = nf > 0 and (hitCount / nf) or 0,
      totalTurnsPerFight  = nf > 0 and ((resolutions + enemyTurns) / nf) or 0,
      avgHpLostPerFight   = nf > 0 and (hpLost / nf) or 0,
      eliteWinRate        = eliteF > 0 and (eliteW / eliteF) or 0,
      bossWinRate         = bossF > 0 and (bossW / bossF) or 0,
      floorHisto          = floorHisto,
    }
  end
  return results
end

-- EDPT threshold sweep (for EDPT plateau check)
local function runThresholdSweep(N, seed)
  local pool = {}
  for _, e in ipairs(data.enemies) do if e.pool == 'normal' then table.insert(pool, e.id) end end

  local results = {}
  for T = 12, 21 do
    local rng = RNG.new(seed)
    local wins=0; local busts=0; local pt=0; local dmg=0; local hpLost=0
    for b = 1, N do
      -- DataLoader already loaded once at startup
      local eId = pool[rng:random(1, #pool)]
      local res  = simulateBattle(T, nil, eId, rng, nil, cfgOrig.player.maxHp)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; hpLost=hpLost+res.hpLost
    end
    local bustRate = pt > 0 and (busts / pt) or 0
    local edpt     = pt > 0 and (dmg / pt) or 0
    results[T] = { bustRate=bustRate, edpt=edpt, batWinR=wins/N, hpLostF=N>0 and hpLost/N or 0 }
  end
  return results
end

-- Relic metrics
local function runRelicMetrics(N, seed)
  local mvp  = RelicManager.getMvpPool()
  local pool = {}
  for _, e in ipairs(data.enemies) do if e.pool == 'normal' then table.insert(pool, e.id) end end

  local baseline = {}
  for _, bot in ipairs({ 'cautious', 'standard', 'greedy' }) do
    local rng = RNG.new(seed + 777)
    local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local hp_lost=0
    for b = 1, N do
      -- DataLoader already loaded once at startup
      local eId = pool[rng:random(1, #pool)]
      local res = simulateBattle(bot, nil, eId, rng, nil, cfgOrig.player.maxHp)
      if res.won then wins = wins + 1 end
      busts=busts+res.bustCount; pt=pt+res.playerTurns
      dmg=dmg+res.damage; stands=stands+res.standCount; hp_lost=hp_lost+res.hpLost
    end
    baseline[bot] = { wr=wins/N, br=pt>0 and busts/pt or 0, dmg=stands>0 and dmg/stands or 0, hpl=N>0 and hp_lost/N or 0 }
  end

  local relicStats = {}
  for _, rId in ipairs(mvp) do
    relicStats[rId] = {}
    for _, bot in ipairs({ 'cautious', 'standard', 'greedy' }) do
      local rng = RNG.new(seed + 777)
      local wins=0; local busts=0; local pt=0; local dmg=0; local stands=0; local hp_lost=0
      for b = 1, N do
        -- DataLoader already loaded once at startup
        local eId = pool[rng:random(1, #pool)]
        local res = simulateBattle(bot, rId, eId, rng, nil, cfgOrig.player.maxHp)
        if res.won then wins = wins + 1 end
        busts=busts+res.bustCount; pt=pt+res.playerTurns
        dmg=dmg+res.damage; stands=stands+res.standCount; hp_lost=hp_lost+res.hpLost
      end
      local base = baseline[bot]
      local lift = base.dmg > 0 and ((stands>0 and dmg/stands or 0) - base.dmg) / base.dmg or 0
      relicStats[rId][bot] = { wr=wins/N, br=pt>0 and busts/pt or 0, dmg=stands>0 and dmg/stands or 0, hpl=N>0 and hp_lost/N or 0, lift=lift }
    end
  end
  return relicStats
end

-- Formatting
local function pct(v) return string.format('%6.2f%%', (v or 0) * 100) end
local function f2(v)  return string.format('%7.2f', v or 0) end
local function f1(v)  return string.format('%6.1f', v or 0) end
local function printSep(w) print(string.rep('-', w or 110)) end

-- Main
local N = args.battles
local seeds = SEEDS

print(string.format('=== Risk & Reckon Simulator - %d runs x %d seeds ===', N, #seeds))
print(string.format('Config: closenessRamp=%s enemyScale=hpx%.1f dmgx%.1f',
  (next(rampCfg) and 'ON' or 'OFF'), enemyScale.hp, enemyScale.damage))
printSep()

local battleAcc = {}
local runAcc    = {}
local histoAcc  = {}

for _, bot in ipairs(ALL_BOTS) do
  battleAcc[bot] = { battleWinRate=0, bustRate=0, avgDmg=0, avgHpLost=0 }
  runAcc[bot]    = {
    runWinRate          = 0,
    bustRate            = 0,
    playerTurnsPerFight = 0,
    standsPerFight      = 0,
    bustsPerFight       = 0,
    enemyTurnsPerFight  = 0,
    hitPerFight         = 0,
    totalTurnsPerFight  = 0,
    avgHpLostPerFight   = 0,
    eliteWinRate        = 0,
    bossWinRate         = 0,
  }
  histoAcc[bot] = { [1]=0, [2]=0, [3]=0, [4]=0, [5]=0, [6]=0, [7]=0, [8]=0 }
end

for si, seed in ipairs(seeds) do
  local br = runBattleSuite(N, seed)
  local rr = runRunSuite(N, seed)
  for _, bot in ipairs(ALL_BOTS) do
    local b = br[bot] or {}
    local r = rr[bot] or {}
    battleAcc[bot].battleWinRate = battleAcc[bot].battleWinRate + (b.battleWinRate or 0)
    battleAcc[bot].bustRate      = battleAcc[bot].bustRate      + (b.bustRate      or 0)
    battleAcc[bot].avgDmg        = battleAcc[bot].avgDmg        + (b.avgDmg        or 0)
    battleAcc[bot].avgHpLost     = battleAcc[bot].avgHpLost     + (b.avgHpLost     or 0)

    runAcc[bot].runWinRate          = runAcc[bot].runWinRate          + (r.runWinRate          or 0)
    runAcc[bot].bustRate            = runAcc[bot].bustRate            + (r.bustRate            or 0)
    runAcc[bot].playerTurnsPerFight = runAcc[bot].playerTurnsPerFight + (r.playerTurnsPerFight or 0)
    runAcc[bot].standsPerFight      = runAcc[bot].standsPerFight      + (r.standsPerFight      or 0)
    runAcc[bot].bustsPerFight       = runAcc[bot].bustsPerFight       + (r.bustsPerFight       or 0)
    runAcc[bot].enemyTurnsPerFight  = runAcc[bot].enemyTurnsPerFight  + (r.enemyTurnsPerFight  or 0)
    runAcc[bot].hitPerFight         = runAcc[bot].hitPerFight         + (r.hitPerFight         or 0)
    runAcc[bot].totalTurnsPerFight  = runAcc[bot].totalTurnsPerFight  + (r.totalTurnsPerFight  or 0)
    runAcc[bot].avgHpLostPerFight   = runAcc[bot].avgHpLostPerFight   + (r.avgHpLostPerFight   or 0)
    runAcc[bot].eliteWinRate        = runAcc[bot].eliteWinRate        + (r.eliteWinRate        or 0)
    runAcc[bot].bossWinRate         = runAcc[bot].bossWinRate         + (r.bossWinRate         or 0)

    if r.floorHisto then
      for fl = 1, 8 do
        histoAcc[bot][fl] = (histoAcc[bot][fl] or 0) + (r.floorHisto[fl] or 0)
      end
    end
  end
end

local ns = #seeds
local merged = {}
for _, bot in ipairs(ALL_BOTS) do
  merged[bot] = {
    bustRate            = battleAcc[bot].bustRate      / ns,
    battleWinRate       = battleAcc[bot].battleWinRate / ns,
    avgDmg              = battleAcc[bot].avgDmg        / ns,
    avgHpLostBattle     = battleAcc[bot].avgHpLost     / ns,
    runWinRate          = runAcc[bot].runWinRate          / ns,
    playerTurnsPerFight = runAcc[bot].playerTurnsPerFight / ns,
    standsPerFight      = runAcc[bot].standsPerFight      / ns,
    bustsPerFight       = runAcc[bot].bustsPerFight       / ns,
    enemyTurnsPerFight  = runAcc[bot].enemyTurnsPerFight  / ns,
    hitPerFight         = runAcc[bot].hitPerFight         / ns,
    totalTurnsPerFight  = runAcc[bot].totalTurnsPerFight  / ns,
    avgHpLostPerFight   = runAcc[bot].avgHpLostPerFight   / ns,
    eliteWinRate        = runAcc[bot].eliteWinRate        / ns,
    bossWinRate         = runAcc[bot].bossWinRate         / ns,
    floorHisto          = histoAcc[bot],
  }
end

-- Print merged results
printSep(145)
print(string.format('%-10s | %-8s | %-8s | %-8s | %-8s | %-8s | %-8s | %-8s | %-8s | %-8s | %-8s',
  'Bot', 'BatWinR', 'RunWinR', 'Stand/F', 'Bust/F', 'Res/F', 'ETurn/F', 'Hit/F', 'EliteWR', 'BossWR', 'HpLost/F'))
printSep(145)
for _, bot in ipairs(ALL_BOTS) do
  local r = merged[bot]
  print(string.format('%-10s | %s | %s | %s | %s | %s | %s | %s | %s | %s | %s',
    bot, pct(r.battleWinRate), pct(r.runWinRate),
    f2(r.standsPerFight), f2(r.bustsPerFight), f2(r.playerTurnsPerFight),
    f2(r.enemyTurnsPerFight), f2(r.hitPerFight),
    pct(r.eliteWinRate), pct(r.bossWinRate), f1(r.avgHpLostPerFight)))
end
printSep(145)

-- Print Floor Histogram
print('\n=== HISTOGRAM LANTAI BERAKHIR (total over ' .. (N * ns) .. ' runs per bot) ===')
io.write(string.format('%-10s |', 'Bot'))
for fl = 1, 8 do io.write(string.format('   F%-2d    |', fl)) end
print()
printSep(95)
for _, bot in ipairs(ALL_BOTS) do
  io.write(string.format('%-10s |', bot))
  local totalRuns = N * ns
  for fl = 1, 8 do
    local cnt = merged[bot].floorHisto[fl] or 0
    io.write(string.format(' %6.2f%% |', (cnt / totalRuns) * 100))
  end
  print()
end
printSep(95)

-- EDPT Plateau check
print('\n=== EDPT Plateau Check (S1 Threshold Sweep, seed 1) ===')
local thresh = runThresholdSweep(math.min(N, 3000), seeds[1])
local edpt15 = thresh[15].edpt
local edpt17 = thresh[17].edpt
local edpt19 = thresh[19].edpt
local edpt21 = thresh[21].edpt
local maxEDPT = edpt15
for T = 12, 21 do
  if thresh[T].edpt > maxEDPT then maxEDPT = thresh[T].edpt end
end
local ratio17_15 = edpt15 > 0 and (edpt17 / edpt15) or 0
local ratio19_15 = edpt15 > 0 and (edpt19 / edpt15) or 0
local ratio21_max = maxEDPT > 0 and (edpt21 / maxEDPT) or 0
print(string.format('  EDPT: T=15=%.2f  T=17=%.2f (%.1f%% of T15)  T=19=%.2f (%.1f%% of T15)  T=21=%.2f (%.1f%% of max=%.2f)',
  edpt15, edpt17, ratio17_15*100, edpt19, ratio19_15*100, edpt21, ratio21_max*100, maxEDPT))

-- Relic metrics
print('\n=== Relic Metrics (battle-level, seed 1, standard bot) ===')
local rm = runRelicMetrics(math.min(N, 3000), seeds[1])
local mvp = RelicManager.getMvpPool()
for _, rId in ipairs(mvp) do
  local s = rm[rId]['standard'] or {}
  local liftStr = s.lift and string.format('%+5.1f%%', s.lift*100) or 'N/A'
  print(string.format('  %-16s: DmgStand=%.2f  Lift=%s  HPLost=%.1f  BustRate=%s',
    rId, s.dmg, liftStr, s.hpl, pct(s.br)))
end

-- Gate M1 Check
print('\n=== GATE M1 v1.2 / v1.3 CHECK ===')
local std = merged['standard']
local cautious = merged['cautious']
local greedy = merged['greedy']
local adaptive = merged['adaptive']

local checks = {}

-- 1. standardBotBustRate
local b1 = std.bustRate >= simTargets.bustRateStandard[1] and std.bustRate <= simTargets.bustRateStandard[2]
checks[#checks+1] = { name = 'standardBotBustRate', val = string.format('%.1f%%', std.bustRate*100),
  target = string.format('%.0f-%.0f%%', simTargets.bustRateStandard[1]*100, simTargets.bustRateStandard[2]*100), pass = b1 }

-- 2. playerTurnsPerFight (resolutions per fight = stand + bust)
local b2 = std.playerTurnsPerFight >= simTargets.playerTurnsPerFight[1] and std.playerTurnsPerFight <= simTargets.playerTurnsPerFight[2]
checks[#checks+1] = { name = 'playerTurnsPerFight', val = string.format('%.2f', std.playerTurnsPerFight),
  target = string.format('%.0f-%.0f', simTargets.playerTurnsPerFight[1], simTargets.playerTurnsPerFight[2]), pass = b2 }

-- 3. standardBotRunWinRate
local b3 = std.runWinRate >= simTargets.standardBotRunWinRate[1] and std.runWinRate <= simTargets.standardBotRunWinRate[2]
checks[#checks+1] = { name = 'standardBotRunWinRate', val = string.format('%.1f%%', std.runWinRate*100),
  target = string.format('%.0f-%.0f%%', simTargets.standardBotRunWinRate[1]*100, simTargets.standardBotRunWinRate[2]*100), pass = b3 }

-- 4. noBotAbove 90%
local maxRunWR = math.max(cautious.runWinRate, std.runWinRate, greedy.runWinRate, adaptive.runWinRate)
local b4 = maxRunWR <= simTargets.noBotAbove
checks[#checks+1] = { name = 'noBotAbove 90%', val = string.format('%.1f%%', maxRunWR*100),
  target = string.format('<=%.0f%%', simTargets.noBotAbove*100), pass = b4 }

-- 5. adaptiveMinusBestFixedBotRunWinRate >= 8pp
local bestFixed = math.max(cautious.runWinRate, std.runWinRate, greedy.runWinRate)
local diff = adaptive.runWinRate - bestFixed
local b5 = diff >= simTargets.adaptiveMinusBestFixedBotRunWinRate
checks[#checks+1] = { name = 'adaptive - bestFixed >= 8pp', val = string.format('%.1fpp', diff*100),
  target = string.format('>=%.0fpp', simTargets.adaptiveMinusBestFixedBotRunWinRate*100), pass = b5 }

-- 6. EDPT plateau (tolerance: 17,19 >= 89% of T15; 21 <= 70% of max)
local b6 = (ratio17_15 >= 0.89) and (ratio19_15 >= 0.89) and (ratio21_max <= 0.70)
checks[#checks+1] = { name = 'EDPT plateau (17,19>=89% of T15; 21<=70% of max)', val = string.format('17:%.0f%% 19:%.0f%% 21:%.0f%%', ratio17_15*100, ratio19_15*100, ratio21_max*100),
  target = '17,19>=89% of T15; 21<=70% of max', pass = b6 }

-- Print checks
printSep(90)
print(string.format('%-50s | %-10s | %-25s | %s', 'Criterion', 'Value', 'Target', 'Pass'))
printSep(90)
local passed = 0
for _, c in ipairs(checks) do
  print(string.format('%-50s | %-10s | %-25s | %s', c.name, c.val, c.target, c.pass and 'PASS' or 'FAIL'))
  if c.pass then passed = passed + 1 end
end
printSep(90)
print(string.format('PASSED: %d / %d', passed, #checks))

if passed >= 4 then
  print('\n>>> GATE M1 PASSED (majority >= 4/6 criteria) <<<')
else
  print('\n>>> GATE M1 FAILED <<<')
  local failed = {}
  for _, c in ipairs(checks) do if not c.pass then table.insert(failed, c.name) end end
  print('Failed criteria: ' .. table.concat(failed, ', '))
end
