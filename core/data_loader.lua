local json = require("lib.json")

local DataLoader = {}

local cache = nil

local function readFile(path)
  if love and love.filesystem and love.filesystem.read then
    local content = love.filesystem.read(path)
    if content then return content end
  end
  local f = io.open(path, "rb")
  if not f then
    -- Try relative to base if path not found
    f = io.open("../" .. path, "rb")
  end
  if not f then
    error("DataLoader: Could not open file: " .. tostring(path))
  end
  local content = f:read("*a")
  f:close()
  return content
end

function DataLoader.load(baseDir)
  baseDir = baseDir or "data"
  local sep = "/"
  if not baseDir:match("[/\\]$") then
    baseDir = baseDir .. sep
  end

  local cardsRaw = json.decode(readFile(baseDir .. "cards.json"))
  local relicsRaw = json.decode(readFile(baseDir .. "relics.json"))
  local enemiesRaw = json.decode(readFile(baseDir .. "enemies.json"))
  local mapRaw = json.decode(readFile(baseDir .. "map.json"))
  local configRaw = json.decode(readFile(baseDir .. "config.json"))

  local cardsById = {}
  for _, c in ipairs(cardsRaw.cards) do
    cardsById[c.id] = c
  end

  local relicsById = {}
  for _, r in ipairs(relicsRaw.relics) do
    relicsById[r.id] = r
  end

  local enemiesById = {}
  for _, e in ipairs(enemiesRaw.enemies) do
    enemiesById[e.id] = e
  end

  local data = {
    cards = cardsRaw.cards,
    cardsById = cardsById,
    relics = relicsRaw.relics,
    relicsById = relicsById,
    enemies = enemiesRaw.enemies,
    enemiesById = enemiesById,
    map = mapRaw,
    config = configRaw,
  }

  cache = data
  return data
end

function DataLoader.get()
  if not cache then
    return DataLoader.load()
  end
  return cache
end

function DataLoader.reset()
  cache = nil
end

return DataLoader
