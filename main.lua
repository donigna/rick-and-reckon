local DataLoader = require('core.data_loader')
local RNG = require('core.rng')
local Deck = require('core.deck')
local Scoring = require('core.scoring')
local Battle = require('core.battle')
local EnemyAI = require('core.enemy_ai')
local RelicManager = require('core.relic_manager')
local TableBG = require('shaders.table_bg')
local SceneTransition = require('shaders.scene_transition')
local CRT = require('shaders.crt')

local Menu = require('states.menu')
local RelicPick = require('states.relic_pick')
local Map = require('states.map')
local BattleView = require('states.battle_view')
local Reward = require('states.reward')
local EliteReward = require('states.elite_reward')
local Shop = require('states.shop')
local Rest = require('states.rest')
local Victory = require('states.victory')
local GameOver = require('states.game_over')
local Settings = require('states.settings')

local push = require('lib.push')
local Theme = require('ui.theme')

local VIRTUAL_W, VIRTUAL_H = 1920, 1080

local Game = {}
Game.__index = Game

function Game.new()
    local self = setmetatable({}, Game)
    self.state = nil
    self.states = {}
    self.rng = RNG.new(os.time())
    self.startingRelics = {}
    self.player = {
        hp = 70,
        maxHp = 70,
        coins = 0,
        deck = {}
    }
    self.runSeed = self.rng.seed
    self.settings = Settings.load()
    return self
end

function Game:load()
    DataLoader.load('data')
    local data = DataLoader.get()
    
    -- Initialize starting deck
    self.player.deck = {}
    for _, id in ipairs(data.config.startingDeck) do
        table.insert(self.player.deck, Deck.createInstance(id))
    end

    self.states.menu = Menu.new(self)
    self.states.settings = Settings.new(self)
    self.states.relic_pick = RelicPick.new(self)
    self.states.map = Map.new(self)
    self.states.battle = BattleView.new(self)
    self.states.reward = Reward.new(self)
    self.states.elite_reward = EliteReward.new(self)
    self.states.shop = Shop.new(self)
    self.states.rest = Rest.new(self)
    self.states.victory = Victory.new(self)
    self.states.game_over = GameOver.new(self)
    
    self:changeState('menu')
end

function Game:changeState(name, ...)
    local args = {...}
    SceneTransition.switch(function()
        if self.state and self.states[self.state].exit then
            self.states[self.state]:exit()
        end
        self.state = name
        if self.states[name].enter then
            self.states[name]:enter(unpack(args))
        end
    end, 0.45)
end

function Game:toggleFullscreen()
    self.settings.fullscreen = not self.settings.fullscreen
    Settings.apply(self.settings, push)
    Settings.save(self.settings)
    if self.states.settings and self.states.settings.syncButtons then
        self.states.settings:syncButtons()
    end
end

function Game:setStartingRelic(relicId)
    self.startingRelics = {relicId}
end

function Game:startNewRun()
    local data = DataLoader.get()
    -- New RNG seed for new run
    self.rng = RNG.new(os.time())
    self.runSeed = self.rng.seed
    
    -- Reset player state
    self.player.hp = 70
    self.player.maxHp = 70
    self.player.coins = 0
    self.player.deck = {}
    for _, id in ipairs(data.config.startingDeck) do
        table.insert(self.player.deck, Deck.createInstance(id))
    end
    self.startingRelics = {}
    
    -- Recreate map state for fresh map generation
    self.states.map = Map.new(self)
end

function Game:startBattle(nodeType)
    self.pendingBattleType = nodeType
    self:changeState('battle')
end

function Game:update(dt)
    TableBG.update(dt)
    SceneTransition.update(dt)
    -- Convert mouse position to virtual coordinates
    local rawX, rawY = love.mouse.getPosition()
    local gx, gy = push:toGame(rawX, rawY)
    self.mouseX = gx or -9999
    self.mouseY = gy or -9999
    
    local currentState = self.states[self.state]
    if currentState and currentState.update then
        currentState:update(dt)
    end
end

