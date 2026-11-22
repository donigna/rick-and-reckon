-- tests/map_layout_test.lua: Unit tests for ui/map_layout.lua (pure Lua)
local MapLayout = require("ui.map_layout")

local function runTests(assert_eq, assert_true)
  local cfg = {
    virtualWidth = 1920,
    virtualHeight = 1080,
    headerHeight = 120,
    footerHeight = 150,
    laneGap = 240,
    floorGap = 160,
    nodeRadius = 24,
    bossNodeRadius = 40,
    marginTop = 80,
    marginBottom = 80
  }

  -- 1. Standard 5 lanes, 8 floors layout
  local layout = MapLayout.compute(cfg, 5, 8)

  -- Viewport height calculation
  local expectedViewportH = 1080 - 120 - 150 -- 810
  assert_eq("MapLayout viewportH", layout.viewportH, expectedViewportH)

  -- Lane X coordinates centering and symmetry
  assert_eq("MapLayout lane count", #layout.laneX, 5)
  local expectedStartX = (1920 - 4 * 240) / 2 -- (1920 - 960) / 2 = 480
  for i = 1, 5 do
    local expX = expectedStartX + (i - 1) * 240
    assert_eq("MapLayout lane " .. i .. " X", layout.laneX[i], expX)
  end
  -- Center lane (lane 3) must be exactly at virtual center (960)
  assert_eq("MapLayout center lane is centered", layout.laneX[3], 960)

  -- Floor Y coordinates
  -- Floor 8 (Boss) at top
  local bossY = 80 + 40 -- marginTop + bossNodeRadius = 120
  local floor1Y = bossY + 7 * 160 -- 120 + 1120 = 1240
  local contentH = floor1Y + 24 + 80 -- 1240 + 104 = 1344

  -- Content exceeds viewport (1344 > 810), so no shift
  assert_eq("MapLayout floor 8 Y", layout.floorY[8], bossY)
  assert_eq("MapLayout floor 1 Y", layout.floorY[1], floor1Y)
  assert_eq("MapLayout contentH", layout.contentH, contentH)
  assert_eq("MapLayout maxScroll", layout.maxScroll, contentH - expectedViewportH)
  assert_true("MapLayout maxScroll > 0 when content exceeds viewport", layout.maxScroll > 0)

  -- 2. Shift behavior when content fits inside viewport
  local smallCfg = {
    virtualWidth = 1920,
    virtualHeight = 2000,
    headerHeight = 100,
    footerHeight = 100,
    laneGap = 200,
    floorGap = 80,
    nodeRadius = 20,
    bossNodeRadius = 30,
    marginTop = 40,
    marginBottom = 40
  }
  -- Floor 3: bossY = 70, floor1Y = 70 + 2*80 = 230, contentH = 230 + 20 + 40 = 290
  -- viewportH = 2000 - 200 = 1800
  local smallLayout = MapLayout.compute(smallCfg, 3, 3)
  assert_eq("Small map viewportH", smallLayout.viewportH, 1800)
  assert_eq("Small map contentH clamped to viewportH", smallLayout.contentH, 1800)
  assert_eq("Small map maxScroll is 0", smallLayout.maxScroll, 0)
  -- Floors shifted down so floor 1 sits at bottom margin
  local expectedShift = 1800 - 290
  assert_eq("Floor 3 shifted", smallLayout.floorY[3], 70 + expectedShift)
  assert_eq("Floor 1 shifted", smallLayout.floorY[1], 230 + expectedShift)

  -- 3. Default parameters fallback
  local defLayout = MapLayout.compute(cfg)
  assert_eq("Default numLanes is 5", #defLayout.laneX, 5)
  assert_eq("Default numFloors is 8", #defLayout.floorY, 8)

  -- 4. Single lane and single floor edge case
  local singleLayout = MapLayout.compute(cfg, 1, 1)
  assert_eq("Single lane centered", singleLayout.laneX[1], 1920 / 2)
  assert_eq("Single floor count", #singleLayout.floorY, 1)
end

return { run = runTests }
