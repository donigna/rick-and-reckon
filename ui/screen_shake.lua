local ScreenShake = {}
ScreenShake.__index = ScreenShake

function ScreenShake.new()
    local self = setmetatable({}, ScreenShake)
    self.intensity = 0
    self.duration = 0
    self.timer = 0
    self.enabled = true
    return self
end

function ScreenShake:setEnabled(enabled)
    self.enabled = enabled
end

function ScreenShake:shake(intensity, duration)
    if not self.enabled then return end
    self.intensity = intensity or 4
    self.duration = duration or 0.15
    self.timer = self.duration
end

function ScreenShake:update(dt)
    if self.timer > 0 then
        self.timer = self.timer - dt
        if self.timer < 0 then self.timer = 0 end
    end
end

function ScreenShake:apply()
    if self.timer > 0 and self.enabled then
        local progress = 1 - (self.timer / self.duration)
        local currentIntensity = self.intensity * (1 - progress)
        local dx = love.math.random(-currentIntensity, currentIntensity)
        local dy = love.math.random(-currentIntensity, currentIntensity)
        love.graphics.translate(dx, dy)
    end
end

function ScreenShake:getOffset()
    if self.timer > 0 and self.enabled then
        local progress = 1 - (self.timer / self.duration)
        local currentIntensity = self.intensity * (1 - progress)
        return love.math.random(-currentIntensity, currentIntensity), love.math.random(-currentIntensity, currentIntensity)
    end
    return 0, 0
end

return ScreenShake