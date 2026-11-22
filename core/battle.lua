local DataLoader = require("core.data_loader")
local Deck = require("core.deck")
local Scoring = require("core.scoring")
local Events = require("core.events")
local RelicManager = require("core.relic_manager")
local RNG = require("core.rng")

local Battle = {}
Battle.__index = Battle

function Battle.new(params)
  params = params or {}
  local data = DataLoader.get()
  local cfg = data.config.battle
  local enemyScale = data.config.enemyScale or { hp = 1.3, damage = 1.3 }

  local self = setmetatable({}, Battle)
  self.rng = params.rng or RNG.new(params.seed or 1)
  self.events = params.events or Events.new()

  -- Player
  self.player = {
    hp = params.playerHp or data.config.player.maxHp,
    maxHp = params.playerMaxHp or data.config.player.maxHp,
    block = 0,
    coins = params.playerCoins or 0
  }

  -- Enemy
  self.enemy = params.enemy or {
    id = "rookie",
    name = "Rookie Gambler",
    hp = 32,
    maxHp = 32,
    intent = { type = "attack", damage = 5 },
    intentPattern = {
      { type = "attack", damage = 5 },
      { type = "attack", damage = 7 }
    },
    patternIndex = 1
  }

  -- R-074: Enemy Scale - apply at battle start via EnemyAI:applyScale
  if enemyScale and (enemyScale.hp ~= 1 or enemyScale.damage ~= 1) then
    if self.enemy.applyScale then
      self.enemy:applyScale(enemyScale.hp or 1, enemyScale.damage or 1)
    end
  end

  -- Relic Manager
  self.relicManager = params.relicManager or RelicManager.new(params.relics or {})
  self.relics = self.relicManager:getRelicIds()
  self.relicSet = self.relicManager.relicSet

  self.relicState = {
    loaded_dice_used_turn = false
  }

  -- Deck
  if params.deck then
    self.deck = params.deck
  else
    local cards = params.startingDeck or data.config.startingDeck
    self.deck = Deck.new(cards, self.rng)
  end

  self.table = {}
  self.tableMax = cfg.tableMax or 10
  self.bustLimitBase = cfg.bustLimit or 21

  self.bustLimit = self.bustLimitBase
  self.squeezeDebuff = 0

  -- Peek charges
  self.peekCharges = cfg.peekCharges or 2
  self.peekedCard = nil
  self.peeked = false

  self.busted = false
  self.turnEnds = false
  self.turn = 1
  self.state = "player_turn"
  self.log = {}

  self:setupEventHandlers()
  self.relicManager:attach(self)
  self.events:emit("onBattleStart", self)

  return self
end

function Battle:setupEventHandlers()
  -- Eraser card effect (R-052)
  self.events:on("onDraw", function(card, battle)
    if card.def.id == "eraser" then
      local n = #battle.table
      if n >= 2 then
        local removed = table.remove(battle.table, n - 1)
        battle.deck:discard(removed)
      end
    end
  end, 10)
end

function Battle:startPlayerTurn()
  self.table = {}
  self.player.block = 0
  self.busted = false
  self.turnEnds = false
  self.peekedCard = nil
  self.peeked = false
  self.relicState.loaded_dice_used_turn = false

  -- R-003: Squeeze enemy debuff applied to bustLimit
  self.bustLimit = self.bustLimitBase - (self.squeezeDebuff or 0)
  self.squeezeDebuff = 0

  self.state = "player_turn"
  self.events:emit("onTurnStart", self)
end

function Battle:getTotalValue()
  local total, _ = Scoring.counted(self.table, self.bustLimit)
  return total
end

function Battle:canHit()
  if self.state ~= "player_turn" or self.turnEnds or self.busted then
    return false
  end
  if #self.table >= self.tableMax then
    return false
  end
  return self.deck:canDraw()
end

function Battle:canPeek()
  if self.state ~= "player_turn" or self.turnEnds or self.busted then
    return false
  end
  return self.peekCharges > 0 and #self.deck.drawPile > 0
end

function Battle:canStand()
  if self.state ~= "player_turn" or self.turnEnds or self.busted then
    return false
  end
  return #self.table > 0
end

function Battle:addLog(msg)
  table.insert(self.log, msg)
end

function Battle:hit(specificCard)
  if not self:canHit() and not specificCard then
    return nil, "cannot_hit"
  end

  local card = specificCard or self.deck:draw()
  if not card then
    return nil, "no_cards"
  end

  self.peekedCard = nil
  self.peeked = false

  table.insert(self.table, card)
  self:addLog("Hit: drew " .. card.def.name)
  self.events:emit("onDraw", card, self)

  local total = self:getTotalValue()
  if total > self.bustLimit then
    -- Trigger onBust before finalizing
    local bustCtx = {
      card = card,
      totalValue = total,
      canceled = false
    }
    self.events:emit("onBust", bustCtx)

    if bustCtx.canceled then
      self.busted = false
      self.turnEnds = false
      return card, "bust_canceled"
    else
      self:handleBust()
      return card, "busted"
    end
  end

  return card, "ok"
end

function Battle:peek()
  if not self:canPeek() then
    return nil, "cannot_peek"
  end
  self.peekCharges = self.peekCharges - 1
  self.peekedCard = self.deck:peek()
  self.peeked = true
  self:addLog("Peeked: " .. self.peekedCard.def.name)
  self.events:emit("onPeek", self.peekedCard, self)
  return self.peekedCard
