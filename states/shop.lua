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
    local bw, bh = Layout.Shop.buyBtnW, Layout.Shop.buyBtnH
    local y = Layout.Shop.buyBtnY

    for i = 1, 3 do
        local r = Layout.Shop.buyBtnRect(i, 3)
        self.buttons['card_' .. i] = Button.new('BUY ' .. self.shopCards[i].price, r.x, r.y, r.w, r.h, function()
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

    local rrb = Layout.Shop.removeBtnRect(1)
    self.removeButton = Button.new('REMOVE CARD (' .. self.removePrice .. ')', rrb.x, rrb.y, Layout.Shop.removeBtnW, Layout.Shop.removeBtnH, function()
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

    local rb = Layout.Shop.buyRelicBtn
    self.buttons.relic = Button.new('BUY ' .. self.shopRelic.price, rb.x, rb.y, rb.w, rb.h,
        function()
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

    local lb = Layout.Shop.leaveBtn
    self.buttons.exit = Button.new('LEAVE SHOP', lb.x, lb.y, lb.w, lb.h, function()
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
    for i = 1, 3 do
        local r = Layout.Shop.cardRect(i, 3)
        local cv = CardView.new(self.shopCards[i].def, r.x, r.y, 0, true)
        table.insert(self.cardViews, cv)
    end

    local rp = Layout.Shop.relicPanel
    self.relicView = { def = self.shopRelic.def, x = rp.x, y = rp.y, w = rp.w, h = rp.h }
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
        self.floatText:add('Bought ' .. card.def.name, Layout.CENTER_X, 330, Theme.colors.green_light, 1.5, 30)
        self.shopCards[index] = nil
        self.buttons['card_' .. index].enabled = false
        self.buttons['card_' .. index].text = 'SOLD OUT'
    else
        self.floatText:add('Not enough gold!', Layout.CENTER_X, 330, Theme.colors.red_light, 1.5, 30)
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
        self.floatText:add('Bought ' .. self.shopRelic.def.name, Layout.CENTER_X, 330, Theme.colors.green_light, 1.5, 30)
        self.shopRelic = nil
        self.buttons.relic.enabled = false
        self.buttons.relic.text = 'OWNED'
    else
        self.floatText:add('Not enough gold!', Layout.CENTER_X, 330, Theme.colors.red_light, 1.5, 30)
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
        self.floatText:add('Not enough gold!', Layout.CENTER_X, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:createRemoveButtons()
    self.removeButtons = {}
    local maxShow = math.min(5, #self.removeOptions)
    for i = 1, maxShow do
        local r = Layout.Shop.removeBtnRect(i, maxShow)
        local opt = self.removeOptions[i]
        self.removeButtons[i] = Button.new('REMOVE', r.x, r.y, r.w, r.h, function()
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
    local cb = Layout.Shop.cancelBtnRect()
    self.removeButtons.cancel = Button.new('CANCEL', cb.x, cb.y, cb.w, cb.h, function()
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
        self.floatText:add('Removed ' .. removed.def.name, Layout.CENTER_X, 330, Theme.colors.gold, 1.5, 30)
        self.removeButton.text = 'REMOVE CARD (' .. self.removePrice .. ')'
        self.removing = false
        self.removeButtons = nil
    else
        self.floatText:add('Not enough gold!', Layout.CENTER_X, 330, Theme.colors.red_light, 1.5, 30)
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

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, L.title.x, L.title.y, L.title.w, 'center')

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('gold')
    love.graphics.print('Gold: ' .. self.game.player.coins, L.gold.x, L.gold.y)

    if self.removing then
        Theme.setFont(Layout.FS_MD)
        Theme.setColor('text_light')
        love.graphics.printf('Select a card to remove (Cost: ' .. self.removePrice .. ')', 0, L.removeInstrY, Layout.VIRTUAL_W, 'center')

        local maxShow = math.min(5, #self.removeOptions)
        for i = 1, maxShow do
            local r = Layout.Shop.removeCardRect(i, maxShow)
            local opt = self.removeOptions[i]
            local cv = CardView.new(opt.instance.def, r.x, r.y, opt.instance.chipBonus, true)
            cv:draw()
        end

        for _, btn in pairs(self.removeButtons) do
            btn:draw()
        end
    else
        Theme.setFont(Layout.FS_MD)
        Theme.setColor('text_muted')
        love.graphics.printf('Cards for Sale', L.sectionLabel.x, L.sectionLabel.y, L.sectionLabel.w, 'center')

        for i, cv in ipairs(self.cardViews) do
            cv:draw()
            local card = self.shopCards[i]
            if card then
                Theme.setFont(Layout.FS_MD, 'bold')
                Theme.setColor('gold')
                love.graphics.printf('Price: ' .. card.price, cv.x, cv.y + cv.HEIGHT + 8, cv.WIDTH, 'center')
            end
        end

        for _, btn in pairs(self.buttons) do
            if btn ~= self.buttons.exit then
                btn:draw()
            end
        end

        self.removeButton:draw()

        if self.shopRelic then
            Theme.setFont(Layout.FS_SM)
            Theme.setColor('text_muted')
            love.graphics.printf('Relic for Sale', 0, L.relicSectionY, Layout.VIRTUAL_W, 'center')

            local rp = L.relicPanel
            Theme.drawPanel(rp.x, rp.y, rp.w, rp.h, Layout.R_XL, 'bg_panel', 'border_gold')

            Theme.drawRelicIcon(self.shopRelic.def.id, L.relicIcon.x, L.relicIcon.y, 72)

            Theme.setFont(Layout.FS_LG, 'bold')
            Theme.setColor('text_gold')
            love.graphics.printf(self.shopRelic.def.name, rp.x, L.relicNameY, rp.w, 'center')
            Theme.setFont(Layout.FS_MD)
            Theme.setColor('text_light')
            love.graphics.printf(self.shopRelic.def.description or '', rp.x + 30, L.relicDescY, rp.w - 60, 'center')

            self.buttons.relic:draw()
        end

        self.buttons.exit:draw()
    end

    self.tooltip:draw()
    Theme.setFont(12)
end

return Shop