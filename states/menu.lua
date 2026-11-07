local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')

local Menu = {}
Menu.__index = Menu

local Button = require('ui.button')

function Menu.new(game)
    local self = setmetatable({}, Menu)
    self.game = game
    self.buttons = {}
    self.title = 'RISK & RECKON'
    self.subtitle = 'Deckbuilder Roguelike - Blackjack 21 + Chips x Mult'
    self:createButtons()
    return self
end

function Menu:createButtons()
    local cx = 1280 / 2
    local cy = 720 / 2
    local bw, bh = 240, 48
    local gap = 16

    self.buttons.start = Button.new('Start Run', cx - bw/2, cy - 40, bw, bh, function()
        self.game:changeState('relic_pick')
    end)
    self.buttons.quit = Button.new('Quit', cx - bw/2, cy + 40 + gap, bw, bh, function()
        love.event.quit()
    end)
end

function Menu:enter()
    -- Called when state becomes active
end

function Menu:update(dt)
    local mx, my = love.mouse.getPosition()
    for _, btn in pairs(self.buttons) do
        btn:update(mx, my)
    end
end

function Menu:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in pairs(self.buttons) do
            btn:click(x, y)
        end
    end
end

function Menu:draw()
    love.graphics.clear(0.1, 0.1, 0.12, 1)
    
    -- Title
    love.graphics.setColor(1, 0.9, 0.3, 1)
    love.graphics.setFont(love.graphics.newFont(48))
    love.graphics.printf(self.title, 0, 120, 1280, 'center')
    
    love.graphics.setFont(love.graphics.newFont(16))
    love.graphics.setColor(0.7, 0.7, 0.8, 1)
    love.graphics.printf(self.subtitle, 0, 190, 1280, 'center')
    
    -- Version info
    love.graphics.setFont(love.graphics.newFont(12))
    love.graphics.setColor(0.5, 0.5, 0.6, 1)
    love.graphics.printf('v1.2 - Closeness Ramp + Enemy Scale', 0, 650, 1280, 'center')
    
    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end
    
    love.graphics.setFont(love.graphics.newFont(12))
end

return Menu
