-- ui/layout.lua — Semua rect layar (virtual 1280x720). states/*.lua HANYA membaca dari sini.
local Layout = {}

-- Grid & spacing constants
Layout.G = {
  margin = 24,
  gutter = 16,
  grid = 8,
  panelPadding = { min = 8, max = 16 },
  btnMinH = 48,
  btnGap = 16,
}

-- Font sizes (m6x11plus multiples of 11)
Layout.F = {
  S = 22,
  M = 33,
  L = 44,
}

-- Screen size
Layout.W, Layout.H = 1280, 720

-- =====================================================================
-- BATTLE
-- =====================================================================
Layout.Battle = {
  hudPlayer  = {24,   16, 400, 88},
  hudCenter  = {440,  16, 400, 88},
  hudEnemy   = {856,  16, 400, 88},
  relics     = {24,  128, 144, 432},
  table      = {184, 128, 816, 320},
  score      = {184, 464, 816,  96},
  intent     = {1016, 128, 240, 112},
  bust       = {1016, 256, 240, 112},
  log        = {1016, 384, 240, 176},
  drawPile   = {24,  576, 128, 120},
  discard    = {1128, 576, 128, 120},
  btnPeek    = {232,  592, 160,  56},
  btnHit     = {408,  584, 224,  72},
  btnStand   = {648,  584, 224,  72},
  btnSendDown= {888,  592, 160,  56},

  -- Sub-regions inside hudPlayer
  hudPlayerBar = {32, 56, 288, 32},
  hudPlayerBlock = {336, 56, 80, 32},
  hudCenterFloor = {440, 16, 400, 48},
  hudCenterGold  = {440, 64, 400, 24},
  hudEnemyBar = {864, 56, 384, 32},

  -- Sub-regions inside table
  tableTitle = {184, 128, 96, 24},
  scoreCol = { w = 272 },
  intentIcon = {1024, 168, 48, 48},
  intentText = {1080, 168, 176, 40},
  bustBar = {1024, 344, 224, 16},
  logLineH = 24,
  logMaxLines = 5,
}

-- Card sizes for Battle
Layout.Card = {
  table = { w = 100, h = 140 },
  pick  = { w = 240, h = 340 },
  mini  = { w = 64,  h = 90 },
}

-- Relic icon sizes
Layout.Relic = {
  icon  = { w = 56, h = 56 },
  pick  = { w = 96, h = 96 },
}

-- Button sizes
Layout.Btn = {
  main    = { w = 220, h = 72 },
  secondary = { w = 160, h = 56 },
  standard  = { h = 48 },
  leave    = { w = 160, h = 48 },
  back     = { w = 160, h = 48 },
}

-- =====================================================================
-- MAP
-- =====================================================================
Layout.Map = {
  header = {0, 0, 1280, 96},
  viewport = {0, 96, 1280, 552},
  footer = {0, 648, 1280, 72},
  headerBarHP = {24, 32, 280, 32},
  headerFloor = {440, 24, 400, 64},
  headerGold = {1000, 32, 256, 32},
  footerLegend = {24, 648, 600, 72},
  footerHint = {896, 648, 360, 72},
}

-- =====================================================================
-- RELIC PICK / ELITE REWARD (shared)
-- =====================================================================
Layout.RelicPick = {
  titleY = 64,
  cards = {
    {120, 160, 320, 360},
    {480, 160, 320, 360},
    {840, 160, 320, 360},
  },
  btnTake = {
    {120, 536, 320, 56},
    {480, 536, 320, 56},
    {840, 536, 320, 56},
  },
  iconOffset = { x = 112, y = 32 },
  nameOffset = { x = 0, y = 144 },
  descOffset = { x = 16, y = 184 },
  maxNameLines = 2,
  maxDescLines = 5,
}

-- =====================================================================
-- REWARD
-- =====================================================================
Layout.Reward = {
  titleY = 40,
  subtitleY = 88,
  cards = {
    {240, 144, 240, 344},
    {520, 144, 240, 344},
    {800, 144, 240, 344},
  },
  btnTake = {
    {240, 504, 240, 56},
    {520, 504, 240, 56},
    {800, 504, 240, 56},
  },
  btnSkip = {480, 608, 320, 56},
  gold = {24, 24},
  deckCount = {1184, 24, 72, 24},
}

-- =====================================================================
-- SHOP
-- =====================================================================
Layout.Shop = {
  header = {0, 0, 1280, 80},
  headerGold = {24, 24, 304, 40},
  headerTitle = {440, 16, 400, 48},
  btnLeave = {1096, 16, 160, 48},
  items = {
    {112, 104, 240, 344},
    {384, 104, 240, 344},
    {656, 104, 240, 344},
    {928, 104, 240, 344},
  },
  priceY = 456,
  btnBuyY = 488,
  btnBuyH = 48,
  removePanel = {360, 568, 560, 96},
  removeLabel = {376, 584, 336, 24},
  btnRemove = {728, 592, 160, 48},
}

-- =====================================================================
-- REST
-- =====================================================================
Layout.Rest = {
  titleY = 48,
  hpBar = {400, 104, 480, 32},
  healPanel = {216, 176, 400, 304},
  upgradePanel = {664, 176, 400, 304},
  btnHeal = {216, 496, 400, 56},
  btnUpgrade = {664, 496, 400, 56},
  pickerGrid = { w = 64, h = 90, cols = 8, gap = 8 },
  btnBack = {24, 24, 160, 48},
}

-- =====================================================================
-- MENU
-- =====================================================================
Layout.Menu = {
  logoY = 152,
  btnStartY = 304,
  btnGap = 16,
  btn = { w = 320, h = 64 },
  version = {24, 672, 200, 24},
}

-- =====================================================================
-- SETTINGS
-- =====================================================================
Layout.Settings = {
  panel = {320, 136, 640, 448},
  rowH = 72,
  btnBack = {440, 504, 400, 56},
}

-- =====================================================================
-- VICTORY / GAME OVER
-- =====================================================================
Layout.Victory = {
  panel = {280, 120, 720, 424},
  titleY = 144,
  lineGap = 36,
  line1Y = 200,
  btnNewRun = {400, 480, 240, 56},
  btnMenu = {664, 480, 240, 56},
}

Layout.GameOver = {
  panel = {280, 120, 720, 424},
  titleY = 144,
  lineGap = 36,
  line1Y = 200,
  btnNewRun = {400, 480, 240, 56},
  btnMenu = {664, 480, 240, 56},
}

-- =====================================================================
-- TOOLTIP
-- =====================================================================
Layout.Tooltip = {
  maxW = 320,
  pad = 8,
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