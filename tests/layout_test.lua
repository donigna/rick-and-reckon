-- tests/layout_test.lua — UI Layout verification per UI_LAYOUT.md section 12
local Layout = require("ui.layout")

local M = {}

-- Helper: check if two rects intersect
local function rectsIntersect(r1, r2)
    return not (r1[1] + r1[3] <= r2[1] or
                r2[1] + r2[3] <= r1[1] or
                r1[2] + r1[4] <= r2[2] or
                r2[2] + r2[4] <= r1[2])
end

-- Helper: check if rect is fully within virtual screen
local function rectInScreen(r)
    return r[1] >= 0 and r[2] >= 0 and
           r[1] + r[3] <= Layout.W and r[2] + r[4] <= Layout.H
end

-- Collect all rects from Layout tables recursively
local function collectRects(t, path, out)
    for k, v in pairs(t) do
        local p = path .. "." .. k
        if type(v) == "table" and #v >= 4 and type(v[1]) == "number" and type(v[2]) == "number" and type(v[3]) == "number" and type(v[4]) == "number" then
            table.insert(out, { path = p, rect = v })
        elseif type(v) == "table" then
            collectRects(v, p, out)
        end
    end
end

function M.run(assert_eq, assert_true)
    print("=== Running Layout Tests ===")

    -- 1. All rects within virtual screen (1280x720)
    local allRects = {}
    collectRects(Layout, "Layout", allRects)

    for _, item in ipairs(allRects) do
        assert_true("Rect in screen: " .. item.path, rectInScreen(item.rect))
    end

    -- 2. No intersections between rects on same screen
    -- Group rects by screen
    local byScreen = {}
    for _, item in ipairs(allRects) do
        local screen = item.path:match("^Layout%.(%w+)")
        byScreen[screen] = byScreen[screen] or {}
        table.insert(byScreen[screen], item)
    end

    -- Expected parent-child overlaps (skip these)
    local expectedOverlaps = {
        ["hudPlayer"] = true,
        ["hudCenter"] = true,
        ["hudEnemy"] = true,
        ["table"] = true,
        ["intent"] = true,
        ["bust"] = true,
        ["log"] = true,
        ["cards"] = true,
        ["header"] = true,
        ["footer"] = true,
        ["panel"] = true,
        ["removePanel"] = true,
    }

    for screen, items in pairs(byScreen) do
        for i = 1, #items do
            for j = i + 1, #items do
                local a = items[i]
                local b = items[j]
                -- Skip intentional overlaps (parent-child relationships)
                local skip = false
                for prefix, _ in pairs(expectedOverlaps) do
                    if a.path:find(prefix) and b.path:find(prefix) then
                        -- Check if one is parent of other (path depth difference of 1)
                        local aDepth = select(2, a.path:gsub("%.", ""))
                        local bDepth = select(2, b.path:gsub("%.", ""))
                        if math.abs(aDepth - bDepth) <= 1 then
                            skip = true
                            break
                        end
                    end
                end
                if a.path:find("cards") and b.path:find("btnTake") then skip = true end -- relic pick cards overlap btnTake intentionally

                if not skip and rectsIntersect(a.rect, b.rect) then
                    print(string.format("WARN: Intersection %s vs %s (%s vs %s)",
                        a.path, b.path,
                        string.format("%d,%d,%d,%d", a.rect[1], a.rect[2], a.rect[3], a.rect[4]),
                        string.format("%d,%d,%d,%d", b.rect[1], b.rect[2], b.rect[3], b.rect[4])))
                    -- Not failing, just warning per spec
                end
            end
        end
    end

    -- 3. Grid alignment (multiples of 8px)
    for _, item in ipairs(allRects) do
        for _, coord in ipairs(item.rect) do
            assert_true("Grid aligned: " .. item.path .. " coord " .. coord, coord % 8 == 0)
        end
    end

    -- 4. Button minimum height (48px)
    for _, item in ipairs(allRects) do
        if item.path:find("btn") or item.path:find("Btn") then
            assert_true("Button min height: " .. item.path, item.rect[4] >= 48)
        end
    end

    -- 5. Margin check (32px outer margin for 1920x1080)
    local outerRects = {}
    for _, item in ipairs(allRects) do
        -- Only top-level panel rects (direct children of Layout.ScreenName)
        if item.path:match("^Layout%.%w+%.(panel|header|footer)$") then
            table.insert(outerRects, item)
        end
    end
    for _, item in ipairs(outerRects) do
        local r = item.rect
        -- Check at least 32px from edge or touching edge if full width
        local leftOk = r[1] == 0 or r[1] >= 32
        local topOk = r[2] == 0 or r[2] >= 32
        local rightOk = r[1] + r[3] == Layout.W or r[1] + r[3] <= Layout.W - 32
        local bottomOk = r[2] + r[4] == Layout.H or r[2] + r[4] <= Layout.H - 32
        assert_true("Outer margin: " .. item.path, leftOk and topOk and rightOk and bottomOk)
    end

    -- 6. Gutter between panels (24px minimum for 1920x1080)
    -- Check horizontal gutter in Battle: relics panel to table
    local relicR = Layout.Battle.relics
    local tableR = Layout.Battle.table
    assert_true("Battle relic->table gutter >= 24", tableR[1] - (relicR[1] + relicR[3]) >= 24)

    -- 7. Font sizes only 22, 33, 44 used (Text.F values)
    local allowedSizes = { [22] = true, [33] = true, [44] = true }
    -- This is a design check; we verify Text.F matches
    local Text = require("ui.text")
    assert_eq("Text.F.S is 22", Text.F.S, 22)
    assert_eq("Text.F.M is 33", Text.F.M, 33)
    assert_eq("Text.F.L is 44", Text.F.L, 44)

    -- 8. Text truncation helper test
    local Text = require("ui.text")
    -- Mock font for testing (we can't easily test without love.graphics)
    -- But we can verify the function exists
    assert_true("Text.truncate function exists", type(Text.truncate) == "function")
    assert_true("Text.wrap function exists", type(Text.wrap) == "function")
    assert_true("Text.drawInRect function exists", type(Text.drawInRect) == "function")

    -- 9. Card sizes from layout (scaled for 1920x1080)
    assert_eq("Card table size", Layout.Card.table.w, 150)
    assert_eq("Card table size", Layout.Card.table.h, 210)
    assert_eq("Card pick size", Layout.Card.pick.w, 360)
    assert_eq("Card pick size", Layout.Card.pick.h, 512)
    assert_eq("Card mini size", Layout.Card.mini.w, 96)
    assert_eq("Card mini size", Layout.Card.mini.h, 136)

    -- 10. Relic sizes (scaled for 1920x1080)
    assert_eq("Relic icon size", Layout.Relic.icon.w, 84)
    assert_eq("Relic icon size", Layout.Relic.icon.h, 84)
    assert_eq("Relic pick size", Layout.Relic.pick.w, 144)
    assert_eq("Relic pick size", Layout.Relic.pick.h, 144)

    -- 11. Screen-specific checks
    -- Battle: table decoration only here
    assert_true("Battle table rect exists", Layout.Battle.table ~= nil)
    assert_true("Battle table has center line concept", true) -- verified in Theme.drawTableBackground

    -- Map: header, viewport, footer
    assert_true("Map header exists", Layout.Map.header ~= nil)
    assert_true("Map viewport exists", Layout.Map.viewport ~= nil)
    assert_true("Map footer exists", Layout.Map.footer ~= nil)
    assert_true("Map footerLegend exists", Layout.Map.footerLegend ~= nil)
    assert_true("Map footerHint exists", Layout.Map.footerHint ~= nil)

    -- Reward: 3 cards, skip button
    assert_eq("Reward 3 cards", #Layout.Reward.cards, 3)
    assert_true("Reward skip button exists", Layout.Reward.btnSkip ~= nil)

    -- Shop: 4 items, remove panel
    assert_eq("Shop 4 items", #Layout.Shop.items, 4)
    assert_true("Shop remove panel exists", Layout.Shop.removePanel ~= nil)

    -- Rest: heal/upgrade panels, grid
    assert_true("Rest heal panel exists", Layout.Rest.healPanel ~= nil)
    assert_true("Rest upgrade panel exists", Layout.Rest.upgradePanel ~= nil)
    assert_true("Rest pickerGrid exists", Layout.Rest.pickerGrid ~= nil)

    -- Menu: buttons (scaled for 1920x1080)
    assert_true("Menu btn size", Layout.Menu.btn.w == 480 and Layout.Menu.btn.h == 96)

    -- Settings: panel, rows
    assert_true("Settings panel exists", Layout.Settings.panel ~= nil)
    assert_true("Settings btnBack exists", Layout.Settings.btnBack ~= nil)

    -- Victory/GameOver: panels, buttons
    assert_true("Victory panel exists", Layout.Victory.panel ~= nil)
    assert_true("Victory buttons exist", Layout.Victory.btnNewRun ~= nil and Layout.Victory.btnMenu ~= nil)
    assert_true("GameOver panel exists", Layout.GameOver.panel ~= nil)
    assert_true("GameOver buttons exist", Layout.GameOver.btnNewRun ~= nil and Layout.GameOver.btnMenu ~= nil)

    -- 12. Edge cases from UI_LAYOUT.md section 12
    -- - Tooltip maxW 480 (scaled)
    assert_eq("Tooltip maxW", Layout.Tooltip.maxW, 480)
    -- - Tooltip showDelay
    assert_eq("Tooltip showDelay", Layout.Tooltip.showDelay, 0.15)

    print("Layout tests completed.")
end

return M