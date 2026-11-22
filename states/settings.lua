local json = require('lib.json')

local Settings = {}
Settings.__index = Settings

Settings.PRESETS = {
    { width = 1280, height = 720 },
    { width = 1600, height = 900 },
    { width = 1920, height = 1080 },
    { width = 2560, height = 1440 },
}

Settings.DEFAULT = {
    width = 1280,
    height = 720,
    fullscreen = false,
    crt = true,
}

-- Filter presets exceeding desktop dimensions (pure logic, no love.* required if passed)
function Settings.filterPresets(desktopW, desktopH, presets)
    desktopW = desktopW or 1920
    desktopH = desktopH or 1080
    presets = presets or Settings.PRESETS
    local available = {}
    for _, p in ipairs(presets) do
        if p.width <= desktopW and p.height <= desktopH then
            table.insert(available, { width = p.width, height = p.height, label = p.width .. "x" .. p.height })
        end
    end
    if #available == 0 then
        table.insert(available, { width = 1280, height = 720, label = "1280x720" })
    end
    return available
end

-- Validate and parse JSON content with safe desktop dimension fallback
function Settings.validateAndParse(rawStr, desktopW, desktopH, jsonLib)
    desktopW = desktopW or 1920
    desktopH = desktopH or 1080
    jsonLib = jsonLib or json

    local def = Settings.DEFAULT
    if not rawStr or type(rawStr) ~= "string" or #rawStr == 0 then
        return { width = def.width, height = def.height, fullscreen = def.fullscreen, crt = def.crt }
    end

    local ok, parsed = pcall(function() return jsonLib.decode(rawStr) end)
    if not ok or type(parsed) ~= "table" then
        return { width = def.width, height = def.height, fullscreen = def.fullscreen, crt = def.crt }
    end

    local w = tonumber(parsed.width)
    local h = tonumber(parsed.height)
    local fs = parsed.fullscreen == true
    local crt = parsed.crt ~= false

    if not w or not h or w <= 0 or h <= 0 then
        return { width = def.width, height = def.height, fullscreen = def.fullscreen, crt = def.crt }
    end

    -- If saved resolution exceeds current desktop dimensions, fallback to default
    if w > desktopW or h > desktopH then
        return { width = def.width, height = def.height, fullscreen = fs, crt = crt }
    end

    return {
        width = math.floor(w),
        height = math.floor(h),
        fullscreen = fs,
        crt = crt
    }
end

-- Serialize settings to JSON string
function Settings.serialize(settings, jsonLib)
    jsonLib = jsonLib or json
    local data = {
        width = settings.width or Settings.DEFAULT.width,
        height = settings.height or Settings.DEFAULT.height,
        fullscreen = settings.fullscreen == true,
        crt = settings.crt ~= false
    }
    return jsonLib.encode(data)
end

-- Load settings from love.filesystem (with fallback)
function Settings.load()
    local desktopW, desktopH = 1920, 1080
    if love and love.window and love.window.getDesktopDimensions then
        desktopW, desktopH = love.window.getDesktopDimensions()
    end

    local content = nil
    if love and love.filesystem and love.filesystem.getInfo and love.filesystem.getInfo("settings.json") then
        local ok, data = pcall(love.filesystem.read, "settings.json")
        if ok then
            content = data
        end
    end

    return Settings.validateAndParse(content, desktopW, desktopH, json)
end

-- Save settings to love.filesystem
function Settings.save(settings)
    if not (love and love.filesystem and love.filesystem.write) then return false end
    local str = Settings.serialize(settings, json)
    local ok = pcall(love.filesystem.write, "settings.json", str)
    return ok
end

-- Apply resolution and fullscreen mode without changing virtual dimensions
function Settings.apply(settings, push)
    if not (love and love.window) then return end
    local w = settings.width
    local h = settings.height
    local fs = settings.fullscreen

    if fs then
        love.window.setFullscreen(true, "desktop")
        local dw, dh = love.graphics.getDimensions()
        if push and push.resize then
            push:resize(dw, dh)
        end
    else
        love.window.setFullscreen(false)
        love.window.setMode(w, h, {
            fullscreen = false,
            resizable = false,
            highdpi = true,
            vsync = 1
        })
        if push and push.resize then
            push:resize(w, h)
        end
    end
end

