local DataLoader = require('core.data_loader')
local Deck = require('core.deck')

local Rest = {}
Rest.__index = Rest

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local CardView = require('ui.card_view')
local FloatText = require('ui.float_text')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')
local Text = require('ui.text')

function Rest.new(game)
    local self = setmetatable({}, Rest)
    self.game = game
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.cardViews = {}
    self.mode = 'heal'
    self.selectedCardIndex = nil
    self.floatText = FloatText.new()
    return self
end

function Rest:enter()
    self.mode = 'heal'
    self.selectedCardIndex = nil
    self:createButtons()
    self:createCardViews()
end

function Rest:createButtons()
    self.buttons = {}
    local L = Layout.Rest

    self.buttons.heal = Button.new('HEAL 30% MAX HP', L.btnHeal[1], L.btnHeal[2], L.btnHeal[3], L.btnHeal[4], function()
        self.mode = 'heal'
        self.selectedCardIndex = nil
        self.buttons.confirm.enabled = true
    end)
    self.buttons.heal.theme = {
        bg = Theme.colors.green_dark,
        bgHover = Theme.colors.green,
        bgPressed = Theme.colors.green_light,
        border = Theme.colors.green,
        borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white
    }

    self.buttons.upgrade = Button.new('UPGRADE CARD (+6 CHIPS)', L.btnUpgrade[1], L.btnUpgrade[2], L.btnUpgrade[3], L.btnUpgrade[4], function()
        self.mode = 'upgrade'
        self.selectedCardIndex = nil
        self.buttons.confirm.enabled = false
    end)
    self.buttons.upgrade.theme = {
        bg = Theme.colors.blue_dark,
        bgHover = Theme.colors.blue,
        bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue,
        borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white
    }

    -- Confirm button positioned between the two panels
    local cx = Layout.W / 2
    self.buttons.confirm = Button.new('CONFIRM', cx - 150, 620, 300, 72, function()
        self:confirm()
    end)
    self.buttons.confirm.theme = {
        bg = Theme.colors.gold_dark,
        bgHover = Theme.colors.gold,
        bgPressed = Theme.colors.gold_light,
        border = Theme.colors.gold,
        borderHover = Theme.colors.gold_light,
        text = Theme.colors.text_dark
    }
    self.buttons.confirm.enabled = false

    -- Back button
    self.buttons.back = Button.new('BACK', L.btnBack[1], L.btnBack[2], L.btnBack[3], L.btnBack[4], function()
        self.game:changeState('map')
    end)
    self.buttons.back.theme = {
        bg = Theme.colors.bg_panel,
        bgHover = Theme.colors.bg_panel_light,
        border = Theme.colors.border_light,
        borderHover = Theme.colors.border_gold,
        text = Theme.colors.text_white
    }
end

