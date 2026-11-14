local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')

local Menu = {}
Menu.__index = Menu

local Button = require('ui.button')
local Theme = require('ui.theme')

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
    local cx = 1920 / 2
    local cy = 1080 / 2
    local bw, bh = 360, 76
    local gap = 24
    local startY = cy - 80

    self.buttons.start = Button.new('START RUN', cx - bw/2, startY, bw, bh, function()
        self.game:startNewRun()
        self.game:changeState('relic_pick')
    end)
    self.buttons.start.theme = {
        bg = Theme.colors.green_dark, bgHover = Theme.colors.green, bgPressed = Theme.colors.green_light,
        border = Theme.colors.green, borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white
    }

    self.buttons.settings = Button.new('SETTINGS', cx - bw/2, startY + bh + gap, bw, bh, function()
        self.game:changeState('settings', 'menu')
    end)
    self.buttons.settings.theme = {
        bg = Theme.colors.blue_dark, bgHover = Theme.colors.blue, bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue, borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white
    }

    self.buttons.quit = Button.new('QUIT', cx - bw/2, startY + (bh + gap)*2, bw, bh, function()
        love.event.quit()
    end)
    self.buttons.quit.theme = {
        bg = Theme.colors.red_dark, bgHover = Theme.colors.red, bgPressed = Theme.colors.red_light,
        border = Theme.colors.red, borderHover = Theme.colors.red_light,
        text = Theme.colors.text_white
    }
end

function Menu:enter()
end

function Menu:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    if mx and my then
        for _, btn in pairs(self.buttons) do
            btn:update(mx, my)
        end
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
    love.graphics.clear(Theme.colors.bg_dark)

    -- Table background
    Theme.drawTableBackground(0, 0, 1920, 1080)

    -- Title
    Theme.setFont(84, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.title, 0, 210, 1920, 'center')

    -- Subtitle
    Theme.setFont(27)
    Theme.setColor('text_light')
    love.graphics.printf(self.subtitle, 0, 330, 1920, 'center')

    -- Version info
    Theme.setFont(18)
    Theme.setColor('text_muted')
    love.graphics.printf('v1.2 - Closeness Ramp + Enemy Scale', 0, 1005, 1920, 'center')

    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(12)
end

return Menu