function Game:draw()
    local currentState = self.states[self.state]
    if currentState and currentState.draw then
        currentState:draw()
    end
    SceneTransition.draw(1920, 1080)
end

function Game:mousepressed(x, y, button)
    local currentState = self.states[self.state]
    if currentState and currentState.mousepressed then
        currentState:mousepressed(x, y, button)
    end
end

function Game:keypressed(key)
    local currentState = self.states[self.state]
    if currentState and currentState.keypressed then
        currentState:keypressed(key)
    end
end

local game = Game.new()

function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    local settings = Settings.load()
    game.settings = settings
    if settings.fullscreen then
        love.window.setMode(settings.width, settings.height, {
            fullscreen = true,
            fullscreentype = "desktop",
            resizable = false,
            highdpi = true,
            vsync = 1
        })
        local curW, curH = love.graphics.getDimensions()
        push:setupScreen(VIRTUAL_W, VIRTUAL_H, curW, curH, {
            fullscreen = true,
            fullscreentype = "desktop",
            resizable = false,
            highdpi = true,
            pixelperfect = false
        })
    else
        love.window.setMode(settings.width, settings.height, {
            fullscreen = false,
            resizable = false,
            highdpi = true,
            vsync = 1
        })
        push:setupScreen(VIRTUAL_W, VIRTUAL_H, settings.width, settings.height, {
            fullscreen = false,
            resizable = false,
            highdpi = true,
            pixelperfect = false
        })
    end
    push:setBorderColor(Theme.colors.bg_dark)
    TableBG.init()
    SceneTransition.init()
    CRT.init()
    CRT.enabled = (game.settings and game.settings.crt ~= false) or CRT.enabled
    push:setShader("_render", CRT.getShader())
    game:load()
end

function love.update(dt)
    game:update(dt)
    CRT.update(dt)
end

function love.draw()
    push:start()
    push:setShader("_render", CRT.getShader())
    game:draw()
    push:finish()
end

function love.resize(w, h)
    push:resize(w, h)
end

function love.mousepressed(x, y, button)
    local gx, gy = push:toGame(x, y)
    if gx and gy then
        game:mousepressed(gx, gy, button)
    end
end

function love.mousemoved(x, y, dx, dy)
    local gx, gy = push:toGame(x, y)
    if gx and gy then
        if game.states[game.state] and game.states[game.state].mousemoved then
            game.states[game.state]:mousemoved(gx, gy, dx, dy)
        end
    end
end

function love.mousereleased(x, y, button)
    local gx, gy = push:toGame(x, y)
    if game.states[game.state] and game.states[game.state].mousereleased then
        game.states[game.state]:mousereleased(gx or -9999, gy or -9999, button)
    end
end

function love.wheelmoved(x, y)
    if game.states[game.state] and game.states[game.state].wheelmoved then
        game.states[game.state]:wheelmoved(x, y)
    end
end

-- Debug mode state
local debugMode = false
local debugScenes = {
    ['1'] = 'menu',
    ['2'] = 'relic_pick',
    ['3'] = 'map',
    ['4'] = 'battle',
    ['5'] = 'reward',
    ['6'] = 'elite_reward',
    ['7'] = 'shop',
    ['8'] = 'rest',
    ['9'] = 'victory',
    ['0'] = 'game_over',
}

function love.keypressed(key)
    if key == 'f11' then
        game:toggleFullscreen()
        return
    end
    if key == 'f3' then
        local filename = "screenshot_" .. os.date("%Y%m%d_%H%M%S") .. ".png"
        love.graphics.captureScreenshot(filename)
        print("Screenshot saved: " .. filename)
        return
    end
    -- Debug mode toggle: F1
    if key == 'f1' then
        debugMode = not debugMode
        print("Debug mode: " .. (debugMode and "ON" or "OFF"))
        return
    end
    -- Scene switching in debug mode: 1-9,0
    if debugMode and debugScenes[key] then
        local target = debugScenes[key]
        print("Switching to: " .. target)
        game:changeState(target)
        return
    end
    game:keypressed(key)
end
