-- ============================================================================
-- src/hubs/earth.lua -- v5.8 HD Asset-Driven Baltimore Under-Port (112x84)
-- Real sliced PNG buildings, 5 elevated starship landing pads with solid
-- collision & boarding ramp, true-scale ships, 5 distinct ground zones,
-- Epstein statue fountain, scrappy market, power-armor guards & seated NPCs!
-- ============================================================================

local Data = require("src.data")
local S    = require("src.state")

local EarthHub = {}

EarthHub.COLS = 112
EarthHub.ROWS = 84

local function setGround(E, r1, c1, r2, c2, key)
    for r = math.max(1, r1), math.min(E.rows, r2) do
        for c = math.max(1, c1), math.min(E.cols, c2) do
            E.ground_grid[r][c] = key
        end
    end
end

local function fillMap(E, r1, c1, r2, c2, val)
    for r = math.max(1, r1), math.min(E.rows, r2) do
        for c = math.max(1, c1), math.min(E.cols, c2) do
            E.map[r][c] = val
        end
    end
end

local function addSpriteBuilding(E, cfg)
    local TS = Data.TILE_S
    fillMap(E, cfg.r1, cfg.c1, cfg.r2, cfg.c2, 16)
    E.map[cfg.door_r][cfg.door_c] = 19
    for ar = cfg.door_r + 1, math.min(E.rows - 1, cfg.door_r + 2) do
        for ac = math.max(2, cfg.door_c - 1), math.min(E.cols - 1, cfg.door_c + 1) do
            if E.map[ar][ac] == 0 or E.map[ar][ac] == 16 then E.map[ar][ac] = 14 end
        end
    end
    table.insert(E.buildings, {
        id = cfg.id, sprite_key = cfg.sprite_key,
        c1 = cfg.c1, r1 = cfg.r1, c2 = cfg.c2, r2 = cfg.r2,
        door_c = cfg.door_c, door_r = cfg.door_r,
        door_x = (cfg.door_c - 0.5) * TS, door_y = (cfg.door_r - 0.5) * TS,
        sign = cfg.sign, sub = cfg.sub or "", target = cfg.target,
        accent_col = cfg.accent, hide_sign = cfg.hide_sign or false,
        open_amt = 0
    })
end

local function addProp(E, sprite_key, cx, cy, solid_w, solid_h)
    local TS = Data.TILE_S
    table.insert(E.props, {
        sprite_key = sprite_key,
        x = cx * TS, y = cy * TS
    })
    if solid_w and solid_h then
        local c1 = math.floor(cx - solid_w * 0.5)
        local c2 = math.floor(cx + solid_w * 0.5)
        local r1 = math.floor(cy - solid_h)
        local r2 = math.floor(cy)
        fillMap(E, r1, c1, r2, c2, 1)
    end
end

local function addStaticNPC(E, sprite_key, cx, cy, name, role, chatter, p_idx)
    local TS = Data.TILE_S
    table.insert(E.static_npcs, {
        sprite_key = sprite_key,
        x = cx * TS, y = cy * TS,
        name = name, role = role, chatter = chatter, portrait_idx = p_idx or 3
    })
end

