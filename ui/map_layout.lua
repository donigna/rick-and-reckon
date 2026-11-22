-- ui/map_layout.lua  (Lua murni, tanpa love.*)
local L = {}

function L.compute(cfg, numLanes, numFloors)
    numLanes, numFloors = numLanes or 5, numFloors or 8
    local viewportH = cfg.virtualHeight - cfg.headerHeight - cfg.footerHeight

    local laneX = {}
    local startX = (cfg.virtualWidth - (numLanes - 1) * cfg.laneGap) / 2
    for i = 1, numLanes do laneX[i] = startX + (i - 1) * cfg.laneGap end

    -- Ruang konten: y = 0 adalah ujung atas konten yang bisa di-scroll.
    -- Boss (lantai teratas) berjarak marginTop dari ujung atas.
    local floorY = {}
    floorY[numFloors] = cfg.marginTop + cfg.bossNodeRadius
    for f = numFloors - 1, 1, -1 do floorY[f] = floorY[f + 1] + cfg.floorGap end

    -- Lantai 1 berjarak marginBottom dari ujung bawah konten.
    local contentH = floorY[1] + cfg.nodeRadius + cfg.marginBottom

    -- Jika semua muat di satu layar: dorong ke bawah agar lantai 1 tetap di dasar.
    if contentH < viewportH then
        local shift = viewportH - contentH
        for f = 1, numFloors do floorY[f] = floorY[f] + shift end
        contentH = viewportH
    end

    return {
        laneX = laneX,
        floorY = floorY,
        viewportH = viewportH,
        contentH = contentH,
        maxScroll = contentH - viewportH
    }
end

return L
