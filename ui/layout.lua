-- ui/layout.lua — Centralized UI rect definitions + text helpers
-- Lua murni, TIDAK memakai love.* (kecuali di helper yang butuh font measurement)

local Layout = {}

-- ============================================================
-- GLOBAL CONSTANTS
-- ============================================================
Layout.VIRTUAL_W = 1920
Layout.VIRTUAL_H = 1080
Layout.CENTER_X  = Layout.VIRTUAL_W / 2
Layout.CENTER_Y  = Layout.VIRTUAL_H / 2

-- Font sizes — HANYA 3 ukuran ini yang diperbolehkan
Layout.FS_SM = 22
Layout.FS_MD = 33
Layout.FS_LG = 44

-- Standard spacing
Layout.GAP_SM = 12
Layout.GAP_MD = 24
Layout.GAP_LG = 36
Layout.GAP_XL = 48

-- Panel corner radii
Layout.R_SM = 6
Layout.R_MD = 8
Layout.R_LG = 12
Layout.R_XL = 15

-- Card dimensions (from ui/card_view.lua)
Layout.CARD_W = 200
Layout.CARD_H = 300
Layout.CARD_R = 6

-- Button standard sizes
Layout.BTN_W = 210
Layout.BTN_H = 72
Layout.BTN_W_LG = 300
Layout.BTN_H_LG = 84
Layout.BTN_W_XL = 360
Layout.BTN_H_XL = 84

-- ============================================================
-- SCREEN-SPECIFIC LAYOUT TABLES
-- ============================================================

-- ---------- BATTLE ----------
Layout.Battle = {
  enemyPanel      = { x = 0,      y = 0,   w = 1920, h = 300 },
  intentBox       = { x = 960-142.5, y = 30,  w = 285,  h = 240 },
  tableArea       = { x = 150,    y = 330, w = 1620, h = 420 },
  tableLabel      = { x = 180,    y = 300 }, -- "TABLE"
  drawPile        = { x = 180,    y = 480, w = 120,  h = 120 },
  discardPile     = { x = 1620,   y = 480, w = 120,  h = 120 },
  playerPanel     = { x = 0,      y = 780, w = 1920, h = 300 },
  playerName      = { x = 36,     y = 784 }, -- "PLAYER"
  playerHP        = { x = 36,     y = 822 }, -- "HP: X / Y"
  peekLabel       = { x = 36,     y = 885 }, -- "PEEK:"
  peekCount       = { x = 120,    y = 885 },
  bustChance      = { x = 1590,   y = 795, w = 300,  h = 165 },
  totalValue      = { x = 810,    y = 795, w = 300,  h = 75 },
  relicStart      = { x = 36,     y = 330 },
  relicSize       = { w = 72, h = 72 },
  relicSpacing    = 75,
  scoreBreakdown  = { x = 1440,   y = 120, w = 450,  h = 600 },

  -- Action buttons (4 buttons, centered with GAP_LG spacing)
  btnTotalW       = 4 * 200 + 3 * Layout.GAP_LG, -- 800 + 108 = 908
  btnStartX       = 960 - (4 * 200 + 3 * Layout.GAP_LG) / 2, -- 960 - 454 = 506
  btnY            = 930,
  btnW            = 200,
  btnH            = 72,
  btnGap          = Layout.GAP_LG,
}

-- Button indices: 1=HIT, 2=STAND, 3=PEEK, 4=SEND BOTTOM
function Layout.Battle.btnRect(index)
  local b = Layout.Battle
  local x = b.btnStartX + (index - 1) * (b.btnW + b.btnGap)
  return { x = x, y = b.btnY, w = b.btnW, h = b.btnH }
end

-- Relic rect at index i (1-based)
function Layout.Battle.relicRect(i)
  local b = Layout.Battle
  return { x = b.relicStart.x, y = b.relicStart.y + (i - 1) * b.relicSpacing, w = b.relicSize.w, h = b.relicSize.h }
