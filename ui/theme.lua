-- Theme: Retro Arcade Card Table / Dark Fantasy Casino
-- All colors, fonts, and shared drawing utilities

local Theme = {}

-- Color palette
Theme.colors = {
    -- Background
    bg_dark        = { 0.06, 0.06, 0.08, 1 },
    bg_table       = { 0.08, 0.18, 0.10, 1 }, -- Dark green felt
    bg_table_light = { 0.10, 0.22, 0.12, 1 },
    bg_panel       = { 0.10, 0.08, 0.12, 1 },
    bg_panel_light = { 0.14, 0.12, 0.18, 1 },

    -- Accents
    gold           = { 1.00, 0.84, 0.18, 1 },
    gold_dark      = { 0.85, 0.70, 0.10, 1 },
    gold_light     = { 1.00, 0.92, 0.40, 1 },
    red            = { 0.95, 0.25, 0.25, 1 },
    red_dark       = { 0.70, 0.15, 0.15, 1 },
    red_light      = { 1.00, 0.45, 0.45, 1 },
    green          = { 0.25, 0.85, 0.35, 1 },
    green_dark     = { 0.15, 0.65, 0.25, 1 },
    green_light    = { 0.45, 1.00, 0.55, 1 },
    blue           = { 0.30, 0.65, 1.00, 1 },
    blue_dark      = { 0.15, 0.45, 0.80, 1 },
    blue_light     = { 0.55, 0.80, 1.00, 1 },
    purple         = { 0.80, 0.35, 0.95, 1 },
    purple_dark    = { 0.60, 0.20, 0.75, 1 },
    orange         = { 1.00, 0.55, 0.15, 1 },
    orange_dark    = { 0.85, 0.40, 0.05, 1 },

    -- Text
    text_white     = { 1.00, 1.00, 1.00, 1 },
    text_light     = { 0.90, 0.90, 0.95, 1 },
    text_muted     = { 0.65, 0.65, 0.70, 1 },
    text_dark      = { 0.15, 0.12, 0.10, 1 },
    text_gold      = { 1.00, 0.88, 0.25, 1 },

    -- UI
    border_dark    = { 0.25, 0.20, 0.30, 1 },
    border_light   = { 0.45, 0.40, 0.50, 1 },
    border_gold    = { 0.85, 0.70, 0.20, 1 },
    shadow         = { 0.00, 0.00, 0.00, 0.5 },

    -- Card suits
    suit_red       = { 0.95, 0.20, 0.25, 1 },
    suit_black     = { 0.10, 0.10, 0.12, 1 },

    -- Status
    bust_green     = { 0.30, 1.00, 0.40, 1 },
    bust_yellow    = { 1.00, 0.90, 0.20, 1 },
    bust_red       = { 1.00, 0.30, 0.30, 1 },
}

-- Fonts (created on demand)
Theme.fonts = {}

function Theme.getFont(size, style)
    local key = size .. (style or '')
    if not Theme.fonts[key] then
        Theme.fonts[key] = love.graphics.newFont("assets/fonts/m6x11plus.ttf", size)
        Theme.fonts[key]:setFilter("nearest", "nearest")
    end
    return Theme.fonts[key]
end

function Theme.setFont(size, style)
    love.graphics.setFont(Theme.getFont(size, style))
end

-- Color helpers
function Theme.setColor(name, alpha)
    local c = Theme.colors[name] or Theme.colors.text_white
    if alpha then
        love.graphics.setColor(c[1], c[2], c[3], alpha)
    else
        love.graphics.setColor(c)
    end
end

function Theme.withColor(name, fn, alpha)
    local r, g, b, a = love.graphics.getColor()
    Theme.setColor(name, alpha)
    fn()
    love.graphics.setColor(r, g, b, a)
end

-- Draw rounded rectangle with border
function Theme.drawPanel(x, y, w, h, radius, bgName, borderName)
    radius = radius or 6
    local bg = Theme.colors[bgName] or Theme.colors.bg_panel
    local border = Theme.colors[borderName] or Theme.colors.border_light

    Theme.setColor(bgName)
    love.graphics.rectangle('fill', x, y, w, h, radius, radius)

    Theme.setColor(borderName)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle('line', x, y, w, h, radius, radius)
    love.graphics.setLineWidth(1)
