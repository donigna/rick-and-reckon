local DataLoader = require('core.data_loader')

local Victory = {}
Victory.__index = Victory

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')
local Text = require('ui.text')

function Victory.new(game)
    local self = setmetatable({}, Victory)
    self.game = game
    self.buttons = {}
    self:createButtons()
    return self
end

function Victory:enter()
    -- Get floor from map state's chosenPath
    local map = self.game.states.map
    if map and map.chosenPath and #map.chosenPath > 0 then
        local lastNode = map.mapData.nodeById[map.chosenPath[#map.chosenPath]]
        self.finalFloor = lastNode and lastNode.floor or 8
    else
        self.finalFloor = 8
    end
end

function Victory:createButtons()
    self.buttons = {}
    local L = Layout.Victory

    self.buttons.mainMenu = Button.new('MAIN MENU', L.btnMenu[1], L.btnMenu[2], L.btnMenu[3], L.btnMenu[4], function()
        self.game:changeState('menu')
    end)
    self.buttons.mainMenu.theme = {
        bg = Theme.colors.blue_dark,
        bgHover = Theme.colors.blue,
        bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue,
        borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white
    }

    self.buttons.quit = Button.new('QUIT', L.btnNewRun[1], L.btnNewRun[2], L.btnNewRun[3], L.btnNewRun[4], function()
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

    -- New Run button
    self.buttons.newRun = Button.new('NEW RUN', L.btnNewRun[1], L.btnNewRun[2], L.btnNewRun[3], L.btnNewRun[4], function()
        self.game:startNewRun()
        self.game:changeState('relic_pick')
    end)
    self.buttons.newRun.theme = {
        bg = Theme.colors.green_dark,
        bgHover = Theme.colors.green,
        bgPressed = Theme.colors.green_light,
        border = Theme.colors.green,
        borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white
    }
end

function Victory:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    if mx and my then
        for _, btn in pairs(self.buttons) do
            btn:update(mx, my)
        end
    end
end

function Victory:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in pairs(self.buttons) do
            btn:click(x, y)
        end
    end
end

function Victory:draw()
    TableBG.draw()

    local L = Layout.Victory

    -- Panel background
    Theme.drawPanel(L.panel[1], L.panel[2], L.panel[3], L.panel[4], 12, 'bg_panel', 'border_gold')

    Theme.setFont(72, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('VICTORY!', L.panel[1], L.titleY, L.panel[3], 'center')

    Theme.setFont(Text.F.M)
    Theme.setColor('green_light')
    love.graphics.printf('You have defeated THE HOUSE!', L.panel[1], L.titleY + 60, L.panel[3], 'center')

    -- Run summary
    Theme.setFont(Text.F.M)
    Theme.setColor('text_white')
    local summary = {
        'Run Summary:',
        '',
        'Floor Reached: ' .. self.finalFloor .. ' / 8',
        'Final HP: ' .. self.game.player.hp .. ' / ' .. self.game.player.maxHp,
        'Gold: ' .. self.game.player.coins,
        'Deck Size: ' .. #self.game.player.deck,
        'Relics: ' .. table.concat((function()
            local names = {}
            for _, rId in ipairs(self.game.startingRelics) do
                local def = DataLoader.get().relicsById[rId]
                if def then table.insert(names, def.name) end
            end
            return names
        end)(), ', '),
        'Seed: ' .. (self.game.runSeed or 'unknown')
    }

    local y = L.line1Y
    for _, line in ipairs(summary) do
        if line == '' then
            y = y + 15
        else
            love.graphics.printf(line, L.panel[1] + 40, y, L.panel[3] - 80, 'left')
            y = y + L.lineGap
        end
    end

    -- Deck details
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    love.graphics.printf('Final Deck:', L.panel[1] + 40, y + 10, L.panel[3] - 80, 'left')
    y = y + 50

    local deckStr = ''
    for i, card in ipairs(self.game.player.deck) do
        deckStr = deckStr .. card.def.name
        if card.chipBonus and card.chipBonus > 0 then
            deckStr = deckStr .. ' (+' .. card.chipBonus .. ')'
        end
        if i < #self.game.player.deck then deckStr = deckStr .. ', ' end
        if i % 5 == 0 then deckStr = deckStr .. '\n' end
    end
    Theme.setColor('text_light')
    Text.drawInRect(deckStr, { L.panel[1] + 40, y, L.panel[3] - 80, 200 }, Text.F.S, 'left')

    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(Text.F.S)
end

return Victory