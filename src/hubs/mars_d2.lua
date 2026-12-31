-- ============================================================================
-- src/hubs/mars_d2.lua -- v6.0 HD Mariner Valley Foundry (MARS_D2, 112x84)
-- Working-class red-dust shipyard district contrasting Olympus Military Dome:
-- 4 elevated landing pads, twin-track Railgun Test Gantry spine, civilian
-- Terraforming Atmospheric Processor plaza, Red Dust Canteen, Vallis Shipyard,
-- MCRN Frontier Office, Abandoned Rail Bunker (DNG_MARS_2), Smuggler Ore Shaft
-- (MARS_SHAFT), dense worker dwellings & stalls, sentries & patrol walkers.
-- ============================================================================

local Data = require("src.data")
local S    = require("src.state")

local MarsD2Hub = {}

MarsD2Hub.COLS = 112
MarsD2Hub.ROWS = 84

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

function MarsD2Hub.build(E, hub, dist, opts)
    local TS = Data.TILE_S
    local PAL = Data.PAL
    local rows, cols = E.rows, E.cols

    E.asset_ns = "mars2"
    E.hub_style = "MARS_D2"
    E.pad_sprite = "mars_pad"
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
            E.map[r][c] = (r <= 3 or r >= 81 or c <= 4 or c >= 109) and 1 or 0
            E.ground_grid[r][c] = "tile_canyon_dirt"
        end
    end

    -- 5 DISTINCT FRONTIER GROUND ZONES
    setGround(E, 5, 14, 26, 98, "tile_tarmac")
    setGround(E, 28, 6, 40, 106, "tile_rail_gravel")
    setGround(E, 42, 68, 72, 106, "tile_foundry_plate")
    setGround(E, 42, 6, 62, 34, "tile_foundry_plate")
    setGround(E, 44, 36, 70, 66, "tile_civ_concrete")
    setGround(E, 26, 52, 44, 60, "tile_civ_concrete")
    setGround(E, 48, 30, 54, 72, "tile_civ_concrete")

    -- CANYON CLIFF ROCK RIM (solid perimeter framing)
    for _, rx in ipairs({4, 10, 99, 106}) do
        addProp(E, "canyon_rock", rx, 8.5, 4, 2)
        addProp(E, "canyon_rock", rx, 19.5, 4, 2)
    end
    for _, rx in ipairs({5, 12, 22, 34, 44, 62, 74, 86, 98, 106}) do
        addProp(E, "canyon_rock", rx, 82.0, 4, 2)
    end
    for _, ry in ipairs({48, 60, 72}) do
        addProp(E, "canyon_rock", 3.5, ry, 3, 2)
        addProp(E, "canyon_rock", 108.5, ry, 3, 2)
    end

    -- NORTH: 4 INDUSTRIAL ELEVATED LANDING PADS (reusing mars_pad!)
    local padDefs = {
        { pad = "I",   c1 = 19, r1 = 9, sprite = "opa_med",    scale = 1.25, state = "PARKED",  is_player = false },
        { pad = "II",  c1 = 39, r1 = 9, sprite = "pmc_light",  scale = 1.35, state = "PARKED",  is_player = false },
        { pad = "III", c1 = 61, r1 = 9, sprite = "corvette",   scale = 1.25, state = "PLAYER",  is_player = true  },
        { pad = "IV",  c1 = 81, r1 = 9, sprite = "mcrn_light", scale = 1.35, state = "AMBIENT", is_player = false }
    }
    for _, pd in ipairs(padDefs) do
        local c2, r2 = pd.c1 + 9, pd.r1 + 5
        fillMap(E, pd.r1, pd.c1, r2, c2, 1)
        table.insert(E.dock_pads, {
            pad = pd.pad, c1 = pd.c1, r1 = pd.r1, c2 = c2, r2 = r2,
            cx = (pd.c1 + 4.5) * TS, cy = (pd.r1 + 2.2) * TS,
            sprite = pd.sprite, scale = pd.scale, state = pd.state,
            is_player = pd.is_player, z = 0, t = 3.2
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

    -- Dockyard support gear & barricades
    addProp(E, "crane_yellow", 15.5, 22.0, 2, 2)
    addProp(E, "crane_yellow", 96.5, 22.0, 2, 2)
    addProp(E, "fuel_tanks",   34.0, 23.0, 3, 2)
    addProp(E, "fuel_tanks",   101.0, 23.5, 3, 2)
    addProp(E, "ore_crawler",  78.0, 23.5, 4, 2)
    addProp(E, "ammo_pallet",  56.0, 22.0, 1, 1)
    addProp(E, "ammo_pallet",  24.0, 23.0, 1, 1)
    addProp(E, "holo_sign_post", 61.5, 22.5, 1, 1)
    for _, bx in ipairs({19, 39, 48, 64, 72, 91}) do
        addProp(E, "barricade_mcrn", bx, 26.2, 2, 1)
    end

    -- RAILGUN TEST GANTRY SPINE (horizontal twin track drawn in ui.lua!)
    addProp(E, "railgun_gantry", 32.0, 35.8, 8, 3)
    addProp(E, "railgun_gantry", 76.0, 35.8, 8, 3)
    addProp(E, "crane_yellow",   45.0, 38.8, 2, 2)
    addProp(E, "crane_yellow",   90.0, 38.8, 2, 2)
    addProp(E, "ammo_pallet",    20.0, 38.5, 1, 1)
    addProp(E, "ammo_pallet",    63.0, 38.5, 1, 1)
    addProp(E, "fuel_tanks",     13.0, 38.5, 3, 2)

    -- HERO INTERACTIVE BUILDINGS (walkable interiors + transit + 2 dungeons)
    addSpriteBuilding(E, {
        id = "OFFICE", sprite_key = "frontier_office",
        c1 = 16, r1 = 44, c2 = 24, r2 = 49, door_c = 20, door_r = 49,
        sign = "MCRN FRONTIER OFFICE", sub = "ESCORT & SALVAGE JOBS", target = "INT_MARS_FRONTIER", accent = {0.88, 0.28, 0.24}
    })
    addSpriteBuilding(E, {
        id = "TRANSIT", sprite_key = "mars_maglev",
        c1 = 15, r1 = 55, c2 = 26, r2 = 61, door_c = 21, door_r = 61,
        sign = "MARS MAG-LEV", sub = "OLYMPUS DOME LINE", target = "TRANSIT_MODAL", accent = PAL.cyan
    })
    addSpriteBuilding(E, {
        id = "CANTINA", sprite_key = "red_dust_canteen",
        c1 = 37, r1 = 64, c2 = 45, r2 = 68, door_c = 41, door_r = 68,
        sign = "RED DUST CANTEEN", sub = "MINERS, CREW & FIXER", target = "INT_MARS_CANTEEN", accent = PAL.amber
    })
    addSpriteBuilding(E, {
        id = "DEPOT", sprite_key = "vallis_shipyard",
        c1 = 76, r1 = 45, c2 = 85, r2 = 50, door_c = 81, door_r = 50,
        sign = "VALLIS SHIPYARD", sub = "PATCHES, MODS & HULLS", target = "INT_VALLIS_YARD", accent = PAL.console
    })
    addSpriteBuilding(E, {
        id = "DUNGEON", sprite_key = "rail_bunker",
        c1 = 91, r1 = 65, c2 = 100, r2 = 71, door_c = 96, door_r = 71,
        sign = "ABANDONED RAIL BUNKER", sub = "MAIN DUNGEON BREACH", target = "HUB_DUNGEON", accent = PAL.warn
    })
    addSpriteBuilding(E, {
        id = "MARS_SHAFT", sprite_key = "ore_shaft",
        c1 = 19, r1 = 65, c2 = 25, r2 = 71, door_c = 22, door_r = 71,
        sign = "SMUGGLER ORE SHAFT", sub = "1-ROOM BREACH", target = "MARS_SHAFT", accent = PAL.warn
    })

    -- CENTERPIECE: CIVILIAN TERRAFORMING ATMOSPHERIC PROCESSOR TOWER
    addProp(E, "terraform_tower", 51.0, 56.5, 5, 4)

    -- CIVILIAN PLAZA GREEN OASIS, BENCHES & LAMPS
    for _, p in ipairs({
        {41.5, 49.5}, {60.5, 49.5}, {41.5, 62.5}, {60.5, 62.5}
    }) do addProp(E, "hydro_planter", p[1], p[2], 2, 1) end
    for _, p in ipairs({
        {46.0, 62.0}, {56.0, 62.0}, {46.0, 49.0}, {56.0, 49.0}
    }) do addProp(E, "rec_bench", p[1], p[2], 2, 1) end
    for _, p in ipairs({
        {43.0, 56.0}, {59.0, 56.0}, {36.0, 47.0}, {66.0, 47.0},
        {36.0, 65.0}, {66.0, 65.0}, {72.0, 43.0}, {102.0, 43.0}
    }) do addProp(E, "dome_lamp", p[1], p[2], nil, nil) end

    -- NON-INTERACTIVE CIVILIAN & INDUSTRIAL INFILL (solid visual storytelling)
    addProp(E, "comm_dish",        10.0, 48.0, 2, 1)
    addProp(E, "power_substation", 10.5, 69.5, 6, 4)
    addProp(E, "fuel_tanks",       11.5, 76.0, 3, 2)
    addProp(E, "apc_rover",        29.0, 50.5, 3, 2)
    addProp(E, "holo_sign_post",   30.5, 61.0, 1, 1)
    addProp(E, "vending_kiosk",    29.5, 58.0, 1, 1)

    addProp(E, "cafe_tables",      48.5, 69.5, 2, 1)
    addProp(E, "noodle_cart_mars", 53.5, 68.8, 3, 1)
    addProp(E, "supply_shop",      59.5, 68.5, 4, 2)
    addProp(E, "vending_kiosk",    37.5, 60.0, 1, 1)
    addProp(E, "holo_sign_post",   64.5, 60.0, 1, 1)

    -- Dense south worker dwelling village
    addProp(E, "worker_shack_a",   30.0, 74.5, 5, 3)
    addProp(E, "worker_shack_b",   39.0, 76.5, 5, 3)
    addProp(E, "worker_shack_a",   49.0, 76.8, 5, 3)
    addProp(E, "worker_shack_b",   58.0, 76.5, 5, 3)
    addProp(E, "worker_shack_a",   68.0, 75.8, 5, 3)
    addProp(E, "worker_shack_b",   77.0, 76.5, 5, 3)
    addProp(E, "noodle_cart_mars", 43.5, 73.2, 3, 1)
    addProp(E, "terraform_vent",   34.5, 65.5, 2, 1)
    addProp(E, "terraform_vent",   23.0, 74.0, 2, 1)

    -- East shipyard & fuel yard infill
    addProp(E, "fuel_tanks",       97.5, 48.0, 3, 2)
    addProp(E, "crane_yellow",     99.5, 56.0, 2, 2)
    addProp(E, "ore_crawler",      74.0, 54.5, 4, 2)
    addProp(E, "hab_barracks",     76.5, 60.5, 7, 3)
    addProp(E, "supply_shop",      95.5, 61.5, 4, 2)
    addProp(E, "power_substation", 86.0, 61.5, 6, 4)
    addProp(E, "ammo_pallet",      86.0, 53.5, 1, 1)
    addProp(E, "ammo_pallet",      17.0, 71.5, 1, 1)
    addProp(E, "barricade_mcrn",   71.0, 49.0, 1, 1)
    addProp(E, "barricade_mcrn",   89.5, 72.8, 1, 1)
    addProp(E, "ore_crawler",      84.5, 69.5, 4, 2)

    -- STATIC Y-SORTED NPCs & SENTRIES (role-appropriate Mariner Valley chatter)
    addStaticNPC(E, "npc_mcrn_armor",   15.5, 50.5, "FRONTIER SENTRY", "MCRN OUTPOST",
        "Different rules down in the valley, earther. Stay clear of the live railgun coils.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   24.5, 50.5, "FRONTIER SENTRY", "MCRN OUTPOST",
        "Report any missing capacitor crates straight to the Frontier Office.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   89.0, 70.5, "BUNKER GUARD", "RAIL BUNKER",
        "Decommissioned line? Sure. Except the blast doors keep cycling open on their own.", 6)
    addStaticNPC(E, "npc_smelter_boss", 71.0, 39.2, "FOREMAN BRIGGS", "RAILGUN GANTRY",
        "Two orbital barrels behind schedule and half the capacitors walked off last shift.", 5)
    addStaticNPC(E, "npc_smelter_boss", 75.5, 51.8, "YARD BOSS", "VALLIS SHIPYARD",
        "We don't polish hulls like Olympus Dome. We weld them thick enough to survive a rail shot.", 5)
    addStaticNPC(E, "npc_smelter_boss", 49.5, 70.8, "OFF-SHIFT WELDER", "CANTEEN PATIO",
        "Best cold synth-beer south of the dome. Just mind the red grit in your teeth.", 5)
    addStaticNPC(E, "npc_union_rep",    46.5, 58.2, "MARINER STEWARD", "TERRAFORM PLAZA",
        "That scrubber keeps our kids breathing clean. Navy gets the marble; we get the work.", 3)
    addStaticNPC(E, "npc_union_rep",    89.0, 52.0, "DOCK STEWARD", "SHIPYARD GATE",
        "Union backs honest haulers. Cross a scab crew and your hull patches suddenly double in price.", 3)
    addStaticNPC(E, "npc_canyon_miner", 55.5, 58.2, "CANYON MINER", "TERRAFORM PLAZA",
        "Ten-hour shifts on the basalt cut. Five minutes listening to that water makes it worth it.", 2)
    addStaticNPC(E, "npc_canyon_miner", 26.8, 71.8, "SHAFT SPOTTER", "ORE SHAFT RIM",
        "Smugglers fenced a crate of hot railgun coils down that timber shaft. Go in armed.", 2)
    addStaticNPC(E, "npc_foundry_tech", 38.0, 39.2, "GANTRY TECH", "TEST TRACK",
        "Keep clear of the induction rails when the yellow beacons strobe.", 5)
    addStaticNPC(E, "npc_foundry_tech", 58.5, 70.0, "SUIT REPAIRER", "SUPPLY STALL",
        "Patching vac-seals, air scrubbers, and cracked visors. No Navy credit slips.", 5)
    addStaticNPC(E, "npc_dust_runner",  13.5, 62.0, "DOME COMMUTER", "MAG-LEV PLATFORM",
        "Olympus Dome train rolls out every five minutes. Leave your red boots at the airlock.", 2)
    addStaticNPC(E, "npc_dust_runner",  45.0, 70.0, "CANTEEN REGULAR", "RED DUST CANTEEN",
        "Fixer inside buys clean salvage and quiet hands. Ask for the bounty board.", 1)

    -- PATROLLING WALKERS
    E.walkers = {}
    local crowdRoutes = {
        {38.0, 52.0, 64.0, 52.0, 2, 3, "Foundry Resident"},
        {40.0, 63.0, 62.0, 63.0, 4, 5, "Shift Tech"},
        {26.0, 51.0, 36.0, 51.0, 0, 3, "Mag-Lev Rider"},
        {70.0, 53.0, 92.0, 53.0, 4, 5, "Shipyard Hand"},
        {28.0, 25.0, 78.0, 25.0, 4, 5, "Pad Crew"},
        {34.0, 71.0, 64.0, 71.0, 2, 3, "Off-Shift Miner"},
        {16.0, 39.0, 60.0, 39.0, 4, 5, "Track Inspector"}
    }
    for idx, r in ipairs(crowdRoutes) do
        local sx = (r[1] + (r[3] - r[1]) * 0.5) * TS
        local sy = (r[2] + (r[4] - r[2]) * 0.5) * TS
        table.insert(E.walkers, {
            x = sx, y = sy, ax = r[1] * TS, ay = r[2] * TS, bx = r[3] * TS, by = r[4] * TS,
            toB = (idx % 2 == 0), spd = 34 + (idx % 3) * 7, pause_t = 0.9,
            dx = 0, dy = 1, moving = false, npc_idx = r[5], portrait_idx = r[6],
            name = r[7], role = "MARINER VALLEY LOCAL", line_idx = idx
        })
    end

    if opts.spawn_x and opts.spawn_y then
        E.player.x, E.player.y = opts.spawn_x, opts.spawn_y
        E.player.dx, E.player.dy = 0, 1
    else
        E.player.x = 65.5 * TS
        E.player.y = 17.8 * TS
        E.player.dx, E.player.dy = 0, 1
    end
end

return MarsD2Hub
