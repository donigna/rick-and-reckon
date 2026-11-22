local RNG = require("core.rng")
local DataLoader = require("core.data_loader")

local MapGen = {}

-- Node type constants
local NODE_TYPES = {
    FIGHT = "fight",
    ELITE = "elite",
    SHOP = "shop",
    REST = "rest",
    BOSS = "boss"
}

-- Constraint types that cannot be consecutive on a path
local CONSECUTIVE_BLOCKED = {
    [NODE_TYPES.ELITE] = true,
    [NODE_TYPES.SHOP] = true,
    [NODE_TYPES.REST] = true
}

-- Direction offsets for connections (same, left, right)
local LANE_OFFSETS = {0, -1, 1}

-- Internal generation function (single attempt)
local function generateOnce(rng, config)
    local gridWidth = config.gridWidth
    local gridHeight = config.gridHeight
    local nodeWeights = config.nodeWeights
    local constraints = config.constraints

    -- Grid: floor -> lane -> node data {type, id, connections}
    local grid = {}
    for f = 1, gridHeight do
        grid[f] = {}
    end

    -- Floor 1: 3 fight nodes at lanes 1, 3, 5 (spread for 3 paths)
    local startLanes = {1, 3, 5}
    for i, lane in ipairs(startLanes) do
        grid[1][lane] = {
            type = NODE_TYPES.FIGHT,
            id = string.format("f1_l%d", lane),
            floor = 1,
            lane = lane,
            connections = {}
        }
    end

    -- Helper: get valid target lanes from a source lane
    local function getTargetLanes(sourceLane)
        local targets = {}
        for _, offset in ipairs(LANE_OFFSETS) do
            local tl = sourceLane + offset
            if tl >= 1 and tl <= gridWidth then
                table.insert(targets, tl)
            end
        end
        return targets
    end

    -- Helper: check if adding connection would cause crossing
    local function wouldCross(connections, newFromLane, newToLane)
        for _, conn in ipairs(connections) do
            if conn.from < newFromLane and conn.to > newToLane then
                return true
            end
            if conn.from > newFromLane and conn.to < newToLane then
                return true
            end
        end
        return false
    end

    -- Helper: pick node type based on weights and constraints
    local function pickNodeType(floor, incomingTypes)
        local allowedTypes = {}
        local totalWeight = 0

        for typeName, weight in pairs(nodeWeights) do
            local allowed = true

            -- Elite min floor constraint
            if typeName == NODE_TYPES.ELITE and floor < constraints.eliteMinFloor then
                allowed = false
            end

            -- Floor 6 cannot be rest (floor 7 is all rest, would create consecutive rest)
            if typeName == NODE_TYPES.REST and floor == 6 then
                allowed = false
            end

            -- No consecutive blocked types on any incoming path
            if allowed and CONSECUTIVE_BLOCKED[typeName] then
                for _, incType in ipairs(incomingTypes) do
                    if incType == typeName then
                        allowed = false
                        break
                    end
                end
            end

            if allowed then
                table.insert(allowedTypes, {type = typeName, weight = weight})
                totalWeight = totalWeight + weight
            end
        end

        if #allowedTypes == 0 then
            return NODE_TYPES.FIGHT
        end

        local roll = rng:random(1, totalWeight)
        local accum = 0
        for _, opt in ipairs(allowedTypes) do
            accum = accum + opt.weight
            if roll <= accum then
                return opt.type
            end
        end
        return allowedTypes[1].type
    end

    -- Generate floors 2-6
    for floor = 2, 6 do
        local prevFloor = grid[floor - 1]
        local connections = {}

        -- Determine all connections from previous floor
        for lane, node in pairs(prevFloor) do
            local targetLanes = getTargetLanes(lane)
            local numConnections = rng:random(1, 2)
            rng:shuffle(targetLanes)

            local added = 0
            for _, tl in ipairs(targetLanes) do
                if added >= numConnections then break end
                if not wouldCross(connections, lane, tl) then
                    table.insert(connections, {from = lane, to = tl})
                    added = added + 1
                end
            end

            -- Ensure at least 1 connection
            if added == 0 then
                local tl = targetLanes[1]
                table.insert(connections, {from = lane, to = tl})
            end
        end

        -- Sort connections by from-lane for deterministic assignment
        table.sort(connections, function(a, b) return a.from < b.from end)

        -- Collect unique target lanes
        local targetLanesSet = {}
        for _, conn in ipairs(connections) do
            targetLanesSet[conn.to] = true
        end

        -- For each target lane, collect incoming node types
        local incomingTypesByLane = {}
        for _, conn in ipairs(connections) do
            local fromNode = prevFloor[conn.from]
            if fromNode then
                incomingTypesByLane[conn.to] = incomingTypesByLane[conn.to] or {}
                table.insert(incomingTypesByLane[conn.to], fromNode.type)
            end
        end

        -- Create nodes for this floor
        for lane in pairs(targetLanesSet) do
            local incomingTypes = incomingTypesByLane[lane] or {}
            local nodeType = pickNodeType(floor, incomingTypes)
            grid[floor][lane] = {
                type = nodeType,
                id = string.format("f%d_l%d", floor, lane),
                floor = floor,
                lane = lane,
                connections = {}
            }
        end

        -- Store connections in source nodes
        for _, conn in ipairs(connections) do
            local fromNode = prevFloor[conn.from]
            local toNode = grid[floor][conn.to]
            if fromNode and toNode then
                table.insert(fromNode.connections, toNode.id)
            end
        end
    end

    -- Floor 7: all Rest (only lanes 2,3,4 can connect to boss at lane 3)
    -- Connect from floor 6
    local prevFloor = grid[6]
    local connections = {}

    for lane, node in pairs(prevFloor) do
        local targetLanes = getTargetLanes(lane)
        -- Filter: only lanes 2,3,4 can connect to boss at lane 3
        local validTargets = {}
        for _, tl in ipairs(targetLanes) do
            if tl >= 2 and tl <= 4 then
                table.insert(validTargets, tl)
            end
        end
        if #validTargets == 0 then
            -- Fallback: use closest valid lane
            if lane < 2 then table.insert(validTargets, 2)
            elseif lane > 4 then table.insert(validTargets, 4)
            else table.insert(validTargets, 3) end
        end
        local numConnections = rng:random(1, 2)
        rng:shuffle(validTargets)

        local added = 0
        for _, tl in ipairs(validTargets) do
            if added >= numConnections then break end
            if not wouldCross(connections, lane, tl) then
                table.insert(connections, {from = lane, to = tl})
                added = added + 1
            end
        end
        if added == 0 then
            table.insert(connections, {from = lane, to = validTargets[1]})
        end
    end

    table.sort(connections, function(a, b) return a.from < b.from end)

    local targetLanesSet = {}
    for _, conn in ipairs(connections) do
        targetLanesSet[conn.to] = true
    end

    for lane in pairs(targetLanesSet) do
        grid[7][lane] = {
            type = NODE_TYPES.REST,
            id = string.format("f7_l%d", lane),
            floor = 7,
            lane = lane,
            connections = {}
        }
    end

    for _, conn in ipairs(connections) do
        local fromNode = prevFloor[conn.from]
        local toNode = grid[7][conn.to]
        if fromNode and toNode then
            table.insert(fromNode.connections, toNode.id)
        end
    end

    -- Floor 8: single Boss at lane 3 (center)
    grid[8][3] = {
        type = NODE_TYPES.BOSS,
        id = "f8_l3",
        floor = 8,
        lane = 3,
        connections = {}
    }

    -- Connect floor 7 nodes (lanes 2,3,4) to boss
    for lane = 2, 4 do
        if grid[7][lane] then
            table.insert(grid[7][lane].connections, "f8_l3")
        end
    end

    return grid
