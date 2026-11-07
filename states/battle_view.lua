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

function BattleView.new(game)
    local self = setmetatable({}, BattleView)
    self.game = game
    self.battle = nil
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.floatText = FloatText.new()
    self.scoreLog = {}
    self.showScoreBreakdown = false
    self.playerBars = {}
    self.enemyBars = {}
    self.cardViews = {}
    self:createButtons()
    return self
end

function BattleView:createButtons()
    local bw, bh = 120, 44
    local gap = 12
    local startX = 1280 - bw - 24
    local y = 720 - bh - 24
    
    self.buttons.hit = Button.new('Hit', startX, y, bw, bh, function()
        if self.battle and self.battle:canHit() then
            self:doHit()
        end
    end)
    
    self.buttons.peek = Button.new('Peek', startX - bw - gap, y, bw, bh, function()
        if self.battle and self.battle:canPeek() then
            self:doPeek()
        end
    end)
    
    self.buttons.stand = Button.new('Stand', startX - 2*(bw + gap), y, bw, bh, function()
        if self.battle and self.battle:canStand() then
            self:doStand()
        end
    end)
    
    self.buttons.sendBottom = Button.new('Send to Bottom', startX - 3*(bw + gap), y, bw, bh, function()
        if self.battle and self.battle.peeked and self.battle.relicSet['loaded_dice'] then
            self.battle:sendPeekToBottom()
            self:updateCardViews()
        end
    end)
    self.buttons.sendBottom.enabled = false
end