function EarthHub.build(E, hub, dist, opts)
    local TS = Data.TILE_S
    local PAL = Data.PAL
    local rows, cols = E.rows, E.cols

    E.ground_grid = {}
    E.props = {}
    E.static_npcs = {}
    E.dock_pads = {}
    E.fountain = nil
    E.dock_ships = nil

    for r = 1, rows do
        E.map[r] = {}
        E.ground_grid[r] = {}
        for c = 1, cols do
            E.map[r][c] = (r == 1 or r == rows or c == 1 or c == cols) and 1 or 0
            E.ground_grid[r][c] = "tile_asphalt"
        end
    end

    -- 5 DISTINCT URBAN GROUND ZONES
    setGround(E, 3, 30, 28, 86, "tile_dock")
    setGround(E, 33, 44, 51, 68, "tile_cobble")
    setGround(E, 28, 52, 34, 60, "tile_cobble")
    setGround(E, 51, 52, 57, 60, "tile_cobble")
    setGround(E, 40, 22, 44, 45, "tile_cobble")
    setGround(E, 40, 68, 44, 84, "tile_cobble")
    setGround(E, 30, 4, 51, 24, "tile_embassy")
    setGround(E, 4, 4, 28, 29, "tile_slum")
    setGround(E, 55, 22, 76, 68, "tile_slum")
    setGround(E, 4, 87, 30, 108, "tile_slum")

    -- NORTH: 5 LARGE ELEVATED STARSHIP LANDING PADS (SOLID PLATFORMS!)
    for c = 30, 86 do E.map[3][c] = 1; E.map[28][c] = 1 end
    for r = 3, 28 do E.map[r][30] = 1; E.map[r][86] = 1 end
    fillMap(E, 28, 44, 28, 50, 0)
    fillMap(E, 28, 62, 28, 68, 0)

    local padDefs = {
        { pad = "I",   c1 = 33, r1 = 6,  sprite = "un_light",    scale = 1.40, state = "PARKED",  is_player = false },
        { pad = "II",  c1 = 46, r1 = 6,  sprite = "opa_med",     scale = 1.25, state = "PARKED",  is_player = false },
        { pad = "III", c1 = 59, r1 = 6,  sprite = "corvette",    scale = 1.25, state = "PLAYER",  is_player = true  },
        { pad = "IV",  c1 = 72, r1 = 6,  sprite = "corpo_light", scale = 1.40, state = "PARKED",  is_player = false },
        { pad = "V",   c1 = 72, r1 = 18, sprite = "mcrn_light",  scale = 1.40, state = "AMBIENT", is_player = false }
    }
    for _, pd in ipairs(padDefs) do
        local c2, r2 = pd.c1 + 9, pd.r1 + 5
        fillMap(E, pd.r1, pd.c1, r2, c2, 1)
        table.insert(E.dock_pads, {
            pad = pd.pad, c1 = pd.c1, r1 = pd.r1, c2 = c2, r2 = r2,
            cx = (pd.c1 + 4.5) * TS, cy = (pd.r1 + 2.2) * TS,
            sprite = pd.sprite, scale = pd.scale, state = pd.state,
            is_player = pd.is_player, z = 0, t = 2.5
        })
        if pd.is_player then
            local dc = pd.c1 + 4
            local dr = r2
            E.map[dr][dc] = 19
            E.map[dr][dc + 1] = 19
            table.insert(E.buildings, {
                id = "DOCK", sprite_key = nil, skip_draw = true,
                c1 = pd.c1, r1 = pd.r1, c2 = c2, r2 = r2,
                door_c = dc, door_r = dr,
                door_x = (dc - 0.5) * TS, door_y = (dr - 0.5) * TS,
                sign = "PAD III // " .. S.getShipName(), sub = "BOARD AIRLOCK RAMP",
                target = "SHIP", accent_col = PAL.cyan, open_amt = 0
            })
        end
    end

    -- REAL PNG BUILDINGS
    addSpriteBuilding(E, {
        id = "SLUM_SHOP", sprite_key = "slum_tenement",
        c1 = 6, r1 = 6, c2 = 13, r2 = 12, door_c = 9, door_r = 12,
        sign = "SLUMS CONTRABAND", sub = "BLACK MKT & THUGS", target = "INT_SLUM_SHOP", accent = PAL.amber
    })
    addSpriteBuilding(E, {
        id = "SLUM_HIDEOUT", sprite_key = "slum_tenement",
        c1 = 17, r1 = 6, c2 = 24, r2 = 12, door_c = 20, door_r = 12,
        sign = "GANG HIDEOUT", sub = "1-ROOM BREACH", target = "SLUM_HIDEOUT", accent = PAL.warn
    })
    addSpriteBuilding(E, {
        id = "CANTINA", sprite_key = "sinking_keg",
        c1 = 14, r1 = 18, c2 = 22, r2 = 24, door_c = 17, door_r = 24,
        sign = "THE SINKING KEG", sub = "DIVEBAR // MIXED CREW", target = "INT_CANTINA", accent = PAL.amber, hide_sign = true
    })
    addSpriteBuilding(E, {
        id = "EMBASSY", sprite_key = "embassy",
        c1 = 6, r1 = 33, c2 = 15, r2 = 41, door_c = 11, door_r = 41,
        sign = "MARTIAN EMBASSY", sub = "MCRN RECRUITS / FIX REP", target = "INT_EMBASSY", accent = {0.88, 0.28, 0.24}
    })
    addSpriteBuilding(E, {
        id = "DEPOT", sprite_key = "chop_shop",
        c1 = 91, r1 = 7, c2 = 100, r2 = 14, door_c = 96, door_r = 14,
        sign = "SCRAPPER CHOP SHOP", sub = "PILOTS / MECHS / SHIPYARD", target = "INT_DEPOT", accent = PAL.console
    })
    addSpriteBuilding(E, {
        id = "TRANSIT", sprite_key = "maglev",
        c1 = 88, r1 = 35, c2 = 101, r2 = 42, door_c = 95, door_r = 42,
        sign = "EARTH MAG-LEV", sub = "LOCAL DISTRICTS", target = "TRANSIT_MODAL", accent = PAL.cyan
    })
    addSpriteBuilding(E, {
        id = "DUNGEON", sprite_key = "construction",
        c1 = 76, r1 = 56, c2 = 85, r2 = 65, door_c = 81, door_r = 65,
        sign = "CONSTRUCTION YARD", sub = "MAIN DUNGEON BREACH", target = "HUB_DUNGEON", accent = PAL.warn
    })

    -- CENTER: SOLOMON EPSTEIN BRONZE STATUE & WATER FOUNTAIN
    addProp(E, "fountain", 56, 44, 5, 4)

    -- SOUTH: SCRAPPY MARKETPLACE + DENSE URBAN CLUTTER
    addProp(E, "tent_rust",  36, 59, 3, 2)
    addProp(E, "tent_olive", 43, 59, 3, 2)
    addProp(E, "tent_rust",  50, 59, 3, 2)
    addProp(E, "tent_olive", 36, 68, 3, 2)
    addProp(E, "tent_rust",  43, 68, 3, 2)
    addProp(E, "tent_olive", 50, 68, 3, 2)
    addProp(E, "truck",      28, 60, 3, 2)
    addProp(E, "van",        29, 69, 3, 2)
    addProp(E, "truck",      62, 62, 3, 2)
    addProp(E, "camp",        10, 26, 3, 2)
    addProp(E, "camp",        38, 74, 3, 2)
    addProp(E, "camp",        64, 72, 3, 2)
    addProp(E, "wreck_car",   92, 22, 3, 1)
    addProp(E, "wreck_car",   99, 25, 3, 1)
    addProp(E, "crates",      36, 22, 1, 1)
    addProp(E, "crates",      54, 22, 1, 1)
    addProp(E, "crates",      90, 17, 1, 1)
    addProp(E, "crates",      67, 56, 1, 1)
    addProp(E, "barricade",   22, 37, 1, 1)
    addProp(E, "barricade",   22, 46, 1, 1)
    addProp(E, "barricade",   44, 30, 1, 1)
    addProp(E, "barricade",   68, 30, 1, 1)
    addProp(E, "barrel_fire", 15, 14, nil, nil)
    addProp(E, "barrel_fire", 26, 25, nil, nil)
    addProp(E, "barrel_fire", 33, 63, nil, nil)
    addProp(E, "barrel_fire", 57, 65, nil, nil)
    addProp(E, "barrel_fire", 71, 63, nil, nil)
    addProp(E, "trash",       14, 16, nil, nil)
    addProp(E, "trash",       25, 14, nil, nil)
    addProp(E, "trash",       33, 55, nil, nil)
    addProp(E, "trash",       47, 63, nil, nil)
    addProp(E, "trash",       55, 70, nil, nil)
    addProp(E, "trash",       73, 58, nil, nil)
    addProp(E, "trash",       88, 24, nil, nil)
    addProp(E, "streetlamp",  45, 36, nil, nil)
    addProp(E, "streetlamp",  67, 36, nil, nil)
    addProp(E, "streetlamp",  45, 49, nil, nil)
    addProp(E, "streetlamp",  67, 49, nil, nil)
    addProp(E, "streetlamp",  23, 41, nil, nil)
    addProp(E, "streetlamp",  85, 41, nil, nil)

    -- POWER-ARMOR EMBASSY GUARDS, UN DOCKYARD GUARDS & SEATED LOCALS
    addStaticNPC(E, "npc_mcrn_armor", 9,  43, "MCRN GOLIATH GUARD", "MARTIAN EMBASSY",
        "Keep your weapon holstered on Martian soil, Earther. Diplomatic business only inside.", 6)
    addStaticNPC(E, "npc_mcrn_armor", 13, 43, "MCRN GOLIATH GUARD", "MARTIAN EMBASSY",
        "Order ends at the edge of our white stone. Step inside if you need your MCRN transponder cleared.", 6)
    addStaticNPC(E, "npc_un_guard",   45, 29, "UN PORT SECURITY", "DOCKYARD GATE",
        "Pad III is clear for your corvette, spacer. Keep the market crowd off the tarmac.", 4)
    addStaticNPC(E, "npc_un_guard",   67, 29, "UN PORT SECURITY", "DOCKYARD GATE",
        "Watch the blast line on Pad V -- Martian courier shuttle cycles in and out every few minutes.", 4)
    addStaticNPC(E, "npc_vendor",     37, 61, "MARKET VENDOR", "SCRAPPY MARKET",
        "Hydro-greens, patched vac-seals, salvaged copper. Barely making Basic out here.", 3)
    addStaticNPC(E, "npc_vendor",     49, 61, "SCRAP HAWKER", "SCRAPPY MARKET",
        "If you need real firepower or muscle, head up to the Highrise Slums north of the Keg.", 3)
    addStaticNPC(E, "npc_homeless",   12, 27, "BALTIMORE DRIFTER", "SLUM CAMP",
        "Used to weld hull plates before automation took the yards. Got a spare credit?", 3)
    addStaticNPC(E, "npc_homeless",   41, 74, "SEAWALL CAMPER", "SOUTH MARKET",
        "Stay out of the construction site southeast unless you brought armor. Gang squatters took over.", 3)
    addStaticNPC(E, "npc_dockworker", 90, 16, "OFF-SHIFT MECHANIC", "CHOP SHOP YARD",
        "Chief Rigby inside hires out the best pilots and mechanics on Earth. Don't trust Divebar hires.", 5)
    addStaticNPC(E, "npc_dockworker", 51, 47, "PORT LOADER", "EPSTEIN PLAZA",
        "Solomon Epstein gave humanity the stars... and left half of Baltimore sitting in the rain.", 3)
    addStaticNPC(E, "npc_slum_local", 16, 14, "SLUM LOOKOUT", "HIGHRISE SLUMS",
        "Contraband store is on the left. Gang hideout on the right -- walk in there armed.", 2)
    addStaticNPC(E, "npc_slum_local", 24, 25, "KEG REGULAR", "THE SINKING KEG",
        "Cheap synth-ale and desperate crews inside. Half of 'em can fly, the other half can shoot.", 1)

    E.walkers = {}
    local crowdRoutes = {
        {34, 63, 54, 63, 0, 3, "Market Shopper"},
        {46, 37, 66, 37, 2, 3, "Courtyard Spacer"},
        {46, 48, 66, 48, 1, 3, "Baltimore Local"},
        {38, 25, 68, 25, 4, 5, "Dock Tech"},
        {24, 42, 42, 42, 3, 4, "Embassy Courier"},
        {70, 42, 86, 42, 0, 3, "Mag-Lev Commuter"},
        {10, 15, 26, 15, 2, 3, "Slum Resident"}
    }
    for idx, r in ipairs(crowdRoutes) do
        local sx = (r[1] + (r[3] - r[1]) * 0.5) * TS
        local sy = (r[2] + (r[4] - r[2]) * 0.5) * TS
        table.insert(E.walkers, {
            x = sx, y = sy, ax = r[1] * TS, ay = r[2] * TS, bx = r[3] * TS, by = r[4] * TS,
            toB = (idx % 2 == 0), spd = 34 + (idx % 3) * 8, pause_t = 1.0,
            dx = 0, dy = 1, moving = false, npc_idx = r[5], portrait_idx = r[6],
            name = r[7], role = "BALTIMORE LOCAL", line_idx = idx
        })
    end

    if opts.spawn_x and opts.spawn_y then
        E.player.x, E.player.y = opts.spawn_x, opts.spawn_y
        E.player.dx, E.player.dy = 0, 1
    else
        E.player.x = 63.0 * TS
        E.player.y = 13.5 * TS
        E.player.dx, E.player.dy = 0, 1
    end
end

return EarthHub