end

-- Draw button with theme styling
function Theme.drawButton(x, y, w, h, text, fontSize, enabled, hovered, pressed, colors)
    colors = colors or {}
    local bg = enabled and (pressed and colors.bgPressed or (hovered and colors.bgHover or colors.bg))
        or colors.bgDisabled or Theme.colors.bg_panel
    local border = enabled and (hovered and colors.borderHover or colors.border)
        or colors.borderDisabled or Theme.colors.border_dark
    local textColor = enabled and colors.text or colors.textDisabled or Theme.colors.text_muted

    local r, g, b, a = love.graphics.getColor()
    love.graphics.setColor(bg)
    love.graphics.rectangle('fill', x, y, w, h, 6, 6)
    love.graphics.setColor(border)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle('line', x, y, w, h, 6, 6)
    love.graphics.setLineWidth(1)

    if colors.icon then
        love.graphics.setColor(colors.icon)
    else
        love.graphics.setColor(textColor)
    end
    Theme.setFont(fontSize or 16)
    love.graphics.printf(text, x, y + h / 2 - (fontSize or 16) / 2, w, 'center')
    love.graphics.setColor(r, g, b, a)
end

-- Draw card suit symbol
function Theme.drawSuit(suit, x, y, size, colorName)
    colorName = colorName or (suit == 'hearts' or suit == 'diamonds') and 'suit_red' or 'suit_black'
    local r, g, b, a = love.graphics.getColor()
    Theme.setColor(colorName)

    local s = size or 16
    if suit == 'hearts' then
        -- Heart shape
        love.graphics.circle('fill', x - s / 4, y - s / 6, s / 4)
        love.graphics.circle('fill', x + s / 4, y - s / 6, s / 4)
        love.graphics.polygon('fill', x - s / 2, y, x, y + s / 2, x + s / 2, y)
    elseif suit == 'diamonds' then
        love.graphics.polygon('fill', x, y - s / 2, x + s / 2, y, x, y + s / 2, x - s / 2, y)
    elseif suit == 'clubs' then
        love.graphics.circle('fill', x, y - s / 6, s / 4)
        love.graphics.circle('fill', x - s / 4, y + s / 6, s / 4)
        love.graphics.circle('fill', x + s / 4, y + s / 6, s / 4)
        love.graphics.polygon('fill', x - s / 6, y + s / 3, x, y + s / 2, x + s / 6, y + s / 3)
    elseif suit == 'spades' then
        love.graphics.circle('fill', x, y - s / 6, s / 4)
        love.graphics.circle('fill', x - s / 4, y + s / 6, s / 4)
        love.graphics.circle('fill', x + s / 4, y + s / 6, s / 4)
        love.graphics.polygon('fill', x - s / 4, y + s / 3, x, y + s / 2, x + s / 4, y + s / 3)
        love.graphics.polygon('fill', x - s / 6, y + s / 3, x, y + s / 2, x + s / 6, y + s / 3)
    end
    love.graphics.setColor(r, g, b, a)
end

-- Draw card rank/value large
function Theme.drawCardValue(value, x, y, size, colorName)
    Theme.setFont(size or 48, 'bold')
    Theme.setColor(colorName or 'text_white')
    love.graphics.printf(tostring(value), x, y, 100, 'center')
end