end

function Battle:sendPeekToBottom()
  if not self.relicSet["loaded_dice"] then
    return false, "no_relic"
  end
  if self.relicState.loaded_dice_used_turn then
    return false, "already_used"
  end
  if not self.peeked or not self.peekedCard then
    return false, "not_peeked"
  end

  self.deck:sendTopToBottom()
  self.relicState.loaded_dice_used_turn = true
  self.peekedCard = nil
  self.peeked = false
  return true
end

function Battle:stand()
  if not self:canStand() then
    return nil, "cannot_stand"
  end

  local ctx = { bustLimit = self.bustLimit }
  local score = Scoring.compute(self.table, self.relics, ctx)

  self.player.block = score.block
  self.enemy.hp = math.max(0, self.enemy.hp - score.damage)

  -- Golden Ticket check (R-053): coins per golden ticket still in Table from onStandCoins
  for _, c in ipairs(self.table) do
    if c.def.id == "golden_ticket" then
      self.player.coins = self.player.coins + (c.def.onStandCoins or 0)
    end
  end

  self:addLog("Stand: dealt " .. score.damage .. " damage")
  if score.perfect then
    self:addLog("PERFECT!")
  end
  self.events:emit("onStand", score, self)
  if score.perfect then
    self.events:emit("onPerfect", score, self)
  end

  self.turnEnds = true
  if self.enemy.hp <= 0 then
    self.state = "won"
    self.events:emit("onBattleEnd", "win", self)
  else
    self.state = "enemy_turn"
  end

  return score
end

function Battle:handleBust()
  self.busted = true
  self.turnEnds = true
  self.player.block = 0
  self.state = "enemy_turn"
  self:addLog("BUST! Total exceeded " .. self.bustLimit)
end

function Battle:executeEnemyTurn()
  if self.state ~= "enemy_turn" then
    return
  end

  if self.enemy.executeIntent then
    self.enemy:executeIntent(self)
  else
    local intent = self.enemy.intent
    if intent then
      if intent.type == "attack" or intent.type == "heavy_attack" then
        local dmg = intent.damage or 0
        local unblocked = math.max(0, dmg - self.player.block)
        self.player.hp = math.max(0, self.player.hp - unblocked)
        self:addLog("Enemy attacked for " .. unblocked .. " damage")
      elseif intent.type == "squeeze" then
        local dmg = intent.damage or 0
        local unblocked = math.max(0, dmg - self.player.block)
        self.player.hp = math.max(0, self.player.hp - unblocked)
        self.squeezeDebuff = intent.bustLimitReduction or 2
        self:addLog("Enemy squeezed! Bust Limit -" .. (intent.bustLimitReduction or 2))
      elseif intent.type == "curse" then
        local count = intent.count or 1
        for _ = 1, count do
          local dud = Deck.createInstance("dud")
          self.deck:addTemporaryToDraw(dud, true)
        end
        self:addLog("Enemy cursed! Added " .. count .. " Dud(s)")
      end
    end
  end

  if self.player.hp <= 0 then
    self.state = "lost"
    self.events:emit("onBattleEnd", "lose", self)
    return
  end

  self:cleanUp()
end

-- R-012: Clean Up
function Battle:cleanUp()
  -- 1. Roll Glass Card break (shatterChance from card def)
  for i = #self.table, 1, -1 do
    local c = self.table[i]
    if c.def.id == "glass" then
      local roll = self.rng:random()
      local shatterChance = c.def.shatterChance or 0.25
      if roll < shatterChance then
        -- Permanently destroy from player deck
        self.deck:removeCard(c.uid)
        table.remove(self.table, i)
      end
    end
  end

  -- 2. Move Table cards to Discard or Exhaust
  for _, c in ipairs(self.table) do
    if c.def.exhaust then
      self.deck:exhaust(c)
    else
      self.deck:discard(c)
    end
  end
  self.table = {}

  -- 3. Cycle enemy intent
  if self.enemy.advanceIntent then
    self.enemy:advanceIntent()
  elseif self.enemy.intentPattern and #self.enemy.intentPattern > 0 then
    self.enemy.patternIndex = (self.enemy.patternIndex % #self.enemy.intentPattern) + 1
    self.enemy.intent = self.enemy.intentPattern[self.enemy.patternIndex]
  end

  self.turn = self.turn + 1
  self:startPlayerTurn()
end

-- R-040: Bust Chance
function Battle:getBustChance()
  local currentTotal = self:getTotalValue()

  -- If top card was peeked, exact 0.0 or 1.0
  if self.peeked and self.peekedCard then
    local d = self.peekedCard.def
    local v = (d.id == "ace") and (d.valueAlt or 1) or d.value
    return (currentTotal + v > self.bustLimit) and 1.0 or 0.0
  end

  local pile = self.deck.drawPile
  if #pile == 0 then
    pile = self.deck.discardPile
  end
  if #pile == 0 then
    return 0.0
  end

  local bustCount = 0
  for _, c in ipairs(pile) do
    local d = c.def
    local v = (d.id == "ace") and (d.valueAlt or 1) or d.value
    if currentTotal + v > self.bustLimit then
      bustCount = bustCount + 1
    end
  end

  return bustCount / #pile
end

return Battle
