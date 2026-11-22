local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')

local Menu = {}
Menu.__index = Menu

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')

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
    self.buttons = {}

    for i = 1, 3 do
        local r = Layout.Menu.btnRect(i)
        local text, theme
        if i == 1 then
            text = 'START RUN'
            theme = {
                bg = Theme.colors.green_dark,
                bgHover = Theme.colors.green,
                bgPressed = Theme.colors.green_light,
                border = Theme.colors.green,
                borderHover = Theme.colors.green_light,
                text = Theme.colors.text_white
            }
        elseif i == 2 then
            text = 'SETTINGS'
            theme = {
                bg = Theme.colors.blue_dark,
                bgHover = Theme.colors.blue,
                bgPressed = Theme.colors.blue_light,
                border = Theme.colors.blue,
                borderHover = Theme.colors.blue_light,
                text = Theme.colors.text_white
            }
        else
            text = 'QUIT'
            theme = {
                bg = Theme.colors.red_dark,
                bgHover = Theme.colors.red,
                bgPressed = Theme.colors.red_light,
                border = Theme.colors.red,
                borderHover = Theme.colors.red_light,
                text = Theme.colors.text_white
            }
        end
        self.buttons[i] = Button.new(text, r.x, r.y, r.w, r.h, function()
            if i == 1 then
                self.game:startNewRun()
                self.game:changeState('relic_pick')
            elseif i == 2 then
                self.game:changeState('settings', 'menu')
            else
                love.event.quit()
            end
        end)
        self.buttons[i].theme = theme
    end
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
        local dx = (Layout.VIRTUAL_W - dw) / 2
        local dy = 80

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(self.titleImage, dx, dy, 0, scale, scale)
    else
        Theme.setFont(Layout.FS_LG, 'bold')
        Theme.setColor('text_gold')
        love.graphics.printf(self.title, Layout.Menu.titleText.x, Layout.Menu.titleText.y, Layout.Menu.titleText.w, 'center')
    end

    -- Subtitle
    Theme.setFont(Layout.FS_MD)
    Theme.setColor('text_light')
    love.graphics.printf(self.subtitle, Layout.Menu.subtitle.x, Layout.Menu.subtitle.y, Layout.Menu.subtitle.w, 'center')

    -- Version info
    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_muted')
    love.graphics.printf('v1.2 - Closeness Ramp + Enemy Scale', Layout.Menu.version.x, Layout.Menu.version.y, Layout.Menu.version.w, 'center')

    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(12)
end

return Menu