end


-- ---------- REWARD ----------
Layout.Reward = {
  title       = { x = 0, y = 90, w = 1920 },
  subtitle    = { x = 0, y = 310, w = 1920 },
  gold        = { x = 0, y = 255, w = 1920 },
  cardY       = 370,
  btnY        = 710,
  btnW        = 210,
  btnH        = 72,
  skipBtnW    = 310,
  skipBtnH    = 72,
  skipBtnY    = 822, -- 710 + 72 + 40
}

function Layout.Reward.cardStartX(count)
  count = count or 3
  return Layout.CENTER_X - (count * (Layout.CARD_W + Layout.GAP_LG) - Layout.GAP_LG) / 2
end

function Layout.Reward.cardRect(index, count)
  local x = Layout.Reward.cardStartX(count) + (index - 1) * (Layout.CARD_W + Layout.GAP_LG)
  return { x = x, y = Layout.Reward.cardY, w = Layout.CARD_W, h = Layout.CARD_H }
end

function Layout.Reward.takeBtnRect(index, count)
  local x = Layout.Reward.cardStartX(count) + (index - 1) * (Layout.CARD_W + Layout.GAP_LG)
  return { x = x, y = Layout.Reward.btnY, w = Layout.Reward.btnW, h = Layout.Reward.btnH }
end

function Layout.Reward.skipBtnRect()
  return { x = Layout.CENTER_X - Layout.Reward.skipBtnW / 2, y = Layout.Reward.skipBtnY, w = Layout.Reward.skipBtnW, h = Layout.Reward.skipBtnH }
end


-- ---------- SHOP ----------
Layout.Shop = {
  title       = { x = 0, y = 90, w = 1920 },
  gold        = { x = 36, y = 90 },
  sectionLabel= { x = 0, y = 220, w = 1920 }, -- "Cards for Sale"
  cardY       = 270,
  buyBtnY     = 610,
  buyBtnW     = 210,
  buyBtnH     = 62,
  removeBtnY  = 695,
  removeBtnW  = 410,
  removeBtnH  = 62,
  relicSectionY = 780,
  relicPanel  = { x = 960 - 300, y = 810, w = 600, h = 240 },
  relicIcon   = { x = 960, y = 870 }, -- center of panel
  relicNameY  = 930, -- 810 + 120
  relicDescY  = 1005, -- 810 + 195
  buyRelicBtn = { x = 960 - 105, y = 980, w = 210, h = 42 },
  leaveBtn    = { x = 1920 - 240, y = 36, w = 210, h = 60 },

  -- Remove mode
  removeInstrY = 20,
  removeCardY  = 420,
  removeBtnY   = 420 + Layout.CARD_H + 12,
  removeBtnW   = 150,
  removeBtnH   = 54,
  cancelBtnY   = 420 + Layout.CARD_H + 12 + 54 + 36, -- +90 from removeBtnY
  cancelBtnW   = 240,
  cancelBtnH   = 60,
}

function Layout.Shop.cardStartX(count)
  count = count or 3
  return Layout.CENTER_X - (count * (Layout.CARD_W + Layout.GAP_LG) - Layout.GAP_LG) / 2
end

function Layout.Shop.cardRect(index, count)
  local x = Layout.Shop.cardStartX(count) + (index - 1) * (Layout.CARD_W + Layout.GAP_LG)
  return { x = x, y = Layout.Shop.cardY, w = Layout.CARD_W, h = Layout.CARD_H }
end

function Layout.Shop.buyBtnRect(index, count)
  local x = Layout.Shop.cardStartX(count) + (index - 1) * (Layout.CARD_W + Layout.GAP_LG)
  return { x = x, y = Layout.Shop.buyBtnY, w = Layout.Shop.buyBtnW, h = Layout.Shop.buyBtnH }
end

function Layout.Shop.removeCardStartX(count)
  count = count or 5
  return Layout.CENTER_X - (count * (Layout.CARD_W + 18) - 18) / 2
