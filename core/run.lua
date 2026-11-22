local DataLoader = require('core.data_loader')
local Deck       = require('core.deck')
local RNG        = require('core.rng')
local MapGen     = require('core.map_gen')

local Run = {}
Run.__index = Run

function Run.new(seed)
  local data = DataLoader.get()
  local self = setmetatable({}, Run)
  self.seed = seed or os.time()
  self.rng = RNG.new(self.seed)

  local cfg = data.config
  self.maxHp = cfg.player.maxHp
  self.hp = self.maxHp
  self.coins = 0
  self.relics = {}
  self.deck = {}
  for _, id in ipairs(cfg.startingDeck) do
    table.insert(self.deck, Deck.createInstance(id))
  end

  self.removeCount = 0
  self.removeCost = self:getRemoveCost()
  self.floor = 1
  self.lantai = 1
  self.map = MapGen.generate(self.seed)

  return self
end

function Run.startRun(seed)
  return Run.new(seed)
end

function Run:getRemoveCost()
  local cfg = DataLoader.get().config.shop
  return cfg.removeBase + (cfg.removeStep * self.removeCount)
end

function Run:applyBattleResult(battle)
  if not battle then return end

  -- Sync HP
  self.hp = battle.player.hp
  self.maxHp = battle.player.maxHp or self.maxHp

  -- Sync Coins (including Golden Ticket rewards earned during battle)
  if battle.player.coins and battle.player.coins > 0 then
    self.coins = self.coins + battle.player.coins
  end

  -- Sync Deck: battle.deck.allCards retains permanent deck
  -- Temporary cards (e.g. Dud from curse) are only in drawPile, not allCards.
  -- Glass card breaks call deck:removeCard(uid), so it is removed from allCards.
  -- Exhausted cards (e.g. Feather) are in exhaustPile during battle, but remain in allCards.
  if battle.deck and battle.deck.allCards then
    self.deck = battle.deck.allCards
  end
end

function Run:applyReward(rewardType, options)
  local cfg = DataLoader.get().config.rewards
  options = options or {}

  if rewardType == 'skip' then
    self.coins = self.coins + (cfg.skipCoins or 10)
    return true
  elseif rewardType == 'card' then
    if options.cardInstance then
      table.insert(self.deck, options.cardInstance)
      return true
    end
  elseif rewardType == 'fight_coins' then
    local amt = options.amount
    if not amt then
      local fightCoins = cfg.fightCoins or { 15, 25 }
      amt = self.rng:random(fightCoins[1], fightCoins[2])
    end
    self.coins = self.coins + amt
    return amt
  elseif rewardType == 'boss_coins' then
    local amt = cfg.bossCoins or 50
    self.coins = self.coins + amt
    return amt
  elseif rewardType == 'elite_coins' then
    local eliteCfg = DataLoader.get().config.mapGen.eliteRewards or { coins = { 30, 45 } }
    local amt = options.amount or self.rng:random(eliteCfg.coins[1], eliteCfg.coins[2])
    self.coins = self.coins + amt
    return amt
  elseif rewardType == 'relic' then
    if options.relicId then
      table.insert(self.relics, options.relicId)
      return true
    end
  end
  return false
end

function Run:buyItem(itemType, itemData)
  if not itemData or not itemData.price then return false, 'invalid_item' end
  if self.coins < itemData.price then return false, 'not_enough_coins' end

  if itemType == 'card' then
    self.coins = self.coins - itemData.price
    table.insert(self.deck, itemData.instance)
    return true
  elseif itemType == 'relic' then
    self.coins = self.coins - itemData.price
    table.insert(self.relics, itemData.relicId)
    return true
  end
  return false, 'unknown_type'
end

function Run:removeCard(cardIndex)
  local cost = self:getRemoveCost()
  if self.coins < cost then return false, 'not_enough_coins' end
  if not cardIndex or cardIndex < 1 or cardIndex > #self.deck then
    return false, 'invalid_index'
  end

  self.coins = self.coins - cost
  local removed = table.remove(self.deck, cardIndex)
  self.removeCount = self.removeCount + 1
  self.removeCost = self:getRemoveCost()
  return true, removed
end

function Run:restHeal()
  local cfg = DataLoader.get().config.rest
  local healPct = cfg.healPctMaxHp or 0.3
  local healAmt = math.floor(self.maxHp * healPct)
  self.hp = math.min(self.maxHp, self.hp + healAmt)
  return healAmt
end

function Run:restUpgrade(cardIndex)
  local cfg = DataLoader.get().config.upgrade
  if not cardIndex or cardIndex < 1 or cardIndex > #self.deck then
    return false, 'invalid_index'
  end

  local card = self.deck[cardIndex]
  if not card then return false, 'card_not_found' end

  local maxPerCard = cfg.maxPerCard or 1
  local curUpgrades = card.upgradeCount or ((card.chipBonus or 0) > 0 and 1 or 0)
  if curUpgrades >= maxPerCard then
    return false, 'already_upgraded'
  end

  card.chipBonus = (card.chipBonus or 0) + (cfg.chipBonus or 6)
  card.upgradeCount = curUpgrades + 1
  return true, card
end

return Run