-- CRT parameter sliders definition
Settings.CRT_PARAMS = {
    { key = "warp",       label = "Curvature",  min = 0.0, max = 0.5,   step = 0.01,   fmt = "%.2f" },
    { key = "scanline",   label = "Scanlines",  min = 0.0, max = 0.5,   step = 0.01,   fmt = "%.2f" },
    { key = "aberration", label = "Aberration", min = 0.0, max = 0.006, step = 0.0005, fmt = "%.4f" },
    { key = "vignette",   label = "Vignette",   min = 0.0, max = 0.5,   step = 0.01,   fmt = "%.2f" },
}

-- UI State methods
function Settings.new(game)
    local self = setmetatable({}, Settings)
    self.game = game
    self.buttons = {}
    self.fromState = 'menu'
    self.dropdownOpen = false
    self.dropdownHoverIndex = nil
    self.dropdownBounds = { x = 0, y = 0, w = 0, h = 0 }
    -- CRT slider state: track drag per param
    self.sliderDrag = nil -- { key, startX, startVal }
    return self
end

function Settings:enter(fromState)
    self.fromState = fromState or self.fromState or 'menu'
    self.dropdownOpen = false
    self.dropdownHoverIndex = nil
    self:rebuildUI()
end

function Settings:rebuildUI()
    local Theme = require('ui.theme')
    local Button = require('ui.button')
    local Layout = require('ui.layout')

    self.buttons = {}
    local L = Layout.Settings
    local cx = Layout.W / 2
    local current = self.game.settings or Settings.DEFAULT

    local desktopW, desktopH = 1920, 1080
    if love and love.window and love.window.getDesktopDimensions then
        desktopW, desktopH = love.window.getDesktopDimensions()
    end
    self.availablePresets = Settings.filterPresets(desktopW, desktopH)

    local btnW, btnH = L.panel[3], 64
    local gapY = 24
    local startY = L.panel[2] + 24

    -- Dropdown trigger button (Resolution)
    local arrow = self.dropdownOpen and " ▲" or " ▼"
    local resText = "RESOLUTION: " .. current.width .. "x" .. current.height .. arrow
    self.buttons.resolutionDropdown = Button.new(resText, cx - btnW / 2, startY, btnW, btnH, function()
        self.dropdownOpen = not self.dropdownOpen
        self:rebuildUI()
    end)
    self.buttons.resolutionDropdown.theme = {
        bg = self.dropdownOpen and Theme.colors.blue_dark or Theme.colors.bg_panel,
        bgHover = Theme.colors.bg_panel_light,
        bgPressed = Theme.colors.blue_dark,
        border = self.dropdownOpen and Theme.colors.gold or Theme.colors.border_light,
        borderHover = Theme.colors.gold,
        text = self.dropdownOpen and Theme.colors.text_gold or Theme.colors.text_light
    }

    self.dropdownBounds = {
        x = cx - btnW / 2,
        y = startY,
        w = btnW,
        h = btnH
    }

    -- Build CRT slider bounds for hit-testing (computed same as draw)
    local crtEnabled2 = (current.crt ~= false)
    self.sliderBounds = {}
    if crtEnabled2 then
        local fsY2 = startY + btnH + gapY + 40
        local crtY2 = fsY2 + btnH + gapY
        local sliderStartY = crtY2 + btnH + 16
        local sliderW = btnW
        local sliderX = cx - sliderW / 2
        local rowH = 68
        for i, p in ipairs(Settings.CRT_PARAMS) do
            self.sliderBounds[i] = {
                key = p.key,
                x = sliderX,
                y = sliderStartY + (i - 1) * rowH,
                w = sliderW,
                h = rowH,
                param = p
            }
        end
    end

    -- Fullscreen toggle button
    local fsY = startY + btnH + gapY
    local fsText = "FULLSCREEN: " .. (current.fullscreen and "ON" or "OFF")
    self.buttons.fullscreen = Button.new(fsText, cx - btnW / 2, fsY, btnW, btnH, function()
        self.dropdownOpen = false
        self.game:toggleFullscreen()
    end)
    self.buttons.fullscreen.theme = {
        bg = current.fullscreen and Theme.colors.green_dark or Theme.colors.bg_panel,
        bgHover = current.fullscreen and Theme.colors.green or Theme.colors.bg_panel_light,
        bgPressed = Theme.colors.green_light,
        border = current.fullscreen and Theme.colors.green or Theme.colors.border_light,
        borderHover = Theme.colors.gold,
        text = Theme.colors.text_white
    }

    -- CRT Shader toggle button
    local crtY = fsY + btnH + gapY
    local crtEnabled = (current.crt ~= false)
    local crtText = "CRT FILTER: " .. (crtEnabled and "ON" or "OFF")
    self.buttons.crt = Button.new(crtText, cx - btnW / 2, crtY, btnW - 170, btnH, function()
        self.dropdownOpen = false
        local CRT = require('shaders.crt')
        self.game.settings.crt = CRT.toggle()
        Settings.save(self.game.settings)
        self:rebuildUI()
    end)
    self.buttons.crt.theme = {
        bg = crtEnabled and Theme.colors.green_dark or Theme.colors.bg_panel,
        bgHover = crtEnabled and Theme.colors.green or Theme.colors.bg_panel_light,
        bgPressed = Theme.colors.green_light,
        border = crtEnabled and Theme.colors.green or Theme.colors.border_light,
        borderHover = Theme.colors.gold,
        text = Theme.colors.text_white
    }

    -- CRT Reset button (restore defaults)
    if crtEnabled then
        local resetBtnW = 160
        self.buttons.crt_reset = Button.new("RESET CRT", cx + btnW / 2 - resetBtnW, crtY, resetBtnW, btnH, function()
            local CRT = require('shaders.crt')
            CRT.params.warp = 0.25
            CRT.params.scanline = 0.18
            CRT.params.aberration = 0.0015
            CRT.params.vignette = 0.22
            CRT.applyParams()
        end)
        self.buttons.crt_reset.theme = {
            bg = Theme.colors.bg_panel,
            bgHover = Theme.colors.bg_panel_light,
            bgPressed = Theme.colors.orange_dark,
            border = Theme.colors.border_light,
            borderHover = Theme.colors.gold,
            text = Theme.colors.text_muted
        }
    end

    -- Back button
    local backY = L.btnBack[2]
    self.buttons.back = Button.new("BACK", L.btnBack[1], backY, L.btnBack[3], L.btnBack[4], function()
        self.dropdownOpen = false
        self.game:changeState(self.fromState or 'menu')
    end)
    self.buttons.back.theme = {
        bg = Theme.colors.red_dark,
        bgHover = Theme.colors.red,
        bgPressed = Theme.colors.red_light,
        border = Theme.colors.red,
        borderHover = Theme.colors.red_light,
        text = Theme.colors.text_white
    }
