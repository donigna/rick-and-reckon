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
        return { width = def.width, height = def.height, fullscreen = def.fullscreen }
    end

    local ok, parsed = pcall(function() return jsonLib.decode(rawStr) end)
    if not ok or type(parsed) ~= "table" then
        return { width = def.width, height = def.height, fullscreen = def.fullscreen }
    end

    local w = tonumber(parsed.width)
    local h = tonumber(parsed.height)
    local fs = parsed.fullscreen == true

    if not w or not h or w <= 0 or h <= 0 then
        return { width = def.width, height = def.height, fullscreen = def.fullscreen }
    end

    -- If saved resolution exceeds current desktop dimensions, fallback to default
    if w > desktopW or h > desktopH then
        return { width = def.width, height = def.height, fullscreen = fs }
    end

    return {
        width = math.floor(w),
        height = math.floor(h),
        fullscreen = fs
    }
end

-- Serialize settings to JSON string
function Settings.serialize(settings, jsonLib)
    jsonLib = jsonLib or json
    local data = {
        width = settings.width or Settings.DEFAULT.width,
        height = settings.height or Settings.DEFAULT.height,
        fullscreen = settings.fullscreen == true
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

-- UI State methods
function Settings.new(game)
    local self = setmetatable({}, Settings)
    self.game = game
    self.buttons = {}
    self.fromState = 'menu'
    return self
end

function Settings:enter(fromState)
    self.fromState = fromState or self.fromState or 'menu'
    self:rebuildUI()
end

function Settings:rebuildUI()
    local Theme = require('ui.theme')
    local Button = require('ui.button')

    self.buttons = {}
    local cx = 1920 / 2
    local cy = 1080 / 2
    local current = self.game.settings or Settings.DEFAULT

    local desktopW, desktopH = 1920, 1080
    if love and love.window and love.window.getDesktopDimensions then
        desktopW, desktopH = love.window.getDesktopDimensions()
    end
    local availablePresets = Settings.filterPresets(desktopW, desktopH)

    local btnW, btnH = 340, 60
    local gapY = 18
    local totalPresets = #availablePresets
    local startY = cy - 170

    for i, p in ipairs(availablePresets) do
        local y = startY + (i - 1) * (btnH + gapY)
        local isCurrent = (p.width == current.width and p.height == current.height)
        local btnText = p.label .. (isCurrent and "  [ACTIVE]" or "")
        local btn = Button.new(btnText, cx - btnW / 2, y, btnW, btnH, function()
            self:selectResolution(p.width, p.height)
        end)
        if isCurrent then
            btn.theme = {
                bg = Theme.colors.blue_dark,
                bgHover = Theme.colors.blue,
                bgPressed = Theme.colors.blue_light,
                border = Theme.colors.gold,
                borderHover = Theme.colors.gold_light,
                text = Theme.colors.text_gold
            }
        else
            btn.theme = {
                bg = Theme.colors.bg_panel,
                bgHover = Theme.colors.bg_panel_light,
                bgPressed = Theme.colors.blue_dark,
                border = Theme.colors.border_light,
                borderHover = Theme.colors.gold,
                text = Theme.colors.text_light
            }
        end
        self.buttons["preset_" .. i] = btn
    end

    -- Fullscreen toggle button
    local fsY = startY + totalPresets * (btnH + gapY) + 20
    local fsText = "FULLSCREEN: " .. (current.fullscreen and "ON" or "OFF")
    self.buttons.fullscreen = Button.new(fsText, cx - btnW / 2, fsY, btnW, btnH, function()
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

    -- Back button
    local backY = fsY + btnH + 36
    self.buttons.back = Button.new("BACK", cx - btnW / 2, backY, btnW, btnH, function()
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
    for _, btn in pairs(self.buttons) do
        btn:update(mx, my)
    end
end

function Settings:mousepressed(x, y, button)
    if button == 1 then
        for _, btn in pairs(self.buttons) do
            if btn:click(x, y) then return end
        end
    end
end

function Settings:keypressed(key)
    if key == 'escape' then
        self.game:changeState(self.fromState or 'menu')
    end
end

function Settings:draw()
    local Theme = require('ui.theme')

    love.graphics.clear(Theme.colors.bg_dark)
    Theme.drawTableBackground(0, 0, 1920, 1080)

    -- Title
    Theme.setFont(64, 'bold')
    Theme.setColor('text_gold')
    love.graphics.printf("SETTINGS", 0, 110, 1920, 'center')

    Theme.setFont(22)
    Theme.setColor('text_muted')
    love.graphics.printf("Select Window Resolution & Display Mode (Press F11 for Fullscreen)", 0, 195, 1920, 'center')

    -- Draw buttons
    for _, btn in pairs(self.buttons) do
        btn:draw()
    end
end

return Settings