-- Draw relic icon (procedural)
function Theme.drawRelicIcon(relicId, x, y, size)
    size = size or 32
    local r, g, b, a = love.graphics.getColor()
    local half = size / 2

    if relicId == 'lucky_seven' then
        -- Golden 7 with sparkle
        Theme.setColor('gold')
        Theme.setFont(size * 0.9, 'bold')
        love.graphics.printf('7', x - half, y - size * 0.4, size, 'center')
        -- Sparkles
        Theme.setColor('gold_light')
        love.graphics.circle('fill', x - half + 4, y - half + 4, 2)
        love.graphics.circle('fill', x + half - 4, y - half + 4, 2)
        love.graphics.circle('fill', x, y + half - 4, 2)
    elseif relicId == 'pair_power' then
        -- Two overlapping cards with =
        Theme.setColor('blue_light')
        love.graphics.rectangle('fill', x - half + 2, y - half, size * 0.6, size, 3, 3)
        love.graphics.rectangle('fill', x - half + size * 0.3, y - half + 4, size * 0.6, size, 3, 3)
        Theme.setColor('gold')
        Theme.setFont(size * 0.7, 'bold')
        love.graphics.printf('=', x - half, y - size * 0.1, size, 'center')
    elseif relicId == 'underdog_badge' then
        -- Shield with down arrow
        Theme.setColor('purple')
        love.graphics.polygon('fill',
            x, y - half,
            x + half, y - half / 2,
            x + half, y + half / 2,
            x, y + half,
            x - half, y + half / 2,
            x - half, y - half / 2
        )
        Theme.setColor('gold')
        Theme.setFont(size * 0.8, 'bold')
        love.graphics.printf('↓', x - half, y - size * 0.25, size, 'center')
    elseif relicId == 'safety_helmet' then
        -- Hard hat
        Theme.setColor('orange')
        love.graphics.rectangle('fill', x - half, y - half / 2, size, size * 0.6, 4, 4)
        love.graphics.rectangle('fill', x - half * 1.5, y, size * 1.5, size * 0.3, 2, 2)
        -- Reflector stripe
        Theme.setColor('gold')
        love.graphics.rectangle('fill', x - half + 4, y - half / 2 + 4, size - 8, 3, 1, 1)
    elseif relicId == 'loaded_dice' then
        -- Dice showing 6
        Theme.setColor('red_light')
        love.graphics.rectangle('fill', x - half, y - half, size, size, 4, 4)
        Theme.setColor('text_white')
        local dotSize = size / 6
        local offsets = {
            { -half + dotSize * 2, -half + dotSize * 2 }, { -half + dotSize * 2, 0 }, { -half + dotSize * 2, half - dotSize * 2 },
            { half - dotSize * 2, -half + dotSize * 2 }, { half - dotSize * 2, 0 }, { half - dotSize * 2, half - dotSize * 2 }
        }
        for _, o in ipairs(offsets) do
            love.graphics.circle('fill', x + o[1], y + o[2], dotSize / 2)
        end
    elseif relicId == 'vampiric_chip' then
        -- Chip with bat wings
        Theme.setColor('purple_dark')
        love.graphics.circle('fill', x, y, half)
        Theme.setColor('red')
        Theme.setFont(size * 0.6, 'bold')
        love.graphics.printf('♥', x - half, y - size * 0.2, size, 'center')
        -- Wings
        Theme.setColor('purple')
        love.graphics.polygon('fill', x - half, y, x - half * 1.8, y - half / 2, x - half / 2, y - half / 4)
        love.graphics.polygon('fill', x + half, y, x + half * 1.8, y - half / 2, x + half / 2, y - half / 4)
    else
        -- Default: question mark
        Theme.setColor('text_muted')
        Theme.setFont(size, 'bold')
        love.graphics.printf('?', x - half, y - size * 0.4, size, 'center')
    end
    love.graphics.setColor(r, g, b, a)
end

