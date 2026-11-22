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
    local hb = Layout.Rest.healBtnRect()
    self.buttons.heal = Button.new('HEAL 30% MAX HP', hb.x, hb.y, hb.w, hb.h, function()
        self.mode = 'heal'
        self.selectedCardIndex = nil
        self.buttons.confirm.enabled = true
    end)
    self.buttons.heal.theme = {bg = Theme.colors.green_dark, bgHover = Theme.colors.green, bgPressed = Theme.colors.green_light,
                                border = Theme.colors.green, borderHover = Theme.colors.green_light,
                                text = Theme.colors.text_white}

    local ub = Layout.Rest.upgradeBtnRect()
    self.buttons.upgrade = Button.new('UPGRADE CARD (+6 CHIPS)', ub.x, ub.y, ub.w, ub.h, function()
        self.mode = 'upgrade'
        self.selectedCardIndex = nil
        self.buttons.confirm.enabled = false
    end)
    self.buttons.upgrade.theme = {bg = Theme.colors.blue_dark, bgHover = Theme.colors.blue, bgPressed = Theme.colors.blue_light,
                                   border = Theme.colors.blue, borderHover = Theme.colors.blue_light,
                                   text = Theme.colors.text_white}

    local cb = Layout.Rest.confirmBtn
    self.buttons.confirm = Button.new('CONFIRM', cb.x, cb.y, cb.w, cb.h, function()
        self:confirm()
    end)
    self.buttons.confirm.theme = {bg = Theme.colors.gold_dark, bgHover = Theme.colors.gold, bgPressed = Theme.colors.gold_light,
                                   border = Theme.colors.gold, borderHover = Theme.colors.gold_light,
                                   text = Theme.colors.text_dark}
    self.buttons.confirm.enabled = false
end

function Rest:createCardViews()
    self.cardViews = {}
    local maxShow = Layout.Rest.maxCards
    local cardsToShow = {}
    for i = 1, math.min(maxShow, #self.game.player.deck) do
        table.insert(cardsToShow, {index = i, instance = self.game.player.deck[i]})
    end

    local count = #cardsToShow
    for i, card in ipairs(cardsToShow) do
        local r = Layout.Rest.cardRect(i, count)
        local cv = CardView.new(card.instance.def, r.x, r.y, card.instance.chipBonus, true)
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
        self.floatText:add('Healed ' .. heal .. ' HP', Layout.CENTER_X, 330, Theme.colors.green_light, 1.5, 30)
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
            self.floatText:add('Upgraded ' .. card.def.name .. ' (+' .. upgradeCfg.chipBonus .. ' Chips)', Layout.CENTER_X, 330, Theme.colors.gold, 1.5, 30)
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

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Campfire', L.title.x, L.title.y, L.title.w, 'center')

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('green_light')
    love.graphics.printf('HP: ' .. self.game.player.hp .. ' / ' .. self.game.player.maxHp, L.hp.x, L.hp.y, L.hp.w, 'center')

    -- Mode buttons with selected state
    for _, btn in pairs({self.buttons.heal, self.buttons.upgrade}) do
        if (self.mode == 'heal' and btn == self.buttons.heal) or (self.mode == 'upgrade' and btn == self.buttons.upgrade) then
            -- Override theme for selected state
            local origTheme = btn.theme
            btn.theme = {bg = Theme.colors.gold_dark, bgHover = Theme.colors.gold, bgPressed = Theme.colors.gold_light,
                         border = Theme.colors.gold, borderHover = Theme.colors.gold_light,
                         text = Theme.colors.text_dark}
            btn:draw()
            btn.theme = origTheme
        else
            btn:draw()
        end
    end

    Theme.setFont(Layout.FS_MD)
    Theme.setColor('text_light')
    if self.mode == 'heal' then
        local cfg = DataLoader.get().config.rest
        local heal = math.floor(self.game.player.maxHp * cfg.healPctMaxHp)
        love.graphics.printf('Rest and recover ' .. heal .. ' HP (' .. math.floor(cfg.healPctMaxHp * 100) .. '% of Max HP)', 0, L.descY, Layout.VIRTUAL_W, 'center')
    else
        love.graphics.printf('Upgrade a card: permanently increase its Chips by 6 (max once per card)', 0, L.descY, Layout.VIRTUAL_W, 'center')
    end

    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_muted')
    local deckTitle = self.mode == 'upgrade' and 'Select a card to upgrade:' or 'Your Deck:'
    love.graphics.printf(deckTitle, 0, L.deckTitleY, Layout.VIRTUAL_W, 'center')

    for _, cv in ipairs(self.cardViews) do
        if self.mode == 'upgrade' and cv.cardIndex == self.selectedCardIndex then
            local hr = Layout.Rest.selectedHighlightRect(cv)
            Theme.setColor('blue_light', 0.3)
            love.graphics.rectangle('fill', hr.x, hr.y, hr.w, hr.h, Layout.R_LG, Layout.R_LG)
        end
        cv:draw()
    end

    self.buttons.confirm:draw()

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('gold')
    love.graphics.printf('Gold: ' .. self.game.player.coins, L.gold.x, L.gold.y, L.gold.w, 'center')

    self.tooltip:draw()
    Theme.setFont(12)
end

return Rest