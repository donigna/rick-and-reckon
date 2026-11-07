local DataLoader = require('core.data_loader')
local RNG = require('core.rng')

local Menu = require('states.menu')
local RelicPick = require('states.relic_pick')
local BattleView = require('states.battle_view')

local Game = {}
Game.__index = Game

function Game.new()
    local self = setmetatable({}, Game)
    self.state = nil
    self.states = {}
    self.rng = RNG.new(os.time())
    self.startingRelics = {}
    return self
end

function Game:load()
    DataLoader.load('data')
    
    self.states.menu = Menu.new(self)
    self.states.relic_pick = RelicPick.new(self)
    self.states.battle = BattleView.new(self)
    
    self:changeState('menu')
end

function Game:changeState(name)
    if self.state and self.states[self.state].exit then
        self.states[self.state]:exit()
    end
    self.state = name
    if self.states[name].enter then
        self.states[name]:enter()
    end
end

function Game:setStartingRelic(relicId)
    self.startingRelics = {relicId}
end

function Game:update(dt)
    if self.states[self.state].update then
        self.states[self.state]:update(dt)
    end
end

function Game:draw()
    if self.states[self.state].draw then
        self.states[self.state]:draw()
    end
end

function Game:mousepressed(x, y, button)
    if self.states[self.state].mousepressed then
        self.states[self.state]:mousepressed(x, y, button)
    end
end

function Game:keypressed(key)
    if self.states[self.state].keypressed then
        self.states[self.state]:keypressed(key)
    end
end

local game = Game.new()

function love.load()
    game:load()
end

function love.update(dt)
    game:update(dt)
end

function love.draw()
    game:draw()
end

function love.mousepressed(x, y, button)
    game:mousepressed(x, y, button)
end

function love.keypressed(key)
    game:keypressed(key)
end
