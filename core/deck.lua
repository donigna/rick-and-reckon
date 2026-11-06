local DataLoader = require("core.data_loader")

local Deck = {}
Deck.__index = Deck

local nextUid = 1

function Deck.resetUid()
  nextUid = 1
end

function Deck.createInstance(cardDefOrId, chipBonus)
  local def = cardDefOrId
  if type(cardDefOrId) == "string" then
    local data = DataLoader.get()
    def = data.cardsById[cardDefOrId]
    if not def then
      error("Deck: Unknown card id: " .. tostring(cardDefOrId))
    end
  end
  local uid = nextUid
  nextUid = nextUid + 1
  return {
    uid = uid,
    def = def,
    chipBonus = chipBonus or 0
  }
end

function Deck.new(cardList, rng)
  local self = setmetatable({}, Deck)
  self.rng = rng
  self.allCards = {}
  self.drawPile = {}
  self.discardPile = {}
  self.exhaustPile = {}

  if cardList then
    for _, item in ipairs(cardList) do
      if item.def and item.uid then
        table.insert(self.allCards, item)
      else
        table.insert(self.allCards, Deck.createInstance(item))
      end
    end
  end

  return self
end

-- R-001: Start of battle: all cards returned to draw pile and shuffled.
function Deck:resetForBattle()
  self.drawPile = {}
  self.discardPile = {}
  self.exhaustPile = {}

  for _, c in ipairs(self.allCards) do
    table.insert(self.drawPile, c)
  end

  if self.rng then
    self.rng:shuffle(self.drawPile)
  end
end

-- R-006: Reshuffle discard into draw when draw is empty. Table cards must NOT be included.
function Deck:canDraw()
  return #self.drawPile > 0 or #self.discardPile > 0
end

function Deck:draw()
  if #self.drawPile == 0 then
    if #self.discardPile > 0 then
      -- Reshuffle discard into draw
      for _, c in ipairs(self.discardPile) do
        table.insert(self.drawPile, c)
      end
      self.discardPile = {}
      if self.rng then
        self.rng:shuffle(self.drawPile)
      end
    else
      return nil
    end
  end

  return table.remove(self.drawPile, 1)
end

-- R-007: peek top card without drawing it
function Deck:peek()
  if #self.drawPile == 0 then
    return nil
  end
  return self.drawPile[1]
end

-- Loaded Dice relic support: move top card to bottom of draw pile
function Deck:sendTopToBottom()
  if #self.drawPile <= 1 then
    return
  end
  local top = table.remove(self.drawPile, 1)
  table.insert(self.drawPile, top)
end

function Deck:discard(card)
  table.insert(self.discardPile, card)
end

function Deck:exhaust(card)
  table.insert(self.exhaustPile, card)
end

-- Curse mechanic: add temporary card into draw pile and shuffle
function Deck:addTemporaryToDraw(card, shuffle)
  table.insert(self.drawPile, card)
  if shuffle and self.rng then
    self.rng:shuffle(self.drawPile)
  end
end

-- Permanent deck operations
function Deck:addCard(cardDefOrId, chipBonus)
  local inst = Deck.createInstance(cardDefOrId, chipBonus)
  table.insert(self.allCards, inst)
  return inst
end

function Deck:removeCard(uid)
  for i, c in ipairs(self.allCards) do
    if c.uid == uid then
      return table.remove(self.allCards, i)
    end
  end
  return nil
end

function Deck:canUpgrade(card)
  local data = DataLoader.get()
  local maxUpgrades = data.config.upgrade.maxPerCard or 1
  return (card.upgradeCount or 0) < maxUpgrades
end

function Deck:upgradeCard(card)
  if not self:canUpgrade(card) then
    return false
  end
  local data = DataLoader.get()
  local bonus = data.config.upgrade.chipBonus or 6
  card.chipBonus = (card.chipBonus or 0) + bonus
  card.upgradeCount = (card.upgradeCount or 0) + 1
  return true
end

return Deck
