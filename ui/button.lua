local Button = {}
Button.__index = Button

function Button.new(text, x, y, w, h, callback)
    local self = setmetatable({}, Button)
    self.text = text
    self.x = x
    self.y = y
    self.w = w
    self.h = h
    self.callback = callback
    self.hovered = false
    self.enabled = true
    return self
end

function Button:update(mx, my)
    self.hovered = self.enabled and mx >= self.x and mx <= self.x + self.w and my >= self.y and my <= self.y + self.h
end

function Button:click(mx, my)
    if self.hovered and self.callback then
        self.callback()
        return true
    end
    return false
end

function Button:draw()
    local r, g, b, a = love.graphics.getColor()
    if not self.enabled then
        love.graphics.setColor(0.4, 0.4, 0.4, 1)
    elseif self.hovered then
        love.graphics.setColor(0.3, 0.6, 0.9, 1)
    else
        love.graphics.setColor(0.2, 0.2, 0.3, 1)
    end
    love.graphics.rectangle('fill', self.x, self.y, self.w, self.h, 4, 4)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle('line', self.x, self.y, self.w, self.h, 4, 4)
    love.graphics.printf(self.text, self.x, self.y + self.h/2 - 6, self.w, 'center')
    love.graphics.setColor(r, g, b, a)
end

return Button