end

function Settings:selectResolution(w, h)
    self.game.settings.width = w
    self.game.settings.height = h
    self.dropdownOpen = false
    local push = require('lib.push')
    Settings.apply(self.game.settings, push)
    Settings.save(self.game.settings)
    self:rebuildUI()
end

function Settings:syncButtons()
    self:rebuildUI()
end

function Settings:update(dt)
    local mx, my = self.game.mouseX, self.game.mouseY

    -- Live drag slider
    if self.sliderDrag then
        local CRT = require('shaders.crt')
        local d = self.sliderDrag
        local p = d.param
        local sliderInnerW = d.w - 8
        local delta = (mx - d.startX) / sliderInnerW * (p.max - p.min)
        local newVal = math.max(p.min, math.min(p.max, d.startVal + delta))
        -- Snap to step
        newVal = math.floor(newVal / p.step + 0.5) * p.step
        CRT.params[p.key] = newVal
        CRT.applyParams()
    end

    -- Update dropdown hover index if open
    self.dropdownHoverIndex = nil
    if self.dropdownOpen and self.availablePresets then
        local b = self.dropdownBounds
        local popupY = b.y + b.h + 4
        local itemH = 50
        for i = 1, #self.availablePresets do
            local iy = popupY + (i - 1) * itemH
            if mx >= b.x and mx <= b.x + b.w and my >= iy and my <= iy + itemH then
                self.dropdownHoverIndex = i
                break
            end
        end
    end

    for _, btn in pairs(self.buttons) do
        btn:update(mx, my)
    end
end

