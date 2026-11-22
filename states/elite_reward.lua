local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')
local RNG = require('core.rng')

local EliteReward = {}
EliteReward.__index = EliteReward

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')

function EliteReward.new(game)
    local self = setmetatable({}, EliteReward)
    self.game = game
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.relics = {}
    self.coins = 0
    self.selectedIndex = nil
    self.floatText = require('ui.float_text').new()
    return self
end

function EliteReward:enter()
    local data = DataLoader.get()
    local cfg = data.config.mapGen.eliteRewards
    local rng = self.game.rng

    -- Generate coins
    if self.game.run then
        self.coins = self.game.run:applyReward('elite_coins')
    else
        self.coins = rng:random(cfg.coins[1], cfg.coins[2])
        self.game.player.coins = self.game.player.coins + self.coins
    end

    -- Get MVP relics not owned
    local ownedSet = {}
    for _, rId in ipairs(self.game.startingRelics) do
        ownedSet[rId] = true
    end

    local availableRelics = {}
    for _, rId in ipairs(RelicManager.getMvpPool()) do
        if not ownedSet[rId] then
            table.insert(availableRelics, rId)
        end
    end

    -- Shuffle and pick 3
    rng:shuffle(availableRelics)
    self.relics = {}
    for i = 1, math.min(3, #availableRelics) do
        local rId = availableRelics[i]
        local def = data.relicsById[rId]
        table.insert(self.relics, {id = rId, def = def})
    end

    -- If fewer than 3 available (shouldn't happen with 6 MVP), fill with random
    while #self.relics < 3 and #availableRelics > 0 do
        local rId = availableRelics[rng:random(1, #availableRelics)]
        local def = data.relicsById[rId]
        table.insert(self.relics, {id = rId, def = def})
    end

    self:createButtons()
end

function EliteReward:createButtons()
    self.buttons = {}
    for i = 1, 3 do
        local r = Layout.EliteReward.panelRect(i, 3)
        self.buttons[i] = Button.new('', r.x, r.y, r.w, r.h, function()
            self.selectedIndex = i
        end)
    end

    local cb = Layout.EliteReward.confirmBtn
    self.buttons.confirm = Button.new('CLAIM RELIC', cb.x, cb.y, cb.w, cb.h, function()
        if self.selectedIndex then
            local chosen = self.relics[self.selectedIndex].id
            if self.game.run then
                self.game.run:applyReward('relic', { relicId = chosen })
            else
                table.insert(self.game.startingRelics, chosen)
            end
            self.game:changeState('map')
        end
    end)
    self.buttons.confirm.theme = {bg = Theme.colors.green_dark, bgHover = Theme.colors.green, bgPressed = Theme.colors.green_light,
                                   border = Theme.colors.green, borderHover = Theme.colors.green_light,
                                   text = Theme.colors.text_white}
    self.buttons.confirm.enabled = false
end

function EliteReward:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY

    if mx and my then
        for i, btn in ipairs(self.buttons) do
            btn:update(mx, my)
            if btn.hovered then
                local relic = self.relics[i]
                if relic then
                    self.tooltip:set(relic.def.description or 'No description', mx + 16, my)
                end
            end
        end
        self.buttons.confirm:update(mx, my)
    end
    self.buttons.confirm.enabled = self.selectedIndex ~= nil
end

function EliteReward:mousepressed(x, y, button)
    if button == 1 then
        for i, btn in ipairs(self.buttons) do
            btn:click(x, y)
        end
        self.buttons.confirm:click(x, y)
    end
end

function EliteReward:draw()
    TableBG.draw()

    local L = Layout.EliteReward

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('ELITE DEFEATED!', L.title.x, L.title.y, L.title.w, 'center')

    Theme.setFont(Layout.FS_MD)
    Theme.setColor('gold')
    love.graphics.printf('+' .. self.coins .. ' Gold', L.coins.x, L.coins.y, L.coins.w, 'center')

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Choose a Relic:', L.chooseLabel.x, L.chooseLabel.y, L.chooseLabel.w, 'center')

    for i, relic in ipairs(self.relics) do
        local r = L.panelRect(i, 3)
        local def = relic.def

        -- Panel background
        if self.selectedIndex == i then
            Theme.drawPanel(r.x, r.y, r.w, r.h, Layout.R_XL, 'bg_panel', 'gold')
        elseif self.buttons[i].hovered then
            Theme.drawPanel(r.x, r.y, r.w, r.h, Layout.R_XL, 'bg_panel_light', 'border_gold')
        else
            Theme.drawPanel(r.x, r.y, r.w, r.h, Layout.R_XL, 'bg_panel', 'border_light')
        end

        -- Relic icon
        Theme.drawRelicIcon(def.id, r.x + r.w / 2, r.y + L.iconY, 84)

        -- Relic name
        Theme.setFont(Layout.FS_LG, 'bold')
        if self.selectedIndex == i then
            Theme.setColor('text_gold')
        else
            Theme.setColor('text_white')
        end
        love.graphics.printf(def.name, r.x, r.y + L.nameY, r.w, 'center')

        -- Relic description
        Theme.setFont(Layout.FS_MD)
        Theme.setColor('text_muted')
        love.graphics.printf(def.description or '', r.x + 24, r.y + L.descY, r.w - 48, 'center')

        -- Selected indicator
        if self.selectedIndex == i then
            Theme.setFont(Layout.FS_MD, 'bold')
            Theme.setColor('gold')
            love.graphics.printf('SELECTED', r.x, r.y + L.selectedY, r.w, 'center')
        end
    end

    self.buttons.confirm:draw()
    self.tooltip:draw()
    self.floatText:draw()

    Theme.setFont(12)
end

return EliteReward