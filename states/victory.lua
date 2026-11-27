local DataLoader = require('core.data_loader')

local Victory = {}
Victory.__index = Victory

local Button = require('ui.button')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')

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
    local bw, bh = 300, 84
    local cx = 1920 / 2
    
    self.buttons.mainMenu = Button.new('MAIN MENU', cx - bw/2, 750, bw, bh, function()
        self.game:changeState('menu')
    end)
    self.buttons.mainMenu.theme = {bg = Theme.colors.blue_dark, bgHover = Theme.colors.blue, bgPressed = Theme.colors.blue_light,
                                    border = Theme.colors.blue, borderHover = Theme.colors.blue_light,
                                    text = Theme.colors.text_white}
    
    self.buttons.quit = Button.new('QUIT', cx - bw/2, 855, bw, bh, function()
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
    
    Theme.setFont(108, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('VICTORY!', 0, 120, 1920, 'center')
    
    Theme.setFont(36)
    Theme.setColor('green_light')
    love.graphics.printf('You have defeated THE HOUSE!', 0, 240, 1920, 'center')
    
    -- Run summary
    Theme.setFont(27)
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
    
    local y = 360
    for _, line in ipairs(summary) do
        if line == '' then
            y = y + 15
        else
            love.graphics.printf(line, 1920/2 - 450, y, 900, 'left')
            y = y + 45
        end
    end
    
    -- Deck details
    Theme.setFont(21)
    Theme.setColor('text_muted')
    love.graphics.printf('Final Deck:', 1920/2 - 450, y + 30, 900, 'left')
    y = y + 75
    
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
    love.graphics.printf(deckStr, 1920/2 - 450, y, 900, 'left')
    
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end
    
    Theme.setFont(12)
end

return Victory