function Settings:mousepressed(x, y, button)
    if button == 1 then
        -- Slider hit test (before dropdown/buttons)
        if self.sliderBounds and not self.dropdownOpen then
            local CRT = require('shaders.crt')
            for _, sb in ipairs(self.sliderBounds) do
                local trackY = sb.y + 36
                local trackH = 16
                if x >= sb.x + 4 and x <= sb.x + sb.w - 4 and y >= trackY and y <= trackY + trackH then
                    local p = sb.param
                    local sliderInnerW = sb.w - 8
                    local ratio = (x - (sb.x + 4)) / sliderInnerW
                    local newVal = math.max(p.min, math.min(p.max, p.min + ratio * (p.max - p.min)))
                    newVal = math.floor(newVal / p.step + 0.5) * p.step
                    CRT.params[p.key] = newVal
                    CRT.applyParams()
                    self.sliderDrag = {
                        key = p.key,
                        param = p,
                        startX = x,
                        startVal = CRT.params[p.key],
                        x = sb.x + 4,
                        w =
                            sb.w - 8
                    }
                    return
                end
            end
        end

        -- Dropdown handling
        if self.dropdownOpen and self.availablePresets then
            local b = self.dropdownBounds
            local popupY = b.y + b.h + 4
            local itemH = 50
            local totalH = #self.availablePresets * itemH

            -- Clicked inside dropdown popup
            if x >= b.x and x <= b.x + b.w and y >= popupY and y <= popupY + totalH then
                local idx = math.floor((y - popupY) / itemH) + 1
                if self.availablePresets[idx] then
                    local p = self.availablePresets[idx]
                    self:selectResolution(p.width, p.height)
                    return
                end
            end

            -- Clicked on the dropdown trigger button
            if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
                self.dropdownOpen = false
                self:rebuildUI()
                return
            end

            -- Clicked outside dropdown: close it
            self.dropdownOpen = false
            self:rebuildUI()
            -- Don't return, let user click other buttons in the same click if desired
        end

        for _, btn in pairs(self.buttons) do
            if btn:click(x, y) then return end
        end
    end
end

function Settings:mousereleased(x, y, button)
    if button == 1 and self.sliderDrag then
        self.sliderDrag = nil
    end
end

function Settings:keypressed(key)
    if key == 'escape' then
        if self.dropdownOpen then
            self.dropdownOpen = false
            self:rebuildUI()
        else
            self.game:changeState(self.fromState or 'menu')
        end
    end
end

