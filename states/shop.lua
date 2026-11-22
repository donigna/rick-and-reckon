local DataLoader = require('core.data_loader')
local Deck = require('core.deck')
local RNG = require('core.rng')
local RelicManager = require('core.relic_manager')

local Shop = {}
Shop.__index = Shop

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local CardView = require('ui.card_view')
local FloatText = require('ui.float_text')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')
local Text = require('ui.text')

function Shop.new(game)
    local self = setmetatable({}, Shop)
    self.game = game
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.cardViews = {}
    self.message = 'Welcome to the Shop!'
    self.removeCount = 0
    self.floatText = FloatText.new()
    return self
end

function Shop:enter()
    local data = DataLoader.get()
    local cfg = data.config.shop
    local rng = self.game.rng

    local shopCardsPool = {}
    for _, card in ipairs(data.cards) do
        if card.shopPrice then table.insert(shopCardsPool, card.id) end
    end

    self.shopCards = {}
    for i = 1, cfg.cards do
        local id = shopCardsPool[rng:random(1, #shopCardsPool)]
        local def = data.cardsById[id]
        if def then
            local price = def.shopPrice[rng:random(1, #def.shopPrice)]
            table.insert(self.shopCards, { def = def, instance = Deck.createInstance(id), price = price })
        end
    end

    local mvpPool = RelicManager.getMvpPool()
    local relicId = mvpPool[rng:random(1, #mvpPool)]
    local relicDef = data.relicsById[relicId]
    local relicPrice = cfg.relicPrice[rng:random(1, #cfg.relicPrice)]
    self.shopRelic = { def = relicDef, price = relicPrice }

    if self.game.run then
        self.removePrice = self.game.run:getRemoveCost()
    else
        self.removePrice = cfg.removeBase + cfg.removeStep * self.removeCount
    end

    self:createButtons()
    self:createCardViews()
end

function Shop:createButtons()
    self.buttons = {}
    local L = Layout.Shop

    for i, itemR in ipairs(L.items) do
        local card = self.shopCards[i]
        if card then
            self.buttons['card_' .. i] = Button.new('BUY ' .. card.price, itemR[1], L.btnBuyY, itemR[3], L.btnBuyH, function()
                self:buyCard(i)
            end)
            self.buttons['card_' .. i].theme = {
                bg = Theme.colors.green_dark,
                bgHover = Theme.colors.green,
                bgPressed = Theme.colors.green_light,
                border = Theme.colors.green,
                borderHover = Theme.colors.green_light,
                text = Theme.colors.text_white
            }
        end
    end

    -- Relic buy button (at bottom of relic panel)
    self.buttons.relic = Button.new('BUY ' .. self.shopRelic.price, L.removePanel[1] + 320, L.btnBuyY, L.btnBuyH + 80, L.btnBuyH, function()
        self:buyRelic()
    end)
    self.buttons.relic.theme = {
        bg = Theme.colors.purple_dark,
        bgHover = Theme.colors.purple,
        bgPressed = { 0.9, 0.5, 1.0, 1 },
        border = Theme.colors.purple,
        borderHover = { 0.9, 0.5, 1.0, 1 },
        text = Theme.colors.text_white
    }

    self.removeButton = Button.new('REMOVE CARD (' .. self.removePrice .. ')', L.btnRemove[1], L.btnRemove[2], L.btnRemove[3], L.btnRemove[4], function()
        self:openRemoveMenu()
    end)
    self.removeButton.theme = {
        bg = Theme.colors.red_dark,
        bgHover = Theme.colors.red,
        bgPressed = Theme.colors.red_light,
        border = Theme.colors.red,
        borderHover = Theme.colors.red_light,
        text = Theme.colors.text_white
    }

    self.buttons.exit = Button.new('LEAVE SHOP', L.btnLeave[1], L.btnLeave[2], L.btnLeave[3], L.btnLeave[4], function()
        self:nextFloor()
    end)
    self.buttons.exit.theme = {
        bg = Theme.colors.bg_panel,
        bgHover = Theme.colors.bg_panel_light,
        border = Theme.colors.border_light,
        borderHover = Theme.colors.border_gold,
        text = Theme.colors.text_white
    }
end

function Shop:nextFloor()
    self.game:changeState('map')
end

function Shop:createCardViews()
    self.cardViews = {}
    local L = Layout.Shop
    for i, itemR in ipairs(L.items) do
        local cv = CardView.new(self.shopCards[i].def, itemR[1], itemR[2], 0, true, false, 'pick')
        table.insert(self.cardViews, cv)
    end

    self.relicView = { def = self.shopRelic.def, x = L.removePanel[1], y = L.removePanel[2] + 30, w = L.removePanel[3], h = L.removePanel[4] - 30 }
end

function Shop:buyCard(index)
    local card = self.shopCards[index]
    if not card then return end
    local ok = false
    if self.game.run then
        ok = self.game.run:buyItem('card', card)
    else
        if self.game.player.coins >= card.price then
            self.game.player.coins = self.game.player.coins - card.price
            table.insert(self.game.player.deck, card.instance)
            ok = true
        end
    end
    if ok then
        self.floatText:add('Bought ' .. card.def.name, Layout.W / 2, 330, Theme.colors.green_light, 1.5, 30)
        self.shopCards[index] = nil
        self.buttons['card_' .. index].enabled = false
        self.buttons['card_' .. index].text = 'SOLD OUT'
    else
        self.floatText:add('Not enough gold!', Layout.W / 2, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:buyRelic()
    local ok = false
    if self.game.run then
        ok = self.game.run:buyItem('relic', { price = self.shopRelic.price, relicId = self.shopRelic.def.id })
    else
        if self.game.player.coins >= self.shopRelic.price then
            self.game.player.coins = self.game.player.coins - self.shopRelic.price
            table.insert(self.game.startingRelics, self.shopRelic.def.id)
            ok = true
        end
    end
    if ok then
        self.floatText:add('Bought ' .. self.shopRelic.def.name, Layout.W / 2, 330, Theme.colors.green_light, 1.5, 30)
        self.shopRelic = nil
        self.buttons.relic.enabled = false
        self.buttons.relic.text = 'OWNED'
    else
        self.floatText:add('Not enough gold!', Layout.W / 2, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:openRemoveMenu()
    if self.game.run then
        self.removePrice = self.game.run:getRemoveCost()
    end
    if self.game.player.coins >= self.removePrice then
        self.removing = true
        self.removeOptions = {}
        for i, cardInstance in ipairs(self.game.player.deck) do
            table.insert(self.removeOptions, { index = i, instance = cardInstance })
        end
        self:createRemoveButtons()
    else
        self.floatText:add('Not enough gold!', Layout.W / 2, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:createRemoveButtons()
    self.removeButtons = {}
    local L = Layout.Shop
    local cardW = Layout.Card.pick.w
    local gap = 18
    local startX = Layout.W / 2 - (5 * (cardW + gap) - gap) / 2
    local y = 420
    local maxShow = math.min(5, #self.removeOptions)
    for i = 1, maxShow do
        local opt = self.removeOptions[i]
        local x = startX + (i - 1) * (cardW + gap)
        self.removeButtons[i] = Button.new('REMOVE', x, y + Layout.Card.pick.h + 12, 150, 54, function()
            self:removeCard(opt.index)
        end)
        self.removeButtons[i].theme = {
            bg = Theme.colors.red_dark,
            bgHover = Theme.colors.red,
            bgPressed = Theme.colors.red_light,
            border = Theme.colors.red,
            borderHover = Theme.colors.red_light,
            text = Theme.colors.text_white
        }
    end
    self.removeButtons.cancel = Button.new('CANCEL', Layout.W / 2 - 120, y + Layout.Card.pick.h + 90, 240, 60, function()
        self.removing = false
        self.removeButtons = nil
    end)
    self.removeButtons.cancel.theme = {
        bg = Theme.colors.bg_panel,
        bgHover = Theme.colors.bg_panel_light,
        border = Theme.colors.border_light,
        borderHover = Theme.colors.border_gold,
        text = Theme.colors.text_white
    }
end

function Shop:removeCard(deckIndex)
    local ok, removed
    if self.game.run then
        ok, removed = self.game.run:removeCard(deckIndex)
        if ok then
            self.removePrice = self.game.run:getRemoveCost()
        end
    else
        if self.game.player.coins >= self.removePrice then
            self.game.player.coins = self.game.player.coins - self.removePrice
            removed = table.remove(self.game.player.deck, deckIndex)
            self.removeCount = self.removeCount + 1
            self.removePrice = DataLoader.get().config.shop.removeBase +
                DataLoader.get().config.shop.removeStep * self.removeCount
            ok = true
        end
    end
    if ok then
        self.floatText:add('Removed ' .. removed.def.name, Layout.W / 2, 330, Theme.colors.gold, 1.5, 30)
        self.removeButton.text = 'REMOVE CARD (' .. self.removePrice .. ')'
        self.removing = false
        self.removeButtons = nil
    else
        self.floatText:add('Not enough gold!', Layout.W / 2, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    local anyHovered = false

    if mx and my then
        if self.removing then
            for _, btn in pairs(self.removeButtons) do
                btn:update(mx, my)
            end
        else
            for _, btn in pairs(self.buttons) do
                btn:update(mx, my)
            end
            self.removeButton:update(mx, my)

            for i, cv in ipairs(self.cardViews) do
                cv:update(mx, my)
                if cv.hovered then
                    anyHovered = true
                    local card = self.shopCards[i]
                    if card then
                        self.tooltip:set((card.def.description or 'Price: ') .. card.price, mx + 16, my)
                    end
                end
            end
        end
    end

    if not anyHovered then
        self.tooltip:hide()
    end
end

function Shop:mousepressed(x, y, button)
    if button == 1 then
        if self.removing then
            for _, btn in pairs(self.removeButtons) do
                btn:click(x, y)
            end
        else
            for _, btn in pairs(self.buttons) do
                btn:click(x, y)
            end
            self.removeButton:click(x, y)
        end
    end
end

function Shop:draw()
    TableBG.draw()

    local L = Layout.Shop

    -- Header
    Theme.drawPanel(L.header[1], L.header[2], L.header[3], L.header[4], 12, 'bg_panel', 'border_dark')

    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, L.headerTitle[1], L.headerTitle[2], L.headerTitle[3], 'center')

    Theme.setFont(Text.F.M, 'bold')
    Theme.setColor('gold')
    love.graphics.print('Gold: ' .. self.game.player.coins, L.headerGold[1], L.headerGold[2])

    self.buttons.exit:draw()

    if self.removing then
        Theme.setFont(Text.F.M)
        Theme.setColor('text_light')
        love.graphics.printf('Select a card to remove (Cost: ' .. self.removePrice .. ')', 0, 20, Layout.W, 'center')

        local cardW = Layout.Card.pick.w
        local gap = 18
        local startX = Layout.W / 2 - (5 * (cardW + gap) - gap) / 2
        local y = 420
        for i, opt in ipairs(self.removeOptions) do
            if i <= 5 then
                local cv = CardView.new(opt.instance.def, startX + (i - 1) * (cardW + gap), y, opt.instance.chipBonus, true, false, 'pick')
                cv:draw()
            end
        end

        for _, btn in pairs(self.removeButtons) do
            btn:draw()
        end
    else
        Theme.setFont(Text.F.M)
        Theme.setColor('text_muted')
        love.graphics.printf('Cards for Sale', 0, 220, Layout.W, 'center')

        for i, cv in ipairs(self.cardViews) do
            cv:draw()
            local card = self.shopCards[i]
            if card then
                Theme.setFont(Text.F.S, 'bold')
                Theme.setColor('gold')
                love.graphics.printf('Price: ' .. card.price, cv.x, cv.y + cv.h + 8, cv.w, 'center')
            end
        end

        for _, btn in pairs(self.buttons) do
            if btn ~= self.buttons.exit then
                btn:draw()
            end
        end

        self.removeButton:draw()

        if self.shopRelic then
            Theme.setFont(Text.F.M)
            Theme.setColor('text_muted')
            love.graphics.printf('Relic for Sale', 0, L.removePanel[2] - 20, Layout.W, 'center')

            local x, y, w, h = L.removePanel[1], L.removePanel[2], L.removePanel[3], L.removePanel[4]
            Theme.drawPanel(x, y, w, h, 15, 'bg_panel', 'border_gold')

            Theme.drawRelicIcon(self.shopRelic.def.id, x + w / 2, y + 60, 72)

            Theme.setFont(Text.F.M, 'bold')
            Theme.setColor('text_gold')
            love.graphics.printf(self.shopRelic.def.name, x, y + 120, w, 'center')
            Theme.setFont(Text.F.S)
            Theme.setColor('text_light')
            Text.drawInRect(self.shopRelic.def.description or '', { x + 30, y + 195, w - 60, 100 }, Text.F.S, 'center')

            self.buttons.relic:draw()
        end
    end

    self.tooltip:draw()
    self.floatText:draw()
    Theme.setFont(Text.F.S)
end

return Shop