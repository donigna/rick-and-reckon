-- ui/text.lua — Helper teks: ukur, bungkus, potong. Hanya pakai font m6x11plus ukuran 22/33/44.
local Text = {}

Text.fonts = {}
Text.currentFont = nil

function Text.init()
  -- Font akan di-load saat love.load (butuh love.graphics)
  -- Dipanggil dari main.lua setelah push:setupScreen
end

function Text.getFont(size)
  size = size or Text.F.S
  if not Text.fonts[size] then
    Text.fonts[size] = love.graphics.newFont("assets/fonts/m6x11plus.ttf", size)
  end
  return Text.fonts[size]
end

function Text.setFont(size)
  Text.currentFont = Text.getFont(size)
  love.graphics.setFont(Text.currentFont)
  return Text.currentFont
end

Text.F = {
  S = 22,
  M = 33,
  L = 44,
}

-- Ukur lebar teks dengan font size tertentu
function Text.width(str, size)
  local f = Text.getFont(size or Text.F.S)
  return f:getWidth(str)
end

-- Ukur tinggi teks
function Text.height(str, size)
  local f = Text.getFont(size or Text.F.S)
  return f:getHeight()
end

-- Bungkus teks ke lebar maksimal, kembalikan tabel baris
function Text.wrap(str, maxW, size)
  local f = Text.getFont(size or Text.F.S)
  local lines, count = f:getWrap(str, maxW)
  -- LÖVE 11.x returns (table, count), 0.10.x returns (string, count)
  -- Some versions might swap; defensively handle both
  if type(lines) == "table" then
    return lines
  elseif type(lines) == "string" then
    -- Old format: single string with newlines
    local result = {}
    for line in lines:gmatch("[^\n]+") do
      table.insert(result, line)
    end
    return result
  else
    -- Fallback: lines is count (number), count is table - swap
    if type(count) == "table" then
      return count
    end
    -- Last resort: empty table
    return { str }
  end
end

-- Potong teks dengan "..." jika terlalu lebar
-- Kembalikan: { text = string, truncated = bool, fullText = string }
function Text.truncate(str, maxW, size, pad)
  pad = pad or 0
  local f = Text.getFont(size or Text.F.S)
  local w = f:getWidth(str)
  if w <= maxW - 2 * pad then
    return { text = str, truncated = false, fullText = str }
  end
  -- Binary search untuk titik potong
  local ellipsis = "..."
  local ew = f:getWidth(ellipsis)
  local lo, hi = 1, #str
  local best = ""
  while lo <= hi do
    local mid = math.floor((lo + hi) / 2)
    local sub = str:sub(1, mid)
    if f:getWidth(sub) + ew <= maxW - 2 * pad then
      best = sub
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  if best == "" then best = str:sub(1, 1) end
  return { text = best .. ellipsis, truncated = true, fullText = str }
end

-- Gambar teks dengan wrap otomatis, kembalikan baris terakhir y
function Text.drawWrapped(str, x, y, maxW, size, align, lineH, limitLines)
  local f = Text.getFont(size or Text.F.S)
  local lines = Text.wrap(str, maxW, size)
  if limitLines and #lines > limitLines then
    local shown = {}
    for i = 1, limitLines do shown[i] = lines[i] end
    shown[#shown] = shown[#shown] .. "..."
    lines = shown
  end
  local lh = lineH or f:getHeight() + 2
  for i, line in ipairs(lines) do
    local tx = x
    if align == "center" then tx = x + (maxW - f:getWidth(line)) / 2
    elseif align == "right" then tx = x + maxW - f:getWidth(line) end
    love.graphics.print(line, tx, y + (i - 1) * lh)
  end
  return y + #lines * lh
end

-- Gambar teks di dalam rect, auto-wrap, auto-truncate, return nextY
function Text.drawInRect(str, rect, size, align, lineH, pad)
  local x, y, w, h = rect[1], rect[2], rect[3], rect[4]
  local f = Text.getFont(size or Text.F.S)
  local lh = lineH or f:getHeight() + 2
  local lines = Text.wrap(str, w - 2 * (pad or 8), size)
  local maxLines = math.floor((h - 2 * (pad or 8)) / lh)
  if #lines > maxLines then
    lines = { unpack(lines, 1, maxLines - 1) }
    lines[maxLines] = (lines[maxLines] or "") .. "..."
  end
  for i, line in ipairs(lines) do
    local tx = x + (pad or 8)
    if align == "center" then tx = x + (w - f:getWidth(line)) / 2
    elseif align == "right" then tx = x + w - (pad or 8) - f:getWidth(line) end
    love.graphics.print(line, tx, y + (pad or 8) + (i - 1) * lh)
  end
  return y + #lines * lh + (pad or 8)
end

return Text