local DataLoader = require('core.data_loader')
local RelicManager = require('core.relic_manager')
local RNG = require('core.rng')

local RelicPick = {}
RelicPick.__index = RelicPick

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')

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
    local startX = 1920 / 2 - (3 * 300 + 2 * 48) / 2
    local y = 420
    local bw, bh = 300, 330

    for i, relic in ipairs(self.relics) do
        local x = startX + (i - 1) * (bw + 48)
        self.buttons[i] = Button.new('', x, y, bw, bh, function()
            self.selectedIndex = i
        end)
    end

    local cx = 1920 / 2
    self.buttons.confirm = Button.new('CONFIRM', cx - 180, 825, 360, 84, function()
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
            if i ~= 'confirm' then
                btn:update(mx, my)
                if btn.hovered then
                    anyHovered = true
                    local relic = self.relics[i]
                    -- if relic then
                    --     self.tooltip:set(relic.def.description or 'No description', mx, my)
                    -- end
                end
            end
        end
        self.buttons.confirm:update(mx, my)
    end
    self.buttons.confirm.enabled = self.selectedIndex ~= nil

    -- if not anyHovered then
    --     self.tooltip:hide()
    -- end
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
    TableBG.draw()

    Theme.setFont(54, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf(self.message, 0, 90, 1920, 'center')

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
        Theme.drawRelicIcon(def.id, x + w / 2, y + 75, 84)

        -- Relic name
        Theme.setFont(27, 'bold')
        if self.selectedIndex == i then
            Theme.setColor('text_gold')
        else
            Theme.setColor('text_white')
        end
        love.graphics.printf(def.name, x, y + 150, w, 'center')

        -- Relic description
        Theme.setFont(24)
        Theme.setColor('text_muted')
        love.graphics.printf(def.description or '', x + 24, y + 195, w - 48, 'center')

        -- Selected indicator
        if self.selectedIndex == i then
            -- Theme.setFont(21, 'bold')
            -- Theme.setColor('gold')
            -- love.graphics.printf('SELECTED', x, y + h - 60, w, 'center')
        end
    end

    self.buttons.confirm:draw()
    self.tooltip:draw()

    Theme.setFont(12)
end

return RelicPick