function Rest:createCardViews()
    self.cardViews = {}
    local maxShow = 8
    local cardsToShow = {}
    for i = 1, math.min(maxShow, #self.game.player.deck) do
        table.insert(cardsToShow, { index = i, instance = self.game.player.deck[i] })
    end

    local L = Layout.Rest
    local pg = L.pickerGrid
    local cols = pg.cols
    local gap = pg.gap
    local cardW = pg.w
    local cardH = pg.h
    local startX = Layout.W / 2 - (cols * (cardW + gap) - gap) / 2
    local startY = L.upgradePanel[2] + 20

    for i, card in ipairs(cardsToShow) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local x = startX + col * (cardW + gap)
        local y = startY + row * (cardH + gap)
        local cv = CardView.new(card.instance.def, x, y, card.instance.chipBonus, true, false, 'mini')
        cv.cardIndex = card.index
        table.insert(self.cardViews, cv)
    end
end

function Rest:confirm()
    local data = DataLoader.get()
    local restCfg = data.config.rest
    local upgradeCfg = data.config.upgrade

    if self.mode == 'heal' then
        local heal = 0
        if self.game.run then
            heal = self.game.run:restHeal()
        else
            heal = math.floor(self.game.player.maxHp * restCfg.healPctMaxHp)
            self.game.player.hp = math.min(self.game.player.maxHp, self.game.player.hp + heal)
        end
        self.floatText:add('Healed ' .. heal .. ' HP', Layout.W / 2, 330, Theme.colors.green_light, 1.5, 30)
    elseif self.mode == 'upgrade' and self.selectedCardIndex then
        local ok = false
        local card = self.game.player.deck[self.selectedCardIndex]
        if self.game.run then
            ok, card = self.game.run:restUpgrade(self.selectedCardIndex)
        else
            if card and (card.chipBonus or 0) < upgradeCfg.chipBonus then
                card.chipBonus = (card.chipBonus or 0) + upgradeCfg.chipBonus
                if card.chipBonus > upgradeCfg.chipBonus then card.chipBonus = upgradeCfg.chipBonus end
                ok = true
            end
        end
        if ok and card then
            self.floatText:add('Upgraded ' .. card.def.name .. ' (+' .. upgradeCfg.chipBonus .. ' Chips)', Layout.W / 2, 330, Theme.colors.gold, 1.5, 30)
        end
    end

    self:nextFloor()
end

function Rest:nextFloor()
    self.game:changeState('map')
end

function Rest:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    local anyHovered = false

    if mx and my then
        for _, btn in pairs(self.buttons) do
            btn:update(mx, my)
        end

        for _, cv in ipairs(self.cardViews) do
            cv:update(mx, my)
            if cv.hovered and self.mode == 'upgrade' then
                anyHovered = true
                local card = self.game.player.deck[cv.cardIndex]
                if card then
                    local bonus = card.chipBonus or 0
                    local max = DataLoader.get().config.upgrade.chipBonus
                    self.tooltip:set('Current bonus: ' .. bonus .. ' / Max: ' .. max .. '\nClick to select for upgrade', mx + 16, my)
                end
            end
        end
    end

    if not anyHovered then
        self.tooltip:hide()
    end
end

function Rest:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in pairs(self.buttons) do
            if btn:click(x, y) then
                if btn == self.buttons.heal then
                    self.mode = 'heal'
                    self.selectedCardIndex = nil
                    self.buttons.confirm.enabled = true
                elseif btn == self.buttons.upgrade then
                    self.mode = 'upgrade'
                    self.selectedCardIndex = nil
                    self.buttons.confirm.enabled = false
                end
            end
        end
        self.buttons.confirm:click(x, y)
        self.buttons.back:click(x, y)

        if self.mode == 'upgrade' then
            for _, cv in ipairs(self.cardViews) do
                if cv:contains(x, y) then
                    local card = self.game.player.deck[cv.cardIndex]
                    if card and (card.chipBonus or 0) < DataLoader.get().config.upgrade.chipBonus then
                        self.selectedCardIndex = cv.cardIndex
                        self.buttons.confirm.enabled = true
                    end
                end
            end
        end
    end
end

function Rest:draw()
    TableBG.draw()

    local L = Layout.Rest

    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Campfire', 0, L.titleY, Layout.W, 'center')

    -- HP bar
    local hpBar = L.hpBar
    local maxHp = self.game.player.maxHp
    local hp = self.game.player.hp
    Theme.drawPanel(hpBar[1], hpBar[2], hpBar[3], hpBar[4], 8, 'bg_dark', 'border_light')
    Theme.setColor('bg_dark')
    love.graphics.rectangle('fill', hpBar[1] + 4, hpBar[2] + 4, hpBar[3] - 8, hpBar[4] - 8, 6, 6)
    Theme.setColor('green')
    love.graphics.rectangle('fill', hpBar[1] + 4, hpBar[2] + 4, (hpBar[3] - 8) * (hp / maxHp), hpBar[4] - 8, 6, 6)
    Theme.setFont(Text.F.M, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf('HP: ' .. hp .. ' / ' .. maxHp, hpBar[1], hpBar[2] + 4, hpBar[3], 'center')

    -- Panels
    local healP = L.healPanel
    local upP = L.upgradePanel
    Theme.drawPanel(healP[1], healP[2], healP[3], healP[4], 12, 'bg_panel', self.mode == 'heal' and 'gold' or 'border_light')
    Theme.drawPanel(upP[1], upP[2], upP[3], upP[4], 12, 'bg_panel', self.mode == 'upgrade' and 'gold' or 'border_light')

    -- Mode buttons with selected state
    for _, btn in pairs({ self.buttons.heal, self.buttons.upgrade }) do
        if (self.mode == 'heal' and btn == self.buttons.heal) or (self.mode == 'upgrade' and btn == self.buttons.upgrade) then
            local origTheme = btn.theme
            btn.theme = {
                bg = Theme.colors.gold_dark,
                bgHover = Theme.colors.gold,
                bgPressed = Theme.colors.gold_light,
                border = Theme.colors.gold,
                borderHover = Theme.colors.gold_light,
                text = Theme.colors.text_dark
            }
            btn:draw()
            btn.theme = origTheme
        else
            btn:draw()
        end
    end

    Theme.setFont(Text.F.S)
    Theme.setColor('text_light')
    if self.mode == 'heal' then
        local cfg = DataLoader.get().config.rest
        local heal = math.floor(self.game.player.maxHp * cfg.healPctMaxHp)
        love.graphics.printf('Rest and recover ' .. heal .. ' HP (' .. math.floor(cfg.healPctMaxHp * 100) .. '% of Max HP)', healP[1], healP[2] + 20, healP[3], 'center')
    else
        love.graphics.printf('Upgrade a card: permanently increase its Chips by 6 (max once per card)', upP[1], upP[2] + 20, upP[3], 'center')
    end

    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    local deckTitle = self.mode == 'upgrade' and 'Select a card to upgrade:' or 'Your Deck:'
    love.graphics.printf(deckTitle, 0, startY - 30, Layout.W, 'center')

    for _, cv in ipairs(self.cardViews) do
        if self.mode == 'upgrade' and cv.cardIndex == self.selectedCardIndex then
            Theme.setColor('blue_light', 0.3)
            love.graphics.rectangle('fill', cv.x - 6, cv.y - 6, cv.w + 12, cv.h + 12, 12, 12)
        end
        cv:draw()
    end

    self.buttons.confirm:draw()
    self.buttons.back:draw()

    Theme.setFont(Text.F.M, 'bold')
    Theme.setColor('gold')
    love.graphics.printf('Gold: ' .. self.game.player.coins, L.gold[1], L.gold[2], L.gold[3], 'left')

    self.tooltip:draw()
    self.floatText:draw()
    Theme.setFont(Text.F.S)
end

return Rest