-- Draw intent icon
function Theme.drawIntentIcon(intentType, damage, x, y, size)
    size = size or 32
    local r, g, b, a = love.graphics.getColor()
    local half = size / 2

    if intentType == 'attack' then
        -- Sword
        Theme.setColor('red_light')
        love.graphics.rectangle('fill', x - 2, y - half, 4, size * 0.7, 2, 2)
        love.graphics.polygon('fill', x - half / 2, y - half * 0.7, x, y - half, x + half / 2, y - half * 0.7)
        -- Crossguard
        love.graphics.rectangle('fill', x - half, y - half * 0.7, size, 3, 1, 1)
    elseif intentType == 'heavy_attack' then
        -- Big axe
        Theme.setColor('red')
        love.graphics.rectangle('fill', x - 3, y - half, 6, size * 0.75, 2, 2)
        love.graphics.polygon('fill',
            x - half, y - half * 0.7,
            x + half, y - half * 0.3,
            x + half, y + half * 0.3,
            x - half, y + half * 0.7
        )
        -- Double lines for emphasis
        Theme.setColor('gold')
        love.graphics.setLineWidth(2)
        love.graphics.line(x - half * 1.2, y - half * 0.9, x + half * 1.2, y - half * 0.9)
        love.graphics.line(x - half * 1.2, y + half * 0.9, x + half * 1.2, y + half * 0.9)
        love.graphics.setLineWidth(1)
    elseif intentType == 'squeeze' then
        -- Vice/clamp
        Theme.setColor('orange')
        love.graphics.rectangle('fill', x - half, y - half / 3, half * 0.8, half * 0.66, 2, 2)
        love.graphics.rectangle('fill', x + half * 0.2, y - half / 3, half * 0.8, half * 0.66, 2, 2)
        -- Screw
        Theme.setColor('gold')
        love.graphics.circle('fill', x - half / 2, y, 3)
        love.graphics.circle('fill', x + half / 2 + half * 0.2, y, 3)
        -- Arrows pointing in
        Theme.setColor('red_light')
        love.graphics.polygon('fill', x - half, y - half / 4, x - half / 2, y, x - half, y + half / 4)
        love.graphics.polygon('fill', x + half, y - half / 4, x + half / 2, y, x + half, y + half / 4)
    elseif intentType == 'curse' then
        -- Skull
        Theme.setColor('purple_dark')
        love.graphics.circle('fill', x, y - half / 4, half * 0.7)
        -- Eyes
        Theme.setColor('bg_dark')
        love.graphics.circle('fill', x - half / 3, y - half / 2, half / 5)
        love.graphics.circle('fill', x + half / 3, y - half / 2, half / 5)
        -- Teeth
        for i = -2, 2 do
            love.graphics.rectangle('fill', x + i * 4 - 2, y + half / 4, 3, half / 3, 1, 1)
        end
    else
        -- Default: exclamation
        Theme.setColor('text_muted')
        Theme.setFont(size, 'bold')
        love.graphics.printf('!', x - half, y - size * 0.4, size, 'center')
    end

    -- Damage number
    if damage and damage > 0 then
        Theme.setColor('gold')
        Theme.setFont(size * 0.5, 'bold')
        love.graphics.printf(tostring(damage), x - half, y + half * 0.6, size, 'center')
    end

    love.graphics.setColor(r, g, b, a)
end

