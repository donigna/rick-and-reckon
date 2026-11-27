-- SceneTransition.lua
-- Balatro-style spiral dithered transition
local SceneTransition = {
    shader = nil,
    active = false,
    progress = 0.0, -- 0.0 = Layar terlihat penuh, 1.0 = Layar tertutup penuh
    mode = "none",  -- "out" (menutup layar) atau "in" (membuka layar)
    duration = 0.45,
    elapsed = 0.0,
    onCovered = nil,
    onComplete = nil,
    params = {
        pixel_size = 3.0,
        swirl_strength = 3.5,
        cover_col = { 0.02, 0.03, 0.03, 1.0 }
    }
}

SceneTransition.shaderCode = [[
extern vec2 screen_size;
extern number pixel_size;
extern number progress;
extern number swirl_strength;
extern vec4 cover_col;

float bayer4x4(vec2 pos) {
    int x = int(mod(pos.x, 4.0));
    int y = int(mod(pos.y, 4.0));
    int index = x + y * 4;
    if (index == 0)  return 0.0 / 16.0;
    if (index == 1)  return 8.0 / 16.0;
    if (index == 2)  return 2.0 / 16.0;
    if (index == 3)  return 10.0 / 16.0;
    if (index == 4)  return 12.0 / 16.0;
    if (index == 5)  return 4.0 / 16.0;
    if (index == 6)  return 14.0 / 16.0;
    if (index == 7)  return 6.0 / 16.0;
    if (index == 8)  return 3.0 / 16.0;
    if (index == 9)  return 11.0 / 16.0;
    if (index == 10) return 1.0 / 16.0;
    if (index == 11) return 9.0 / 16.0;
    if (index == 12) return 15.0 / 16.0;
    if (index == 13) return 7.0 / 16.0;
    if (index == 14) return 13.0 / 16.0;
    return 5.0 / 16.0;
}

vec4 effect(vec4 color, Image tex, vec2 texture_coords, vec2 screen_coords) {
    if (progress <= 0.001) discard;
    if (progress >= 0.999) return cover_col;

    vec2 coords = texture_coords;
    vec2 pixel_coord = floor(coords * screen_size / pixel_size);
    vec2 uv = (coords - vec2(0.5, 0.5)) * vec2(screen_size.x / screen_size.y, 1.0);

    float dist = length(uv);
    float angle = atan(uv.y, uv.x);

    float spiral = sin(angle * 2.0 + dist * swirl_strength - progress * 8.0) * 0.08;
    
    float radius = (1.0 - progress) * 1.25 + spiral * (1.0 - progress);

    float dither = bayer4x4(pixel_coord);
    float edge = (dist - radius) * 5.5;

    if (edge > dither - 0.5) {
        return cover_col;
    }

    discard;
}
]]

function SceneTransition.init()
    local ok, shader = pcall(love.graphics.newShader, SceneTransition.shaderCode)
    if ok then
        SceneTransition.shader = shader
    else
        print("SceneTransition shader error:", shader)
    end
end

function SceneTransition.switch(onCoveredCallback, duration, onCompleteCallback)
    if SceneTransition.active then return end
    SceneTransition.active = true
    SceneTransition.mode = "out"
    SceneTransition.duration = duration or 0.4
    SceneTransition.elapsed = 0.0
    SceneTransition.progress = 0.0
    SceneTransition.onCovered = onCoveredCallback
    SceneTransition.onComplete = onCompleteCallback
end

function SceneTransition.update(dt)
    if not SceneTransition.active then return end

    SceneTransition.elapsed = SceneTransition.elapsed + dt
    local t = math.min(1.0, SceneTransition.elapsed / SceneTransition.duration)
    local eased = t < 0.5 and 2 * t * t or 1 - math.pow(-2 * t + 2, 2) / 2

    if SceneTransition.mode == "out" then
        SceneTransition.progress = eased
        if t >= 1.0 then
            if SceneTransition.onCovered then
                SceneTransition.onCovered()
            end
            SceneTransition.mode = "in"
            SceneTransition.elapsed = 0.0
        end
    elseif SceneTransition.mode == "in" then
        SceneTransition.progress = 1.0 - eased
        if t >= 1.0 then
            SceneTransition.progress = 0.0
            SceneTransition.active = false
            SceneTransition.mode = "none"
            if SceneTransition.onComplete then
                SceneTransition.onComplete()
            end
        end
    end
end

SceneTransition.mesh = nil

function SceneTransition.getMesh(w, h)
    if not SceneTransition.mesh and love and love.graphics and love.graphics.newMesh then
        SceneTransition.mesh = love.graphics.newMesh({
            { 0, 0, 0, 0, 1, 1, 1, 1 },
            { w, 0, 1, 0, 1, 1, 1, 1 },
            { w, h, 1, 1, 1, 1, 1, 1 },
            { 0, h, 0, 1, 1, 1, 1, 1 }
        }, "fan")
    end
    return SceneTransition.mesh
end

function SceneTransition.draw(w, h)
    if not SceneTransition.active or not SceneTransition.shader then return end
    w = w or 1920
    h = h or 1080

    local s = SceneTransition.shader
    s:send("screen_size", {w, h})
    s:send("pixel_size", SceneTransition.params.pixel_size)
    s:send("progress", SceneTransition.progress)
    s:send("swirl_strength", SceneTransition.params.swirl_strength)
    s:send("cover_col", SceneTransition.params.cover_col)

    love.graphics.setShader(s)
    local mesh = SceneTransition.getMesh(w, h)
    if mesh then
        love.graphics.draw(mesh)
    else
        love.graphics.rectangle("fill", 0, 0, w, h)
    end
    love.graphics.setShader()
end

return SceneTransition