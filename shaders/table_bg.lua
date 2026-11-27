-- Shared Table Background Shader with Dithered In/Out Transitions
local TableBG = {
    shader = nil,
    time = 0,
    params = {
        pixel_size = 3.0,
        shadow_col = { 0.04, 0.06, 0.05, 1.0 },
        mid_col = { 0.08, 0.18, 0.10, 1.0 },
        light_col = { 0.18, 0.35, 0.20, 1.0 },
        transition = 1.0,       -- 0.0 = Tertutup penuh (gelap), 1.0 = Terbuka penuh
        transition_type = 1,    -- 1 = Dithered Spotlight Iris, 2 = CRT Collapse
    },
    anim = {
        active = false,
        startVal = 0.0,
        targetVal = 1.0,
        duration = 0.5,
        elapsed = 0.0,
        onComplete = nil
    }
}

TableBG.shaderCode = [[
extern number time;
extern vec2 screen_size;
extern number pixel_size;
extern vec4 shadow_col;
extern vec4 mid_col;
extern vec4 light_col;
extern number transition;
extern int transition_type;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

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
    vec2 coords = texture_coords;
    vec2 pixel_coord = floor(coords * screen_size / pixel_size);
    vec2 uv = (coords - vec2(0.5, 0.5)) * vec2(screen_size.x / screen_size.y, 1.0);
    float dither = bayer4x4(pixel_coord);

    // --- LOGIKA TRANSISI IN / OUT ---
    if (transition < 0.999) {
        if (transition <= 0.001) {
            return vec4(0.02, 0.03, 0.025, 1.0) * color; // Warna dasar layar mati
        }

        if (transition_type == 1) {
            // Tipe 1: Dithered Spotlight Iris (melingkar dari tengah dengan tepi Bayer Dither)
            float max_radius = 1.15;
            float current_radius = transition * max_radius;
            float dist_center = length(uv);
            float edge = (current_radius - dist_center) * 4.5;
            if (edge < dither - 0.5) {
                return vec4(0.02, 0.03, 0.025, 1.0) * color;
            }
        } else {
            // Tipe 2: CRT TV Power Collapse (menyempit vertikal lalu horizontal)
            float v_open = smoothstep(0.0, 0.65, transition);
            float h_open = smoothstep(0.45, 1.0, transition);
            if (abs(uv.y) > v_open * 0.52 || abs(uv.x) > h_open * 0.92) {
                return vec4(0.02, 0.03, 0.025, 1.0) * color;
            }
        }
    }

    // --- LOGIKA BACKGROUND UTAMA ---
    vec2 light_pos = vec2(sin(time * 0.7) * 0.06, cos(time * 0.5) * 0.04);
    float flicker = 0.97 + 0.03 * sin(time * 23.0) * cos(time * 17.0);
    float dist = length(uv - light_pos);
    
    // Saat transisi masuk, intensitas lampu ikut membesar perlahan
    float spotlight = (1.0 - smoothstep(0.1, 0.85 * transition, dist)) * flicker * transition;

    float surface = noise(uv * 25.0) * 0.6 + noise(uv * 70.0) * 0.9;
    float lum = spotlight * 0.85 + (surface - 0.5) * 0.15;

    float scanline = mod(pixel_coord.y, 2.0) * 0.06;
    lum -= scanline;

    vec4 final_col;
    if (lum > 0.45 + dither * 0.25) {
        final_col = light_col;
    } else if (lum > 0.18 + dither * 0.25) {
        final_col = mid_col;
    } else {
        final_col = shadow_col;
    }

    return final_col * color;
}
]]

function TableBG.init()
    if not (love and love.graphics and love.graphics.newShader) then return end
    local ok, shader = pcall(love.graphics.newShader, TableBG.shaderCode)
    if ok then
        TableBG.shader = shader
        TableBG.applyParams()
    else
        print("TableBG shader error:", shader)
    end
end

function TableBG.applyParams()
    if not TableBG.shader then return end
    local s = TableBG.shader
    local function sendIfHas(name, ...)
        if s:hasUniform(name) then s:send(name, ...) end
    end
    sendIfHas("pixel_size", TableBG.params.pixel_size)
    sendIfHas("shadow_col", TableBG.params.shadow_col)
    sendIfHas("mid_col", TableBG.params.mid_col)
    sendIfHas("light_col", TableBG.params.light_col)
    sendIfHas("transition", TableBG.params.transition)
    sendIfHas("transition_type", TableBG.params.transition_type)
end

-- Fungsi pembantu untuk memulai transisi masuk (Layar terbuka)
function TableBG.fadeIn(duration, transType, onComplete)
    TableBG.params.transition_type = transType or TableBG.params.transition_type
    TableBG.anim = {
        active = true,
        startVal = TableBG.params.transition,
        targetVal = 1.0,
        duration = duration or 0.6,
        elapsed = 0.0,
        onComplete = onComplete
    }
    TableBG.applyParams()
end

-- Fungsi pembantu untuk memulai transisi keluar (Layar menutup)
function TableBG.fadeOut(duration, transType, onComplete)
    TableBG.params.transition_type = transType or TableBG.params.transition_type
    TableBG.anim = {
        active = true,
        startVal = TableBG.params.transition,
        targetVal = 0.0,
        duration = duration or 0.5,
        elapsed = 0.0,
        onComplete = onComplete
    }
    TableBG.applyParams()
end

function TableBG.update(dt)
    if not TableBG.shader then return end
    TableBG.time = TableBG.time + dt

    -- Update animasi transisi dengan Cubic Ease-Out agar terasa responsif
    if TableBG.anim.active then
        TableBG.anim.elapsed = TableBG.anim.elapsed + dt
        local t = math.min(1.0, TableBG.anim.elapsed / TableBG.anim.duration)
        local eased = 1.0 - math.pow(1.0 - t, 3.0) -- Ease-out cubic

        TableBG.params.transition = TableBG.anim.startVal + (TableBG.anim.targetVal - TableBG.anim.startVal) * eased
        if TableBG.shader:hasUniform("transition") then
            TableBG.shader:send("transition", TableBG.params.transition)
        end

        if t >= 1.0 then
            TableBG.anim.active = false
            if TableBG.anim.onComplete then
                local cb = TableBG.anim.onComplete
                TableBG.anim.onComplete = nil
                cb()
            end
        end
    end

    if TableBG.shader:hasUniform("time") then
        TableBG.shader:send("time", TableBG.time)
    end
    if TableBG.shader:hasUniform("screen_size") then
        TableBG.shader:send("screen_size", {1920, 1080})
    end
end

TableBG.mesh = nil

function TableBG.getMesh()
    if not TableBG.mesh and love and love.graphics and love.graphics.newMesh then
        TableBG.mesh = love.graphics.newMesh({
            { 0,    0,    0, 0, 1, 1, 1, 1 },
            { 1920, 0,    1, 0, 1, 1, 1, 1 },
            { 1920, 1080, 1, 1, 1, 1, 1, 1 },
            { 0,    1080, 0, 1, 1, 1, 1, 1 }
        }, "fan")
    end
    return TableBG.mesh
end

function TableBG.draw()
    if not TableBG.shader then return end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setShader(TableBG.shader)
    local mesh = TableBG.getMesh()
    if mesh then
        love.graphics.draw(mesh)
    else
        love.graphics.rectangle("fill", 0, 0, 1920, 1080)
    end
    love.graphics.setShader()
end

function TableBG.setParams(params)
    for k, v in pairs(params) do
        if TableBG.params[k] ~= nil then
            TableBG.params[k] = v
        end
    end
    TableBG.applyParams()
end

return TableBG