end

function Layout.Shop.removeCardRect(index, count)
  local x = Layout.Shop.removeCardStartX(count) + (index - 1) * (Layout.CARD_W + 18)
  return { x = x, y = Layout.Shop.removeCardY, w = Layout.CARD_W, h = Layout.CARD_H }
end

function Layout.Shop.removeBtnRect(index, count)
  local x = Layout.Shop.removeCardStartX(count) + (index - 1) * (Layout.CARD_W + 18)
  return { x = x, y = Layout.Shop.removeBtnY, w = Layout.Shop.removeBtnW, h = Layout.Shop.removeBtnH }
end

function Layout.Shop.cancelBtnRect()
  return { x = Layout.CENTER_X - Layout.Shop.cancelBtnW / 2, y = Layout.Shop.cancelBtnY, w = Layout.Shop.cancelBtnW, h = Layout.Shop.cancelBtnH }
end


-- ---------- ELITE REWARD ----------
Layout.EliteReward = {
  title       = { x = 0, y = 80, w = 1920 },
  coins       = { x = 0, y = 160, w = 1920 },
  chooseLabel = { x = 0, y = 240, w = 1920 },
  panelY      = 500,
  panelW      = 300,
  panelH      = 330,
  panelGap    = 48,
  iconY       = 75, -- relative to panel
  nameY       = 150,
  descY       = 195,
  selectedY   = 270, -- panelH - 60
  confirmBtn  = { x = 960 - 180, y = 880, w = 360, h = 84 },
}

function Layout.EliteReward.panelStartX(count)
  count = count or 3
  return Layout.CENTER_X - (count * Layout.EliteReward.panelW + (count - 1) * Layout.EliteReward.panelGap) / 2
end

function Layout.EliteReward.panelRect(index, count)
  local x = Layout.EliteReward.panelStartX(count) + (index - 1) * (Layout.EliteReward.panelW + Layout.EliteReward.panelGap)
  return { x = x, y = Layout.EliteReward.panelY, w = Layout.EliteReward.panelW, h = Layout.EliteReward.panelH }
end


-- ---------- RELIC PICK ----------
Layout.RelicPick = {
  title       = { x = 0, y = 90, w = 1920 },
  panelY      = 420,
  panelW      = 300,
  panelH      = 330,
  panelGap    = 48,
  iconY       = 75,
  nameY       = 150,
  descY       = 195,
  confirmBtn  = { x = 960 - 180, y = 825, w = 360, h = 84 },
}

function Layout.RelicPick.panelStartX(count)
  count = count or 3
  return Layout.CENTER_X - (count * Layout.RelicPick.panelW + (count - 1) * Layout.RelicPick.panelGap) / 2
end

function Layout.RelicPick.panelRect(index, count)
  local x = Layout.RelicPick.panelStartX(count) + (index - 1) * (Layout.RelicPick.panelW + Layout.RelicPick.panelGap)
  return { x = x, y = Layout.RelicPick.panelY, w = Layout.RelicPick.panelW, h = Layout.RelicPick.panelH }
end


-- ---------- REST ----------
Layout.Rest = {
  title       = { x = 0, y = 90, w = 1920 },
  hp          = { x = 0, y = 180, w = 1920 },
  modeBtnY    = 270,
  modeBtnW    = 330,
  modeBtnH    = 78,
  modeBtnGap  = 36,
  descY       = 375,
  deckTitleY  = 420,
  cardY       = 480,
  cardGap     = 18,
  maxCards    = 8,
  confirmBtn  = { x = 960 - 150, y = 870, w = 300, h = 78 },
  gold        = { x = 0, y = 975, w = 1920 },
}

function Layout.Rest.healBtnRect()
  return { x = Layout.CENTER_X - Layout.Rest.modeBtnW - Layout.Rest.modeBtnGap / 2, y = Layout.Rest.modeBtnY, w = Layout.Rest.modeBtnW, h = Layout.Rest.modeBtnH }
