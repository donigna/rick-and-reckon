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
    local bw, bh = 210, 72
    local gap = 36
    local startX = 1920 / 2 - (3 * (CardView.WIDTH + gap) - gap) / 2
    local y = 710

    for i, card in ipairs(self.rewardCards) do
        local x = startX + (i - 1) * (CardView.WIDTH + gap)
        self.buttons[i] = Button.new('TAKE', x, y, bw, bh, function()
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

    local skipX = 1920 / 2 - (bw + 100) / 2
    self.skipButton = Button.new('SKIP (+10 GOLD)', skipX, y + bh + 40, bw + 100, bh, function()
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
    local startX = 1920 / 2 - (3 * (CardView.WIDTH + 36) - 36) / 2
    local y = 370
    for i, card in ipairs(self.rewardCards) do
        local cv = CardView.new(card.def, startX + (i - 1) * (CardView.WIDTH + 36), y, 0, true)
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
        self.floatText:add('Obtained ' .. card.def.name, 1920 / 2, 330, Theme.colors.green_light, 1.5, 30)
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
    self.floatText:add('+' .. skipCoins .. ' Gold', 1920 / 2, 330, Theme.colors.gold, 1.5, 30)
    self:nextFloor()
end

function Reward:nextFloor()
    -- Map derives current floor from chosenPath; just return to map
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

    Theme.setFont(64, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, 0, 90, 1920, 'center')

    Theme.setFont(24)
    Theme.setColor('text_muted')
    love.graphics.printf('Rewards (pick 1)', 0, 310, 1920, 'center')

    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end

    for _, btn in ipairs(self.buttons) do
        btn:draw()
    end
    self.skipButton:draw()

    Theme.setFont(32, 'bold')
    Theme.setColor('gold')
    love.graphics.printf('Gold: ' .. self.game.player.coins, 0, 255, 1920, 'center')

    self.tooltip:draw()
    Theme.setFont(12)
end

return Reward
