local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')
local RNG = require('core.rng')

local RelicPick = {}
RelicPick.__index = RelicPick

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local Layout = require('ui.layout')
local Text = require('ui.text')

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
            table.insert(self.relics, { id = id, def = def })
        end
    end

    self:createButtons()
    self.selectedIndex = nil
end

function RelicPick:createButtons()
    self.buttons = {}
    local L = Layout.RelicPick

    for i, cardR in ipairs(L.cards) do
        self.buttons[i] = Button.new('', cardR[1], cardR[2], cardR[3], cardR[4], function()
            self.selectedIndex = i
        end)
    end

    local cx = Layout.W / 2
    self.buttons.confirm = Button.new('CONFIRM', cx - 180, 620, 360, 64, function()
        if self.selectedIndex then
            local chosen = self.relics[self.selectedIndex].id
            self.game:setStartingRelic(chosen)
            self.game:changeState('map')
        end
    end)
    self.buttons.confirm.theme = {
        bg = Theme.colors.green_dark,
        bgHover = Theme.colors.green,
        bgPressed = Theme.colors.green_light,
        border = Theme.colors.green,
        borderHover = Theme.colors.green_light,
        text = Theme.colors.text_white
    }
    self.buttons.confirm.enabled = false
end

function RelicPick:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY
    local anyHovered = false

    if mx and my then
        for i, btn in ipairs(self.buttons) do
            btn:update(mx, my)
            if btn.hovered then
                anyHovered = true
                local relic = self.relics[i]
                if relic then
                    self.tooltip:set(relic.def.description or 'No description', mx + 16, my)
                end
            end
        end
        self.buttons.confirm:update(mx, my)
    end
    self.buttons.confirm.enabled = self.selectedIndex ~= nil

    if not anyHovered then
        self.tooltip:hide()
    end
end

function RelicPick:mousepressed(x, y, button)
    if button == 1 then
        for i, btn in ipairs(self.buttons) do
            if btn:click(x, y) then
                self.selectedIndex = i
            end
        end
        self.buttons.confirm:click(x, y)
    end
end

function RelicPick:draw()
    TableBG.draw()

    local L = Layout.RelicPick

    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, 0, L.titleY, Layout.W, 'center')

    for i, relic in ipairs(self.relics) do
        local btn = self.buttons[i]
        local x, y, w, h = btn.x, btn.y, btn.w, btn.h
        local def = relic.def

        -- Panel background
        if self.selectedIndex == i then
            Theme.drawPanel(x, y, w, h, 15, 'bg_panel', 'gold')
        elseif btn.hovered then
            Theme.drawPanel(x, y, w, h, 15, 'bg_panel_light', 'border_gold')
        else
            Theme.drawPanel(x, y, w, h, 15, 'bg_panel', 'border_light')
        end

        -- Relic icon
        Theme.drawRelicIcon(def.id, x + w / 2, y + L.iconOffset.y, L.iconOffset.y * 1.5)

        -- Relic name
        Theme.setFont(Text.F.M, 'bold')
        if self.selectedIndex == i then
            Theme.setColor('text_gold')
        else
            Theme.setColor('text_white')
        end
        Text.drawInRect(def.name, { x, y + L.nameOffset.y, w, 40 }, Text.F.M, 'center')

        -- Relic description
        Theme.setFont(Text.F.S)
        Theme.setColor('text_muted')
        Text.drawInRect(def.description or '', { x + L.descOffset.x, y + L.descOffset.y, w - 2 * L.descOffset.x, h - L.descOffset.y - 20 }, Text.F.S, 'center', nil, L.maxDescLines)

        -- Selected indicator
        if self.selectedIndex == i then
            Theme.setFont(Text.F.S, 'bold')
            Theme.setColor('gold')
            love.graphics.printf('SELECTED', x, y + h - 50, w, 'center')
        end
    end

    self.buttons.confirm:draw()
    self.tooltip:draw()

    Theme.setFont(Text.F.S)
end

return RelicPick