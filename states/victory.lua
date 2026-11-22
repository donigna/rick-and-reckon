local DataLoader = require('core.data_loader')

local Victory = {}
Victory.__index = Victory

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')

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

    local mb = Layout.EndScreen.menuBtnRect()
    self.buttons.mainMenu = Button.new('MAIN MENU', mb.x, mb.y, mb.w, mb.h, function()
        self.game:changeState('menu')
    end)
    self.buttons.mainMenu.theme = {bg = Theme.colors.blue_dark, bgHover = Theme.colors.blue, bgPressed = Theme.colors.blue_light,
                                    border = Theme.colors.blue, borderHover = Theme.colors.blue_light,
                                    text = Theme.colors.text_white}

    local qb = Layout.EndScreen.quitBtnRect()
    self.buttons.quit = Button.new('QUIT', qb.x, qb.y, qb.w, qb.h, function()
        love.event.quit()
    end)
    self.buttons.quit.theme = {bg = Theme.colors.red_dark, bgHover = Theme.colors.red, bgPressed = Theme.colors.red_light,
                                border = Theme.colors.red, borderHover = Theme.colors.red_light,
                                text = Theme.colors.text_white}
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

    local L = Layout.EndScreen

    Theme.setFont(Layout.FS_LG + 64, 'bold') -- 108
    Theme.setColor('text_gold')
    love.graphics.printf('VICTORY!', L.title.x, L.title.y, L.title.w, 'center')

    Theme.setFont(Layout.FS_LG, 'bold') -- 44, was 36
    Theme.setColor('green_light')
    love.graphics.printf('You have defeated THE HOUSE!', L.subtitle.x, L.subtitle.y, L.subtitle.w, 'center')

    -- Run summary
    Theme.setFont(Layout.FS_MD) -- 33, was 27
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

    local y = L.summaryY
    for _, line in ipairs(summary) do
        if line == '' then
            y = y + 15
        else
            love.graphics.printf(line, L.summaryX, y, L.summaryW, 'left')
            y = y + L.summaryLineH
        end
    end

    -- Deck details
    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_muted')
    love.graphics.printf('Final Deck:', L.summaryX, y + L.deckLabelY, L.summaryW, 'left')
    y = y + L.deckTextY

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
    love.graphics.printf(deckStr, L.summaryX, y, L.summaryW, 'left')

    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.setFont(12)
end

return Victory