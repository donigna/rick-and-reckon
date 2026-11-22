local CardView = {}
CardView.__index = CardView

local Theme = require('ui.theme')

local CARD_W = 200
local CARD_H = 300
local CARD_RADIUS = 6

function CardView.new(cardDef, x, y, chipBonus, faceUp, shattered)
    local self = setmetatable({}, CardView)
    self.def = cardDef
    self.x = x or 0
    self.y = y or 0
    self.chipBonus = chipBonus or 0
    self.faceUp = faceUp ~= false
    self.selected = false
    self.hovered = false
    self.shattered = shattered or false
    return self
end

function CardView:update(mx, my)
    self.hovered = mx >= self.x and mx <= self.x + CARD_W and my >= self.y and my <= self.y + CARD_H
end

function CardView:contains(mx, my)
    return mx >= self.x and mx <= self.x + CARD_W and my >= self.y and my <= self.y + CARD_H
end

function CardView:draw()
    local r, g, b, a = love.graphics.getColor()

    if not self.faceUp then
        -- Card back
        Theme.setColor('bg_panel')
        love.graphics.rectangle('fill', self.x, self.y, CARD_W, CARD_H, CARD_RADIUS, CARD_RADIUS)
        Theme.setColor('border_light')
        love.graphics.setLineWidth(2)
        love.graphics.rectangle('line', self.x, self.y, CARD_W, CARD_H, CARD_RADIUS, CARD_RADIUS)
        love.graphics.setLineWidth(1)

        -- Pattern on back
        Theme.setColor('gold', 0.15)
        local cx, cy = self.x + CARD_W / 2, self.y + CARD_H / 2
        love.graphics.circle('fill', cx, cy, 20)
        Theme.setColor('gold', 0.1)
        love.graphics.circle('line', cx, cy, 20)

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
    love.graphics.rectangle('fill', self.x, self.y, CARD_W, CARD_H, CARD_RADIUS, CARD_RADIUS)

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
    love.graphics.rectangle('line', self.x, self.y, CARD_W, CARD_H, CARD_RADIUS, CARD_RADIUS)
    love.graphics.setLineWidth(1)

    -- Card content
    local cx = self.x + CARD_W / 2
    local cy = self.y + CARD_H / 2

    -- Top-left: Value
    local val = def.value or 0
    if def.id == 'ace' then val = 'A' end
    Theme.setColor(isSpecial and 'gold' or 'text_white')
    Theme.setFont(42, 'bold')
    love.graphics.print(val, self.x + 6, self.y + 4)

    -- Top-right: Suit indicator for number cards
    if def.id:match('^n%d+$') then
        local suits = { 'hearts', 'diamonds', 'clubs', 'spades' }
        local suitIdx = (def.value - 2) % 4 + 1
        Theme.drawSuit(suits[suitIdx], self.x + CARD_W - 18, self.y + 6, 14)
    elseif def.id == 'ace' then
        Theme.drawSuit('hearts', self.x + CARD_W - 18, self.y + 6, 14)
        Theme.drawSuit('spades', self.x + CARD_W - 18, self.y + 22, 14)
    end

    -- Center: Large icon for special cards, or large number
    if isSpecial then
        Theme.drawCardIcon(def.id, cx, cy, 36)
    else
        -- Number card: large value
        Theme.setFont(62, 'bold')
        Theme.setColor('text_white')
        love.graphics.printf(tostring(def.value), self.x + 4, cy - 16, CARD_W - 8, 'center')
    end

    -- Glass crack overlay
    if def.id == 'glass' and self.shattered then
        Theme.drawGlassCrack(self.x + 4, self.y + 4, CARD_W - 8, CARD_H - 8, true)
    elseif def.id == 'glass' then
        -- Subtle crack indicator
        Theme.drawGlassCrack(self.x + 4, self.y + 4, CARD_W - 8, CARD_H - 8, false)
    end

    -- Bottom stats bar
    local barY = self.y + CARD_H - 70
    Theme.setColor('bg_dark', 0.8)
    love.graphics.rectangle('fill', self.x + 2, barY, CARD_W - 4, 68, 3, 3)

    -- Chips
    local baseChips = def.chips
    if baseChips == 'counted_value' then baseChips = 11 end
    local chips = (baseChips or 0) + self.chipBonus
    Theme.setFont(32)
    Theme.setColor('green_light')
    love.graphics.print('♦ ' .. chips, self.x + 6, barY + 3)

    Theme.setFont(22)
    -- AddMult
    if (def.addMult or 0) > 0 then
        Theme.setColor('orange')
        love.graphics.print('+' .. def.addMult .. 'M', self.x + 6, barY + 40)
    end

    -- MulMult
    if (def.mulMult or 1) ~= 1 then
        Theme.setColor('purple')
        love.graphics.print('×' .. def.mulMult, self.x + CARD_W - 30, barY + 40)
    end

    -- Upgrade marker
    if self.chipBonus > 0 then
        Theme.drawUpgradeMarker(self.x + CARD_W - 18, barY + 16, 14)
    end

    -- Exhaust indicator
    if def.exhaust then
        Theme.setColor('red_light', 0.8)
        love.graphics.printf('EXHAUST', self.x, barY + 40, CARD_W, 'center')
    end

    love.graphics.setColor(r, g, b, a)
end

CardView.WIDTH = CARD_W
CardView.HEIGHT = CARD_H

return CardView
