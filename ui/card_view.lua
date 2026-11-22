local CardView = {}
CardView.__index = CardView

local Theme = require('ui.theme')
local Layout = require('ui.layout')
local Text = require('ui.text')

local CARD_RADIUS = 6

-- Size presets from layout
local SIZES = {
    table = Layout.Card.table,
    pick = Layout.Card.pick,
    mini = Layout.Card.mini,
}

function CardView.new(cardDef, x, y, chipBonus, faceUp, shattered, sizePreset)
    sizePreset = sizePreset or 'table'
    local size = SIZES[sizePreset] or SIZES.table
    local self = setmetatable({}, CardView)
    self.def = cardDef
    self.x = x or 0
    self.y = y or 0
    self.w = size.w
    self.h = size.h
    self.chipBonus = chipBonus or 0
    self.faceUp = faceUp ~= false
    self.selected = false
    self.hovered = false
    self.shattered = shattered or false
    self.sizePreset = sizePreset
    return self
end

function CardView:update(mx, my)
    self.hovered = mx >= self.x and mx <= self.x + self.w and my >= self.y and my <= self.y + self.h
end

function CardView:contains(mx, my)
    return mx >= self.x and mx <= self.x + self.w and my >= self.y and my <= self.y + self.h
end

function CardView:draw()
    local r, g, b, a = love.graphics.getColor()

    if not self.faceUp then
        -- Card back
        Theme.setColor('bg_panel')
        love.graphics.rectangle('fill', self.x, self.y, self.w, self.h, CARD_RADIUS, CARD_RADIUS)
        Theme.setColor('border_light')
        love.graphics.setLineWidth(2)
        love.graphics.rectangle('line', self.x, self.y, self.w, self.h, CARD_RADIUS, CARD_RADIUS)
        love.graphics.setLineWidth(1)

        -- Pattern on back
        Theme.setColor('gold', 0.15)
        local cx, cy = self.x + self.w / 2, self.y + self.h / 2
        love.graphics.circle('fill', cx, cy, math.min(self.w, self.h) * 0.2)
        Theme.setColor('gold', 0.1)
        love.graphics.circle('line', cx, cy, math.min(self.w, self.h) * 0.2)

        love.graphics.setColor(r, g, b, a)
        return
    end

    local def = self.def
    local isSpecial = def.id == 'ace' or def.id == 'feather' or def.id == 'dud'
        or def.id == 'heavy_iron' or def.id == 'glass'
        or def.id == 'eraser' or def.id == 'golden_ticket'

    -- Card background with selection/hover states
    if self.selected then
        Theme.setColor('blue_light')
    elseif self.hovered then
        Theme.setColor('bg_panel_light')
    else
        Theme.setColor('bg_panel')
    end
    love.graphics.rectangle('fill', self.x, self.y, self.w, self.h, CARD_RADIUS, CARD_RADIUS)

    -- Border
    if isSpecial then
        Theme.setColor('gold')
    elseif self.selected then
        Theme.setColor('blue')
    elseif self.hovered then
        Theme.setColor('border_gold')
    else
        Theme.setColor('border_light')
    end
    love.graphics.setLineWidth(self.selected and 3 or (self.hovered and 2 or 1))
    love.graphics.rectangle('line', self.x, self.y, self.w, self.h, CARD_RADIUS, CARD_RADIUS)
    love.graphics.setLineWidth(1)

    -- Card content
    local cx = self.x + self.w / 2
    local cy = self.y + self.h / 2
    local pad = math.max(4, self.w * 0.03)

    -- Top-left: Value
    local val = def.value or 0
    if def.id == 'ace' then val = 'A' end
    Theme.setColor(isSpecial and 'gold' or 'text_white')
    Theme.setFont(math.max(22, self.w * 0.25), 'bold')
    love.graphics.print(val, self.x + pad, self.y + pad)

    -- Top-right: Suit indicator for number cards
    local suitSize = math.max(10, self.w * 0.07)
    if def.id:match('^n%d+$') then
        local suits = { 'hearts', 'diamonds', 'clubs', 'spades' }
        local suitIdx = (def.value - 2) % 4 + 1
        Theme.drawSuit(suits[suitIdx], self.x + self.w - suitSize * 1.5, self.y + pad, suitSize)
    elseif def.id == 'ace' then
        Theme.drawSuit('hearts', self.x + self.w - suitSize * 1.5, self.y + pad, suitSize)
        Theme.drawSuit('spades', self.x + self.w - suitSize * 1.5, self.y + pad + suitSize * 1.2, suitSize)
    end

    -- Center: Large icon for special cards, or large number
    local iconSize = math.max(24, self.w * 0.35)
    if isSpecial then
        Theme.drawCardIcon(def.id, cx, cy, iconSize)
    else
        -- Number card: large value
        Theme.setFont(math.max(33, self.w * 0.4), 'bold')
        Theme.setColor('text_white')
        love.graphics.printf(tostring(def.value), self.x + pad, cy - iconSize / 2, self.w - 2 * pad, 'center')
    end

    -- Glass crack overlay
    if def.id == 'glass' and self.shattered then
        Theme.drawGlassCrack(self.x + pad, self.y + pad, self.w - 2 * pad, self.h - 2 * pad, true)
    elseif def.id == 'glass' then
        -- Subtle crack indicator
        Theme.drawGlassCrack(self.x + pad, self.y + pad, self.w - 2 * pad, self.h - 2 * pad, false)
    end

    -- Bottom stats bar
    local barH = math.max(50, self.h * 0.2)
    local barY = self.y + self.h - barH
    Theme.setColor('bg_dark', 0.8)
    love.graphics.rectangle('fill', self.x + 2, barY, self.w - 4, barH - 4, 3, 3)

    -- Chips
    local baseChips = def.chips
    if baseChips == 'counted_value' then baseChips = 11 end
    local chips = (baseChips or 0) + self.chipBonus
    local statFont = math.max(16, self.w * 0.13)
    Theme.setFont(statFont)
    Theme.setColor('green_light')
    love.graphics.print('♦ ' .. chips, self.x + pad, barY + 4)

    Theme.setFont(math.max(14, self.w * 0.1))
    -- AddMult
    if (def.addMult or 0) > 0 then
        Theme.setColor('orange')
        love.graphics.print('+' .. def.addMult .. 'M', self.x + pad, barY + barH * 0.55)
    end

    -- MulMult
    if (def.mulMult or 1) ~= 1 then
        Theme.setColor('purple')
        love.graphics.print('×' .. def.mulMult, self.x + self.w - pad - 30, barY + barH * 0.55)
    end

    -- Upgrade marker
    if self.chipBonus > 0 then
        Theme.drawUpgradeMarker(self.x + self.w - pad - 18, barY + barH * 0.25, 14)
    end

    -- Exhaust indicator
    if def.exhaust then
        Theme.setColor('red_light', 0.8)
        love.graphics.printf('EXHAUST', self.x, barY + barH * 0.55, self.w, 'center')
    end

    love.graphics.setColor(r, g, b, a)
end

CardView.WIDTH = SIZES.table.w
CardView.HEIGHT = SIZES.table.h

return CardView
