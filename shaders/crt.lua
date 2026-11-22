-- CRT Post-Processing Shader Module for LÖVE / push.lua
local CRT = {
    enabled = true,
    time = 0,
    shader = nil,
    params = {
        warp = 0.25,          -- Curvature amount (0.0 = flat, 0.25 - 0.5 = curved CRT)
        scanline = 0.18,      -- Scanline intensity (0.0 = none, 0.3 = strong)
        aberration = 0.00001, -- Chromatic aberration / RGB fringe
        vignette = 0.22,      -- Corner shadow / tube bezel
        resolution = { 1920, 1080 }
    }
}

CRT.shaderCode = [[
extern number time;
extern vec2 resolution;
extern number warp;
extern number scanline;
extern number aberration;
extern number vignette;

// Barrel distortion (kelengkungan layar kaca cembung)
vec2 curve(vec2 uv) {
    vec2 coord = (uv - 0.5) * 2.0;
    coord.x *= 1.0 + pow(abs(coord.y) * warp, 2.0);
    coord.y *= 1.0 + pow(abs(coord.x) * warp, 2.0);
    return coord * 0.5 + 0.5;
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
    vec2 uv = curve(texture_coords);

    // Bezel / border hitam di luar batas lengkungan layar CRT
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return vec4(0.0, 0.0, 0.0, 1.0);
    }

    // Chromatic Aberration (pemisahan warna RGB di tepi)
    vec2 r_offset = vec2(aberration, 0.0);
    vec2 b_offset = vec2(-aberration, 0.0);

    float r = Texel(tex, uv + r_offset).r;
    float g = Texel(tex, uv).g;
    float b = Texel(tex, uv + b_offset).b;
    float a = Texel(tex, uv).a;

    vec4 col = vec4(r, g, b, a);

    // Scanlines horizontal
    float scan = sin(uv.y * resolution.y * 3.14159265);
    col.rgb *= (1.0 - scanline * (scan * scan));

    // Vignette (bayangan gelap di sudut layar cembung)
    float vig = 16.0 * uv.x * uv.y * (1.0 - uv.x) * (1.0 - uv.y);
    col.rgb *= clamp(pow(vig, vignette), 0.0, 1.0);

    // Sedikit flicker halus khas tabung fosfor
    col.rgb *= 0.99 + 0.01 * sin(time * 30.0);

    return col * color;
}
]]

function CRT.init()
    if not (love and love.graphics and love.graphics.newShader) then return end
    local ok, s = pcall(love.graphics.newShader, CRT.shaderCode)
    if ok then
        CRT.shader = s
        CRT.applyParams()
    else
        print("CRT Shader compile error:", s)
    end
end

function CRT.applyParams()
    if not CRT.shader then return end
    local s = CRT.shader
    local function sendIfHas(name, ...)
        if s:hasUniform(name) then s:send(name, ...) end
    end
    sendIfHas("warp", CRT.params.warp)
    sendIfHas("scanline", CRT.params.scanline)
    sendIfHas("aberration", CRT.params.aberration)
    sendIfHas("vignette", CRT.params.vignette)
    sendIfHas("resolution", CRT.params.resolution)
end

function CRT.update(dt)
    if not (CRT.enabled and CRT.shader) then return end
    CRT.time = CRT.time + dt
    if CRT.shader:hasUniform("time") then
        CRT.shader:send("time", CRT.time)
    end
end

function CRT.getShader()
    if CRT.enabled and CRT.shader then
        return CRT.shader
    end
    return nil
end

function CRT.toggle()
    CRT.enabled = not CRT.enabled
    return CRT.enabled
end

return CRT