end

function Layout.Rest.upgradeBtnRect()
  return { x = Layout.CENTER_X + Layout.Rest.modeBtnGap / 2, y = Layout.Rest.modeBtnY, w = Layout.Rest.modeBtnW, h = Layout.Rest.modeBtnH }
end

function Layout.Rest.cardStartX(count)
  count = math.min(count, Layout.Rest.maxCards)
  return Layout.CENTER_X - (count * (Layout.CARD_W + Layout.Rest.cardGap) - Layout.Rest.cardGap) / 2
end

function Layout.Rest.cardRect(index, count)
  local x = Layout.Rest.cardStartX(count) + (index - 1) * (Layout.CARD_W + Layout.Rest.cardGap)
  return { x = x, y = Layout.Rest.cardY, w = Layout.CARD_W, h = Layout.CARD_H }
end

function Layout.Rest.selectedHighlightRect(cardRect)
  return { x = cardRect.x - 6, y = cardRect.y - 6, w = Layout.CARD_W + 12, h = Layout.CARD_H + 12 }
end


-- ---------- MAP ----------
-- Uses ui/map_layout.lua for computed positions (LANE_X, FLOOR_Y, etc.)
-- Constants from data/config.json → ui.map
Layout.Map = {
  VIRTUAL_W     = 1920,
  VIRTUAL_H     = 1080,
  HEADER_H      = 140,
  FOOTER_H      = 140,
  MARGIN_TOP    = 100,
  MARGIN_BOTTOM = 100,
  LANE_GAP      = 200,
  FLOOR_GAP     = 250,
  NODE_R        = 42,
  BOSS_R        = 56,
  NUM_LANES     = 5,
  NUM_FLOORS    = 8,
  SCROLL_SPEED  = 600,
  WHEEL_SPEED   = 300,
  DRAG_THRESHOLD= 6,
  AUTO_CENTER_DUR = 0.5,
}

-- Computed by MapLayout.compute(cfg, 5, 8) → { laneX, floorY, viewportH, contentH, maxScroll }
Layout.Map.headerPanel   = { x = 0, y = 0, w = 1920, h = 140 }
Layout.Map.headerTitle   = { x = 0, y = 18, w = 1920 }
Layout.Map.headerFloor   = { x = 0, y = 68, w = 1920 }
Layout.Map.headerPath    = { x = 40, y = 104, w = 1840 }

Layout.Map.footerY       = 940 -- 1080 - 140
Layout.Map.footerPanel   = { x = 0, y = 940, w = 1920, h = 140 }
Layout.Map.footerTitle   = { x = 0, y = 952, w = 1920 }
Layout.Map.footerStats   = { x = 40, y = 1000, w = 1840 }
Layout.Map.footerHint    = { x = 0, y = 1040, w = 1920 }

Layout.Map.contentScissor = { x = 0, y = 140, w = 1920, h = 800 } -- VIRTUAL_H - HEADER_H - FOOTER_H


-- ---------- MENU ----------
Layout.Menu = {
  titleImg    = { x = 960 - 540, y = 80, w = 1080 }, -- if image exists
  titleText   = { x = 0, y = 410, w = 1920 },
  subtitle    = { x = 0, y = 330, w = 1920 },
  version     = { x = 0, y = 1005, w = 1920 },
  btnW        = 350,
  btnH        = 76,
  btnGap      = 36,
  startY      = 660, -- CENTER_Y + 120
}

function Layout.Menu.btnRect(index)
  -- index: 1=START, 2=SETTINGS, 3=QUIT
  local b = Layout.Menu
  return { x = Layout.CENTER_X - b.btnW / 2, y = b.startY + (index - 1) * (b.btnH + b.btnGap), w = b.btnW, h = b.btnH }
end


