-- ============================================================================
-- src/assets.lua -- v5.4 HD Atlas (16-Col 4-Way Stardew Walk Cycles for ALL!)
-- ============================================================================

local Assets = {
    loaded = false,
    tileset = nil,
    tile_quads = {},
    chars = nil,
    char_quads = {},
    captain_armed = nil,
    armed_quads = {},
    npcs = nil,
    npc_quads = {},
    portraits = nil,
    portrait_quads = {},
    buildings = {},
    earth = {},
    mars = {},
    mars2 = {},
    ships = {},
    plumes = nil,
    plume_quads = {},
    title_art = nil
}

local function safeLoadImage(path)
    local ok, img = pcall(function()
        if love.filesystem.getInfo(path) then
            local i = love.graphics.newImage(path)
            i:setFilter("nearest", "nearest")
            return i
        end
        return nil
    end)
    if ok then return img end
    return nil
end

function Assets.init()
    Assets.tileset = safeLoadImage("assets/tiles/tileset_32.png")
    if Assets.tileset then
        local tw, th = Assets.tileset:getDimensions()
        local nrows = math.floor(th / 32)
        for r = 0, nrows - 1 do
            Assets.tile_quads[r] = {}
            for c = 0, 7 do
                Assets.tile_quads[r][c] = love.graphics.newQuad(c * 32, r * 32, 32, 32, tw, th)
            end
        end
    end

    -- 16 cols x 15 rows (512x720): Cols 0..3=DOWN, 4..7=UP, 8..11=RIGHT, 12..15=LEFT
    Assets.chars = safeLoadImage("assets/sprites/characters_hd.png")
    if Assets.chars then
        local cw, ch = Assets.chars:getDimensions()
        local nrows = math.floor(ch / 48)
        local ncols = math.floor(cw / 32)
        for r = 0, nrows - 1 do
            Assets.char_quads[r] = {}
            for c = 0, ncols - 1 do
                Assets.char_quads[r][c] = love.graphics.newQuad(c * 32, r * 48, 32, 48, cw, ch)
            end
        end
    end

    -- 16 cols x 8 rows (512x384): True weapon-holding Captain frames (4 Weapons x 2 Armors)!
    Assets.captain_armed = safeLoadImage("assets/sprites/captain_armed_hd.png")
    if Assets.captain_armed then
        local aw, ah = Assets.captain_armed:getDimensions()
        local nrows, ncols = math.floor(ah / 48), math.floor(aw / 32)
        for r = 0, nrows - 1 do
            Assets.armed_quads[r] = {}
            for c = 0, ncols - 1 do
                Assets.armed_quads[r][c] = love.graphics.newQuad(c * 32, r * 48, 32, 48, aw, ah)
            end
        end
    end

    -- 16 cols x 5 rows (512x240): Full 4-way Stardew walk animations for Hub & Wandering NPCs!
    Assets.npcs = safeLoadImage("assets/sprites/npcs_hd.png")
    if Assets.npcs then
        local nw, nh = Assets.npcs:getDimensions()
        local nrows = math.floor(nh / 48)
        local ncols = math.floor(nw / 32)
        for r = 0, nrows - 1 do
            Assets.npc_quads[r] = {}
            for c = 0, ncols - 1 do
                Assets.npc_quads[r][c] = love.graphics.newQuad(c * 32, r * 48, 32, 48, nw, nh)
            end
        end
    end

    Assets.portraits = safeLoadImage("assets/portraits/portraits.png")
    if Assets.portraits then
        local pw, ph = Assets.portraits:getDimensions()
        local count = math.floor(pw / 64)
        for c = 0, count - 1 do
            Assets.portrait_quads[c] = love.graphics.newQuad(c * 64, 0, 64, 64, pw, ph)
        end
    end

    local bkeys = {
        DOCK    = "assets/buildings/dock_hd.png",
        CANTINA = "assets/buildings/cantina_hd.png",
        DEPOT   = "assets/buildings/depot_hd.png",
        OFFICE  = "assets/buildings/office_hd.png",
        TRANSIT = "assets/buildings/transit_hd.png",
        DUNGEON = "assets/buildings/dungeon_hd.png"
    }
    for k, path in pairs(bkeys) do Assets.buildings[k] = safeLoadImage(path) end

    local skeys = {
        corvette    = "assets/ships/corvette_hd.png",
        dt_kestrel  = "assets/ships/dt_kestrel_hd.png",
        dt_vanguard = "assets/ships/dt_vanguard_hd.png",
        dt_mule     = "assets/ships/dt_mule_hd.png",
        frigate     = "assets/ships/frigate_hd.png",
        raider      = "assets/ships/raider_hd.png",
        dreadnought = "assets/ships/dreadnought_hd.png",
        interceptor = "assets/ships/interceptor_hd.png",
        syndicate_light = "assets/ships/syndicate_light_hd.png",
        syndicate_med   = "assets/ships/syndicate_med_hd.png",
        syndicate_heavy = "assets/ships/syndicate_heavy_hd.png",
        un_light        = "assets/ships/un_light_hd.png",
        un_med          = "assets/ships/un_med_hd.png",
        un_heavy        = "assets/ships/un_heavy_hd.png",
        pmc_light       = "assets/ships/pmc_light_hd.png",
        pmc_med         = "assets/ships/pmc_med_hd.png",
        pmc_heavy       = "assets/ships/pmc_heavy_hd.png",
        opa_light       = "assets/ships/opa_light_hd.png",
        opa_med         = "assets/ships/opa_med_hd.png",
        opa_heavy       = "assets/ships/opa_heavy_hd.png",
        mcrn_light      = "assets/ships/mcrn_light_hd.png",
        mcrn_med        = "assets/ships/mcrn_med_hd.png",
        mcrn_heavy      = "assets/ships/mcrn_heavy_hd.png",
        corpo_light     = "assets/ships/corpo_light_hd.png",
        corpo_med       = "assets/ships/corpo_med_hd.png",
        corpo_heavy     = "assets/ships/corpo_heavy_hd.png",
    }
    for k, path in pairs(skeys) do Assets.ships[k] = safeLoadImage(path) end

    Assets.plumes = safeLoadImage("assets/ships/plumes_hd.png")
    if Assets.plumes then
        local pw, ph = Assets.plumes:getDimensions()
        Assets.plume_quads.cyan1 = love.graphics.newQuad(0,  0,  48, 32, pw, ph)
        Assets.plume_quads.cyan2 = love.graphics.newQuad(48, 0,  48, 32, pw, ph)
        Assets.plume_quads.amber = love.graphics.newQuad(0,  32, 48, 32, pw, ph)
        Assets.plume_quads.torp  = love.graphics.newQuad(48, 32, 48, 32, pw, ph)
    end

    Assets.title_art = safeLoadImage("assets/sprites/title_art_hd.png")
    -- v5.8 HD: Real sliced Baltimore Under-Port pixel-art PNGs (buildings, pads, props, tiles, NPCs)
    local earthKeys = {
        "embassy", "sinking_keg", "slum_tenement", "chop_shop",
        "maglev", "construction", "landing_pad",
        "fountain", "tent_rust", "tent_olive", "truck", "van", "camp",
        "barrel_fire", "trash", "crates", "barricade", "wreck_car", "streetlamp",
        "tile_asphalt", "tile_cobble", "tile_embassy", "tile_dock", "tile_slum",
        "npc_mcrn_armor", "npc_un_guard", "npc_homeless", "npc_vendor", "npc_dockworker", "npc_slum_local"
    }
    for _, ek in ipairs(earthKeys) do
        Assets.earth[ek] = safeLoadImage("assets/earth/" .. ek .. ".png")
    end

    -- v5.9 HD: Real sliced Olympus Military Dome (MARS_D1) pixel-art PNGs (41 assets + reused MCRN armor)
    local marsKeys = {
        "tile_parade", "tile_command", "tile_tarmac", "tile_service", "tile_regolith",
        "naval_cmd", "war_mess", "mcrn_depot", "silo_hatch",
        "mars_pad", "mars_maglev", "guard_checkpoint", "opa_lockup",
        "mars_monument", "aa_turret", "banner_crimson", "apc_rover", "ammo_pallet",
        "comm_dish", "dome_lamp", "barricade_mcrn", "terraform_vent",
        "npc_mcrn_officer", "npc_mcrn_cadet", "npc_foundry_tech", "npc_mess_steward", "npc_dust_runner",
        "hab_block_crimson", "cafe_martian", "civic_office", "hab_barracks",
        "ramen_shop", "med_clinic", "power_substation", "officer_tower",
        "cafe_tables", "vending_kiosk", "holo_sign_post", "hydro_planter", "rec_bench", "news_terminal"
    }
    for _, mk in ipairs(marsKeys) do
        Assets.mars[mk] = safeLoadImage("assets/mars/" .. mk .. ".png")
    end
    Assets.mars.npc_mcrn_armor = Assets.earth.npc_mcrn_armor

    -- v6.0 HD: Real sliced Mariner Valley Foundry (MARS_D2) PNGs (23 new + reused M1/Earth sprites)
    local mars2Keys = {
        "tile_canyon_dirt", "tile_foundry_plate", "tile_rail_gravel", "tile_civ_concrete",
        "red_dust_canteen", "frontier_office", "vallis_shipyard", "rail_bunker", "ore_shaft",
        "terraform_tower", "railgun_gantry", "ore_crawler", "worker_shack_a", "worker_shack_b",
        "supply_shop", "noodle_cart_mars", "crane_yellow", "fuel_tanks", "rail_track_seg", "canyon_rock",
        "npc_smelter_boss", "npc_canyon_miner", "npc_union_rep"
    }
    for _, m2k in ipairs(mars2Keys) do
        Assets.mars2[m2k] = safeLoadImage("assets/mars2/" .. m2k .. ".png")
    end
    for _, rk in ipairs({
        "tile_tarmac", "mars_pad", "mars_maglev", "hab_barracks", "power_substation",
        "cafe_tables", "vending_kiosk", "holo_sign_post", "hydro_planter", "rec_bench",
        "ammo_pallet", "barricade_mcrn", "dome_lamp", "terraform_vent", "comm_dish", "apc_rover",
        "npc_foundry_tech", "npc_dust_runner", "npc_mcrn_armor"
    }) do
        Assets.mars2[rk] = Assets.mars[rk]
    end

    Assets.loaded = (Assets.tileset ~= nil and Assets.chars ~= nil)
