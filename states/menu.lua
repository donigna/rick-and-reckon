local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')

local Menu = {}
Menu.__index = Menu

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')
local Text = require('ui.text')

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
    local L = Layout.Menu
    local cx = Layout.W / 2
    local bw, bh = L.btn.w, L.btn.h
    local gap = L.btnGap

    self.buttons.start = Button.new('START RUN', cx - bw / 2, L.btnStartY, bw, bh, function()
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

    self.buttons.settings = Button.new('SETTINGS', cx - bw / 2, L.btnStartY + bh + gap, bw, bh, function()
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

    self.buttons.quit = Button.new('QUIT', cx - bw / 2, L.btnStartY + (bh + gap) * 2, bw, bh, function()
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

    local L = Layout.Menu

    -- Title
    if not self.titleImageLoaded then
        self.titleImageLoaded = true
        if love.filesystem.getInfo('assets/ui/mainmenu-title.png') then
            self.titleImage = love.graphics.newImage('assets/ui/mainmenu-title.png')
        end
    end

    if self.titleImage then
        local imgW, imgH = self.titleImage:getDimensions()
        local targetW = 800
        local scale = targetW / imgW
        local dw = imgW * scale
        local dx = (Layout.W - dw) / 2
        local dy = L.logoY

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.titleImage, dx, dy, 0, scale, scale)
    else
        Theme.setFont(66, 'bold')
        Theme.setColor('text_gold')
        love.graphics.printf(self.title, 0, L.logoY + 120, Layout.W, 'center')
    end

    -- Subtitle
    Theme.setFont(Text.F.M)
    Theme.setColor('text_light')
    love.graphics.printf(self.subtitle, 0, L.logoY + 80, Layout.W, 'center')

    -- Version info
    local V = L.version
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    love.graphics.print('v1.2', V[1], V[2])

    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(Text.F.S)
end

return Menu