-- ---------- SETTINGS ----------
Layout.Settings = {
  title       = { x = 0, y = 120, w = 1920 },
  subtitle    = { x = 0, y = 205, w = 1920 },
  btnW        = 420,
  btnH        = 64,
  gapY        = 24,
  startY      = 300, -- CENTER_Y - 240
  dropdownW   = 420,
  dropdownItemH = 50,
  sliderW     = 420,
  sliderH     = 68,
  sliderStartY= 556, -- crtY + btnH + 16 = 476 + 64 + 16
  resetBtnW   = 160,
}

function Layout.Settings.dropdownRect()
  return { x = Layout.CENTER_X - Layout.Settings.btnW / 2, y = Layout.Settings.startY, w = Layout.Settings.btnW, h = Layout.Settings.btnH }
end

function Layout.Settings.fullscreenRect()
  return { x = Layout.CENTER_X - Layout.Settings.btnW / 2, y = Layout.Settings.startY + Layout.Settings.btnH + Layout.Settings.gapY, w = Layout.Settings.btnW, h = Layout.Settings.btnH }
end

function Layout.Settings.crtRect()
  local fsY = Layout.Settings.startY + Layout.Settings.btnH + Layout.Settings.gapY
  return { x = Layout.CENTER_X - Layout.Settings.btnW / 2, y = fsY + Layout.Settings.btnH + Layout.Settings.gapY, w = Layout.Settings.btnW - 170, h = Layout.Settings.btnH }
end

function Layout.Settings.crtResetRect()
  local crtY = Layout.Settings.crtRect().y
  return { x = Layout.CENTER_X + Layout.Settings.btnW / 2 - Layout.Settings.resetBtnW, y = crtY, w = Layout.Settings.resetBtnW, h = Layout.Settings.btnH }
end

function Layout.Settings.sliderRect(index)
  -- index 1..4 for warp, scanline, aberration, vignette
  return { x = Layout.CENTER_X - Layout.Settings.sliderW / 2, y = Layout.Settings.sliderStartY + (index - 1) * Layout.Settings.sliderH, w = Layout.Settings.sliderW, h = Layout.Settings.sliderH }
end

function Layout.Settings.backRect(crtEnabled)
  local crtY = Layout.Settings.crtRect().y
  local extra = crtEnabled and (4 * Layout.Settings.sliderH + 20) or 36
  local y = crtY + 40 + Layout.Settings.btnH + extra
  return { x = Layout.CENTER_X - Layout.Settings.btnW / 2, y = y, w = Layout.Settings.btnW, h = Layout.Settings.btnH }
end


-- ---------- VICTORY / GAME OVER ----------
Layout.EndScreen = {
  title       = { x = 0, y = 120, w = 1920 },
  subtitle    = { x = 0, y = 240, w = 1920 },
  summaryX    = 960 - 450,
  summaryY    = 360,
  summaryW    = 900,
  summaryLineH= 45,
  deckLabelY  = 30, -- relative to end of summary
  deckTextY   = 75,
  btnW        = 300,
  btnH        = 84,
  btnGap      = 21, -- 855 - 750 - 84 = 21
  menuBtnY    = 750,
  quitBtnY    = 855,
}

function Layout.EndScreen.menuBtnRect()
  return { x = Layout.CENTER_X - Layout.EndScreen.btnW / 2, y = Layout.EndScreen.menuBtnY, w = Layout.EndScreen.btnW, h = Layout.EndScreen.btnH }
end

function Layout.EndScreen.quitBtnRect()
  return { x = Layout.CENTER_X - Layout.EndScreen.btnW / 2, y = Layout.EndScreen.quitBtnY, w = Layout.EndScreen.btnW, h = Layout.EndScreen.btnH }
end


-- ============================================================
-- TEXT HELPERS (require love.graphics for font measurement)
-- ============================================================

-- Cache for font objects (created on demand)
local _fontCache = {}

