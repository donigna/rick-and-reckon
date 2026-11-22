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
local Layout = require('ui.layout')
local Text = require('ui.text')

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
    local L = Layout.Battle

    -- Hit button (green)
    local hb = L.btnHit
    self.buttons.hit = Button.new('HIT', hb[1], hb[2], hb[3], hb[4], function()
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
    local pb = L.btnPeek
    self.buttons.peek = Button.new('PEEK', pb[1], pb[2], pb[3], pb[4], function()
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
    local sb = L.btnStand
    self.buttons.stand = Button.new('STAND', sb[1], sb[2], sb[3], sb[4], function()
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
    local sdb = L.btnSendDown
    self.buttons.sendBottom = Button.new('SEND DOWN', sdb[1], sdb[2], sdb[3], sdb[4], function()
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

    -- Player HP bar
    local hpBar = L.hudPlayerBar
    self.playerBars.hp = Bar.new(hpBar[1], hpBar[2], hpBar[3], hpBar[4],
        self.battle.player.maxHp, self.battle.player.hp, 'HP', { 0.8, 0.2, 0.2, 1 })

    -- Player Block bar
    local blockBar = L.hudPlayerBlock
    self.playerBars.block = Bar.new(blockBar[1], blockBar[2], blockBar[3], blockBar[4],
        99, self.battle.player.block, 'Block', { 0.3, 0.6, 1, 1 })

    -- Enemy HP bar
    local ehp = L.hudEnemyBar
    self.enemyBars.hp = Bar.new(ehp[1], ehp[2], ehp[3], ehp[4],
        self.battle.enemy.maxHp, self.battle.enemy.hp, 'Enemy HP',
        { 0.8, 0.3, 0.3, 1 }, 'center')
end

function BattleView:updateBars()
    self.playerBars.hp:setValue(self.battle.player.hp)
    self.playerBars.block:setValue(self.battle.player.block)
    self.enemyBars.hp:setValue(self.battle.enemy.hp)
end

function BattleView:updateCardViews()
    self.cardViews = {}
    local L = Layout.Battle
    local tableR = L.table
    local cardW = Layout.Card.table.w
    local cardH = Layout.Card.table.h
    local gap = 12
    local startX = tableR[1] + (tableR[3] - (#self.battle.table * (cardW + gap) - gap)) / 2
    local y = tableR[2] + tableR[4] - cardH - 8 -- near bottom of table area
    for i, card in ipairs(self.battle.table) do
        local cv = CardView.new(card.def, startX + (i - 1) * (cardW + gap), y, card.chipBonus, true)
        table.insert(self.cardViews, cv)
    end
end

function BattleView:doHit()
    local card, res = self.battle:hit()
    local totalValue = self.battle:getTotalValue()
    if res == 'busted' then
        self.floatText:addScaled('BUST!', Layout.W / 2, 525, { 1, 0.3, 0.3, 1 }, 2, 50)
        self.screenShake:shake(6, 0.25)
        self.sfx:play('bust')
    elseif res == 'bust_canceled' then
        self.floatText:add('Safety Helmet saved you!', Layout.W / 2, 525, { 1, 1, 0.2, 1 }, 2, 50)
    else
        self.floatText:addScaled('Drew ' .. card.def.name, Layout.W / 2, 525, { 0.3, 1, 0.5, 1 }, 1, 30)
        self.sfx:playDrawCard(totalValue)
    end
    self:updateCardViews()
    self:updateBars()
end

function BattleView:doPeek()
    local card = self.battle:peek()
    self.floatText:add('Peeked: ' .. card.def.name, Layout.W / 2, 525, { 0.3, 0.8, 1, 1 }, 1.5, 30)
    self.buttons.sendBottom.enabled = self.battle.relicSet['loaded_dice'] and self.battle.peeked
end

function BattleView:doStand()
    local score = self.battle:stand()
    if score then
        self.showScoreBreakdown = true
        self.scoreLog = score.scoreLog or {}
        self.floatText:addScaled('Dealt ' .. score.damage .. ' damage!', Layout.W / 2, 525, { 1, 0.8, 0.2, 1 }, 2, 40)
        self.sfx:playDamage(score.damage)
        if score.damage >= 40 then
            self.screenShake:shake(4, 0.2)
        end
        if score.perfect then
            self.floatText:addScaled('PERFECT!', Layout.W / 2, 450, { 1, 1, 0.2, 1 }, 2.5, 60)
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
            self.floatText:addScaled('Enemy dealt ' .. dmg .. ' damage', Layout.W / 2, 525, { 1, 0.3, 0.3, 1 }, 1.5, 30)
            self.sfx:play('player_hit')
            if dmg >= 10 then
                self.screenShake:shake(4, 0.2)
            end
        end
        self:updateBars()

        if self.battle.state == 'lost' then
            self.floatText:addScaled('DEFEATED', Layout.W / 2, 450, { 1, 0.2, 0.2, 1 }, 3, 80)
            self.screenShake:shake(8, 0.4)
            self.game:changeState('game_over')
        end
    end

    -- Handle win (can happen on player turn from stand, or enemy turn)
    if self.battle.state == 'won' and not self.victoryShown then
        self.victoryShown = true
        self.floatText:addScaled('VICTORY!', Layout.W / 2, 450, { 0.3, 1, 0.4, 1 }, 3, 80)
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

    local L = Layout.Battle
    local W, H = Layout.W, Layout.H

    -- ===== RELIC DISPLAY (Left side) =====
    local relicR = L.relics
    Theme.setFont(Text.F.M)
    Theme.setColor('text_gold')
    love.graphics.print('RELICS', relicR[1], relicR[2] - 28)

    for i, relicId in ipairs(self.game.startingRelics) do
        local ry = relicR[2] + (i - 1) * 80
        Theme.drawPanel(relicR[1], ry, Layout.Relic.icon.w, Layout.Relic.icon.h, 9, 'bg_panel', 'border_light')
        Theme.drawRelicIcon(relicId, relicR[1] + Layout.Relic.icon.w / 2, ry + Layout.Relic.icon.h / 2, 54)

        -- Relic name on hover
        local mx, my = self.game.mouseX, self.game.mouseY
        if mx and my and mx >= relicR[1] and mx <= relicR[1] + Layout.Relic.icon.w and my >= ry and my <= ry + Layout.Relic.icon.h then
            local data = DataLoader.get()
            local def = data.relicsById[relicId]
            if def then
                Theme.setFont(Text.F.S)
                Theme.setColor('text_light')
                love.graphics.print(def.name, relicR[1] + Layout.Relic.icon.w + 8, ry + 4)
                Theme.setColor('text_muted')
                -- Use Text.wrap for tooltip-like display
                local lines = Text.wrap(def.description or '', 300, Text.F.S)
                for j, line in ipairs(lines) do
                    love.graphics.print(line, relicR[1] + Layout.Relic.icon.w + 8, ry + 24 + (j - 1) * 18)
                end
            end
        end
    end

    -- ===== HUD PANELS (Top) =====
    -- Player HUD
    local hpR = L.hudPlayer
    Theme.drawPanel(hpR[1], hpR[2], hpR[3], hpR[4], 12, 'bg_panel', 'border_dark')
    Theme.setFont(Text.F.M)
    Theme.setColor('text_gold')
    love.graphics.print('PLAYER', hpR[1] + 8, hpR[2] + 4)
    self.playerBars.hp:draw()
    self.playerBars.block:draw()

    -- Peek charges
    Theme.setFont(Text.F.L)
    Theme.setColor('text_gold')
    love.graphics.print('PEEK:', hpR[1] + 8, hpR[2] + hpR[4] - 40)
    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('blue_light')
    love.graphics.print(self.battle.peekCharges, hpR[1] + 80, hpR[2] + hpR[4] - 40)

    -- Center HUD (Floor / Gold)
    local cR = L.hudCenter
    Theme.drawPanel(cR[1], cR[2], cR[3], cR[4], 12, 'bg_panel', 'border_dark')
    Theme.setFont(Text.F.L)
    Theme.setColor('text_gold')
    love.graphics.printf('FLOOR ' .. (self.game.currentFloor or 1), cR[1], cR[2] + 4, cR[3], 'center')
    Theme.setFont(Text.F.M)
    Theme.setColor('text_light')
    love.graphics.printf('GOLD: ' .. (self.game.player.coins or 0), cR[1], cR[2] + 48, cR[3], 'center')

    -- Enemy HUD
    local eR = L.hudEnemy
    Theme.drawPanel(eR[1], eR[2], eR[3], eR[4], 12, 'bg_panel', 'border_dark')

    -- Intent display
    local intent = self.battle.enemy.intent
    if intent then
        local ii = L.intentIcon
        local it = L.intentText
        Theme.drawPanel(L.intent[1], L.intent[2], L.intent[3], L.intent[4], 12, 'bg_dark', 'border_gold')

        Theme.setFont(Text.F.M)
        Theme.setColor('text_gold')
        love.graphics.printf('INTENT', L.intent[1], L.intent[2] + 8, L.intent[3], 'center')

        Theme.drawIntentIcon(intent.type, intent.damage, ii[1] + ii[3] / 2, ii[2] + ii[4] / 2, 48)

        local desc = {
            attack = 'Deals damage',
            heavy_attack = 'Heavy damage!',
            squeeze = 'Reduces Bust Limit by 2',
            curse = 'Adds Dud to draw pile'
        }
        Theme.setFont(Text.F.S)
        Theme.setColor('text_muted')
        love.graphics.printf(desc[intent.type] or '', it[1], it[2], it[3], 'center')
    end

    self.enemyBars.hp:draw()

    -- ===== TABLE AREA =====
    local tR = L.table
    Theme.drawTableBackground(tR[1], tR[2], tR[3], tR[4])

    -- Table label
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    love.graphics.print('TABLE', tR[1] + 8, tR[2] - 24)

    -- Draw pile indicator (left)
    local drawCount = #self.battle.deck.drawPile
    local dpR = L.drawPile
    Theme.drawPanel(dpR[1], dpR[2], dpR[3], dpR[4], 12, 'bg_panel', 'border_light')
    Theme.setFont(Text.F.M)
    Theme.setColor('text_gold')
    love.graphics.printf('DRAW', dpR[1], dpR[2] + 12, dpR[3], 'center')
    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf(tostring(drawCount), dpR[1], dpR[2] + 50, dpR[3], 'center')

    -- Discard pile indicator (right)
    local discardCount = #self.battle.deck.discardPile
    local dcR = L.discard
    Theme.drawPanel(dcR[1], dcR[2], dcR[3], dcR[4], 12, 'bg_panel', 'border_light')
    Theme.setFont(Text.F.M)
    Theme.setColor('text_gold')
    love.graphics.printf('DISCARD', dcR[1], dcR[2] + 12, dcR[3], 'center')
    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_white')
    love.graphics.printf(tostring(discardCount), dcR[1], dcR[2] + 50, dcR[3], 'center')

    -- Table cards
    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end

    -- Total Value display on table (below table)
    local totalValue = self.battle:getTotalValue()
    local bustChance = self.battle:getBustChance()
    local isBusted = totalValue > self.battle.bustLimit

    local scoreR = L.score
    Theme.drawPanel(scoreR[1], scoreR[2], scoreR[3], scoreR[4], 12, 'bg_dark',
        isBusted and 'bust_red' or 'border_gold')
    Theme.setFont(Text.F.S)
    Theme.setColor('text_gold')
    love.graphics.printf('TOTAL VALUE', scoreR[1], scoreR[2] + 4, scoreR[3], 'center')
    Theme.setFont(Text.F.L, 'bold')
    if isBusted then
        Theme.setColor('bust_red')
    elseif totalValue == 21 then
        Theme.setColor('gold')
    else
        Theme.setColor('text_white')
    end
    love.graphics.printf(totalValue .. ' / ' .. self.battle.bustLimit, scoreR[1], scoreR[2] + 32, scoreR[3], 'center')

    -- ===== BUST CHANCE PANEL (Right side) =====
    local bR = L.bust
    Theme.drawBustChance(bR[1], bR[2], bR[3], bR[4], bustChance)

    -- Log
    local logR = L.log
    if #self.battle.log > 0 then
        Theme.setFont(Text.F.S)
        Theme.setColor('text_muted')
        love.graphics.print('LOG', logR[1], logR[2] - 20)
        Theme.setFont(Text.F.S)
        Theme.setColor('text_light')
        local start = math.max(1, #self.battle.log - L.logMaxLines + 1)
        for i = start, #self.battle.log do
            local ly = logR[2] + (i - start) * L.logLineH
            love.graphics.print(self.battle.log[i], logR[1], ly)
        end
    end

    -- ===== SCORE BREAKDOWN (on stand) =====
    if self.showScoreBreakdown and #self.scoreLog > 0 then
        self:drawScoreBreakdown()
    end

    -- ===== BUTTONS =====
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    self.floatText:draw()

    -- ===== GAME STATE MESSAGES =====
    if self.battle.state == 'won' then
        if self.game.pendingBattleType == 'boss' then
            Theme.setColor('shadow', 0.7)
            love.graphics.rectangle('fill', 0, 0, W, H)
            Theme.setColor('green_light')
            Theme.setFont(88, 'bold')
            love.graphics.printf('VICTORY!', 0, H / 2 - 60, W, 'center')
            Theme.setFont(Text.F.M)
            Theme.setColor('text_light')
            love.graphics.printf('Press ESC for menu', 0, H / 2 + 40, W, 'center')
        end
    elseif self.battle.state == 'lost' then
        Theme.setColor('shadow', 0.7)
        love.graphics.rectangle('fill', 0, 0, W, H)
        Theme.setColor('red_light')
        Theme.setFont(88, 'bold')
        love.graphics.printf('DEFEATED', 0, H / 2 - 60, W, 'center')
        Theme.setFont(Text.F.M)
        Theme.setColor('text_light')
        love.graphics.printf('Press ESC for menu', 0, H / 2 + 40, W, 'center')
    end

    love.graphics.pop()
    Theme.setFont(Text.F.S)
end

function BattleView:drawScoreBreakdown()
    local W, H = Layout.W, Layout.H
    local x = W - 480
    local y = 120
    local w = 450

    Theme.setColor('shadow', 0.85)
    love.graphics.rectangle('fill', x, y, w, 600, 12, 12)
    Theme.setColor('blue_light')
    love.graphics.rectangle('line', x, y, w, 600, 12, 12)

    Theme.setFont(Text.F.M, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('Score Breakdown', x, y + 18, w, 'center')

    local totalChips = 0
    local totalAddMult = 0
    local totalMulMult = 1

    for i, entry in ipairs(self.scoreLog) do
        local ey = y + 60 + (i - 1) * 33
        Theme.setFont(Text.F.S)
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
    Theme.setFont(Text.F.M, 'bold')
    love.graphics.printf('Chips: ' .. totalChips, x + 24, ey, w - 48, 'left')
    ey = ey + 33
    Theme.setColor('orange_light')
    love.graphics.printf('Add Mult: ' .. totalAddMult, x + 24, ey, w - 48, 'left')
    ey = ey + 33
    Theme.setColor('pink_light')
    love.graphics.printf('Mul Mult: x' .. string.format('%.2f', totalMulMult), x + 24, ey, w - 48, 'left')
end

return BattleView