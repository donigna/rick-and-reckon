local FloatText = {}
FloatText.__index = FloatText

function FloatText.new()
    local self = setmetatable({}, FloatText)
    self.texts = {}
    return self
end

function FloatText:add(text, x, y, color, duration, speed)
    table.insert(self.texts, {
        text = text,
        x = x,
        y = y,
        startY = y,
        color = color or {1, 1, 1, 1},
        duration = duration or 1.5,
        timer = 0,
        speed = speed or 30
    })
end

function FloatText:update(dt)
    for i = #self.texts, 1, -1 do
        local t = self.texts[i]
        t.timer = t.timer + dt
        t.y = t.startY - t.speed * t.timer
        t.color[4] = 1 - (t.timer / t.duration)
        if t.timer >= t.duration then
            table.remove(self.texts, i)
        end
    end
end

function FloatText:draw()
    local r, g, b, a = love.graphics.getColor()
    local font = love.graphics.getFont()
    for _, t in ipairs(self.texts) do
        love.graphics.setColor(t.color[1], t.color[2], t.color[3], t.color[4])
        local w = font:getWidth(t.text)
        love.graphics.print(t.text, t.x - w/2, t.y)
    end
    love.graphics.setColor(r, g, b, a)
end

function FloatText:clear()
    self.texts = {}
end

return FloatText
