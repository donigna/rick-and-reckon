local Tooltip = {}
Tooltip.__index = Tooltip

function Tooltip.new()
    local self = setmetatable({}, Tooltip)
    self.text = ''
    self.x = 0
    self.y = 0
    self.visible = false
    self.padding = 8
    return self
end

function Tooltip:set(text, x, y)
    self.text = text
    self.x = x
    self.y = y
    self.visible = text and text ~= ''
end

function Tooltip:hide()
    self.visible = false
    self.text = ''
end

function Tooltip:draw()
    if not self.visible or self.text == '' then return end
    local font = love.graphics.getFont()
    local w = font:getWidth(self.text) + self.padding * 2
    local h = font:getHeight() + self.padding * 2
    local r, g, b, a = love.graphics.getColor()
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.rectangle('fill', self.x, self.y, w, h, 4, 4)
    love.graphics.setColor(0.8, 0.8, 0.9, 1)
    love.graphics.rectangle('line', self.x, self.y, w, h, 4, 4)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(self.text, self.x + self.padding, self.y + self.padding)
    love.graphics.setColor(r, g, b, a)
end

return Tooltip
