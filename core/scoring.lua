local DataLoader = require("core.data_loader")

local Scoring = {}

local function normalizeTable(tableCards)
  local data = DataLoader.get()
  local normalized = {}
  for _, c in ipairs(tableCards) do
    if type(c) == "string" then
      local def = data.cardsById[c]
      if not def then error("Scoring: Unknown card id " .. tostring(c)) end
      table.insert(normalized, { def = def, chipBonus = 0 })
    elseif c.def then
      table.insert(normalized, { def = c.def, chipBonus = c.chipBonus or 0 })
    elseif c.id then
      local def = data.cardsById[c.id]
      if not def then error("Scoring: Unknown card id " .. tostring(c.id)) end
      table.insert(normalized, { def = def, chipBonus = c.chipBonus or 0 })
    else
      error("Scoring: Invalid card format in table")
    end
  end
  return normalized
end

local function normalizeRelics(relics)
  local set = {}
  if not relics then return set end
  for _, r in ipairs(relics) do
    if type(r) == "string" then
      set[r] = true
    elseif type(r) == "table" and r.id then
      set[r.id] = true
    end
  end
  return set
end

-- R-030: Count Ace as 1, promote to 11 while total <= bustLimit
function Scoring.counted(tableCards, limit)
  local fixed = 0
  local aces = 0
  for _, c in ipairs(tableCards) do
    if c.def.id == "ace" then
      aces = aces + 1
    else
      fixed = fixed + c.def.value
    end
  end

  local total = fixed + aces
  local elevens = 0
  while elevens < aces and (total + 10) <= limit do
    total = total + 10
    elevens = elevens + 1
  end

  return total, elevens
end

-- R-020: Score Pipeline
function Scoring.compute(tableCards, relics, ctx)
  local data = DataLoader.get()
  local cfg = data.config.battle
  local rampCfg = data.config.closenessRamp or {}
  ctx = ctx or {}
  local limit = ctx.bustLimit or cfg.bustLimit

  local tableNorm = normalizeTable(tableCards)
  local relicSet = normalizeRelics(relics)

  local totalValue, elevens = Scoring.counted(tableNorm, limit)

  local scoreLog = {}
  local baseChips = 0
  local bonusChips = 0
  local addMult = 0
  local mulMult = 1.0

  local aceLeft = elevens
  for _, c in ipairs(tableNorm) do
    local d = c.def
    local cardChips = 0
    if d.id == "ace" then
      if aceLeft > 0 then
        cardChips = 11
        aceLeft = aceLeft - 1
      else
        cardChips = 1
      end
    else
      cardChips = d.chips
    end
    cardChips = cardChips + (c.chipBonus or 0)
    baseChips = baseChips + cardChips
    table.insert(scoreLog, { source = d.name or d.id, kind = "chips", amount = cardChips })

    if (d.addMult or 0) > 0 then
      addMult = addMult + d.addMult
      table.insert(scoreLog, { source = d.name or d.id, kind = "addMult", amount = d.addMult })
    end
    if (d.mulMult or 1) ~= 1 then
      mulMult = mulMult * d.mulMult
      table.insert(scoreLog, { source = d.name or d.id, kind = "mulMult", amount = d.mulMult })
    end
  end

  -- Relic bonuses (Phase 1 / MVP)
  if relicSet["lucky_seven"] then
    local hasSeven = false
    for _, c in ipairs(tableNorm) do
      if c.def.id ~= "ace" and c.def.value == 7 then
        hasSeven = true
        break
      end
    end
    if hasSeven then
      addMult = addMult + 1
      table.insert(scoreLog, { source = "Lucky Seven", kind = "addMult", amount = 1 })
    end
  end

  if relicSet["pair_power"] then
    local ranks = {}
    local hasPair = false
    for _, c in ipairs(tableNorm) do
      local r = c.def.rank
      if r ~= nil then
        if ranks[r] then
          hasPair = true
          break
        end
        ranks[r] = true
      end
    end
    if hasPair then
      bonusChips = bonusChips + 15
      table.insert(scoreLog, { source = "Pair Power", kind = "chips", amount = 15 })
    end
  end

  local chipsTotal = baseChips + bonusChips

  -- Perfect check (R-021, R-024)
  local perfect = (totalValue == cfg.perfectValue)
  if limit < cfg.perfectValue then
    perfect = false
  end

  local perfectMult = cfg.perfectMult
  if relicSet["extended_limit"] then
    perfectMult = 2
  end

  -- R-025, R-026: Closeness Ramp (applied at Stage 4, multiplicative on MulFactor)
  -- Only for non-Perfect, non-Underdog stands. Ramp, Perfect, and Underdog are mutually exclusive.
  local underdogActive = relicSet["underdog_badge"] and totalValue <= 15

  if perfect then
    mulMult = mulMult * perfectMult
    table.insert(scoreLog, { source = "Perfect", kind = "mulMult", amount = perfectMult })
  elseif underdogActive then
    -- R-022: Underdog and Perfect MUST NOT be active together
    mulMult = mulMult * 2.5
    table.insert(scoreLog, { source = "Underdog Badge", kind = "mulMult", amount = 2.5 })
  else
    -- R-025: Closeness Ramp from config
    local rampMult = rampCfg[tostring(totalValue)]
    if rampMult and rampMult ~= 1 then
      mulMult = mulMult * rampMult
      table.insert(scoreLog, { source = "Closeness Ramp", kind = "mulMult", amount = rampMult })
    end
  end

  local multTotal = 1 + addMult
  local damage = math.floor(chipsTotal * multTotal * mulMult + 1e-9)
  local block = math.floor(totalValue / cfg.guardDivisor)

  return {
    totalValue = totalValue,
    chips = chipsTotal,
    addMult = multTotal,
    mulMult = mulMult,
    perfect = perfect,
    damage = damage,
    block = block,
    scoreLog = scoreLog
  }
end

return Scoring
