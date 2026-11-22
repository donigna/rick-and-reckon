-- ui/layout.lua — Semua rect layar (virtual 1920x1080). states/*.lua HANYA membaca dari sini.
local Layout = {}

-- Grid & spacing constants (scaled 1.5x from 1280x720 base, rounded to multiples of 8)
Layout.G = {
  margin = 32,
  gutter = 24,
  grid = 8,
  panelPadding = { min = 16, max = 24 },
  btnMinH = 72,
  btnGap = 24,
}

-- Font sizes (m6x11plus multiples of 11)
Layout.F = {
  S = 22,
  M = 33,
  L = 44,
}

-- Screen size
Layout.W, Layout.H = 1920, 1080

-- =====================================================================
-- BATTLE
-- =====================================================================
Layout.Battle = {
  hudPlayer  = {32,   16, 600, 136},
  hudCenter  = {664,  16, 600, 136},
  hudEnemy   = {1288, 16, 600, 136},
  relics     = {32,  184, 216, 648},
  table      = {272, 184, 1224, 480},
  score      = {272, 688, 1224, 144},
  intent     = {1520, 184, 360, 168},
  bust       = {1520, 376, 360, 168},
  log        = {1520, 568, 360, 264},
  drawPile   = {32,  856, 192, 176},
  discard    = {1696, 856, 192, 176},
  btnPeek    = {344,  880, 240,  80},
  btnHit     = {608,  872, 336, 104},
  btnStand   = {968,  872, 336, 104},
  btnSendDown= {1328, 880, 240,  80},

  -- Sub-regions inside hudPlayer
  hudPlayerBar = {48, 80, 432, 48},
  hudPlayerBlock = {504, 80, 120, 48},
  hudCenterFloor = {664, 16, 600, 72},
  hudCenterGold  = {664, 96, 600, 40},
  hudEnemyBar = {1296, 80, 576, 48},

  -- Sub-regions inside table
  tableTitle = {272, 184, 144, 40},
  scoreCol = { w = 408 },
  intentIcon = {1536, 248, 72, 72},
  intentText = {1616, 248, 264, 64},
  bustBar = {1536, 512, 336, 24},
  logLineH = 32,
  logMaxLines = 5,
}

-- Card sizes for Battle
Layout.Card = {
  table = { w = 150, h = 210 },
  pick  = { w = 360, h = 512 },
  mini  = { w = 96,  h = 136 },
}

-- Relic icon sizes
Layout.Relic = {
  icon  = { w = 84, h = 84 },
  pick  = { w = 144, h = 144 },
}

-- Button sizes
Layout.Btn = {
  main    = { w = 330, h = 104 },
  secondary = { w = 240, h = 80 },
  standard  = { h = 72 },
  leave    = { w = 240, h = 72 },
  back     = { w = 240, h = 72 },
}

-- =====================================================================
-- MAP
-- =====================================================================
Layout.Map = {
  header = {0, 0, 1920, 144},
  viewport = {0, 144, 1920, 832},
  footer = {0, 976, 1920, 104},
  headerBarHP = {32, 48, 416, 48},
  headerFloor = {664, 32, 600, 96},
  headerGold = {1504, 48, 384, 48},
  footerLegend = {32, 976, 896, 104},
  footerHint = {1344, 976, 544, 104},
}

-- =====================================================================
-- RELIC PICK / ELITE REWARD (shared)
-- =====================================================================
Layout.RelicPick = {
  titleY = 96,
  cards = {
    {176, 240, 480, 544},
    {720, 240, 480, 544},
    {1264, 240, 480, 544},
  },
  btnTake = {
    {176, 800, 480, 80},
    {720, 800, 480, 80},
    {1264, 800, 480, 80},
  },
  iconOffset = { x = 168, y = 48 },
  nameOffset = { x = 0, y = 216 },
  descOffset = { x = 24, y = 280 },
  maxNameLines = 2,
  maxDescLines = 5,
}

-- =====================================================================
-- REWARD
-- =====================================================================
Layout.Reward = {
  titleY = 64,
  subtitleY = 128,
  cards = {
    {360, 208, 360, 512},
    {784, 208, 360, 512},
    {1208, 208, 360, 512},
  },
  btnTake = {
    {360, 736, 360, 80},
    {784, 736, 360, 80},
    {1208, 736, 360, 80},
  },
  btnSkip = {720, 912, 480, 80},
  gold = {32, 32},
  deckCount = {1776, 32, 112, 32},
}

-- =====================================================================
-- SHOP
-- =====================================================================
Layout.Shop = {
  header = {0, 0, 1920, 120},
  headerGold = {32, 32, 456, 56},
  headerTitle = {664, 24, 600, 72},
  btnLeave = {1640, 24, 240, 72},
  items = {
    {168, 152, 360, 512},
    {576, 152, 360, 512},
    {984, 152, 360, 512},
    {1392, 152, 360, 512},
  },
  priceY = 680,
  btnBuyY = 728,
  btnBuyH = 72,
  removePanel = {536, 840, 848, 152},
  removeLabel = {560, 872, 504, 40},
  btnRemove = {1088, 888, 240, 72},
}

-- =====================================================================
-- REST
-- =====================================================================
Layout.Rest = {
  titleY = 72,
  hpBar = {600, 152, 720, 48},
  healPanel = {320, 256, 608, 456},
  upgradePanel = {1000, 256, 608, 456},
  btnHeal = {320, 728, 608, 80},
  btnUpgrade = {1000, 728, 608, 80},
  pickerGrid = { w = 96, h = 136, cols = 8, gap = 12 },
  btnBack = {32, 32, 240, 72},
}

-- =====================================================================
-- MENU
-- =====================================================================
Layout.Menu = {
  logoY = 224,
  btnStartY = 456,
  btnGap = 24,
  btn = { w = 480, h = 96 },
  version = {32, 1008, 304, 32},
}

-- =====================================================================
-- SETTINGS
-- =====================================================================
Layout.Settings = {
  panel = {480, 192, 960, 688},
  rowH = 104,
  btnBack = {664, 760, 600, 80},
}

-- =====================================================================
-- VICTORY / GAME OVER
-- =====================================================================
Layout.Victory = {
  panel = {424, 176, 1072, 640},
  titleY = 216,
  lineGap = 56,
  line1Y = 304,
  btnNewRun = {600, 720, 360, 80},
  btnMenu = {1000, 720, 360, 80},
}

Layout.GameOver = {
  panel = {424, 176, 1072, 640},
  titleY = 216,
  lineGap = 56,
  line1Y = 304,
  btnNewRun = {600, 720, 360, 80},
  btnMenu = {1000, 720, 360, 80},
}

-- =====================================================================
-- TOOLTIP
-- =====================================================================
Layout.Tooltip = {
  maxW = 480,
  pad = 12,
  showDelay = 0.15,
}

-- =====================================================================
-- Helper: hit test
-- =====================================================================
function Layout.inRect(mx, my, rect)
  return mx >= rect[1] and mx <= rect[1] + rect[3]
     and my >= rect[2] and my <= rect[2] + rect[4]
end

function Layout.centerX(rect, textW)
  return rect[1] + (rect[3] - textW) / 2
end

function Layout.centerY(rect, textH)
  return rect[2] + (rect[4] - textH) / 2
end

return Layout