function BattleView:enter()
    local data = DataLoader.get()
    local rng = self.game.rng or RNG.new(os.time())
    
    -- Create enemy
    local enemyPool = {}
    for _, e in ipairs(data.enemies) do
        if e.pool == 'normal' then table.insert(enemyPool, e.id) end
    end
    local enemyId = enemyPool[rng:random(1, #enemyPool)]
    local enemy = EnemyAI.new(enemyId)
    
    -- Create battle
    local relics = self.game.startingRelics or {}
    self.battle = Battle.new({
        relics = relics,
        enemy = enemy,
        rng = rng,
        playerHp = data.config.player.maxHp,
        playerMaxHp = data.config.player.maxHp,
    })
    self.battle.deck:resetForBattle()
    
    self:updateCardViews()
    self:createBars()
    self.showScoreBreakdown = false
    self.scoreLog = {}
    self.floatText:clear()
end

function BattleView:createBars()
    self.playerBars.hp = Bar.new(24, 24, 200, 20, self.battle.player.maxHp, self.battle.player.hp, 'HP', {0.8, 0.2, 0.2, 1})
    self.playerBars.block = Bar.new(24, 54, 200, 16, 99, self.battle.player.block, 'Block', {0.3, 0.6, 1, 1})
    
    self.enemyBars.hp = Bar.new(1280 - 224, 24, 200, 20, self.battle.enemy.maxHp, self.battle.enemy.hp, 'Enemy HP', {0.8, 0.3, 0.3, 1})
end

function BattleView:updateBars()
    self.playerBars.hp:setValue(self.battle.player.hp)
    self.playerBars.block:setValue(self.battle.player.block)
    self.enemyBars.hp:setValue(self.battle.enemy.hp)
end

function BattleView:updateCardViews()
    self.cardViews = {}
    local startX = 1280 / 2 - (#self.battle.table * (CardView.WIDTH + 8)) / 2
    local y = 400
    for i, card in ipairs(self.battle.table) do
        local cv = CardView.new(card.def, startX + (i-1)*(CardView.WIDTH+8), y, card.chipBonus, true)
        table.insert(self.cardViews, cv)
    end
end

function BattleView:doHit()
    local card, res = self.battle:hit()
    if res == 'busted' then
        self.floatText:add('BUST!', 1280/2, 350, {1, 0.3, 0.3, 1}, 2, 50)
        -- Enemy turn handled in update
    elseif res == 'bust_canceled' then
        self.floatText:add('Safety Helmet saved you!', 1280/2, 350, {1, 1, 0.2, 1}, 2, 50)
    else
        self.floatText:add('Drew ' .. card.def.name, 1280/2, 350, {0.3, 1, 0.5, 1}, 1, 30)
    end
    self:updateCardViews()
    self:updateBars()
end

function BattleView:doPeek()
    local card = self.battle:peek()
    self.floatText:add('Peeked: ' .. card.def.name, 1280/2, 350, {0.3, 0.8, 1, 1}, 1.5, 30)
    self.buttons.sendBottom.enabled = self.battle.relicSet['loaded_dice'] and self.battle.peeked
end

function BattleView:doStand()
    local score = self.battle:stand()
    if score then
        self.showScoreBreakdown = true
        self.scoreLog = score.scoreLog or {}
        self.floatText:add('Dealt ' .. score.damage .. ' damage!', 1280/2, 350, {1, 0.8, 0.2, 1}, 2, 40)
        if score.perfect then
            self.floatText:add('PERFECT!', 1280/2, 300, {1, 1, 0.2, 1}, 2.5, 60)
        end
    end
    self:updateCardViews()
    self:updateBars()
    self.buttons.sendBottom.enabled = false
end

function BattleView:update(dt)
    self.floatText:update(dt)
    
    if not self.battle then return end
    
    local mx, my = love.mouse.getPosition()
    for _, btn in pairs(self.buttons) do
        btn:update(mx, my)
    end
    
    -- Update button enabled states
    self.buttons.hit.enabled = self.battle:canHit() and self.battle.state == 'player_turn'
    self.buttons.peek.enabled = self.battle:canPeek() and self.battle.state == 'player_turn'
    self.buttons.stand.enabled = self.battle:canStand() and self.battle.state == 'player_turn'
    self.buttons.sendBottom.enabled = self.battle.peeked and self.battle.relicSet['loaded_dice'] and not self.battle.relicState.loaded_dice_used_turn and self.battle.state == 'player_turn'
    
    -- Handle enemy turn
    if self.battle.state == 'enemy_turn' then
        local hpBefore = self.battle.player.hp
        self.battle:executeEnemyTurn()
        local dmg = hpBefore - self.battle.player.hp
        if dmg > 0 then
            self.floatText:add('Enemy dealt ' .. dmg .. ' damage', 1280/2, 350, {1, 0.3, 0.3, 1}, 1.5, 30)
        end
        self:updateBars()
        
        if self.battle.state == 'lost' then
            self.floatText:add('DEFEATED', 1280/2, 300, {1, 0.2, 0.2, 1}, 3, 80)
        elseif self.battle.state == 'won' then
            self.floatText:add('VICTORY!', 1280/2, 300, {0.3, 1, 0.4, 1}, 3, 80)
        end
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
    love.graphics.clear(0.08, 0.08, 0.1, 1)
    
    -- Enemy area
    love.graphics.setColor(0.15, 0.1, 0.1, 1)
    love.graphics.rectangle('fill', 0, 0, 1280, 200)
    love.graphics.setColor(0.3, 0.2, 0.2, 1)
    love.graphics.rectangle('line', 0, 200, 1280, 2)
    
    -- Enemy name and intent
    love.graphics.setColor(1, 0.8, 0.8, 1)
    love.graphics.setFont(love.graphics.newFont(20))
    love.graphics.print(self.battle.enemy.name .. ' (' .. self.battle.enemy.hp .. '/' .. self.battle.enemy.maxHp .. ')', 24, 24)
    
    local intent = self.battle.enemy.intent
    if intent then
        love.graphics.setColor(1, 0.6, 0.3, 1)
        love.graphics.setFont(love.graphics.newFont(16))
        local intentText = intent.type:upper()
        if intent.damage then intentText = intentText .. ' ' .. intent.damage end
        love.graphics.print('Intent: ' .. intentText, 24, 54)
    end
    
    self.enemyBars.hp:draw()
    
    -- Player area
    love.graphics.setColor(0.1, 0.15, 0.1, 1)
    love.graphics.rectangle('fill', 0, 520, 1280, 200)
    love.graphics.setColor(0.2, 0.3, 0.2, 1)
    love.graphics.rectangle('line', 0, 520, 1280, 2)
    
    love.graphics.setColor(0.8, 1, 0.8, 1)
    love.graphics.setFont(love.graphics.newFont(16))
    love.graphics.print('Player (' .. self.battle.player.hp .. '/' .. self.battle.player.maxHp .. ')', 24, 524)
    
    self.playerBars.hp:draw()
    self.playerBars.block:draw()
    
    -- Bust info
    local totalValue = self.battle:getTotalValue()
    local bustChance = self.battle:getBustChance()
    love.graphics.setColor(1, 1, 0.3, 1)
    love.graphics.setFont(love.graphics.newFont(18))
    love.graphics.print('Total Value: ' .. totalValue .. ' / ' .. self.battle.bustLimit, 24, 580)
    love.graphics.setFont(love.graphics.newFont(16))
    love.graphics.print('Bust Chance: ' .. math.floor(bustChance * 100) .. '%', 24, 610)
    love.graphics.print('Peek Charges: ' .. self.battle.peekCharges, 24, 635)
    
    -- Table cards
    love.graphics.setColor(0.7, 0.7, 0.8, 1)
    love.graphics.setFont(love.graphics.newFont(14))
    love.graphics.print('Table:', 24, 360)
    for _, cv in ipairs(self.cardViews) do
        cv:draw()
    end
    
    -- Score breakdown (on stand)
    if self.showScoreBreakdown and #self.scoreLog > 0 then
        self:drawScoreBreakdown()
    end
    
    -- Buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end
    
    self.floatText:draw()
    
    -- Game state messages
    if self.battle.state == 'won' then
        love.graphics.setColor(0, 0, 0, 0.7)
        love.graphics.rectangle('fill', 0, 0, 1280, 720)
        love.graphics.setColor(0.3, 1, 0.4, 1)
        love.graphics.setFont(love.graphics.newFont(64))
        love.graphics.printf('VICTORY!', 0, 280, 1280, 'center')
        love.graphics.setFont(love.graphics.newFont(20))
        love.graphics.setColor(0.8, 1, 0.8, 1)
        love.graphics.printf('Press ESC for menu', 0, 360, 1280, 'center')
    elseif self.battle.state == 'lost' then
        love.graphics.setColor(0, 0, 0, 0.7)
        love.graphics.rectangle('fill', 0, 0, 1280, 720)
        love.graphics.setColor(1, 0.3, 0.3, 1)
        love.graphics.setFont(love.graphics.newFont(64))
        love.graphics.printf('DEFEATED', 0, 280, 1280, 'center')
        love.graphics.setFont(love.graphics.newFont(20))
        love.graphics.setColor(1, 0.6, 0.6, 1)
        love.graphics.printf('Press ESC for menu', 0, 360, 1280, 'center')
    end
    
    love.graphics.setFont(love.graphics.newFont(12))
end

function BattleView:drawScoreBreakdown()
    local x = 1280 - 320
    local y = 80
    local w = 300
    
    love.graphics.setColor(0, 0, 0, 0.85)
    love.graphics.rectangle('fill', x, y, w, 400, 8, 8)
    love.graphics.setColor(0.4, 0.8, 1, 1)
    love.graphics.rectangle('line', x, y, w, 400, 8, 8)
    
    love.graphics.setColor(1, 1, 0.3, 1)
    love.graphics.setFont(love.graphics.newFont(18))
    love.graphics.printf('Score Breakdown', x, y + 12, w, 'center')
    
    local totalChips = 0
    local totalAddMult = 0
    local totalMulMult = 1
    
    for i, entry in ipairs(self.scoreLog) do
        local ey = y + 40 + (i-1) * 22
        love.graphics.setColor(0.8, 0.8, 0.9, 1)
        love.graphics.setFont(love.graphics.newFont(12))
        local sign = entry.amount >= 0 and '+' or ''
        love.graphics.print(entry.source .. ': ' .. entry.kind .. ' ' .. sign .. entry.amount, x + 16, ey)
        
        if entry.kind == 'chips' then totalChips = totalChips + entry.amount
        elseif entry.kind == 'addMult' then totalAddMult = totalAddMult + entry.amount
        elseif entry.kind == 'mulMult' then totalMulMult = totalMulMult * entry.amount end
    end
    
    local ey = y + 40 + #self.scoreLog * 22 + 16
    love.graphics.setColor(0.3, 1, 0.4, 1)
    love.graphics.printf('Chips: ' .. totalChips, x + 16, ey, w - 32, 'left')
    ey = ey + 22
    love.graphics.setColor(1, 0.6, 0.2, 1)
    love.graphics.printf('Add Mult: ' .. totalAddMult, x + 16, ey, w - 32, 'left')
    ey = ey + 22
    love.graphics.setColor(1, 0.3, 0.6, 1)
    love.graphics.printf('Mul Mult: x' .. string.format('%.2f', totalMulMult), x + 16, ey, w - 32, 'left')
end

return BattleView
