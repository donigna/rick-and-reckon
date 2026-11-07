-- play_cli.lua — CLI playtest for Risk & Reckon core mechanics
-- Usage: luajit play_cli.lua [seed]
package.path = package.path .. ";./?.lua;./lib/?.lua"

local DataLoader = require("core.data_loader")
local Deck       = require("core.deck")
local Scoring    = require("core.scoring")
local RNG        = require("core.rng")
local Battle     = require("core.battle")
local EnemyAI    = require("core.enemy_ai")
local RelicManager = require("core.relic_manager")

local data = DataLoader.load("data")
local cfg = data.config

local seed = tonumber(arg[1]) or os.time()
print(string.format("=== Risk & Reckon CLI Playtest (seed: %d) ===", seed))
print("Commands: h=hit, p=peek, s=stand, q=quit, ?=help")
print()

local rng = RNG.new(seed)
local mvpPool = RelicManager.getMvpPool()
local chosenRelic = mvpPool[rng:random(1, #mvpPool)]
print(string.format("Starting relic: %s", data.relicsById[chosenRelic].name))

local enemyPool = {}
for _, e in ipairs(data.enemies) do
  if e.pool == "normal" then table.insert(enemyPool, e.id) end
end
local enemyId = enemyPool[rng:random(1, #enemyPool)]
local enemy = EnemyAI.new(enemyId)

local battle = Battle.new({
  relics = { chosenRelic },
  enemy = enemy,
  rng = rng,
  playerHp = cfg.player.maxHp,
  playerMaxHp = cfg.player.maxHp,
})
battle.deck:resetForBattle()

local function printState()
  print(string.rep("-", 60))
  print(string.format("HP: %d/%d  |  Enemy: %s (%d/%d)  |  Intent: %s %d",
    battle.player.hp, battle.player.maxHp,
    battle.enemy.name, battle.enemy.hp, battle.enemy.maxHp,
    battle.enemy.intent.type:upper(), battle.enemy.intent.damage or 0))
  print(string.format("Bust Limit: %d  |  Peek Charges: %d  |  Bust Chance: %.0f%%",
    battle.bustLimit, battle.peekCharges, battle:getBustChance() * 100))
  print("Table:")
  if #battle.table == 0 then
    print("  (empty)")
  else
    local total = 0
    for i, c in ipairs(battle.table) do
      local def = c.def
      local val = (def.id == "ace") and (def.valueAlt or 1) or def.value
      total = total + val
      print(string.format("  %d. %s (val=%d, chips=%d, addMult=%s, mulMult=%s)",
        i, def.name, val, c.chipBonus + (def.chips or 0),
        tostring(def.addMult or 0), tostring(def.mulMult or 1)))
    end
    print(string.format("  Total Value: %d", battle:getTotalValue()))
  end
  print()
end

local function printScore()
  local score = Scoring.compute(battle.table, battle.relics, { bustLimit = battle.bustLimit })
  print(string.format("Score: Chips=%d  Mult=%.2f  Mul=%.2f  Damage=%d  Block=%d  Perfect=%s",
    score.chips, score.addMult, score.mulMult, score.damage, score.block, tostring(score.perfect)))
  if #score.scoreLog > 0 then
    print("  Breakdown:")
    for _, entry in ipairs(score.scoreLog) do
      print(string.format("    %s: %s %+s", entry.source, entry.kind, tostring(entry.amount)))
    end
  end
end

printState()

while true do
  local canHit = battle:canHit()
  local canPeek = battle:canPeek()
  local canStand = battle:canStand()
  
  local prompt = "Action"
  local opts = {}
  if canHit then table.insert(opts, "h=hit") end
  if canPeek then table.insert(opts, "p=peek") end
  if canStand then table.insert(opts, "s=stand") end
  table.insert(opts, "q=quit")
  prompt = prompt .. " [" .. table.concat(opts, ", ") .. "]: "
  
  io.write(prompt)
  io.flush()
  local input = io.read()
  if not input then break end
  input = input:lower():match("^%s*(.-)%s*$")
  
  if input == "h" or input == "hit" then
    if not canHit then
      print("Cannot hit!")
    else
      local card, res = battle:hit()
      if res == "busted" then
        print(string.format("Drew %s -> BUST! (Total was %d, limit %d)",
          card.def.name, battle:getTotalValue() + (card.def.id == "ace" and 1 or card.def.value), battle.bustLimit))
        print("Turn ends. Enemy attacks...")
        printState()
        battle:executeEnemyTurn()
        if battle.state == "lost" then
          print("YOU DIED!")
          break
        end
        printState()
      elseif res == "bust_canceled" then
        print(string.format("Drew %s -> Safety Helmet canceled bust! Turn continues.", card.def.name))
        printState()
      else
        print(string.format("Drew %s (Total: %d)", card.def.name, battle:getTotalValue()))
        printState()
      end
    end
    
  elseif input == "p" or input == "peek" then
    if not canPeek then
      print("Cannot peek!")
    else
      local card = battle:peek()
      print(string.format("Peeked: %s (value=%d)", card.def.name, (card.def.id == "ace" and 1 or card.def.value)))
      if battle.relicSet["loaded_dice"] then
        print("  (Loaded Dice: type 'b' to send to bottom)")
      end
    end
    
  elseif input == "b" and battle.peeked and battle.relicSet["loaded_dice"] then
    local ok = battle:sendPeekToBottom()
    if ok then
      print("Sent peeked card to bottom of draw pile.")
    else
      print("Cannot send to bottom.")
    end
    
  elseif input == "s" or input == "stand" then
    if not canStand then
      print("Cannot stand (need at least 1 card)!")
    else
      printScore()
      local score = battle:stand()
      if score then
        print(string.format("Dealt %d damage to %s!", score.damage, battle.enemy.name))
        if score.perfect then
          print("*** PERFECT! ***")
        end
      end
      
      if battle.enemy.hp <= 0 then
        print(string.format("%s DEFEATED! Victory!", battle.enemy.name))
        -- For CLI, just end after one battle
        print("Battle won!")
        break
      end
      
      print("Enemy turn...")
      battle:executeEnemyTurn()
      if battle.state == "lost" then
        print("YOU DIED!")
        break
      end
      printState()
    end
    
  elseif input == "q" or input == "quit" then
    print("Quitting...")
    break
    
  elseif input == "?" or input == "help" then
    print("Commands:")
    print("  h / hit     - Draw a card")
    print("  p / peek    - Look at top card (costs 1 peek charge)")
    print("  b           - Send peeked card to bottom (Loaded Dice)")
    print("  s / stand   - End turn, deal damage, gain block")
    print("  q / quit    - Exit")
    print()
    
  else
    print("Unknown command. Type ? for help.")
  end
  
  if battle.state == "won" or battle.state == "lost" then
    break
  end
end

print(string.format("Final: Player HP %d, Enemy HP %d", battle.player.hp, battle.enemy.hp))