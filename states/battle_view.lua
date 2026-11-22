local DataLoader = require('core.data_loader')
local Deck = require('core.deck')
local Scoring = require('core.scoring')
local RNG = require('core.rng')
local Battle = require('core.battle')
local EnemyAI = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')

local BattleView = {}
BattleView.__index = BattleView

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Bar = require('ui.bar')
local CardView = require('ui.card_view')
local FloatText = require('ui.float_text')
local ScreenShake = require('ui.screen_shake')
local SFX = require('ui.sfx')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')

function BattleView.new(game)
    local self = setmetatable({}, BattleView)
    self.game = game
    self.battle = nil
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.floatText = FloatText.new()
    self.screenShake = ScreenShake.new()
    self.sfx = SFX.new()
    self.scoreLog = {}
    self.showScoreBreakdown = false
    self.playerBars = {}
    self.enemyBars = {}
    self.cardViews = {}
    self:createButtons()
    return self
end

function BattleView:createButtons()
    local bw, bh = 210, 78
    local gap = 24
    local startX = 1920 - bw - 36
    local y = 1080 - bh - 36

    -- Hit button (green)
    self.buttons.hit = Button.new('HIT', startX, y, bw, bh, function()
        if self.battle and self.battle:canHit() then self:doHit() end
    end, nil)
    self.buttons.hit.theme = {
        bg = Theme.colors.green_dark,
        bgHover = Theme.colors.green,
        bgPressed = Theme.colors.green_light,
        border = Theme.colors.green,
        borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white,
        icon = Theme.colors.text_white
    }

    -- Peek button (blue)
    self.buttons.peek = Button.new('PEEK', startX - bw - gap, y, bw, bh, function()
        if self.battle and self.battle:canPeek() then self:doPeek() end
    end, nil)
    self.buttons.peek.theme = {
        bg = Theme.colors.blue_dark,
        bgHover = Theme.colors.blue,
        bgPressed = Theme.colors.blue_light,
        border = Theme.colors.blue,
        borderHover = Theme.colors.blue_light,
        text = Theme.colors.text_white,
        icon = Theme.colors.text_white
    }

    -- Stand button (gold)
    self.buttons.stand = Button.new('STAND', startX - 2 * (bw + gap), y, bw, bh, function()
        if self.battle and self.battle:canStand() then self:doStand() end
    end, nil)
    self.buttons.stand.theme = {
        bg = Theme.colors.gold_dark,
        bgHover = Theme.colors.gold,
        bgPressed = Theme.colors.gold_light,
        border = Theme.colors.gold,
        borderHover = Theme.colors.gold_light,
        text = Theme.colors.text_dark,
        icon = Theme.colors.text_dark
    }

    -- Send to Bottom button (purple)
    self.buttons.sendBottom = Button.new('SEND DOWN', startX - 3 * (bw + gap), y, bw, bh, function()
        if self.battle and self.battle.peeked and self.battle.relicSet['loaded_dice'] then
            self.battle:sendPeekToBottom()
            self:updateCardViews()
        end
    end, nil)
    self.buttons.sendBottom.enabled = false
    self.buttons.sendBottom.theme = {
        bg = Theme.colors.purple_dark,
        bgHover = Theme.colors.purple,
        bgPressed = { 0.9, 0.5, 1.0, 1 },
        border = Theme.colors.purple,
        borderHover = { 0.9, 0.5, 1.0, 1 },
        text = Theme.colors.text_white,
        icon = Theme.colors.text_white
    }
end

