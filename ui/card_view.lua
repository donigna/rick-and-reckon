local CardView = {}
CardView.__index = CardView

local CARD_W = 80
local CARD_H = 112

function CardView.new(cardDef, x, y, chipBonus, faceUp)
    local self = setmetatable({}, CardView)
    self.def = cardDef
    self.x = x or 0
    self.y = y or 0
    self.chipBonus = chipBonus or 0
    self.faceUp = faceUp ~= false
    self.selected = false
    self.hovered = false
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
        love.graphics.setColor(0.15, 0.15, 0.25, 1)
        love.graphics.rectangle('fill', self.x, self.y, CARD_W, CARD_H, 4, 4)
        love.graphics.setColor(0.4, 0.4, 0.6, 1)
        love.graphics.rectangle('line', self.x, self.y, CARD_W, CARD_H, 4, 4)
        love.graphics.setColor(0.6, 0.6, 0.8, 1)
        love.graphics.printf('?', self.x, self.y + CARD_H/2 - 12, CARD_W, 'center')
        love.graphics.setColor(r, g, b, a)
        return
    end

    local def = self.def
    local isSpecial = def.id == 'ace' or def.id == 'feather' or def.id == 'dud' or def.id == 'joker'

    -- Card background
    if self.selected then
        love.graphics.setColor(0.3, 0.7, 1, 1)
    elseif self.hovered then
        love.graphics.setColor(0.25, 0.5, 0.8, 1)
    else
        love.graphics.setColor(0.18, 0.18, 0.22, 1)
    end
    love.graphics.rectangle('fill', self.x, self.y, CARD_W, CARD_H, 4, 4)

    -- Border
    if isSpecial then
        love.graphics.setColor(1, 0.8, 0.2, 1)
    else
        love.graphics.setColor(0.5, 0.5, 0.6, 1)
    end
    love.graphics.rectangle('line', self.x, self.y, CARD_W, CARD_H, 4, 4)

    -- Card name
    love.graphics.setColor(1, 1, 1, 1)
    local name = def.name or def.id
    love.graphics.printf(name, self.x + 4, self.y + 4, CARD_W - 8, 'center')

    -- Value
    local val = def.value or 0
    if def.id == 'ace' then val = '1/11' end
    love.graphics.setColor(0.9, 0.9, 1, 1)
    love.graphics.printf('Val: ' .. tostring(val), self.x + 4, self.y + 24, CARD_W - 8, 'center')

    -- Chips
    local baseChips = def.chips
    if baseChips == 'counted_value' then baseChips = 11 end  -- Ace shows 11 as base
    local chips = (baseChips or 0) + self.chipBonus
    love.graphics.setColor(0.3, 1, 0.4, 1)
    love.graphics.printf('Chips: ' .. chips, self.x + 4, self.y + 42, CARD_W - 8, 'center')

    -- AddMult
    if (def.addMult or 0) > 0 then
        love.graphics.setColor(1, 0.6, 0.2, 1)
        love.graphics.printf('+Mult: ' .. def.addMult, self.x + 4, self.y + 60, CARD_W - 8, 'center')
    end

    -- MulMult
    if (def.mulMult or 1) ~= 1 then
        love.graphics.setColor(1, 0.3, 0.6, 1)
        love.graphics.printf('xMult: ' .. def.mulMult, self.x + 4, self.y + 78, CARD_W - 8, 'center')
    end

    -- Chip bonus indicator
    if self.chipBonus > 0 then
        love.graphics.setColor(1, 1, 0.2, 1)
        love.graphics.printf('+ ' .. self.chipBonus .. ' Chip', self.x + 4, self.y + 96, CARD_W - 8, 'center')
    end

    love.graphics.setColor(r, g, b, a)
end

CardView.WIDTH = CARD_W
CardView.HEIGHT = CARD_H

return CardView
