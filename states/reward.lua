local DataLoader = require('core.data_loader')
local Deck = require('core.deck')
local RNG = require('core.rng')

local Reward = {}
Reward.__index = Reward

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local CardView = require('ui.card_view')
local FloatText = require('ui.float_text')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')

function Reward.new(game)
    local self = setmetatable({}, Reward)
    self.game = game
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.cardViews = {}
    self.rewardCards = {}
    self.skipButton = nil
    self.message = 'Choose a reward:'
    self.floatText = FloatText.new()
    return self
end

function Reward:enter()
    local data = DataLoader.get()
    local cfg = data.config.rewards

    if self.game.pendingBattleType == 'boss' then
        if self.game.run then
            self.game.run:applyReward('boss_coins')
        else
            self.game.player.coins = self.game.player.coins + cfg.bossCoins
        end
        self.message = 'BOSS DEFEATED! Choose a reward:'
    else
        if self.game.run then
            self.game.run:applyReward('fight_coins')
        else
            local fightCoins = cfg.fightCoins
            local coins = self.game.rng:random(fightCoins[1], fightCoins[2])
            self.game.player.coins = self.game.player.coins + coins
        end
        self.message = 'Victory! Choose a reward:'
    end

    local rewardable = {}
    for _, card in ipairs(data.cards) do
        if card.rewardable then table.insert(rewardable, card.id) end
    end

    self.rewardCards = {}
    for i = 1, 3 do
        local id = rewardable[self.game.rng:random(1, #rewardable)]
        local def = data.cardsById[id]
        if def then table.insert(self.rewardCards, { def = def, instance = Deck.createInstance(id) }) end
    end

    self:createButtons()
    self:createCardViews()
end

function Reward:createButtons()
    self.buttons = {}
    self.cardViews = {}
    local bw, bh = Layout.Reward.btnW, Layout.Reward.btnH
    local y = Layout.Reward.btnY

    for i = 1, 3 do
        local r = Layout.Reward.takeBtnRect(i, 3)
        self.buttons[i] = Button.new('TAKE', r.x, r.y, r.w, r.h, function()
            self:chooseCard(i)
        end)
        self.buttons[i].theme = {
            bg = Theme.colors.green_dark,
            bgHover = Theme.colors.green,
            bgPressed = Theme.colors.green_light,
            border = Theme.colors.green,
            borderHover = Theme.colors.green_light,
            text = Theme.colors.text_white
        }
    end

    local sr = Layout.Reward.skipBtnRect()
    self.skipButton = Button.new('SKIP (+10 GOLD)', sr.x, sr.y, sr.w, sr.h, function()
        self:skipReward()
    end)
    self.skipButton.theme = {
        bg = Theme.colors.blue_dark,
        bgHover = Theme.colors.blue,
        bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue,
        borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white
    }
end

function Reward:createCardViews()
    self.cardViews = {}
    for i = 1, 3 do
        local r = Layout.Reward.cardRect(i, 3)
        local cv = CardView.new(self.rewardCards[i].def, r.x, r.y, 0, true)
        table.insert(self.cardViews, cv)
    end
end

function Reward:chooseCard(index)
    local card = self.rewardCards[index]
    if card then
        if self.game.run then
            self.game.run:applyReward('card', { cardInstance = card.instance })
        else
            table.insert(self.game.player.deck, card.instance)
        end
        self.floatText:add('Obtained ' .. card.def.name, Layout.CENTER_X, 330, Theme.colors.green_light, 1.5, 30)
    end
    self:nextFloor()
end

function Reward:skipReward()
    local data = DataLoader.get()
    local skipCoins = data.config.rewards.skipCoins
    if self.game.run then
        self.game.run:applyReward('skip')
    else
        self.game.player.coins = self.game.player.coins + skipCoins
    end
    self.floatText:add('+' .. skipCoins .. ' Gold', Layout.CENTER_X, 330, Theme.colors.gold, 1.5, 30)
    self:nextFloor()
end

function Reward:nextFloor()
    self.game:changeState('map')
end

function Reward:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    local anyHovered = false

    if mx and my then
        for i, btn in ipairs(self.buttons) do
            btn:update(mx, my)
            if btn.hovered then
                anyHovered = true
                local card = self.rewardCards[i]
                if card then
                    self.tooltip:set(card.def.description or 'No description', mx + 16, my)
                end
            end
        end

        self.skipButton:update(mx, my)
        if self.skipButton.hovered then
            anyHovered = true
            self.tooltip:set('Skip reward and gain 10 gold', mx + 16, my)
        end
    end

    if not anyHovered then
        self.tooltip:hide()
    end
end

function Reward:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in ipairs(self.buttons) do
            btn:click(x, y)
        end
        self.skipButton:click(x, y)
    end
end

function Reward:draw()
    TableBG.draw()

    local L = Layout.Reward

    Theme.setFont(Layout.FS_LG + 20, 'bold') -- 64 -> use FS_LG (44) + 20 = 64, but we only have 22,33,44
    -- Use FS_LG (44) for title, but spec says only 22,33,44. Let's use FS_LG
    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, L.title.x, L.title.y, L.title.w, 'center')

    Theme.setFont(Layout.FS_MD)
    Theme.setColor('text_muted')
    love.graphics.printf('Rewards (pick 1)', L.subtitle.x, L.subtitle.y, L.subtitle.w, 'center')

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('gold')
    love.graphics.printf('Gold: ' .. self.game.player.coins, L.gold.x, L.gold.y, L.gold.w, 'center')

    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end

    for _, btn in ipairs(self.buttons) do
        btn:draw()
    end
    self.skipButton:draw()

    self.tooltip:draw()
    Theme.setFont(12)
end

return Reward