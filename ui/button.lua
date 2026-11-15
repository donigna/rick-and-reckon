-- Button: Base component with pixel-notched 3D style
-- Uses ui/button_style.lua for ALL rendering

local Theme = require('ui.theme')
local SFX = require('ui.sfx')
local ButtonStyle = require('ui.button_style')
local flux = require('lib.flux')

local Button = {}
Button.__index = Button
Button._sfx = SFX.new()

function Button.new(text, x, y, w, h, callback, onClickSound)
    local self = setmetatable({}, Button)
    self.text = text
    self.x = x
    self.y = y
    self.w = w
    self.h = h
    self.callback = callback
    self.hovered = false
    self.enabled = true
    self.visible = true
    self.onClickSound = onClickSound or 'click'
    self.theme = nil
    self.fontSize = nil -- nil = auto-calculate from button height in style
    -- Internal animation state (not part of hitbox)
    self._pressed = false
    self._scale = 1.0
    self._tween = nil
    self._hoverTween = nil
    self._hoverEntered = false
    return self
end

function Button:update(mx, my)
    -- Hitbox uses BASE x,y,w,h (ignores _pressed offset and _scale)
    -- This ensures click area never shifts
    self.hovered = self.enabled
        and mx >= self.x and mx <= self.x + self.w
        and my >= self.y and my <= self.y + self.h

    -- Hover scale animation (subtle)
    if self.hovered and not self._hoverEntered then
        self._hoverEntered = true
        ButtonStyle.animateHover(self, true)
    elseif not self.hovered and self._hoverEntered then
        self._hoverEntered = false
        ButtonStyle.animateHover(self, false)
    end
end

function Button:click(mx, my)
    -- Use same hitbox as update (base dimensions)
    if self.enabled
        and mx >= self.x and mx <= self.x + self.w
        and my >= self.y and my <= self.y + self.h then
        if self.onClickSound then
            Button._sfx:play(self.onClickSound)
        end
        -- Fire callback immediately for responsive feel
        if self.callback then self.callback() end
        -- Visual press animation (feedback only)
        ButtonStyle.animateClick(self)
        return true
    end
    return false
end

function Button:draw()
    if not self.visible then return end

    -- Prepare button data for style
    local b = {
        x = self.x,
        y = self.y,
        w = self.w,
        h = self.h,
        color = (self.theme and self.theme.bg) or Theme.colors.bg_panel,
        label = self.text,
        fontSize = self.fontSize
    }

    local state = {
        hover = self.hovered,
        pressed = self._pressed,
        disabled = not self.enabled
    }

    ButtonStyle.draw(b, state)
end

function Button:setEnabled(enabled)
    self.enabled = enabled
    if not enabled then
        self.hovered = false
        self._pressed = false
        self._scale = 1.0
        if self._tween then
            flux.remove(self._tween)
            self._tween = nil
        end
        if self._hoverTween then
            flux.remove(self._hoverTween)
            self._hoverTween = nil
        end
    end
end

function Button:setVisible(visible)
    self.visible = visible
end

function Button:setTheme(theme)
    self.theme = theme
end

return Button
