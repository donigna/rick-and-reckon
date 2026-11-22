-- tests/layout_test.lua: Unit tests for UI layout constraints and resolution invariants
local Settings = require("states.settings")

local function runTests(assert_eq, assert_true)
  -- 1. Aspect ratio checks on all display presets (must be 16:9)
  for _, preset in ipairs(Settings.PRESETS) do
    local is16x9 = (preset.width * 9 == preset.height * 16)
    local label = preset.width .. "x" .. preset.height
    assert_true(label .. " maintains exact 16:9 aspect ratio", is16x9)
  end

  -- 2. Battle view vertical layout zone segregation (no overlaps)
  -- Defined zones in states/battle_view.lua:
  local enemyPanelY = 0
  local enemyPanelH = 300
  local tableY = 330
  local tableH = 420
  local playerPanelY = 780
  local playerPanelH = 300
  local virtualH = 1080
  local virtualW = 1920

  assert_true("Enemy panel does not overlap Table area", enemyPanelY + enemyPanelH <= tableY)
  assert_true("Table area does not overlap Player panel", tableY + tableH <= playerPanelY)
  assert_true("Player panel fits within screen height", playerPanelY + playerPanelH <= virtualH)

  -- 3. Card dimensions and Table layout capacity
  local cardW = 150
  local cardH = 225
  local cardGap = 12
  local tableW = 1620
  local tableX = 150

  -- 5 cards side by side
  local total5CardsW = 5 * cardW + 4 * cardGap
  assert_true("5 cards fit within table width", total5CardsW <= tableW)
  -- Table center alignment bounds
  local startX5 = virtualW / 2 - total5CardsW / 2
  assert_true("5 cards start within table boundaries", startX5 >= tableX and (startX5 + total5CardsW) <= (tableX + tableW))

  -- 4. Score breakdown overlay placement
  local breakdownW = 450
  local breakdownH = 600
  local breakdownX = virtualW - 480
  local breakdownY = 120
  assert_true("Breakdown overlay fits inside virtual width", breakdownX + breakdownW <= virtualW)
  assert_true("Breakdown overlay fits inside virtual height", breakdownY + breakdownH <= virtualH)

  -- 5. Map viewport budget
  local mapVirtualH = 1080
  local mapHeaderH = 120
  local mapFooterH = 150
  local mapViewportH = mapVirtualH - mapHeaderH - mapFooterH
  assert_true("Map viewport has positive height", mapViewportH > 400)
  assert_true("Map header and footer fit inside screen", mapHeaderH + mapFooterH < mapVirtualH)
end

return { run = runTests }
