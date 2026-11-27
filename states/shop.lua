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
    local bw, bh = 210, 62
    local gap = 36
    local startX = 1920 / 2 - (3 * (CardView.WIDTH + gap) - gap) / 2
    local y = 610

    for i, card in ipairs(self.shopCards) do
        local x = startX + (i - 1) * (CardView.WIDTH + gap)
        self.buttons['card_' .. i] = Button.new('BUY ' .. card.price, x, y, bw, bh, function()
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

    local relicX = 1920 / 2
    local relicY = 980
    self.buttons.relic = Button.new('BUY ' .. self.shopRelic.price, relicX - bw / 2, relicY, bw, bh - 20,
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

    self.removeButton = Button.new('REMOVE CARD (' .. self.removePrice .. ')', 1920 / 2 - (bw + 200) / 2, 695,
        bw + 200,
        bh,
        function()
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

    self.buttons.exit = Button.new('LEAVE SHOP', 1920 - 240, 36, 210, 60, function()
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
    -- Map derives current floor from chosenPath; just return to map
    self.game:changeState('map')
end

function Shop:createCardViews()
    self.cardViews = {}
    local startX = 1920 / 2 - (3 * (CardView.WIDTH + 36) - 36) / 2
    local y = 270
    for i, card in ipairs(self.shopCards) do
        local cv = CardView.new(card.def, startX + (i - 1) * (CardView.WIDTH + 36), y, 0, true)
        table.insert(self.cardViews, cv)
    end

    local relicX = 1920 / 2 - 300
    local relicY = 450
    self.relicView = { def = self.shopRelic.def, x = relicX, y = relicY, w = 600, h = 300 }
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
        self.floatText:add('Bought ' .. card.def.name, 1920 / 2, 330, Theme.colors.green_light, 1.5, 30)
        self.shopCards[index] = nil
        self.buttons['card_' .. index].enabled = false
        self.buttons['card_' .. index].text = 'SOLD OUT'
    else
        self.floatText:add('Not enough gold!', 1920 / 2, 330, Theme.colors.red_light, 1.5, 30)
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
        self.floatText:add('Bought ' .. self.shopRelic.def.name, 1920 / 2, 330, Theme.colors.green_light, 1.5, 30)
        self.shopRelic = nil
        self.buttons.relic.enabled = false
        self.buttons.relic.text = 'OWNED'
    else
        self.floatText:add('Not enough gold!', 1920 / 2, 330, Theme.colors.red_light, 1.5, 30)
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
        self.floatText:add('Not enough gold!', 1920 / 2, 330, Theme.colors.red_light, 1.5, 30)
    end
end

function Shop:createRemoveButtons()
    self.removeButtons = {}
    local startX = 1920 / 2 - (5 * (CardView.WIDTH + 18) - 18) / 2
    local y = 600
    local maxShow = math.min(5, #self.removeOptions)
    for i = 1, maxShow do
        local opt = self.removeOptions[i]
        local x = startX + (i - 1) * (CardView.WIDTH + 18)
        self.removeButtons[i] = Button.new('REMOVE', x, y + CardView.HEIGHT + 12, 150, 54, function()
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
    self.removeButtons.cancel = Button.new('CANCEL', 1920 / 2 - 120, y + CardView.HEIGHT + 90, 240, 60, function()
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
        self.floatText:add('Removed ' .. removed.def.name, 1920 / 2, 330, Theme.colors.gold, 1.5, 30)
        self.removeButton.text = 'REMOVE CARD (' .. self.removePrice .. ')'
        self.removing = false
        self.removeButtons = nil
    else
        self.floatText:add('Not enough gold!', 1920 / 2, 330, Theme.colors.red_light, 1.5, 30)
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

    Theme.setFont(64, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, 0, 90, 1920, 'center')

    Theme.setFont(42, 'bold')
    Theme.setColor('gold')
    love.graphics.print('Gold: ' .. self.game.player.coins, 36, 90)

    if self.removing then
        Theme.setFont(27)
        Theme.setColor('text_light')
        love.graphics.printf('Select a card to remove (Cost: ' .. self.removePrice .. ')', 0, 20, 1920, 'center')

        for i, opt in ipairs(self.removeOptions) do
            if i <= 5 then
                local cv = CardView.new(opt.instance.def,
                    1920 / 2 - (5 * (CardView.WIDTH + 18) - 18) / 2 + (i - 1) * (CardView.WIDTH + 18), 420,
                    opt.instance.chipBonus, true)
                cv:draw()
            end
        end

        for _, btn in pairs(self.removeButtons) do
            btn:draw()
        end
    else
        Theme.setFont(27)
        Theme.setColor('text_muted')
        love.graphics.printf('Cards for Sale', 0, 220, 1920, 'center')

        for i, cv in ipairs(self.cardViews) do
            cv:draw()
            local card = self.shopCards[i]
            if card then
                Theme.setFont(24, 'bold')
                Theme.setColor('gold')
                love.graphics.printf('Price: ' .. card.price, cv.x, cv.y + cv.HEIGHT + 8, cv.WIDTH, 'center')
            end
        end

        for _, btn in pairs(self.buttons) do
            if btn ~= self.buttons.exit then
                btn:draw()
            end
        end

        -- Theme.setFont(21)
        -- Theme.setColor('text_muted')
        -- love.graphics.printf('Remove Card from Deck', 0, 780, 1920, 'center')
        self.removeButton:draw()

        if self.shopRelic then
            Theme.setFont(21)
            Theme.setColor('text_muted')
            love.graphics.printf('Relic for Sale', 0, 780, 1920, 'center')

            local x, y, w, h = 1920 / 2 - 300, 810, 600, 240
            Theme.drawPanel(x, y, w, h, 15, 'bg_panel', 'border_gold')

            Theme.drawRelicIcon(self.shopRelic.def.id, x + w / 2, y + 60, 72)

            Theme.setFont(30, 'bold')
            Theme.setColor('text_gold')
            love.graphics.printf(self.shopRelic.def.name, x, y + 120, w, 'center')
            Theme.setFont(21)
            Theme.setColor('text_light')
            love.graphics.printf(self.shopRelic.def.description or '', x + 30, y + 195, w - 60, 'center')

            self.buttons.relic:draw()
        end

        self.buttons.exit:draw()
    end

    self.tooltip:draw()
    Theme.setFont(12)
end

return Shop
