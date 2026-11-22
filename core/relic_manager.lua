local DataLoader = require("core.data_loader")

local RelicManager = {}
RelicManager.__index = RelicManager

function RelicManager.new(relicIds)
  local self = setmetatable({}, RelicManager)
  self.relics = {}
  self.relicSet = {}
  local data = DataLoader.get()

  if relicIds then
    for _, id in ipairs(relicIds) do
      self:addRelic(id)
    end
  end

  return self
end

function RelicManager.getMvpPool()
  local data = DataLoader.get()
  local pool = {}
  for _, r in ipairs(data.relics) do
    if r.mvp then
      table.insert(pool, r.id)
    end
  end
  return pool
end

function RelicManager:has(relicId)
  return self.relicSet[relicId] == true
end

function RelicManager:addRelic(relicId)
  local data = DataLoader.get()
  local def = data.relicsById[relicId]
  if not def then
    error("RelicManager: Unknown relic id " .. tostring(relicId))
  end
  if not self.relicSet[relicId] then
    self.relicSet[relicId] = true
    table.insert(self.relics, def)
  end
end

function RelicManager:getRelicIds()
  local ids = {}
  for _, r in ipairs(self.relics) do
    table.insert(ids, r.id)
  end
  return ids
end

function RelicManager:attach(battle)
  local data = DataLoader.get()
  local relicsById = data.relicsById or {}
  local uses = {}

  -- onBattleStart
  battle.events:on("onBattleStart", function(b)
    uses["safety_helmet"] = 0
    if self:has("loaded_dice") then
      local rDef = relicsById["loaded_dice"]
      local peekAdd = 2
      if rDef and rDef.effect and rDef.effect.effects then
        for _, eff in ipairs(rDef.effect.effects) do
          if eff.type == "addPeekCharges" then peekAdd = eff.amount or peekAdd end
        end
      end
      b.peekCharges = b.peekCharges + peekAdd
    end
    if self:has("extended_limit") then
      local rDef = relicsById["extended_limit"]
      local newLimit = 23
      if rDef and rDef.effect and rDef.effect.effects then
        for _, eff in ipairs(rDef.effect.effects) do
          if eff.type == "setBustLimit" then newLimit = eff.value or newLimit end
        end
      end
      b.bustLimitBase = newLimit
      b.bustLimit = newLimit
    end
  end, 20)

  -- onTurnStart
  battle.events:on("onTurnStart", function(b)
    b.relicState.loaded_dice_used_turn = false
  end, 20)

  -- onBust: Safety Helmet
  battle.events:on("onBust", function(ctx)
    local rDef = relicsById["safety_helmet"]
    local maxUses = (rDef and rDef.limit and rDef.limit.uses) or 1
    if self:has("safety_helmet") and (uses["safety_helmet"] or 0) < maxUses then
      uses["safety_helmet"] = (uses["safety_helmet"] or 0) + 1
      ctx.canceled = true
      for i = #battle.table, 1, -1 do
        if battle.table[i] == ctx.card then
          table.remove(battle.table, i)
          break
        end
      end
      battle.deck:discard(ctx.card)
    end
  end, 20)

  -- onPerfect: Vampiric Chip
  battle.events:on("onPerfect", function(score, b)
    if self:has("vampiric_chip") then
      local rDef = relicsById["vampiric_chip"]
      local healAmt = (rDef and rDef.effect and rDef.effect.amount) or 5
      b.player.hp = math.min(b.player.maxHp, b.player.hp + healAmt)
    end
  end, 20)
end

return RelicManager
