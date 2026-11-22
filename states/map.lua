local DataLoader = require('core.data_loader')
local MapGen = require('core.map_gen')
local RNG = require('core.rng')
local flux = require('lib.flux')

local Map = {}
Map.__index = Map

local Button = require('ui.button')
local Tooltip = require('ui.tooltip')
local Theme = require('ui.theme')
local TableBG = require('shaders.table_bg')
local MapLayout = require('ui.map_layout')
local Layout = require('ui.layout')
local Text = require('ui.text')

-- ===== MAP UI CONSTANTS (from config) =====
local function getMapConfig()
    local data = DataLoader.get()
    return data.config.ui.map
end

local function getConstants()
    local cfg = getMapConfig()
    local VIRTUAL_W = cfg.virtualWidth
    local VIRTUAL_H = cfg.virtualHeight
    local HEADER_H = cfg.headerHeight
    local FOOTER_H = cfg.footerHeight
    local MARGIN_TOP = cfg.marginTop
    local MARGIN_BOTTOM = cfg.marginBottom
    local LANE_GAP = cfg.laneGap
    local FLOOR_GAP = cfg.floorGap
    local NODE_R = cfg.nodeRadius
    local BOSS_R = cfg.bossNodeRadius
    local NUM_LANES = 5
    local NUM_FLOORS = 8

    local layout = MapLayout.compute(cfg, NUM_LANES, NUM_FLOORS)

    return {
        VIRTUAL_W = VIRTUAL_W,
        VIRTUAL_H = VIRTUAL_H,
        HEADER_H = HEADER_H,
        FOOTER_H = FOOTER_H,
        MARGIN_TOP = MARGIN_TOP,
        MARGIN_BOTTOM = MARGIN_BOTTOM,
        LANE_GAP = LANE_GAP,
        FLOOR_GAP = FLOOR_GAP,
        NODE_R = NODE_R,
        BOSS_R = BOSS_R,
        NUM_LANES = NUM_LANES,
        NUM_FLOORS = NUM_FLOORS,
        LANE_X = layout.laneX,
        FLOOR_Y = layout.floorY,
        VIEWPORT_H = layout.viewportH,
        minScroll = 0,
        maxScroll = layout.maxScroll,
        SCROLL_SPEED = cfg.scrollSpeed,
        WHEEL_SPEED = cfg.wheelScrollSpeed,
        DRAG_THRESHOLD = cfg.dragThreshold,
        AUTO_CENTER_DUR = cfg.autoCenterDuration,
    }
end

local C = getConstants()

function Map.new(game)
    local self = setmetatable({}, Map)
    self.game = game
    self.tooltip = Tooltip.new()
    self.currentFloor = 1
    self.chosenPath = {}     -- list of nodeIds
    self.mapData = nil
    self.availableNodes = {} -- nodeIds that can be chosen next
    self.hoveredNodeId = nil
    self.pendingClickNodeId = nil

    -- Scroll state
    self.scrollY = 0
    self.targetScrollY = 0
    self.isDragging = false
    self.dragStartY = 0
    self.dragStartScroll = 0
    self.dragStartX = 0
    self.dragStartMouseY = 0

    -- Animation
    self.animating = false

    self:generateMap()
    return self
end

function Map:generateMap()
    local seed = self.game.runSeed or os.time()
    self.mapData = MapGen.generate(seed)
    self.currentFloor = 1
    self.chosenPath = {}
    self:updateAvailableNodes()
    self:updateConstants()
    self:centerOnFloor(1, true) -- instant on first generate
end

function Map:updateConstants()
    C = getConstants()
end

function Map:enter()
    self:updateConstants()
    self:updateAvailableNodes()
    self:updateCurrentFloorFromPath()
    self:centerOnFloor(self.currentFloor, false) -- animated
end

