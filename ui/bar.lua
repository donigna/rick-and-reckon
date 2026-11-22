local Bar = {}
Bar.__index = Bar

function Bar.new(x, y, w, h, max, current, label, color, align)
    local self = setmetatable({}, Bar)
    self.x = x
    self.y = y
    self.w = w
    self.h = h
    self.max = max or 100
    self.current = current or 0
    self.label = label or ''
    self.color = color or { 0.2, 0.8, 0.3, 1 }
    self.bgColor = { 0.15, 0.15, 0.2, 1 }
    self.align = align or 'left'
    return self
end

function Bar:setValue(current, max)
    self.current = current or self.current
    if max then self.max = max end
end

function Bar:draw()
    local r, g, b, a = love.graphics.getColor()
    local pct = math.max(0, math.min(1, self.current / math.max(1, self.max)))
    love.graphics.setColor(self.bgColor)
    love.graphics.rectangle('fill', self.x, self.y, self.w, self.h, 3, 3)
    love.graphics.setColor(self.color)
    love.graphics.rectangle('fill', self.x, self.y, self.w * pct, self.h, 3, 3)
    love.graphics.setColor(0.5, 0.5, 0.6, 1)
    love.graphics.rectangle('line', self.x, self.y, self.w, self.h, 3, 3)
    if self.label ~= '' then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.printf(self.label .. ': ' .. math.floor(self.current) .. '/' .. self.max, self.x, self.y - 32,
            self.w, self.align)
    end
    love.graphics.setColor(r, g, b, a)
end

return Bar