-- Draw special card icon
function Theme.drawCardIcon(cardId, x, y, size)
    size = size or 24
    local r, g, b, a = love.graphics.getColor()
    local half = size / 2

    if cardId == 'feather' then
        -- Feather
        Theme.setColor('blue_light')
        love.graphics.polygon('fill',
            x, y - half,
            x + half / 2, y - half / 3,
            x + half, y,
            x + half / 2, y + half / 3,
            x, y + half,
            x - half / 2, y + half / 3,
            x - half, y,
            x - half / 2, y - half / 3
        )
        -- Center line
        Theme.setColor('blue')
        love.graphics.setLineWidth(1)
        love.graphics.line(x, y - half, x, y + half)
    elseif cardId == 'heavy_iron' then
        -- Anvil/weight
        Theme.setColor('text_muted')
        love.graphics.rectangle('fill', x - half, y - half / 3, size, half * 0.5, 2, 2)
        love.graphics.rectangle('fill', x - half * 0.5, y - half, size * 0.5, half * 1.2, 2, 2)
        Theme.setColor('gold')
        Theme.setFont(half, 'bold')
        love.graphics.printf('9', x - half, y - half / 2, size, 'center')
    elseif cardId == 'glass' then
        -- Diamond shape with crack
        Theme.setColor('blue_light')
        love.graphics.polygon('fill', x, y - half, x + half, y, x, y + half, x - half, y)
        Theme.setColor('blue')
        love.graphics.setLineWidth(2)
        love.graphics.polygon('line', x, y - half, x + half, y, x, y + half, x - half, y)
        -- Crack
        Theme.setColor('red')
        love.graphics.setLineWidth(1.5)
        love.graphics.line(x - half / 2, y - half / 3, x + half / 3, y + half / 2)
        love.graphics.line(x, y, x + half / 2, y - half / 4)
    elseif cardId == 'eraser' then
        -- Eraser block
        Theme.setColor('orange')
        love.graphics.rectangle('fill', x - half, y - half / 2, size, size * 0.7, 2, 2)
        Theme.setColor('orange_dark')
        love.graphics.setLineWidth(1)
        love.graphics.rectangle('line', x - half, y - half / 2, size, size * 0.7, 2, 2)
        Theme.setColor('text_white')
        Theme.setFont(half * 0.8, 'bold')
        love.graphics.printf('✕', x - half, y - half / 2, size, 'center')
    elseif cardId == 'golden_ticket' then
        -- Ticket with star
        Theme.setColor('gold')
        love.graphics.rectangle('fill', x - half, y - half, size, size, 3, 3)
        Theme.setColor('gold_dark')
        love.graphics.setLineWidth(2)
        love.graphics.rectangle('line', x - half + 2, y - half + 2, size - 4, size - 4, 2, 2)
        Theme.setColor('text_dark')
        Theme.setFont(half, 'bold')
        love.graphics.printf('★', x - half, y - half, size, 'center')
    elseif cardId == 'dud' then
        -- Cursed card - X'd out
        Theme.setColor('red_dark')
        love.graphics.rectangle('fill', x - half, y - half, size, size * 1.2, 2, 2)
        Theme.setColor('red')
        love.graphics.setLineWidth(2)
        love.graphics.line(x - half, y - half, x + half, y + half * 1.2)
        love.graphics.line(x + half, y - half, x - half, y + half * 1.2)
    elseif cardId == 'ace' then
        -- Large A with suit symbols
        Theme.setColor('gold_light')
        Theme.setFont(size * 0.9, 'bold')
        love.graphics.printf('A', x - half, y - half, size, 'center')
        -- Mini suits at corners
        Theme.setColor('suit_red')
        Theme.drawSuit('hearts', x - half / 2, y - half / 2, half / 2)
        Theme.drawSuit('diamonds', x + half / 2, y - half / 2, half / 2)
        Theme.setColor('suit_black')
        Theme.drawSuit('spades', x - half / 2, y + half / 2, half / 2)
        Theme.drawSuit('clubs', x + half / 2, y + half / 2, half / 2)
    else
        -- Number card
        local val = cardId:match('n(%d+)') or cardId:match('(%d+)')
        if val then
            Theme.setColor('text_white')
            Theme.setFont(size * 0.7, 'bold')
            love.graphics.printf(val, x - half, y - half / 2, size, 'center')
        end
    end

    love.graphics.setColor(r, g, b, a)
end

-- Draw upgrade marker
function Theme.drawUpgradeMarker(x, y, size)
    size = size or 16
    local r, g, b, a = love.graphics.getColor()
    -- Star badge
    Theme.setColor('gold')
    local spikes = 5
    local outer = size / 2
    local inner = outer * 0.4
    local points = {}
    for i = 1, spikes * 2 do
        local angle = (i - 1) * math.pi / spikes - math.pi / 2
        local r = (i % 2 == 1) and outer or inner
        table.insert(points, x + r * math.cos(angle))
        table.insert(points, y + r * math.sin(angle))
    end
    love.graphics.polygon('fill', points)
    -- +6 inside
    Theme.setColor('text_dark')
    Theme.setFont(size * 0.5, 'bold')
    love.graphics.printf('+6', x - outer, y - outer / 2, outer * 2, 'center')
    love.graphics.setColor(r, g, b, a)
end

