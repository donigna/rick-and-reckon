local Flux = require('lib.flux')

local FloatText = {}
FloatText.__index = FloatText

function FloatText.new()
    local self = setmetatable({}, FloatText)
    self.texts = {}
    self._addCounter = 0
    return self
end

function FloatText:add(text, x, y, color, duration, speed, scaleAnim)
    self._addCounter = self._addCounter + 1
    local lineH = love.graphics.getFont():getHeight()
    -- Stagger by add order with horizontal spread to avoid overlap
    local stackIndex = #self.texts
    local offsetY = stackIndex * (lineH + 6)
    local offsetX = (stackIndex % 3 - 1) * 12  -- spread: -12, 0, +12
    
    table.insert(self.texts, {
        text = text,
        x = x + offsetX,
        y = y - offsetY,
        startY = y - offsetY,
        targetX = x + offsetX,
        color = color or {1, 1, 1, 1},
        duration = duration or 1.5,
        timer = 0,
        speed = speed or 30,
        scale = 1,
        scaleAnim = scaleAnim or false,
        stackIndex = stackIndex,
        id = self._addCounter
    })
    -- Pop-in animation
    local t = self.texts[#self.texts]
    t.scale = 0.5
    Flux.to(t, 0.15, { scale = 1.2 }):ease('backout'):oncomplete(function()
        Flux.to(t, 0.1, { scale = 1 }):ease('quadout')
    end)
end

function FloatText:addScaled(text, x, y, color, duration, speed)
    return self:add(text, x, y, color, duration, speed, true)
end

function FloatText:update(dt)
    Flux.update(dt)
    local lineH = love.graphics.getFont():getHeight()
    for i = #self.texts, 1, -1 do
        local t = self.texts[i]
        t.timer = t.timer + dt
        t.y = t.startY - t.speed * t.timer
        t.color[4] = 1 - (t.timer / t.duration)
        if t.timer >= t.duration then
            table.remove(self.texts, i)
        end
    end
    -- Re-stack remaining texts smoothly
    for i, t in ipairs(self.texts) do
        local newOffset = (i - 1) * (lineH + 6)
        local newX = t.targetX
        if t.stackIndex ~= i - 1 then
            t.stackIndex = i - 1
            -- Animate to new position
            Flux.to(t, 0.2, { 
                startY = t.y + t.speed * t.timer - newOffset,
                targetX = newX
            }):ease('quadout')
            t.x = newX  -- immediate X for visual
        end
    end
end

function FloatText:draw()
    local r, g, b, a = love.graphics.getColor()
    local font = love.graphics.getFont()
    for _, t in ipairs(self.texts) do
        love.graphics.setColor(t.color[1], t.color[2], t.color[3], t.color[4])
        local w = font:getWidth(t.text)
        local h = font:getHeight()
        love.graphics.push()
        love.graphics.translate(t.x, t.y)
        love.graphics.scale(t.scale, t.scale)
        love.graphics.print(t.text, -w/2, -h/2)
        love.graphics.pop()
    end
    love.graphics.setColor(r, g, b, a)
end

function FloatText:clear()
    self.texts = {}
end

return FloatText