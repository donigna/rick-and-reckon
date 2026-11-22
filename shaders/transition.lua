-- Shader Transition Manager
-- Smoothly interpolates shader uniforms when switching states
local Transition = {
    active = false,
    duration = 0.8,        -- detik
    timer = 0,
    fromParams = {},
    toParams = {},
    currentParams = {},
    onComplete = nil,
    easing = "outCubic"
}

-- Easing functions
local easing = {
    linear = function(t) return t end,
    outCubic = function(t) return 1 - (1 - t)^3 end,
    inCubic = function(t) return t^3 end,
    inOutCubic = function(t)
        if t < 0.5 then return 4 * t^3 else return 1 - (-2 * t + 2)^3 / 2 end
    end,
    outExpo = function(t) return t == 1 and 1 or 1 - 2^(-10 * t) end,
    outElastic = function(t)
        local c4 = (2 * math.pi) / 3
        return t == 0 and 0 or t == 1 and 1 or 2^(-10 * t) * math.sin((t * 10 - 0.75) * c4) + 1
    end
}

-- Default shader parameter presets per state
Transition.presets = {
    menu = {
        warp = 0.25, scanline = 0.18, aberration = 0.0015, vignette = 0.22,
        -- background shader specific
        timeScale = 1.0
    },
    battle = {
        warp = 0.15, scanline = 0.12, aberration = 0.003, vignette = 0.30,
        timeScale = 1.3
    },
    map = {
        warp = 0.10, scanline = 0.08, aberration = 0.0008, vignette = 0.15,
        timeScale = 0.7
    },
    shop = {
        warp = 0.20, scanline = 0.10, aberration = 0.001, vignette = 0.18,
        timeScale = 0.8
    },
    rest = {
        warp = 0.05, scanline = 0.04, aberration = 0.0005, vignette = 0.10,
        timeScale = 0.5
    },
    reward = {
        warp = 0.12, scanline = 0.09, aberration = 0.0012, vignette = 0.20,
        timeScale = 0.9
    },
    elite_reward = {
        warp = 0.18, scanline = 0.14, aberration = 0.002, vignette = 0.25,
        timeScale = 1.0
    },
    relic_pick = {
        warp = 0.22, scanline = 0.16, aberration = 0.0018, vignette = 0.23,
        timeScale = 0.8
    },
    victory = {
        warp = 0.0, scanline = 0.0, aberration = 0.0, vignette = 0.0,
        timeScale = 0.3
    },
    game_over = {
        warp = 0.4, scanline = 0.3, aberration = 0.005, vignette = 0.5,
        timeScale = 0.2
    },
    settings = {
        warp = 0.25, scanline = 0.18, aberration = 0.0015, vignette = 0.22,
        timeScale = 1.0
    },
    default = {
        warp = 0.25, scanline = 0.18, aberration = 0.0015, vignette = 0.22,
        timeScale = 1.0
    }
}

function Transition.start(fromState, toState, duration, easingName, onComplete)
    local from = Transition.presets[fromState] or Transition.presets.default
    local to = Transition.presets[toState] or Transition.presets.default

    Transition.active = true
    Transition.timer = 0
    Transition.duration = duration or 0.8
    Transition.easing = easingName or "outCubic"
    Transition.fromParams = {}
    Transition.toParams = {}
    Transition.currentParams = {}
    Transition.onComplete = onComplete

    -- Copy all keys
    for k, v in pairs(from) do
        Transition.fromParams[k] = v
        Transition.toParams[k] = to[k] or v
        Transition.currentParams[k] = v
    end
    -- Ensure to has all keys from from
    for k, v in pairs(to) do
        if Transition.fromParams[k] == nil then
            Transition.fromParams[k] = v
            Transition.currentParams[k] = v
        end
    end
end

function Transition.update(dt)
    if not Transition.active then return end

    Transition.timer = Transition.timer + dt
    local t = math.min(Transition.timer / Transition.duration, 1.0)
    local eased = easing[Transition.easing](t)

    for k, v in pairs(Transition.currentParams) do
        local fromV = Transition.fromParams[k]
        local toV = Transition.toParams[k]
        Transition.currentParams[k] = fromV + (toV - fromV) * eased
    end

    if t >= 1.0 then
        Transition.active = false
        if Transition.onComplete then
            Transition.onComplete()
            Transition.onComplete = nil
        end
    end
end

function Transition.getParams()
    return Transition.currentParams
end

function Transition.isActive()
    return Transition.active
end

function Transition.getProgress()
    if not Transition.active then return 1.0 end
    return Transition.timer / Transition.duration
end

-- Apply current interpolated params to CRT shader
function Transition.applyToCRT()
    if not Transition.active then return end
    local CRT = require('shaders.crt')
    if CRT.shader and CRT.params then
        local p = Transition.currentParams
        CRT.params.warp = p.warp or CRT.params.warp
        CRT.params.scanline = p.scanline or CRT.params.scanline
        CRT.params.aberration = p.aberration or CRT.params.aberration
        CRT.params.vignette = p.vignette or CRT.params.vignette
        CRT.applyParams()
    end
end

return Transition