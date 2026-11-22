local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')

local Menu = {}
Menu.__index = Menu

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')

function Menu.new(game)
    local self = setmetatable({}, Menu)
    self.game = game
    self.buttons = {}
    self.title = 'RISK & RECKON'
    self.subtitle = ''
    self:createButtons()
    return self
end

function Menu:createButtons()
    local cx = 1920 / 2
    local cy = 1080 / 2
    local bw, bh = 350, 76
    local gap = 24
    local startY = cy + 120

    self.buttons.start = Button.new('START RUN', cx - bw / 2, startY, bw, bh, function()
        self.game:startNewRun()
        self.game:changeState('relic_pick')
    end)
    self.buttons.start.theme = {
        bg = Theme.colors.green_dark,
        bgHover = Theme.colors.green,
        bgPressed = Theme.colors.green_light,
        border = Theme.colors.green,
        borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white
    }

    self.buttons.settings = Button.new('SETTINGS', cx - bw / 2, startY + bh + gap, bw, bh, function()
        self.game:changeState('settings', 'menu')
    end)
    self.buttons.settings.theme = {
        bg = Theme.colors.blue_dark,
        bgHover = Theme.colors.blue,
        bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue,
        borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white
    }

    self.buttons.quit = Button.new('QUIT', cx - bw / 2, startY + (bh + gap) * 2, bw, bh, function()
        love.event.quit()
    end)
    self.buttons.quit.theme = {
        bg = Theme.colors.red_dark,
        bgHover = Theme.colors.red,
        bgPressed = Theme.colors.red_light,
        border = Theme.colors.red,
        borderHover = Theme.colors.red_light,
        text = Theme.colors.text_white
    }
end

function Menu:enter()
end

function Menu:update(dt)
    TableBG.update(dt)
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
    TableBG.draw()

    -- Title
    if not self.titleImageLoaded then
        self.titleImageLoaded = true
        if love.filesystem.getInfo('assets/ui/mainmenu-title.png') then
            self.titleImage = love.graphics.newImage('assets/ui/mainmenu-title.png')
        end
    end

    if self.titleImage then
        local imgW, imgH = self.titleImage:getDimensions()
        local targetW = 1080
        local scale = targetW / imgW
        local dw = imgW * scale
        local dx = (1920 - dw) / 2
        local dy = 80

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.titleImage, dx, dy, 0, scale, scale)
    else
        Theme.setFont(84, 'bold')
        Theme.setColor('text_gold')
        love.graphics.printf(self.title, 0, 410, 1920, 'center')
    end

    -- Subtitle
    Theme.setFont(27)
    Theme.setColor('text_light')
    love.graphics.printf(self.subtitle, 0, 330, 1920, 'center')

    -- Version info
    Theme.setFont(24)
    Theme.setColor('text_muted')
    love.graphics.printf('v1.2 - Closeness Ramp + Enemy Scale', 0, 1005, 1920, 'center')

    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(12)
end

return Menu
