local DataLoader = require('core.data_loader')
local Deck = require('core.deck')
local Scoring = require('core.scoring')
local RNG = require('core.rng')
local Battle = require('core.battle')
local EnemyAI = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Bar = require('ui.bar')
local CardView = require('ui.card_view')
local FloatText = require('ui.float_text')
local ScreenShake = require('ui.screen_shake')
local SFX = require('ui.sfx')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')

local BattleView = {}
BattleView.__index = BattleView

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
    local b = Layout.Battle

    -- HIT (green)
    local r1 = Layout.Battle.btnRect(1)
    self.buttons.hit = Button.new('HIT', r1.x, r1.y, r1.w, r1.h, function()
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

    -- PEEK (blue)
    local r3 = Layout.Battle.btnRect(3)
    self.buttons.peek = Button.new('PEEK', r3.x, r3.y, r3.w, r3.h, function()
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

    -- STAND (gold)
    local r2 = Layout.Battle.btnRect(2)
    self.buttons.stand = Button.new('STAND', r2.x, r2.y, r2.w, r2.h, function()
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

    -- SEND BOTTOM (purple)
    local r4 = Layout.Battle.btnRect(4)
    self.buttons.sendBottom = Button.new('SEND DOWN', r4.x, r4.y, r4.w, r4.h, function()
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
    local L = Layout.Battle
    self.playerBars.hp = Bar.new(36, 36, 300, 30, self.battle.player.maxHp, self.battle.player.hp, 'HP',
        { 0.8, 0.2, 0.2, 1 })
    self.playerBars.block = Bar.new(36, 110, 300, 24, 99, self.battle.player.block, 'Block', { 0.3, 0.6, 1, 1 })

    -- Enemy HP bar centered in enemy panel (1920 wide, 300 tall)
    local enemyBarW = 600
    local enemyBarX = Layout.CENTER_X - enemyBarW / 2
    local enemyBarY = 375 -- inside enemy panel (0-300), below intent
    self.enemyBars.hp = Bar.new(enemyBarX, enemyBarY, enemyBarW, 42, self.battle.enemy.maxHp, self.battle.enemy.hp,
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
    local tableArea = Layout.Battle.tableArea
    local tableCards = #self.battle.table
    local startX = tableArea.x + (tableArea.w - tableCards * (CardView.WIDTH + 12)) / 2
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
        self.floatText:addScaled('BUST!', Layout.CENTER_X, 525, { 1, 0.3, 0.3, 1 }, 2, 50)
        self.screenShake:shake(6, 0.25)
        self.sfx:play('bust')
    elseif res == 'bust_canceled' then
        self.floatText:add('Safety Helmet saved you!', Layout.CENTER_X, 525, { 1, 1, 0.2, 1 }, 2, 50)
    else
        self.floatText:addScaled('Drew ' .. card.def.name, Layout.CENTER_X, 525, { 0.3, 1, 0.5, 1 }, 1, 30)
        self.sfx:playDrawCard(totalValue)
    end
    self:updateCardViews()
    self:updateBars()
end

function BattleView:doPeek()
    local card = self.battle:peek()
    self.floatText:add('Peeked: ' .. card.def.name, Layout.CENTER_X, 525, { 0.3, 0.8, 1, 1 }, 1.5, 30)
    self.buttons.sendBottom.enabled = self.battle.relicSet['loaded_dice'] and self.battle.peeked
end

function BattleView:doStand()
    local score = self.battle:stand()
    if score then
        self.showScoreBreakdown = true
        self.scoreLog = score.scoreLog or {}
        self.floatText:addScaled('Dealt ' .. score.damage .. ' damage!', Layout.CENTER_X, 525, { 1, 0.8, 0.2, 1 }, 2, 40)
        self.sfx:playDamage(score.damage)
        if score.damage >= 40 then
            self.screenShake:shake(4, 0.2)
        end
        if score.perfect then
            self.floatText:addScaled('PERFECT!', Layout.CENTER_X, 450, { 1, 1, 0.2, 1 }, 2.5, 60)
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
            self.floatText:addScaled('Enemy dealt ' .. dmg .. ' damage', Layout.CENTER_X, 525, { 1, 0.3, 0.3, 1 }, 1.5, 30)
            self.sfx:play('player_hit')
            if dmg >= 10 then
                self.screenShake:shake(4, 0.2)
            end
        end
        self:updateBars()

        if self.battle.state == 'lost' then
            self.floatText:addScaled('DEFEATED', Layout.CENTER_X, 450, { 1, 0.2, 0.2, 1 }, 3, 80)
            self.screenShake:shake(8, 0.4)
            self.game:changeState('game_over')
        end
    end

    -- Handle win
    if self.battle.state == 'won' and not self.victoryShown then
        self.victoryShown = true
        self.floatText:addScaled('VICTORY!', Layout.CENTER_X, 450, { 0.3, 1, 0.4, 1 }, 3, 80)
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

    local L = Layout.Battle

    -- ===== TABLE AREA (Center) =====
    local t = L.tableArea
    Theme.drawTableBackground(t.x, t.y, t.w, t.h)

    -- ===== ENEMY AREA (Top) =====
    local ep = L.enemyPanel
    Theme.drawPanel(ep.x, ep.y, ep.w, ep.h, 0, 'bg_panel', 'border_dark')

    -- Intent display with icon
    local intent = self.battle.enemy.intent
    if intent then
        local ib = L.intentBox
        Theme.drawPanel(ib.x, ib.y - 15, ib.w, ib.h, Layout.R_LG, 'bg_dark', 'border_gold')

        -- Intent label
        Theme.setFont(Layout.FS_LG)
        Theme.setColor('text_gold')
        love.graphics.printf('INTENT', ib.x + 20, ib.y, 255, 'center')

        -- Intent icon
        Theme.drawIntentIcon(intent.type, intent.damage, ib.x + (ib.w / 2), ib.y + 100, 72)

        -- Intent description
        Theme.setFont(Layout.FS_MD)
        Theme.setColor('text_muted')
        local desc = {
            attack = 'Deals damage',
            heavy_attack = 'Heavy damage!',
            squeeze = 'Reduces Bust Limit by 2',
            curse = 'Adds Dud to draw pile'
        }
        love.graphics.printf(desc[intent.type] or '', ib.x + 20, ib.y + 180, 255, 'center')
    end

    -- Enemy HP bar
    Theme.setFont(Layout.FS_MD)
    self.enemyBars.hp:draw()

    -- ===== RELIC DISPLAY (Left side) =====
    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_gold')
    love.graphics.print('RELICS', L.relicStart.x, L.relicStart.y - Layout.FS_SM - 4)

    for i, relicId in ipairs(self.game.startingRelics) do
        local rr = L.relicRect(i)
        Theme.drawPanel(rr.x, rr.y, rr.w, rr.h, Layout.R_MD, 'bg_panel', 'border_light')
        Theme.drawRelicIcon(relicId, rr.x + rr.w / 2, rr.y + rr.h / 2, 54)

        -- Relic name on hover
        local mx, my = self.game.mouseX, self.game.mouseY
        if mx and my and mx >= rr.x and mx <= rr.x + rr.w and my >= rr.y and my <= rr.y + rr.h then
            local data = DataLoader.get()
            local def = data.relicsById[relicId]
            if def then
                Theme.setFont(Layout.FS_SM - 6) -- 16
                Theme.setColor('text_light')
                love.graphics.print(def.name, rr.x + 82, rr.y + 12)
                Theme.setColor('text_muted')
                love.graphics.printf(def.description or '', rr.x + 82, rr.y + 33, 300, 'left')
            end
        end
    end

    -- Draw pile indicator (left)
    local dp = L.drawPile
    local drawCount = #self.battle.deck.drawPile
    Theme.drawPanel(dp.x, dp.y, dp.w, dp.h, Layout.R_LG, 'bg_panel', 'border_light')
    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('DRAW', dp.x, dp.y + 15, dp.w, 'center')
    Theme.setFont(Layout.FS_LG + 4, 'bold') -- 48
    Theme.setColor('text_white')
    love.graphics.printf(tostring(drawCount), dp.x, dp.y + 47, dp.w, 'center')

    -- Discard pile indicator (right)
    local dsc = L.discardPile
    local discardCount = #self.battle.deck.discardPile
    Theme.drawPanel(dsc.x, dsc.y, dsc.w, dsc.h, Layout.R_LG, 'bg_panel', 'border_light')
    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('DISCARD', dsc.x, dsc.y + 15, dsc.w, 'center')
    Theme.setFont(Layout.FS_LG + 4, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf(tostring(discardCount), dsc.x, dsc.y + 47, dsc.w, 'center')

    -- Table label
    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_muted')
    love.graphics.print('TABLE', t.x + 30, t.y - 30)

    -- Table cards
    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end

    -- Total Value display on table
    local totalValue = self.battle:getTotalValue()
    local bustChance = self.battle:getBustChance()
    local isBusted = totalValue > self.battle.bustLimit

    -- ===== PLAYER AREA (Bottom) =====
    local pp = L.playerPanel
    Theme.drawPanel(pp.x, pp.y, pp.w, pp.h, 0, 'bg_panel', 'border_dark')

    -- Player name and HP
    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.print('PLAYER', L.playerName.x, L.playerName.y)
    Theme.setFont(Layout.FS_MD)
    Theme.setColor('text_light')
    love.graphics.print('HP: ' .. self.battle.player.hp .. ' / ' .. self.battle.player.maxHp, L.playerHP.x, L.playerHP.y)

    self.playerBars.hp:draw()
    self.playerBars.block:draw()

    -- Peek charges
    Theme.setFont(Layout.FS_LG)
    Theme.setColor('text_gold')
    love.graphics.print('PEEK:', L.peekLabel.x, L.peekLabel.y)
    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('blue_light')
    love.graphics.print(self.battle.peekCharges, L.peekCount.x, L.peekCount.y)

    -- ===== BUST CHANCE PANEL (Right side) =====
    Theme.drawBustChance(L.bustChance.x, L.bustChance.y, L.bustChance.w, L.bustChance.h, bustChance)

    -- ===== SCORE BREAKDOWN (on stand) =====
    if self.showScoreBreakdown and #self.scoreLog > 0 then
        self:drawScoreBreakdown()
    end

    -- ===== BUTTONS =====
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    -- Total Value below table
    local tv = L.totalValue
    Theme.drawPanel(tv.x, tv.y, tv.w, tv.h, Layout.R_LG, 'bg_dark',
        isBusted and 'red' or 'border_gold')
    Theme.setFont(Layout.FS_SM)
    Theme.setColor('text_gold')
    love.graphics.printf('TOTAL VALUE', tv.x, tv.y + 7, tv.w, 'center')
    Theme.setFont(Layout.FS_LG, 'bold')
    if isBusted then
        Theme.setColor('bust_red')
    elseif totalValue == 21 then
        Theme.setColor('gold')
    else
        Theme.setColor('text_white')
    end
    love.graphics.printf(totalValue .. ' / ' .. self.battle.bustLimit, tv.x, tv.y + 33, tv.w, 'center')

    self.floatText:draw()

    -- ===== GAME STATE MESSAGES =====
    if self.battle.state == 'won' then
        if self.game.pendingBattleType == 'boss' then
            Theme.setColor('shadow', 0.7)
            love.graphics.rectangle('fill', 0, 0, Layout.VIRTUAL_W, Layout.VIRTUAL_H)
            Theme.setColor('green_light')
            Theme.setFont(Layout.FS_LG + 64, 'bold') -- 108
            love.graphics.printf('VICTORY!', 0, 420, Layout.VIRTUAL_W, 'center')
            Theme.setFont(Layout.FS_MD - 3) -- 30
            Theme.setColor('text_light')
            love.graphics.printf('Press ESC for menu', 0, 540, Layout.VIRTUAL_W, 'center')
        end
    elseif self.battle.state == 'lost' then
        Theme.setColor('shadow', 0.7)
        love.graphics.rectangle('fill', 0, 0, Layout.VIRTUAL_W, Layout.VIRTUAL_H)
        Theme.setColor('red_light')
        Theme.setFont(Layout.FS_LG + 64, 'bold')
        love.graphics.printf('DEFEATED', 0, 420, Layout.VIRTUAL_W, 'center')
        Theme.setFont(Layout.FS_MD - 3)
        Theme.setColor('text_light')
        love.graphics.printf('Press ESC for menu', 0, 540, Layout.VIRTUAL_W, 'center')
    end

    love.graphics.pop()
    Theme.setFont(12)
end

function BattleView:drawScoreBreakdown()
    local L = Layout.Battle
    local x = L.scoreBreakdown.x
    local y = L.scoreBreakdown.y
    local w = L.scoreBreakdown.w

    Theme.setColor('shadow', 0.85)
    love.graphics.rectangle('fill', x, y, w, 600, Layout.R_LG, Layout.R_LG)
    Theme.setColor('blue_light')
    love.graphics.rectangle('line', x, y, w, 600, Layout.R_LG, Layout.R_LG)

    Theme.setFont(Layout.FS_LG, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Score Breakdown', x, y + 18, w, 'center')

    Theme.setFont(Layout.FS_MD)
    Theme.setColor('text_light')
    local lineY = y + 60
    for _, entry in ipairs(self.scoreLog) do
        if entry.type == 'card' then
            love.graphics.printf(entry.card .. '  →  Chips: ' .. entry.chips .. '  Mult: ' .. entry.mult, x + 20, lineY, w - 40, 'left')
            lineY = lineY + 28
        elseif entry.type == 'perfect' then
            Theme.setColor('gold')
            love.graphics.printf('PERFECT 21!  ×' .. entry.mult .. '  =  ' .. entry.score, x + 20, lineY, w - 40, 'left')
            Theme.setColor('text_light')
            lineY = lineY + 28
        elseif entry.type == 'relic' then
            Theme.setColor('text_gold')
            love.graphics.printf(entry.name .. ': ' .. entry.desc, x + 20, lineY, w - 40, 'left')
            Theme.setColor('text_light')
            lineY = lineY + 28
        elseif entry.type == 'total' then
            Theme.setFont(Layout.FS_LG, 'bold')
            Theme.setColor('gold')
            love.graphics.printf('TOTAL: ' .. entry.score, x + 20, lineY, w - 40, 'left')
            Theme.setFont(Layout.FS_MD)
            Theme.setColor('text_light')
        end
    end

    Theme.setFont(12)
end

return BattleView