function Settings:draw()
    local Theme = require('ui.theme')
    local Layout = require('ui.layout')
    local Text = require('ui.text')

    love.graphics.clear(Theme.colors.bg_dark)
    Theme.drawTableBackground(0, 0, Layout.W, Layout.H)

    -- Panel background
    local L = Layout.Settings
    Theme.drawPanel(L.panel[1], L.panel[2], L.panel[3], L.panel[4], 12, 'bg_panel', 'border_dark')

    -- Title
    Theme.setFont(Text.F.L, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf("SETTINGS", L.panel[1], L.panel[2] + 20, L.panel[3], 'center')

    Theme.setFont(Text.F.M)
    Theme.setColor('text_muted')
    love.graphics.printf("Configure Display, Resolution & Retro CRT Filter (F11: Fullscreen | F2: CRT)", L.panel[1], L.panel[2] + 80, L.panel[3], 'center')

    -- Draw base buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end

    -- Draw CRT parameter sliders (shown when CRT enabled)
    local current = self.game.settings or Settings.DEFAULT
    if self.sliderBounds and (current.crt ~= false) then
        local CRT = require('shaders.crt')
        local mx, my = self.game.mouseX, self.game.mouseY

        -- Section label
        Theme.setFont(Text.F.M, 'bold')
        Theme.setColor('text_gold')
        if #self.sliderBounds > 0 then
            local sb0 = self.sliderBounds[1]
            love.graphics.printf("CRT Parameters", sb0.x, sb0.y - 30, sb0.w, 'center')
        end

        for _, sb in ipairs(self.sliderBounds) do
            local p = sb.param
            local val = CRT.params[p.key]
            local ratio = (val - p.min) / (p.max - p.min)
            local trackX = sb.x + 4
            local trackY = sb.y + 36
            local trackW = sb.w - 8
            local trackH = 14
            local handleX = trackX + ratio * trackW
            local isHovered = (mx >= sb.x and mx <= sb.x + sb.w and my >= trackY - 6 and my <= trackY + trackH + 6)
            local isDragging = (self.sliderDrag and self.sliderDrag.key == p.key)

            -- Row background on hover/drag
            if isDragging then
                love.graphics.setColor(0.15, 0.20, 0.30, 0.5)
                love.graphics.rectangle('fill', sb.x, sb.y, sb.w, sb.h, 6, 6)
            elseif isHovered then
                love.graphics.setColor(0.10, 0.12, 0.18, 0.4)
                love.graphics.rectangle('fill', sb.x, sb.y, sb.w, sb.h, 6, 6)
            end

            -- Label + value
            Theme.setFont(Text.F.S)
            Theme.setColor('text_light')
            love.graphics.printf(p.label, sb.x + 8, sb.y + 8, sb.w / 2 - 8, 'left')
            Theme.setColor(isDragging and 'text_gold' or 'text_white')
            love.graphics.printf(string.format(p.fmt, val), sb.x + sb.w / 2, sb.y + 8, sb.w / 2 - 8, 'right')

            -- Track background
            love.graphics.setColor(Theme.colors.bg_panel)
            love.graphics.rectangle('fill', trackX, trackY, trackW, trackH, 4, 4)

            -- Track fill
            love.graphics.setColor(isDragging and Theme.colors.gold or Theme.colors.blue)
            love.graphics.rectangle('fill', trackX, trackY, ratio * trackW, trackH, 4, 4)

            -- Track border
            love.graphics.setColor(isDragging and Theme.colors.gold or Theme.colors.border_light)
            love.graphics.setLineWidth(1)
            love.graphics.rectangle('line', trackX, trackY, trackW, trackH, 4, 4)

            -- Handle
            love.graphics.setColor(isDragging and Theme.colors.gold or
                (isHovered and Theme.colors.blue_light or Theme.colors.text_white))
            love.graphics.circle('fill', handleX, trackY + trackH / 2, isDragging and 11 or 9)
            love.graphics.setColor(Theme.colors.bg_dark)
            love.graphics.circle('fill', handleX, trackY + trackH / 2, 4)
        end
    end

    -- If dropdown is open, draw overlay popup menu on top of buttons
    if self.dropdownOpen and self.availablePresets then
        local b = self.dropdownBounds
        local popupY = b.y + b.h + 4
        local itemH = 50
        local totalH = #self.availablePresets * itemH
        local current = self.game.settings or Settings.DEFAULT

        -- Background shadow
        love.graphics.setColor(0, 0, 0, 0.6)
        love.graphics.rectangle('fill', b.x + 4, popupY + 4, b.w, totalH, 8, 8)

        -- Background panel
        love.graphics.setColor(Theme.colors.bg_panel)
        love.graphics.rectangle('fill', b.x, popupY, b.w, totalH, 8, 8)

        -- Border
        love.graphics.setColor(Theme.colors.gold)
        love.graphics.setLineWidth(2)
        love.graphics.rectangle('line', b.x, popupY, b.w, totalH, 8, 8)
        love.graphics.setLineWidth(1)

        -- Items
        for i, p in ipairs(self.availablePresets) do
            local iy = popupY + (i - 1) * itemH
            local isCurrent = (p.width == current.width and p.height == current.height)
            local isHovered = (self.dropdownHoverIndex == i)

            if isHovered then
                love.graphics.setColor(Theme.colors.blue_dark)
                love.graphics.rectangle('fill', b.x + 4, iy + 4, b.w - 8, itemH - 8, 6, 6)
            end

            -- Divider line between items
            if i < #self.availablePresets then
                love.graphics.setColor(Theme.colors.border_dark)
                love.graphics.line(b.x + 12, iy + itemH, b.x + b.w - 12, iy + itemH)
            end

            -- Item Text
            Theme.setFont(Text.F.S)
            if isCurrent then
                Theme.setColor('text_gold')
                love.graphics.printf(p.label .. "  [x]", b.x + 20, iy + 14, b.w - 40, 'center')
            elseif isHovered then
                Theme.setColor('text_white')
                love.graphics.printf(p.label, b.x + 20, iy + 14, b.w - 40, 'center')
            else
                Theme.setColor('text_light')
                love.graphics.printf(p.label, b.x + 20, iy + 14, b.w - 40, 'center')
            end
        end
    end
end

return Settings