end

function MapGen.generate(seed)
    local config = DataLoader.get().config.mapGen
    local constraints = config.constraints
    local grid = nil
    local verified = false
    local maxRetries = 100
    
    for attempt = 0, maxRetries do
        local trySeed = seed + attempt
        local rng = RNG.new(trySeed)
        grid = generateOnce(rng, config)
        verified = MapGen.verify(grid, constraints)
        if verified then
            break
        end
    end
    
    if not verified then
        print("WARNING: Map generation failed verification after " .. maxRetries .. " retries, using last attempt")
    end

    -- Flatten grid to node list with adjacency
    local gridHeight = config.gridHeight
    local nodes = {}
    local nodeById = {}
    for floor = 1, gridHeight do
        for lane, node in pairs(grid[floor]) do
            nodes[node.id] = node
            nodeById[node.id] = node
        end
    end

    -- Add enemy info for fight/elite/boss nodes
    for _, node in pairs(nodes) do
        if node.type == NODE_TYPES.FIGHT then
            node.enemyPool = "normal"
        elseif node.type == NODE_TYPES.ELITE then
            node.enemyPool = "elite"
        elseif node.type == NODE_TYPES.BOSS then
            node.enemyPool = "boss"
        end
    end

    return {
        nodes = nodes,
        nodeById = nodeById,
        startNodes = {grid[1][1].id, grid[1][3].id, grid[1][5].id},
        bossNode = "f8_l3",
        seed = seed
    }
end

function MapGen.verify(grid, constraints)
    local gridHeight = 8
    local gridWidth = 5

    -- Build nodeById map for lookup
    local nodeById = {}
    for f = 1, gridHeight do
        for _, node in pairs(grid[f]) do
            nodeById[node.id] = node
        end
    end

    -- Check: each path from start to boss has >= minFightsPerPath fights
    -- Check: at least 1 reachable shop, 1 reachable rest
    -- Check: no consecutive blocked types on any path

    local startNodes = {grid[1][1], grid[1][3], grid[1][5]}
    local reachableShop = false
    local reachableRest = false

    local function dfs(node, fightCount, prevType)
        if node.type == NODE_TYPES.FIGHT then
            fightCount = fightCount + 1
        elseif node.type == NODE_TYPES.SHOP then
            reachableShop = true
        elseif node.type == NODE_TYPES.REST then
            reachableRest = true
        end

        -- Check consecutive blocked
        if CONSECUTIVE_BLOCKED[node.type] and prevType == node.type then
            return false
        end

        if node.type == NODE_TYPES.BOSS then
            return fightCount >= constraints.minFightsPerPath
        end

        for _, connId in ipairs(node.connections) do
            local nextNode = nodeById[connId]
            if nextNode and not dfs(nextNode, fightCount, node.type) then
                return false
            end
        end
        return true
    end

    for _, startNode in ipairs(startNodes) do
        if startNode and not dfs(startNode, 0, nil) then
            return false
        end
    end

    if not reachableShop or not reachableRest then
        return false
    end

    return true
end

function MapGen.getNode(map, nodeId)
    return map.nodeById[nodeId]
end

function MapGen.getNextNodes(map, nodeId)
    local node = map.nodeById[nodeId]
    if not node then return {} end
    local nextNodes = {}
    for _, connId in ipairs(node.connections) do
        local n = map.nodeById[connId]
        if n then table.insert(nextNodes, n) end
    end
    return nextNodes
end

return MapGen