local function _getFont(size, style)
  local key = size .. (style or '')
  if not _fontCache[key] then
    -- This will only work when love is loaded; for headless tests, we mock
    if love and love.graphics and love.graphics.newFont then
      _fontCache[key] = love.graphics.newFont("assets/fonts/m6x11plus.ttf", size)
      _fontCache[key]:setFilter("nearest", "nearest")
    else
      -- Fallback for headless: approximate width (monospace-ish)
      _fontCache[key] = { size = size, style = style, _mock = true }
    end
  end
  return _fontCache[key]
end

-- Measure text width at given font size
function Layout.textWidth(str, fontSize, style)
  fontSize = fontSize or Layout.FS_MD
  local font = _getFont(fontSize, style)
  if font._mock then
    -- Rough approximation: m6x11plus is ~6px wide per char at size 11
    -- At size 22: ~12px/char, 33: ~18px/char, 44: ~24px/char
    local scale = fontSize / 11
    return #tostring(str) * 6 * scale
  end
  return font:getWidth(str)
end

-- Wrap text to max width, return array of lines
function Layout.wrapText(str, maxWidth, fontSize, style)
  fontSize = fontSize or Layout.FS_MD
  local font = _getFont(fontSize, style)
  if font._mock then
    -- Simple word wrap approximation
    local words = {}
    for w in tostring(str):gmatch("%S+") do table.insert(words, w) end
    local lines = {}
    local cur = ""
    for _, w in ipairs(words) do
      local test = cur == "" and w or (cur .. " " .. w)
      if Layout.textWidth(test, fontSize, style) <= maxWidth then
        cur = test
      else
        table.insert(lines, cur)
        cur = w
      end
    end
    if cur ~= "" then table.insert(lines, cur) end
    return lines
  end
  -- Real LÖVE wrap
  local _, lines = font:getWrap(str, maxWidth)
  return lines
end

-- Truncate with ellipsis if exceeds maxWidth
function Layout.truncate(str, maxWidth, fontSize, style)
  fontSize = fontSize or Layout.FS_MD
  local s = tostring(str)
  if Layout.textWidth(s, fontSize, style) <= maxWidth then
    return s
  end
  local ellipsis = "..."
  local ellipsisW = Layout.textWidth(ellipsis, fontSize, style)
  local targetW = maxWidth - ellipsisW
  if targetW <= 0 then return ellipsis end
  -- Binary search for max length
  local lo, hi = 1, #s
  while lo <= hi do
    local mid = math.floor((lo + hi) / 2)
    local sub = s:sub(1, mid)
    if Layout.textWidth(sub, fontSize, style) <= targetW then
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return s:sub(1, hi) .. ellipsis
end

-- Get line height for a font size
function Layout.lineHeight(fontSize, style)
  fontSize = fontSize or Layout.FS_MD
  local font = _getFont(fontSize, style)
  if font._mock then
    return fontSize * 1.2
  end
  return font:getHeight()
end


-- ============================================================
-- RECT UTILITIES
-- ============================================================

-- Check if two rects intersect (a and b are {x,y,w,h})
function Layout.rectsIntersect(a, b)
  return not (a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y)
end

-- Check if rect is fully inside virtual screen
function Layout.rectOnScreen(r)
  return r.x >= 0 and r.y >= 0 and r.x + r.w <= Layout.VIRTUAL_W and r.y + r.h <= Layout.VIRTUAL_H
end

-- Get all rects for a screen (for intersection testing)
function Layout.getAllRects(screenName)
  local t = Layout[screenName]
  if not t then return {} end
  local rects = {}
  local function collect(obj, prefix)
    for k, v in pairs(obj) do
      if type(v) == "table" and v.x and v.y and v.w and v.h then
        table.insert(rects, { name = (prefix or "") .. k, rect = v })
      elseif type(v) == "function" then
        -- Skip functions
      elseif type(v) == "table" then
        collect(v, (prefix or "") .. k .. ".")
      end
    end
  end
  collect(t)
  return rects
end


return Layout