function Map:updateCurrentFloorFromPath()
    if #self.chosenPath == 0 then
        self.currentFloor = 1
    else
        local lastNode = self.mapData.nodeById[self.chosenPath[#self.chosenPath]]
        self.currentFloor = lastNode.floor + 1
    end
end

function Map:updateAvailableNodes()
    self.availableNodes = {}
    if #self.chosenPath == 0 then
        -- At start, all 3 start nodes are available
        for _, nodeId in ipairs(self.mapData.startNodes) do
            self.availableNodes[nodeId] = true
        end
    else
        -- Available nodes are connections from the last chosen node
        local lastNodeId = self.chosenPath[#self.chosenPath]
        if lastNodeId then
            local lastNode = self.mapData.nodeById[lastNodeId]
            for _, connId in ipairs(lastNode.connections) do
                self.availableNodes[connId] = true
            end
        end
    end
end

function Map:centerOnFloor(floor, instant)
    local nodeY = C.FLOOR_Y[floor]
    if not nodeY then return end
    local target = nodeY - C.VIEWPORT_H / 2
    target = math.max(C.minScroll, math.min(C.maxScroll, target))
    self.targetScrollY = target
    if instant then
        self.scrollY = target
    else
        self.animating = true
        flux.to(self, C.AUTO_CENTER_DUR, { scrollY = target }):ease('quadout'):oncomplete(function()
            self.animating = false
        end)
    end
end

function Map:clampScroll(y)
    return math.max(C.minScroll, math.min(C.maxScroll, y))
end

function Map:chooseNode(nodeId)
    if not self.availableNodes[nodeId] then return end

    table.insert(self.chosenPath, nodeId)
    local node = self.mapData.nodeById[nodeId]
    self.currentFloor = node.floor + 1

    if node.type == "fight" then
        self.game:startBattle("fight")
    elseif node.type == "elite" then
        self.game:startBattle("elite")
    elseif node.type == "shop" then
        self.game:changeState("shop")
    elseif node.type == "rest" then
        self.game:changeState("rest")
    elseif node.type == "boss" then
        self.game:startBattle("boss")
    end
end

-- Convert screen coordinates to map coordinates (accounting for scroll)
-- Input coordinates are already in virtual space (converted by main.lua)
function Map:screenToMap(mx, my)
    if not mx or not my then return nil, nil end
    if my < C.HEADER_H or my > C.VIRTUAL_H - C.FOOTER_H then return nil, nil end
    return mx, my - C.HEADER_H + self.scrollY
end

function Map:update(dt)
    flux.update(dt)

    local mx, my = self.game.mouseX, self.game.mouseY
    self.hoveredNodeId = nil

    -- Convert mouse to map coordinates
    local mapX, mapY = self:screenToMap(mx, my)
    if mapX and mapY then
        -- Check hover on all nodes (for tooltip)
        for _, node in pairs(self.mapData.nodes) do
            local nx = C.LANE_X[node.lane]
            local ny = C.FLOOR_Y[node.floor]
            local r = (node.type == "boss") and C.BOSS_R or C.NODE_R
            local dx = mapX - nx
            local dy = mapY - ny
            if dx * dx + dy * dy <= r * r then
                self.hoveredNodeId = node.id
                self.tooltip:set(self:getNodeTooltip(node), mx + 16, my)
                break
            end
        end
    end

    if not self.hoveredNodeId then
        self.tooltip:hide()
    end

    -- Keyboard scroll
    if love.keyboard.isDown('up') then
        self.targetScrollY = self:clampScroll(self.targetScrollY - C.SCROLL_SPEED * dt)
        self.scrollY = self.targetScrollY -- immediate for keyboard
    elseif love.keyboard.isDown('down') then
        self.targetScrollY = self:clampScroll(self.targetScrollY + C.SCROLL_SPEED * dt)
        self.scrollY = self.targetScrollY
    end
end

function Map:wheelmoved(x, y)
    -- y > 0 = scroll up (toward boss)
    self.targetScrollY = self:clampScroll(self.targetScrollY - y * C.WHEEL_SPEED)
end

function Map:mousepressed(x, y, button)
    if button == 1 then
        -- Start potential drag
        self.isDragging = true
        self.dragStartX = x
        self.dragStartMouseY = y
        self.dragStartScroll = self.scrollY
    end

    -- Click on node (only if not dragging beyond threshold)
    -- We check drag threshold in mousereleased
    local mapX, mapY = self:screenToMap(x, y)
    if mapX and mapY then
        for nodeId, _ in pairs(self.availableNodes) do
            local node = self.mapData.nodeById[nodeId]
            local nx = C.LANE_X[node.lane]
            local ny = C.FLOOR_Y[node.floor]
            local r = (node.type == "boss") and C.BOSS_R or C.NODE_R
            local dx = mapX - nx
            local dy = mapY - ny
            if dx * dx + dy * dy <= r * r then
                self.pendingClickNodeId = nodeId
                return
            end
        end
    end
end

function Map:mousemoved(x, y, dx, dy)
    if self.isDragging then
        local dragDist = math.abs(y - self.dragStartMouseY)
        if dragDist > C.DRAG_THRESHOLD then
            -- Dragging: update scroll
            self.targetScrollY = self:clampScroll(self.dragStartScroll - (y - self.dragStartMouseY))
            self.scrollY = self.targetScrollY -- immediate drag response
            self.pendingClickNodeId = nil     -- cancel click if dragging
        end
    end
end

function Map:mousereleased(x, y, button)
    if button == 1 then
        -- If we had a pending click and didn't drag beyond threshold, execute it
        if self.pendingClickNodeId and self.availableNodes[self.pendingClickNodeId] then
            self:chooseNode(self.pendingClickNodeId)
        end
        self.pendingClickNodeId = nil
        self.isDragging = false
    end
end

function Map:getNodeTooltip(node)
    local labels = {
        fight = "FIGHT - Battle an enemy. Win for coins + card reward.",
        elite = "ELITE - Tough enemy (~1.5x HP, special mechanic). Win for 30-45 coins + choose 1 of 3 MVP relics.",
        shop = "SHOP - Buy cards, relics, or remove a card from deck.",
        rest = "REST - Heal 30% Max HP or upgrade a card (+6 Chips, max 1/card).",
        boss = "BOSS - Defeat THE HOUSE to win the run."
    }
    return labels[node.type] or node.type:upper()
end

function Map:getNodeColors(node)
    local isChosen = false
    for _, id in ipairs(self.chosenPath) do
        if id == node.id then
            isChosen = true
            break
        end
    end
    local isAvailable = self.availableNodes[node.id]
    local isHovered = self.hoveredNodeId == node.id

    if isChosen then
        return Theme.colors.gold, Theme.colors.gold_light, Theme.colors.text_dark, true
    elseif isAvailable then
        if node.type == "fight" then
            return Theme.colors.red, Theme.colors.red_light, Theme.colors.text_white, true
        elseif node.type == "elite" then
            return Theme.colors.purple, { 0.9, 0.5, 1.0, 1 }, Theme.colors.text_white, true
        elseif node.type == "shop" then
            return Theme.colors.gold, Theme.colors.gold_light, Theme.colors.text_dark, true
        elseif node.type == "rest" then
            return Theme.colors.green, Theme.colors.green_light, Theme.colors.text_white, true
        elseif node.type == "boss" then
            return Theme.colors.purple, { 0.9, 0.5, 1.0, 1 }, Theme.colors.text_white, true
        end
    elseif isHovered then
        return Theme.colors.border_gold, Theme.colors.gold_light, Theme.colors.text_white, false
    else
        -- Unavailable/future nodes - dimmed
        if node.type == "fight" then
            return Theme.colors.border_dark, { 0.25, 0.15, 0.15, 0.4 }, Theme.colors.text_muted, false
        elseif node.type == "elite" then
            return Theme.colors.border_dark, { 0.2, 0.08, 0.2, 0.4 }, Theme.colors.text_muted, false
        elseif node.type == "shop" then
            return Theme.colors.border_dark, { 0.2, 0.18, 0.08, 0.4 }, Theme.colors.text_muted, false
        elseif node.type == "rest" then
            return Theme.colors.border_dark, { 0.15, 0.2, 0.15, 0.4 }, Theme.colors.text_muted, false
        elseif node.type == "boss" then
            return Theme.colors.border_dark, { 0.2, 0.08, 0.2, 0.4 }, Theme.colors.text_muted, false
        end
    end
    return Theme.colors.border_dark, Theme.colors.bg_panel, Theme.colors.text_muted, false
end

function Map:getNodeIcon(node)
    if node.type == "fight" then
        return "X"
    elseif node.type == "elite" then
        return "*"
    elseif node.type == "shop" then
        return "$"
    elseif node.type == "rest" then
        return "+"
    elseif node.type == "boss" then
        return "#"
    end
    return "?"
end

function Map:isConnectionChosen(fromId, toId)
    for i = 1, #self.chosenPath - 1 do
        if self.chosenPath[i] == fromId and self.chosenPath[i + 1] == toId then
            return true
        end
    end
    return false
end

function Map:draw()
    TableBG.draw()

    -- ===== DRAW HEADER (fixed, no scroll) =====
    local LH = Layout.Map.header
    love.graphics.setScissor(LH[1], LH[2], LH[3], LH[4])
    Theme.drawPanel(LH[1], LH[2], LH[3], LH[4], 0, 'bg_panel', 'border_dark')

    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('EXPEDITION', LH[1], LH[2] + 18, LH[3], 'center')

    Theme.setFont(Text.F.M)
    Theme.setColor('text_light')
    love.graphics.printf('Floor ' .. self.currentFloor .. ' / 8', LH[1], LH[2] + 68, LH[3], 'center')

    -- Path history
    local pathStr = 'Path: '
    for i, nodeId in ipairs(self.chosenPath) do
        local node = self.mapData.nodeById[nodeId]
        pathStr = pathStr .. self:getNodeIcon(node) .. ' '
        if i < #self.chosenPath then pathStr = pathStr .. '-> ' end
    end
    if #self.chosenPath == 0 then pathStr = 'Path: (start)' end
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    love.graphics.printf(pathStr, LH[1] + 40, LH[2] + 104, LH[3] - 80, 'center')

    love.graphics.setScissor()

    -- ===== DRAW MAP CONTENT (with scroll + clipping) =====
    local mapYStart = C.HEADER_H
    local mapHeight = C.VIRTUAL_H - C.HEADER_H - C.FOOTER_H
    love.graphics.setScissor(0, mapYStart, C.VIRTUAL_W, mapHeight)

    love.graphics.push()
    love.graphics.translate(0, C.HEADER_H - self.scrollY)

    -- Draw all connections first (behind nodes)
    love.graphics.setLineWidth(3)
    local lastChosenId = self.chosenPath[#self.chosenPath]
    for _, node in pairs(self.mapData.nodes) do
        local x1 = C.LANE_X[node.lane]
        local y1 = C.FLOOR_Y[node.floor]
        for _, connId in ipairs(node.connections) do
            local target = self.mapData.nodeById[connId]
            local x2 = C.LANE_X[target.lane]
            local y2 = C.FLOOR_Y[target.floor]

            local isChosenPath = self:isConnectionChosen(node.id, connId)
            local isFromLastChosen = (lastChosenId and node.id == lastChosenId)
            local isTargetAvailable = self.availableNodes[target.id] and not isChosenPath
            local isTargetChosen = false
            for _, id in ipairs(self.chosenPath) do
                if id == target.id then
                    isTargetChosen = true
                    break
                end
            end

            if isChosenPath then
                Theme.setColor('gold')
                love.graphics.setLineWidth(5)
            elseif isFromLastChosen and isTargetAvailable then
                Theme.setColor('green') -- accessible nodes (from last chosen)
                love.graphics.setLineWidth(3)
            elseif isFromLastChosen and isTargetChosen then
                Theme.setColor('green_light') -- completed nodes
                love.graphics.setLineWidth(3)
            else
                Theme.setColor('border_dark')
                love.graphics.setLineWidth(3)
            end
            love.graphics.line(x1, y1, x2, y2)
        end
    end
    love.graphics.setLineWidth(1)

    -- Draw all nodes
    for _, node in pairs(self.mapData.nodes) do
        local x = C.LANE_X[node.lane]
        local y = C.FLOOR_Y[node.floor]
        local isChosen = false
        for _, id in ipairs(self.chosenPath) do
            if id == node.id then
                isChosen = true
                break
            end
        end
        local isAvailable = self.availableNodes[node.id]
        local isHovered = self.hoveredNodeId == node.id
        local r = (node.type == "boss") and C.BOSS_R or C.NODE_R

        local borderCol, bgCol, textCol, isActive = self:getNodeColors(node)

        -- Node background circle
        Theme.setColor(bgCol)
        love.graphics.circle('fill', x, y, r)

        -- Node border
        Theme.setColor(borderCol)
        love.graphics.setLineWidth((isChosen or isAvailable) and 4 or 2)
        love.graphics.circle('line', x, y, r)
        love.graphics.setLineWidth(1)

        -- Node icon
        local iconSize = (node.type == "boss") and 36 or 24
        Theme.setFont(iconSize, 'bold')
        Theme.setColor(textCol)
        local icon = self:getNodeIcon(node)
        local fw = love.graphics.getFont():getWidth(icon)
        love.graphics.print(icon, x - fw / 2, y - iconSize / 2)

        -- Available indicator
        if isAvailable then
            Theme.setColor('gold')
            love.graphics.setLineWidth(2)
            love.graphics.circle('line', x, y, r + 8)
            love.graphics.setLineWidth(1)
        end

        -- Current position pulse
        if isChosen and #self.chosenPath > 0 and self.chosenPath[#self.chosenPath] == node.id then
            local pulse = 1 + 0.15 * math.sin(love.timer.getTime() * 4)
            Theme.setColor('gold')
            love.graphics.setLineWidth(3)
            love.graphics.circle('line', x, y, (r + 12) * pulse)
            love.graphics.setLineWidth(1)
        end
    end

    love.graphics.pop()
    love.graphics.setScissor()

    -- ===== DRAW FOOTER (fixed, no scroll) =====
    local LF = Layout.Map.footer
    local footerY = LF[2]
    love.graphics.setScissor(LF[1], footerY, LF[3], LF[4])

    Theme.drawPanel(LF[1], footerY, LF[3], LF[4], 0, 'bg_panel', 'border_light')

    -- Run info
    Theme.setFont(Text.F.M, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf('RUN STATUS', LF[1], footerY + 12, LF[3], 'center')

    Theme.setFont(Text.F.S)
    Theme.setColor('text_light')
    local relicName = (self.game.startingRelics[1] and DataLoader.get().relicsById[self.game.startingRelics[1]].name) or
        'None'
    love.graphics.printf('HP: ' .. self.game.player.hp .. '/' .. self.game.player.maxHp ..
        '   |   Gold: ' .. self.game.player.coins ..
        '   |   Relic: ' .. relicName, LF[1] + 40, footerY + 52, LF[3] - 80, 'center')

    -- Legend
    local LL = Layout.Map.footerLegend
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    local legend = 'Nodes: X=Fight  *=Elite  $=Shop  +=Rest  #=Boss   |   Gold=Chosen  Green=Available  Dim=Future'
    love.graphics.print(legend, LL[1], LL[2])

    -- Scroll hint
    local LHint = Layout.Map.footerHint
    Theme.setFont(Text.F.S)
    Theme.setColor('text_muted')
    local scrollPct = C.maxScroll > 0 and math.floor((self.scrollY / C.maxScroll) * 100) or 0
    local hint = 'Scroll: Wheel / Drag / Up Down'
    if C.maxScroll > 0 then
        hint = hint .. '  |  Position: ' .. scrollPct .. '%'
    else
        hint = hint .. '  |  Fit to screen'
    end
    love.graphics.printf(hint, LHint[1], LHint[2], LHint[3], 'right')

    love.graphics.setScissor()

    -- Tooltip on top of everything
    self.tooltip:draw()
    Theme.setFont(Text.F.S)
end

return Map