function BattleView:enter()
    local data = DataLoader.get()
    local rng = self.game.rng

    -- Screen shake setting
    self.screenShake:setEnabled(data.config.ui and data.config.ui.screenShake ~= false)

    -- Create enemy based on battle type
    local enemyId
    if self.game.pendingBattleType == 'boss' then
        enemyId = 'the_house'
    elseif self.game.pendingBattleType == 'elite' then
        local elitePool = {}
        for _, e in ipairs(data.enemies) do
            if e.pool == 'elite' then table.insert(elitePool, e.id) end
        end
        enemyId = elitePool[rng:random(1, #elitePool)]
    else
        local enemyPool = {}
        for _, e in ipairs(data.enemies) do
            if e.pool == 'normal' then table.insert(enemyPool, e.id) end
        end
        enemyId = enemyPool[rng:random(1, #enemyPool)]
    end
    local enemy = EnemyAI.new(enemyId)

    -- Create deck from game's player deck
    local deck = Deck.new(self.game.player.deck, rng)

    -- Create battle
    local relics = self.game.startingRelics or {}
    self.battle = Battle.new({
        deck        = deck,
        relics      = relics,
        enemy       = enemy,
        rng         = rng,
        playerHp    = self.game.player.hp,
        playerMaxHp = self.game.player.maxHp,
    })
    self.battle.deck:resetForBattle()

    self:updateCardViews()
    self:createBars()
    self.showScoreBreakdown = false
    self.scoreLog = {}
    self.floatText:clear()
    self.victoryShown = false
end

function BattleView:createBars()
    self.playerBars.hp = Bar.new(36, 36, 300, 30, self.battle.player.maxHp, self.battle.player.hp, 'HP',
        { 0.8, 0.2, 0.2, 1 })
    self.playerBars.block = Bar.new(36, 110, 300, 24, 99, self.battle.player.block, 'Block', { 0.3, 0.6, 1, 1 })

    self.enemyBars.hp = Bar.new((1920 / 2) - (600 / 2), 375, 600, 42, self.battle.enemy.maxHp, self.battle.enemy.hp,
        'Enemy HP',
        { 0.8, 0.3, 0.3, 1 }, 'center')
end

function BattleView:updateBars()
    self.playerBars.hp:setValue(self.battle.player.hp)
    self.playerBars.block:setValue(self.battle.player.block)
    self.enemyBars.hp:setValue(self.battle.enemy.hp)
end

function BattleView:updateCardViews()
    self.cardViews = {}
    local startX = 1920 / 2 - (#self.battle.table * (CardView.WIDTH + 12)) / 2
    local y = 450
    for i, card in ipairs(self.battle.table) do
        local cv = CardView.new(card.def, startX + (i - 1) * (CardView.WIDTH + 12), y, card.chipBonus, true)
        table.insert(self.cardViews, cv)
    end
end

function BattleView:doHit()
    local card, res = self.battle:hit()
    local totalValue = self.battle:getTotalValue()
    if res == 'busted' then
        self.floatText:addScaled('BUST!', 1920 / 2, 525, { 1, 0.3, 0.3, 1 }, 2, 50)
        self.screenShake:shake(6, 0.25)
        self.sfx:play('bust')
    elseif res == 'bust_canceled' then
        self.floatText:add('Safety Helmet saved you!', 1920 / 2, 525, { 1, 1, 0.2, 1 }, 2, 50)
    else
        self.floatText:addScaled('Drew ' .. card.def.name, 1920 / 2, 525, { 0.3, 1, 0.5, 1 }, 1, 30)
        self.sfx:playDrawCard(totalValue)
    end
    self:updateCardViews()
    self:updateBars()
end

function BattleView:doPeek()
    local card = self.battle:peek()
    self.floatText:add('Peeked: ' .. card.def.name, 1920 / 2, 525, { 0.3, 0.8, 1, 1 }, 1.5, 30)
    self.buttons.sendBottom.enabled = self.battle.relicSet['loaded_dice'] and self.battle.peeked
end

function BattleView:doStand()
    local score = self.battle:stand()
    if score then
        self.showScoreBreakdown = true
        self.scoreLog = score.scoreLog or {}
        self.floatText:addScaled('Dealt ' .. score.damage .. ' damage!', 1920 / 2, 525, { 1, 0.8, 0.2, 1 }, 2, 40)
        self.sfx:playDamage(score.damage)
        if score.damage >= 40 then
            self.screenShake:shake(4, 0.2)
        end
        if score.perfect then
            self.floatText:addScaled('PERFECT!', 1920 / 2, 450, { 1, 1, 0.2, 1 }, 2.5, 60)
            self.screenShake:shake(3, 0.15)
            self.sfx:play('perfect')
        end
    end
    self:updateCardViews()
    self:updateBars()
    self.buttons.sendBottom.enabled = false
end

function BattleView:update(dt)
    self.floatText:update(dt)
    self.screenShake:update(dt)

    if not self.battle then return end

    local mx, my = self.game.mouseX, self.game.mouseY
    if mx and my then
        for _, btn in pairs(self.buttons) do
            btn:update(mx, my)
        end
    end

    -- Update button enabled states
    self.buttons.hit.enabled = self.battle:canHit() and self.battle.state == 'player_turn'
    self.buttons.peek.enabled = self.battle:canPeek() and self.battle.state == 'player_turn'
    self.buttons.stand.enabled = self.battle:canStand() and self.battle.state == 'player_turn'
    self.buttons.sendBottom.enabled = self.battle.peeked and self.battle.relicSet['loaded_dice'] and
        not self.battle.relicState.loaded_dice_used_turn and self.battle.state == 'player_turn'

    -- Handle enemy turn
    if self.battle.state == 'enemy_turn' then
        local hpBefore = self.battle.player.hp
        self.battle:executeEnemyTurn()
        local dmg = hpBefore - self.battle.player.hp
        if dmg > 0 then
            self.floatText:addScaled('Enemy dealt ' .. dmg .. ' damage', 1920 / 2, 525, { 1, 0.3, 0.3, 1 }, 1.5, 30)
            self.sfx:play('player_hit')
            if dmg >= 10 then
                self.screenShake:shake(4, 0.2)
            end
        end
        self:updateBars()

        if self.battle.state == 'lost' then
            self.floatText:addScaled('DEFEATED', 1920 / 2, 450, { 1, 0.2, 0.2, 1 }, 3, 80)
            self.screenShake:shake(8, 0.4)
            self.game:changeState('game_over')
        end
    end

    -- Handle win (can happen on player turn from stand, or enemy turn)
    if self.battle.state == 'won' and not self.victoryShown then
        self.victoryShown = true
        self.floatText:addScaled('VICTORY!', 1920 / 2, 450, { 0.3, 1, 0.4, 1 }, 3, 80)
        if self.game.pendingBattleType == 'boss' then
            self.game:changeState('victory')
        else
            self:afterBattleWin()
        end
    end
end

function BattleView:afterBattleWin()
    if self.game.run then
        self.game.run:applyBattleResult(self.battle)
        self.game.player.deck = self.game.run.deck
        self.game.player.hp = self.game.run.hp
        self.game.player.coins = self.game.run.coins
    else
        -- Sync deck back to game
        self.game.player.deck = self.battle.deck.allCards
        self.game.player.hp = self.battle.player.hp
    end
    self.game.player.block = self.battle.player.block

    if self.game.pendingBattleType == 'elite' then
        self.game:changeState('elite_reward')
    else
        self.game:changeState('reward')
    end
end

function BattleView:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in pairs(self.buttons) do
            btn:click(x, y)
        end
    end
end

function BattleView:keypressed(key)
    if key == 'h' and self.buttons.hit.enabled then self:doHit() end
    if key == 'p' and self.buttons.peek.enabled then self:doPeek() end
    if key == 's' and self.buttons.stand.enabled then self:doStand() end
    if key == 'b' and self.buttons.sendBottom.enabled then
        self.battle:sendPeekToBottom()
        self:updateCardViews()
    end
    if key == 'escape' then
        self.game:changeState('menu')
    end
end

function BattleView:draw()
    TableBG.draw()

    -- Apply screen shake
    love.graphics.push()
    self.screenShake:apply()

    -- ===== TABLE AREA (Center) =====
    local tableX, tableY, tableW, tableH = 150, 330, 1620, 420
    Theme.drawTableBackground(tableX, tableY, tableW, tableH)

    -- ===== ENEMY AREA (Top) =====
    Theme.drawPanel(0, 0, 1920, 300, 0, 'bg_panel', 'border_dark')

    -- Intent display with icon
    local intent = self.battle.enemy.intent
    if intent then
        local intentX = 1920 / 2 - (285 * 0.5)
        local intentY = 45
        Theme.drawPanel(intentX, intentY - 15, 285, 240, 12, 'bg_dark', 'border_gold')

        -- Intent label
        Theme.setFont(32)
        Theme.setColor('text_gold')
        love.graphics.printf('INTENT', intentX + 20, intentY, 255, 'center')

        -- Intent icon
        Theme.drawIntentIcon(intent.type, intent.damage, intentX + (285 / 2), intentY + 100, 72)

        -- Intent description
        Theme.setFont(24)
        Theme.setColor('text_muted')
        local desc = {
            attack = 'Deals damage',
            heavy_attack = 'Heavy damage!',
            squeeze = 'Reduces Bust Limit by 2',
            curse = 'Adds Dud to draw pile'
        }
        love.graphics.printf(desc[intent.type] or '', intentX + 20, intentY + 180, 255, 'center')
    end

    Theme.setFont(32)
    self.enemyBars.hp:draw()

    -- ===== RELIC DISPLAY (Left side) =====
    local relicX = 36
    local relicY = 330
    Theme.setFont(21)
    Theme.setColor('text_gold')
    love.graphics.print('RELICS', relicX, relicY - 36)

    for i, relicId in ipairs(self.game.startingRelics) do
        local ry = relicY + (i - 1) * 75
        Theme.drawPanel(relicX, ry, 72, 72, 9, 'bg_panel', 'border_light')
        Theme.drawRelicIcon(relicId, relicX + 36, ry + 36, 54)

        -- Relic name on hover (tooltip handles details)
        local mx, my = self.game.mouseX, self.game.mouseY
        if mx and my and mx >= relicX and mx <= relicX + 72 and my >= ry and my <= ry + 72 then
            local data = DataLoader.get()
            local def = data.relicsById[relicId]
            if def then
                Theme.setFont(16)
                Theme.setColor('text_light')
                love.graphics.print(def.name, relicX + 82, ry + 12)
                Theme.setColor('text_muted')
                love.graphics.printf(def.description or '', relicX + 82, ry + 33, 300, 'left')
            end
        end
    end

    -- Draw pile indicator (left)
    local drawCount = #self.battle.deck.drawPile
    local discardCount = #self.battle.deck.discardPile
    Theme.drawPanel(tableX + 30, tableY + tableH / 2 - 60, 120, 120, 12, 'bg_panel', 'border_light')
    Theme.setFont(36, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('DRAW', tableX + 30, tableY + tableH / 2 - 45, 120, 'center')
    Theme.setFont(48, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf(tostring(drawCount), tableX + 30, tableY + tableH / 2 + 7, 120, 'center')

    -- Discard pile indicator (right)
    Theme.drawPanel(tableX + tableW - 150, tableY + tableH / 2 - 60, 120, 120, 12, 'bg_panel', 'border_light')
    Theme.setFont(36, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('DISCARD', tableX + tableW - 150, tableY + tableH / 2 - 45, 120, 'center')
    Theme.setFont(48, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf(tostring(discardCount), tableX + tableW - 150, tableY + tableH / 2 + 7, 120, 'center')

    -- Table label
    Theme.setFont(21)
    Theme.setColor('text_muted')
    love.graphics.print('TABLE', tableX + 30, tableY - 30)

    -- Table cards
    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end

    -- Total Value display on table
    local totalValue = self.battle:getTotalValue()
    local bustChance = self.battle:getBustChance()
    local isBusted = totalValue > self.battle.bustLimit

    -- ===== PLAYER AREA (Bottom) =====
    Theme.drawPanel(0, 780, 1920, 300, 0, 'bg_panel', 'border_dark')

    -- Player name and HP
    Theme.setFont(36, 'bold')
    Theme.setColor('text_gold')
    love.graphics.print('PLAYER', 36, 784)
    Theme.setFont(32)
    Theme.setColor('text_light')
    love.graphics.print('HP: ' .. self.battle.player.hp .. ' / ' .. self.battle.player.maxHp, 36, 822)

    self.playerBars.hp:draw()
    self.playerBars.block:draw()

    -- Peek charges
    Theme.setFont(36)
    Theme.setColor('text_gold')
    love.graphics.print('PEEK:', 36, 885)
    Theme.setFont(36, 'bold')
    Theme.setColor('blue_light')
    love.graphics.print(self.battle.peekCharges, 120, 885)

    -- ===== BUST CHANCE PANEL (Right side) =====
    Theme.drawBustChance(1590, 795, 300, 165, bustChance)

    -- ===== SCORE BREAKDOWN (on stand) =====
    if self.showScoreBreakdown and #self.scoreLog > 0 then
        self:drawScoreBreakdown()
    end

    -- ===== BUTTONS =====
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    Theme.drawPanel(tableX + tableW / 2 - 150, tableY + tableH + 45, 300, 75, 12, 'bg_dark',
        isBusted and 'red' or 'border_gold')
    Theme.setFont(21)
    Theme.setColor('text_gold')
    love.graphics.printf('TOTAL VALUE', tableX + tableW / 2 - 150, tableY + tableH + 52, 300, 'center')
    Theme.setFont(36, 'bold')
    if isBusted then
        Theme.setColor('bust_red')
    elseif totalValue == 21 then
        Theme.setColor('gold')
    else
        Theme.setColor('text_white')
    end
    love.graphics.printf(totalValue .. ' / ' .. self.battle.bustLimit, tableX + tableW / 2 - 150, tableY + tableH + 78,
        300, 'center')

    self.floatText:draw()

    -- ===== GAME STATE MESSAGES =====
    if self.battle.state == 'won' then
        if self.game.pendingBattleType == 'boss' then
            Theme.setColor('shadow', 0.7)
            love.graphics.rectangle('fill', 0, 0, 1920, 1080)
            Theme.setColor('green_light')
            Theme.setFont(108, 'bold')
            love.graphics.printf('VICTORY!', 0, 420, 1920, 'center')
            Theme.setFont(30)
            Theme.setColor('text_light')
            love.graphics.printf('Press ESC for menu', 0, 540, 1920, 'center')
        end
    elseif self.battle.state == 'lost' then
        Theme.setColor('shadow', 0.7)
        love.graphics.rectangle('fill', 0, 0, 1920, 1080)
        Theme.setColor('red_light')
        Theme.setFont(108, 'bold')
        love.graphics.printf('DEFEATED', 0, 420, 1920, 'center')
        Theme.setFont(30)
        Theme.setColor('text_light')
        love.graphics.printf('Press ESC for menu', 0, 540, 1920, 'center')
    end

    love.graphics.pop()
    Theme.setFont(12)
end

function BattleView:drawScoreBreakdown()
    local x = 1920 - 480
    local y = 120
    local w = 450

    Theme.setColor('shadow', 0.85)
    love.graphics.rectangle('fill', x, y, w, 600, 12, 12)
    Theme.setColor('blue_light')
    love.graphics.rectangle('line', x, y, w, 600, 12, 12)

    Theme.setFont(27, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Score Breakdown', x, y + 18, w, 'center')

    local totalChips = 0
    local totalAddMult = 0
    local totalMulMult = 1

    for i, entry in ipairs(self.scoreLog) do
        local ey = y + 60 + (i - 1) * 33
        Theme.setFont(22)
        Theme.setColor('text_light')
        local sign = entry.amount >= 0 and '+' or ''
        love.graphics.print(entry.source .. ': ' .. entry.kind .. ' ' .. sign .. entry.amount, x + 24, ey)

        if entry.kind == 'chips' then
            totalChips = totalChips + entry.amount
        elseif entry.kind == 'addMult' then
            totalAddMult = totalAddMult + entry.amount
        elseif entry.kind == 'mulMult' then
            totalMulMult = totalMulMult * entry.amount
        end
    end

    local ey = y + 60 + #self.scoreLog * 33 + 24
    Theme.setColor('green_light')
    Theme.setFont(24, 'bold')
    love.graphics.printf('Chips: ' .. totalChips, x + 24, ey, w - 48, 'left')
    ey = ey + 33
    Theme.setColor('orange_light')
    love.graphics.printf('Add Mult: ' .. totalAddMult, x + 24, ey, w - 48, 'left')
    ey = ey + 33
    Theme.setColor('pink_light')
    love.graphics.printf('Mul Mult: x' .. string.format('%.2f', totalMulMult), x + 24, ey, w - 48, 'left')
end

return BattleView
