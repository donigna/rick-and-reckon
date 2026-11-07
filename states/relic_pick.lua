local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')
local RNG = require('core.rng')

local RelicPick = {}
RelicPick.__index = RelicPick

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')

function RelicPick.new(game)
    local self = setmetatable({}, RelicPick)
    self.game = game
    self.relics = {}
    self.buttons = {}
    self.tooltip = Tooltip.new()
    self.selectedIndex = nil
    self.message = 'Choose your starting relic:'
    return self
end

function RelicPick:enter()
    local data = DataLoader.get()
    local mvpPool = RelicManager.getMvpPool()
    local rng = self.game.rng or RNG.new(os.time())
    
    -- Pick 3 random relics from MVP pool
    local shuffled = {}
    for _, id in ipairs(mvpPool) do table.insert(shuffled, id) end
    for i = #shuffled, 2, -1 do
        local j = rng:random(1, i)
        shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
    end
    
    self.relics = {}
    for i = 1, 3 do
        local id = shuffled[i]
        local def = data.relicsById[id]
        if def then
            table.insert(self.relics, {id = id, def = def})
        end
    end
    
    self:createButtons()
    self.selectedIndex = nil
end

function RelicPick:createButtons()
    self.buttons = {}
    local startX = 1280 / 2 - (3 * 180 + 2 * 24) / 2
    local y = 300
    local bw, bh = 180, 200
    
    for i, relic in ipairs(self.relics) do
        local x = startX + (i - 1) * (bw + 24)
        self.buttons[i] = Button.new('', x, y, bw, bh, function()
            self.selectedIndex = i
        end)
    end
    
    -- Confirm button
    local cx = 1280 / 2
    self.buttons.confirm = Button.new('Confirm', cx - 100, 540, 200, 48, function()
        if self.selectedIndex then
            local chosen = self.relics[self.selectedIndex].id
            self.game:setStartingRelic(chosen)
            self.game:changeState('battle')
        end
    end)
    self.buttons.confirm.enabled = false
end

function RelicPick:update(dt)
    local mx, my = love.mouse.getPosition()
    local anyHovered = false
    
    for i, btn in ipairs(self.buttons) do
        if i ~= 'confirm' then
            btn:update(mx, my)
            if btn.hovered then
                anyHovered = true
                local relic = self.relics[i]
                if relic then
                    self.tooltip:set(relic.def.description or 'No description', mx + 16, my)
                end
            end
        end
    end
    
    self.buttons.confirm:update(mx, my)
    self.buttons.confirm.enabled = self.selectedIndex ~= nil
    
    if not anyHovered then
        self.tooltip:hide()
    end
end

function RelicPick:mousepressed(x, y, button)
    if button == 1 then
        for i, btn in ipairs(self.buttons) do
            if i ~= 'confirm' and btn:click(x, y) then
                self.selectedIndex = i
            end
        end
        self.buttons.confirm:click(x, y)
    end
end

function RelicPick:draw()
    love.graphics.clear(0.1, 0.1, 0.12, 1)
    
    love.graphics.setColor(1, 0.9, 0.3, 1)
    love.graphics.setFont(love.graphics.newFont(32))
    love.graphics.printf(self.message, 0, 80, 1280, 'center')
    
    for i, relic in ipairs(self.relics) do
        local btn = self.buttons[i]
        local x, y, w, h = btn.x, btn.y, btn.w, btn.h
        local def = relic.def
        
        -- Card background
        if self.selectedIndex == i then
            love.graphics.setColor(0.3, 0.7, 1, 1)
        elseif btn.hovered then
            love.graphics.setColor(0.25, 0.5, 0.8, 1)
        else
            love.graphics.setColor(0.18, 0.18, 0.22, 1)
        end
        love.graphics.rectangle('fill', x, y, w, h, 8, 8)
        
        -- Border
        if self.selectedIndex == i then
            love.graphics.setColor(0.4, 0.9, 1, 1)
        else
            love.graphics.setColor(0.5, 0.5, 0.6, 1)
        end
        love.graphics.rectangle('line', x, y, w, h, 8, 8)
        
        -- Relic name
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setFont(love.graphics.newFont(18))
        love.graphics.printf(def.name, x, y + 16, w, 'center')
        
        -- Relic description
        love.graphics.setFont(love.graphics.newFont(12))
        love.graphics.setColor(0.8, 0.8, 0.9, 1)
        love.graphics.printf(def.description or '', x + 12, y + 56, w - 24, 'center')
        
        -- Selected indicator
        if self.selectedIndex == i then
            love.graphics.setColor(1, 1, 0.2, 1)
            love.graphics.setFont(love.graphics.newFont(14))
            love.graphics.printf('SELECTED', x, y + h - 36, w, 'center')
        end
    end
    
    self.buttons.confirm:draw()
    self.tooltip:draw()
    
    love.graphics.setFont(love.graphics.newFont(12))
end

return RelicPick