end

function Assets.drawTile(col, row, x, y)
    if Assets.tileset and Assets.tile_quads[row] and Assets.tile_quads[row][col] then
        love.graphics.draw(Assets.tileset, Assets.tile_quads[row][col], x, y)
        return true
    end
    return false
end

function Assets.drawPortrait(idx, x, y, scale, tint)
    scale = scale or 1
    local q = Assets.portrait_quads[idx or 0] or Assets.portrait_quads[0]
    if Assets.portraits and q then
        if tint then love.graphics.setColor(tint[1], tint[2], tint[3], tint[4] or 1)
        else love.graphics.setColor(1, 1, 1, 1) end
        love.graphics.draw(Assets.portraits, q, x, y, 0, scale, scale)
        return true
    end
    return false
end

function Assets.getPlayerShipSprite(sprite_key)
    return Assets.ships[sprite_key or "corvette"] or Assets.ships.corvette
end

function Assets.getEnemyShipSprite(enemy_name, isBoss, faction_id)
    local nm = string.upper(enemy_name or "")
    local fid = string.lower(faction_id or "")
    if fid == "" then
        if string.find(nm, "PMC") or string.find(nm, "REPO") or string.find(nm, "WARDEN") then fid = "pmc"
        elseif string.find(nm, "MCRN") or string.find(nm, "MARTIAN") then fid = "mcrn"
        elseif string.find(nm, "OPA") or string.find(nm, "BELTER") then fid = "opa"
        elseif string.find(nm, "CORPO") or string.find(nm, "EXEC") then fid = "corpo"
        elseif string.find(nm, "UN ") or string.find(nm, "NAVAL") or string.find(nm, "PATROL") then fid = "un"
        else fid = "syndicate" end
    end
    local tier = "med"
    if isBoss or string.find(nm, "DREADNOUGHT") or string.find(nm, "CRUISER") or string.find(nm, "WARDEN") then tier = "heavy"
    elseif string.find(nm, "INTERCEPTOR") or string.find(nm, "DART") or string.find(nm, "SKIFF") then tier = "light" end
    return Assets.ships[fid .. "_" .. tier] or Assets.ships.syndicate_med or Assets.ships.frigate
end

return Assets
