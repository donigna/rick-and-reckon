local DataLoader = require("core.data_loader")
local Deck = require("core.deck")

local EnemyAI = {}
EnemyAI.__index = EnemyAI

function EnemyAI.new(enemyDefOrId)
  local def = enemyDefOrId
  if type(enemyDefOrId) == "string" then
    local data = DataLoader.get()
    def = data.enemiesById[enemyDefOrId]
    if not def then
      error("EnemyAI: Unknown enemy id " .. tostring(enemyDefOrId))
    end
  end

  local self = setmetatable({}, EnemyAI)
  self.def = def
  self.id = def.id
  self.name = def.name
  self.maxHp = def.hp
  self.hp = def.hp
  self.currentPhaseIndex = 1
  self.patternIndex = 1

  -- Store own copy of pattern (for scaling)
  if def.phases then
    self.phasePatterns = {}
    for _, phase in ipairs(def.phases) do
      local patternCopy = {}
      for _, intent in ipairs(phase.pattern) do
        table.insert(patternCopy, { type = intent.type, damage = intent.damage, bustLimitReduction = intent.bustLimitReduction, count = intent.count, addCard = intent.addCard })
      end
      table.insert(self.phasePatterns, patternCopy)
    end
  else
    self.pattern = {}
    for _, intent in ipairs(def.pattern) do
      table.insert(self.pattern, { type = intent.type, damage = intent.damage, bustLimitReduction = intent.bustLimitReduction, count = intent.count, addCard = intent.addCard })
    end
  end

  self:init()
  return self
end

function EnemyAI:init()
  local pattern = self:evaluatePattern()
  self.patternIndex = 1
  self.intent = pattern[1]
end

function EnemyAI:evaluatePattern()
  if self.def.phases then
    local hpPct = self.hp / self.maxHp
    local targetPhaseIndex = 1
    for i, phase in ipairs(self.def.phases) do
      if phase.when == "hp_pct_above_50" and hpPct > 0.5 then
        targetPhaseIndex = i
        break
      elseif phase.when == "hp_pct_at_or_below_50" and hpPct <= 0.5 then
        targetPhaseIndex = i
        break
      end
    end

    if targetPhaseIndex ~= self.currentPhaseIndex then
      self.currentPhaseIndex = targetPhaseIndex
      self.patternIndex = 1
    end

    return self.phasePatterns[self.currentPhaseIndex]
  else
    return self.pattern
  end
end

function EnemyAI:advanceIntent()
  local prevPhase = self.currentPhaseIndex
  local pattern = self:evaluatePattern()

  if self.def.phases and prevPhase ~= self.currentPhaseIndex then
    -- R-073: pattern index resets to 1 on phase change
    self.patternIndex = 1
  else
    self.patternIndex = (self.patternIndex % #pattern) + 1
  end

  self.intent = pattern[self.patternIndex]
  return self.intent
end

function EnemyAI:executeIntent(battle)
  local intent = self.intent
  if not intent then return end

  if intent.type == "attack" or intent.type == "heavy_attack" then
    local dmg = intent.damage or 0
    local unblocked = math.max(0, dmg - battle.player.block)
    battle.player.hp = math.max(0, battle.player.hp - unblocked)
  elseif intent.type == "squeeze" then
    local dmg = intent.damage or 0
    local unblocked = math.max(0, dmg - battle.player.block)
    battle.player.hp = math.max(0, battle.player.hp - unblocked)
    battle.squeezeDebuff = intent.bustLimitReduction or 2
  elseif intent.type == "curse" then
    local count = intent.count or 1
    local cardId = intent.addCard or "dud"
    for _ = 1, count do
      local dud = Deck.createInstance(cardId)
      battle.deck:addTemporaryToDraw(dud, true)
    end
  end
end

-- Apply enemy scale (R-074) to this enemy's patterns
function EnemyAI:applyScale(hpScale, dmgScale)
  self.maxHp = math.floor(self.maxHp * hpScale)
  self.hp = self.maxHp
  local function scaleIntent(intent)
    if intent.damage then
      intent.damage = math.floor(intent.damage * dmgScale)
    end
  end
  if self.def.phases then
    for _, pattern in ipairs(self.phasePatterns) do
      for _, intent in ipairs(pattern) do
        scaleIntent(intent)
      end
    end
  else
    for _, intent in ipairs(self.pattern) do
      scaleIntent(intent)
    end
  end
  -- Re-evaluate current intent after scaling
  self:init()
end

return EnemyAI