-- Draw glass crack overlay (for cards on table)
function Theme.drawGlassCrack(x, y, w, h, shattered)
    local r, g, b, a = love.graphics.getColor()
    if shattered then
        -- Shattered - draw crack pattern
        Theme.setColor('red', 0.6)
        love.graphics.setLineWidth(2)
        -- Main crack
        love.graphics.line(x + w * 0.2, y + h * 0.1, x + w * 0.8, y + h * 0.9)
        love.graphics.line(x + w * 0.5, y + h * 0.05, x + w * 0.5, y + h * 0.95)
        love.graphics.line(x + w * 0.1, y + h * 0.5, x + w * 0.9, y + h * 0.5)
        -- Spider cracks
        for i = 1, 4 do
            local angle = i * math.pi / 2
            love.graphics.line(x + w / 2, y + h / 2,
                x + w / 2 + math.cos(angle) * w * 0.3,
                y + h / 2 + math.sin(angle) * h * 0.3)
        end
    else
        -- Subtle crack indicator (25% chance visual hint)
        Theme.setColor('red', 0.3)
        love.graphics.setLineWidth(1)
        love.graphics.line(x + w * 0.3, y + h * 0.2, x + w * 0.7, y + h * 0.8)
    end
    love.graphics.setLineWidth(1)
    love.graphics.setColor(r, g, b, a)
end

-- Draw table background (green felt with grid)
function Theme.drawTableBackground(x, y, w, h)
    local r, g, b, a = love.graphics.getColor()

    -- Base felt
    Theme.setColor('bg_table')
    love.graphics.rectangle('fill', x, y, w, h)

    -- Subtle grid pattern
    Theme.setColor('bg_table_light', 0.3)
    local gridSize = 40
    for gx = x, x + w, gridSize do
        love.graphics.line(gx, y, gx, y + h)
    end
    for gy = y, y + h, gridSize do
        love.graphics.line(x, gy, x + w, gy)
    end

    -- Center line
    Theme.setColor('gold', 0.2)
    love.graphics.setLineWidth(2)
    love.graphics.line(x + w / 2, y, x + w / 2, y + h)
    love.graphics.setLineWidth(1)

    -- Corner decorations
    Theme.setColor('gold', 0.15)
    local cornerSize = 60
    love.graphics.arc('fill', x + cornerSize, y + cornerSize, cornerSize, math.pi, 3 * math.pi / 2)
    love.graphics.arc('fill', x + w - cornerSize, y + cornerSize, cornerSize, 3 * math.pi / 2, 2 * math.pi)
    love.graphics.arc('fill', x + cornerSize, y + h - cornerSize, cornerSize, math.pi / 2, math.pi)
    love.graphics.arc('fill', x + w - cornerSize, y + h - cornerSize, cornerSize, 0, math.pi / 2)

    love.graphics.setColor(r, g, b, a)
end

-- Draw Bust Chance indicator with color coding
function Theme.drawBustChance(x, y, w, h, chance)
    local r, g, b, a = love.graphics.getColor()

    -- Background
    Theme.setColor('bg_panel')
    love.graphics.rectangle('fill', x, y, w, h, 8, 8)
    Theme.setColor('border_gold')
    love.graphics.setLineWidth(2)
    love.graphics.rectangle('line', x, y, w, h, 8, 8)
    love.graphics.setLineWidth(1)

    -- Label
    Theme.setFont(24)
    Theme.setColor('text_gold')
    love.graphics.printf('BUST CHANCE', x, y + 8, w, 'center')

    -- Percentage with color coding
    local pct = math.floor(chance * 100)
    local colorName = 'bust_green'
    if pct >= 50 then
        colorName = 'bust_red'
    elseif pct >= 25 then
        colorName = 'bust_yellow'
    end

    Theme.setColor(colorName)
    Theme.setFont(48, 'bold')
    love.graphics.printf(pct .. '%', x, y + 30, w, 'center')

    -- Bar
    local barX, barY, barW, barH = x + 16, y + 88, w - 32, 12
    Theme.setColor('bg_dark')
    love.graphics.rectangle('fill', barX, barY, barW, barH, 6, 6)
    Theme.setColor(colorName)
    love.graphics.rectangle('fill', barX, barY, barW * chance, barH, 6, 6)

    love.graphics.setColor(r, g, b, a)
end

return Theme
