-- ui/button_style.lua  (implementasi baru pixel-notched)
local S = {}

-- Profil sudut dari atas: {inset, tinggi} dalam satuan u.
-- Menghasilkan sudut "pixel-rounded" dengan radius sekitar 4u.
local PROFILE = { { 4, 1 }, { 2, 1 }, { 1, 2 } }

-- Cache font
local fontCache = {}
local function getFont(size)
    size = math.floor(size)
    if not fontCache[size] then
        fontCache[size] = love.graphics.newFont("assets/fonts/m6x11plus.ttf", size)
        fontCache[size]:setFilter("nearest", "nearest")
    end
    return fontCache[size]
end

-- Tinggi baris-baris sudut = 4u, jadi h harus >= 8u agar tidak bertabrakan.
local function notched(x, y, w, h, u)
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    local top = 0
    for _, row in ipairs(PROFILE) do
        local inset, rh = row[1] * u, row[2] * u
        love.graphics.rectangle("fill", x + inset, y + top, w - 2 * inset, rh)          -- sisi atas
        love.graphics.rectangle("fill", x + inset, y + h - top - rh, w - 2 * inset, rh) -- sisi bawah (cermin)
        top = top + rh
    end
    love.graphics.rectangle("fill", x, y + top, w, h - 2 * top) -- badan tengah, penuh
end

local function shade(c, k) return { c[1] * k, c[2] * k, c[3] * k, 1 } end
local function lighten(c, t) return { c[1] + (1 - c[1]) * t, c[2] + (1 - c[2]) * t, c[3] + (1 - c[3]) * t, 1 } end

-- b = {x,y,w,h,color,label,fontSize}; state = {hover, pressed, disabled}
function S.draw(b, state)
    local u    = math.max(2, math.floor(b.h / 24)) -- sudut ikut ukuran tombol (tombol 75 px -> u = 3)
    local lift = math.max(4, u * 2)                -- tinggi tepi 3D
    local base = state.disabled and { 0.30, 0.30, 0.34, 1 } or b.color
    local face = (state.hover and not state.disabled) and lighten(base, 0.15) or base
    local dy   = state.pressed and lift or 0

    love.graphics.setColor(0.04, 0.04, 0.06, 1) -- bayangan
    notched(b.x + u, b.y + lift + u * 2, b.w, b.h, u)
    love.graphics.setColor(shade(base, 0.55))   -- tepi 3D (emboss)
    notched(b.x, b.y + lift, b.w, b.h, u)
    love.graphics.setColor(face)                -- wajah tombol
    notched(b.x, b.y + dy, b.w, b.h, u)

    -- teks + bayangan teks
    local fontSize = b.fontSize or math.max(10, math.floor(b.h * 0.6))
    local font = getFont(fontSize)
    love.graphics.setFont(font)
    local ty = math.floor(b.y + dy + (b.h - font:getHeight()) / 2)
    love.graphics.setColor(0, 0, 0, 0.3)
    love.graphics.printf(b.label, b.x + 1, ty + 2, b.w, "center")
    love.graphics.setColor(state.disabled and { 0.6, 0.6, 0.65, 1 } or { 1, 1, 1, 1 })
    love.graphics.printf(b.label, b.x, ty, b.w, "center")
end

local flux = require('lib.flux')
local SCALE_PRESS = 1.08

function S.animateClick(btn)
    if btn._tween then flux.remove(btn._tween) end
    btn._pressed = true
    btn._scale = 1.0
    btn._tween = flux.to(btn, 0.06, { _scale = SCALE_PRESS })
        :ease('quadout')
        :oncomplete(function()
            flux.to(btn, 0.1, { _scale = 1.0 })
                :ease('backout')
                :oncomplete(function()
                    btn._pressed = false
                    btn._tween = nil
                end)
        end)
end

function S.animateHover(btn, entering)
    if not btn.enabled or btn._pressed then return end
    if btn._hoverTween then flux.remove(btn._hoverTween) end
    local target = entering and 1.02 or 1.0
    btn._hoverTween = flux.to(btn, 0.12, { _scale = target }):ease('quadout')
end

return S
