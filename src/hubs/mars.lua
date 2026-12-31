-- ============================================================================
-- src/hubs/mars.lua -- v5.9 HD Olympus Military Dome (MARS_D1, 112x84)
-- Brutalist MCRN naval concourse with 4 symmetrical elevated landing pads,
-- Security Checkpoint, Holographic Obelisk Plaza, 5 ground zones, 6 hero
-- interactive structures (incl. OPA Capacitor Lockup breach), 14 solid
-- non-interactive urban infill buildings/props, sentries & patrol walkers.
-- ============================================================================

local Data = require("src.data")
local S    = require("src.state")

local MarsHub = {}

MarsHub.COLS = 112
MarsHub.ROWS = 84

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
        name = name, role = role, chatter = chatter, portrait_idx = p_idx or 6
    })
end

function MarsHub.build(E, hub, dist, opts)
    local TS = Data.TILE_S
    local PAL = Data.PAL
    local rows, cols = E.rows, E.cols

    E.asset_ns = "mars"
    E.hub_style = "MARS_D1"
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
            E.map[r][c] = (r <= 4 or r >= 80 or c <= 5 or c >= 108) and 1 or 0
            E.ground_grid[r][c] = "tile_regolith"
        end
    end

    -- 5 DISTINCT MARTIAN GROUND ZONES (order-to-utility storytelling)
    setGround(E, 5, 6, 79, 107, "tile_parade")
    setGround(E, 6, 16, 28, 96, "tile_tarmac")
    setGround(E, 6, 6, 28, 15, "tile_service")
    setGround(E, 6, 97, 28, 107, "tile_service")
    setGround(E, 30, 70, 55, 106, "tile_service")
    setGround(E, 58, 70, 78, 106, "tile_service")
    setGround(E, 30, 7, 45, 42, "tile_command")
    setGround(E, 62, 7, 78, 42, "tile_regolith")
    setGround(E, 44, 7, 51, 106, "tile_parade")
    setGround(E, 28, 48, 77, 64, "tile_parade")
    setGround(E, 39, 43, 55, 69, "tile_command")

    -- NORTH: 4 SYMMETRICAL ELEVATED STARSHIP LANDING PADS (10x6.7 solid platforms)
    local padDefs = {
        { pad = "I",   c1 = 20, r1 = 10, sprite = "mcrn_med",   scale = 1.25, state = "PARKED",  is_player = false },
        { pad = "II",  c1 = 39, r1 = 10, sprite = "un_light",   scale = 1.35, state = "PARKED",  is_player = false },
        { pad = "III", c1 = 63, r1 = 10, sprite = "corvette",   scale = 1.25, state = "PLAYER",  is_player = true  },
        { pad = "IV",  c1 = 82, r1 = 10, sprite = "mcrn_light", scale = 1.35, state = "AMBIENT", is_player = false }
    }
    for _, pd in ipairs(padDefs) do
        local c2, r2 = pd.c1 + 9, pd.r1 + 5
        fillMap(E, pd.r1, pd.c1, r2, c2, 1)
        table.insert(E.dock_pads, {
            pad = pd.pad, c1 = pd.c1, r1 = pd.r1, c2 = c2, r2 = r2,
            cx = (pd.c1 + 4.5) * TS, cy = (pd.r1 + 2.2) * TS,
            sprite = pd.sprite, scale = pd.scale, state = pd.state,
            is_player = pd.is_player, z = 0, t = 3.0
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

    -- Dockyard perimeter barricades (walk around, open Parade Spine gate at c51..61)
    for _, bx in ipairs({19, 32, 37, 46, 66, 75, 81, 93}) do
        addProp(E, "barricade_mcrn", bx, 27.6, 2, 1)
    end
    addProp(E, "guard_checkpoint", 56, 29.0, nil, nil)
    -- Solid flank guard towers on checkpoint while leaving central archway walkable!
    fillMap(E, 25, 51, 28, 53, 1)
    fillMap(E, 25, 59, 28, 61, 1)

    -- HERO INTERACTIVE BUILDINGS (walkable interiors + dungeons + transit)
    addSpriteBuilding(E, {
        id = "OFFICE", sprite_key = "naval_cmd",
        c1 = 21, r1 = 35, c2 = 30, r2 = 41, door_c = 26, door_r = 41,
        sign = "MCRN NAVAL COMMAND", sub = "CONTRACTS & REP", target = "INT_MCRN_CMD", accent = {0.88, 0.28, 0.24}
    })
    addSpriteBuilding(E, {
        id = "CANTINA", sprite_key = "war_mess",
        c1 = 21, r1 = 52, c2 = 29, r2 = 57, door_c = 25, door_r = 57,
        sign = "WAR COLLEGE MESS", sub = "MCRN CREW & FIXER", target = "INT_WAR_MESS", accent = PAL.amber
    })
    addSpriteBuilding(E, {
        id = "MARS_LOCKUP", sprite_key = "opa_lockup",
        c1 = 19, r1 = 68, c2 = 26, r2 = 73, door_c = 23, door_r = 73,
        sign = "OPA CAPACITOR LOCKUP", sub = "1-ROOM BREACH", target = "MARS_LOCKUP", accent = PAL.warn
    })
    addSpriteBuilding(E, {
        id = "DEPOT", sprite_key = "mcrn_depot",
        c1 = 80, r1 = 34, c2 = 89, r2 = 40, door_c = 85, door_r = 40,
        sign = "MCRN LOGISTICS DEPOT", sub = "ARMOR, MODS & SHIPYARD", target = "INT_MCRN_DEPOT", accent = PAL.console
    })
    addSpriteBuilding(E, {
        id = "TRANSIT", sprite_key = "mars_maglev",
        c1 = 80, r1 = 47, c2 = 92, r2 = 53, door_c = 86, door_r = 53,
        sign = "MARS MAG-LEV", sub = "MARINER VALLEY LINE", target = "TRANSIT_MODAL", accent = PAL.cyan
    })
    addSpriteBuilding(E, {
        id = "DUNGEON", sprite_key = "silo_hatch",
        c1 = 83, r1 = 66, c2 = 92, r2 = 71, door_c = 88, door_r = 71,
        sign = "SUB-SURFACE SILO", sub = "MAIN DUNGEON BREACH", target = "HUB_DUNGEON", accent = PAL.warn
    })

    -- CENTERPIECE: HOLOGRAPHIC MARTIAN REPUBLIC OBELISK
    addProp(E, "mars_monument", 56, 48.8, 4, 3)

    -- NON-INTERACTIVE URBAN INFILL BUILDINGS (solid collision, visual storytelling)
    -- North dockyard flanks
    addProp(E, "civic_office",     10.5, 15.0, 6, 4)
    addProp(E, "hab_barracks",     10.5, 24.5, 7, 3)
    addProp(E, "hab_barracks",    101.5, 15.0, 7, 3)
    addProp(E, "power_substation",101.5, 24.5, 6, 4)

    -- Northwest Command Quarter (officer tower + med-clinic)
    addProp(E, "officer_tower",    10.5, 38.5, 4, 4)
    addProp(E, "med_clinic",       38.0, 41.0, 6, 4)

    -- West-Mid Mess Strip (apartments, ramen bar, corner synth-coffee cafe)
    addProp(E, "hab_block_crimson", 11.0, 57.0, 6, 4)
    addProp(E, "ramen_shop",        17.5, 56.8, 4, 4)
    addProp(E, "cafe_martian",      38.0, 56.8, 5, 3)

    -- Southwest Utility / Substation next to OPA Lockup
    addProp(E, "power_substation",  11.5, 72.5, 6, 4)
    addProp(E, "hab_barracks",      35.5, 72.5, 7, 3)

    -- Northeast Logistics Support Blocks
    addProp(E, "hab_barracks",      74.0, 39.2, 7, 3)
    addProp(E, "officer_tower",    100.5, 39.5, 4, 4)

    -- East-Mid Mag-Lev Concourse (ramen nudged clear of Mag-Lev rail stub!)
    addProp(E, "cafe_martian",      73.8, 53.2, 5, 3)
    addProp(E, "civic_office",     101.8, 53.5, 6, 4)
    addProp(E, "ramen_shop",        97.8, 60.0, 4, 4)

    -- Southeast Silo Garrison & Field Triage
    addProp(E, "med_clinic",        74.5, 65.5, 6, 4)
    addProp(E, "power_substation", 101.5, 66.5, 6, 4)
    addProp(E, "hab_block_crimson",101.0, 75.8, 6, 4)

    -- South Parade Spine framing hab blocks
    addProp(E, "hab_block_crimson", 43.0, 75.5, 6, 4)
    addProp(E, "hab_block_crimson", 69.0, 75.5, 6, 4)

    -- STREET DRESSING, SIGNAGE, PLANTERS, BENCHES, VEHICLES & DEFENSE PROPS
    for _, p in ipairs({
        {45.5, 42.5}, {66.5, 42.5}, {45.5, 53.5}, {66.5, 53.5},
        {17.0, 42.2}, {34.5, 42.2}, {12.0, 60.0}, {43.5, 59.8}, {90.0, 55.6}
    }) do addProp(E, "hydro_planter", p[1], p[2], 2, 1) end

    for _, p in ipairs({
        {51.5, 42.2}, {60.5, 42.2}, {51.5, 53.2}, {60.5, 53.2},
        {11.5, 42.5}, {24.5, 60.0}, {85.0, 55.6}, {65.2, 71.0}
    }) do addProp(E, "rec_bench", p[1], p[2], 2, 1) end

    for _, p in ipairs({
        {38.0, 59.8}, {33.8, 59.8}, {74.0, 55.8}
    }) do addProp(E, "cafe_tables", p[1], p[2], 2, 1) end

    for _, p in ipairs({
        {50.0, 22.0}, {33.2, 56.0}, {80.5, 55.0}, {46.8, 71.0}
    }) do addProp(E, "vending_kiosk", p[1], p[2], 1, 1) end

    for _, p in ipairs({
        {62.0, 22.5}, {42.2, 42.0}, {71.0, 42.5}, {70.5, 54.2}, {47.0, 64.5}, {65.0, 64.5}
    }) do addProp(E, "holo_sign_post", p[1], p[2], 1, 1) end

    for _, p in ipairs({
        {31.8, 43.2}, {44.5, 56.2}, {45.2, 48.0}, {66.8, 48.0}, {93.5, 55.6}
    }) do addProp(E, "news_terminal", p[1], p[2], 1, 1) end

    for _, bx in ipairs({49.2, 62.8}) do
        for _, by in ipairs({34, 40, 56, 63, 70}) do
            addProp(E, "banner_crimson", bx, by, nil, nil)
        end
        for _, ly in ipairs({36.5, 47.0, 59.5, 67.5}) do
            addProp(E, "dome_lamp", bx, ly, nil, nil)
        end
    end

    -- AA Turrets (south pair nudged inward off hab doorways!)
    for _, p in ipairs({
        {44.5, 33.0}, {67.5, 33.0}, {50.5, 76.0}, {61.5, 76.0}, {72.5, 60.5}, {102.0, 60.0}
    }) do addProp(E, "aa_turret", p[1], p[2], 2, 1) end

    -- APC Motorpool & Dockyard Support
    for _, p in ipairs({
        {28.0, 23.0}, {84.0, 23.0}, {44.5, 37.5}, {67.5, 37.5}, {76.0, 42.2}, {42.5, 68.5}, {75.0, 73.5}
    }) do addProp(E, "apc_rover", p[1], p[2], 3, 2) end

    for _, p in ipairs({
        {16.5, 35.5}, {35.0, 35.5}, {94.5, 33.8}
    }) do addProp(E, "comm_dish", p[1], p[2], 2, 1) end

    for _, p in ipairs({
        {21.0, 22.5}, {35.0, 22.5}, {77.0, 22.5}, {91.0, 22.5},
        {92.5, 37.0}, {95.0, 40.5}, {28.0, 70.0}, {16.5, 69.5}, {77.5, 75.2}
    }) do addProp(E, "ammo_pallet", p[1], p[2], 1, 1) end

    for _, p in ipairs({
        {10.5, 76.5}, {18.0, 76.5}, {95.5, 66.5}
    }) do addProp(E, "terraform_vent", p[1], p[2], 2, 1) end

    for _, p in ipairs({
        {30.5, 74.8}, {40.5, 75.0}, {83.0, 75.0}, {93.0, 75.0}
    }) do addProp(E, "barricade_mcrn", p[1], p[2], 1, 1) end

    -- STATIC Y-SORTED SENTRIES & MARTIAN LOCALS (role-appropriate chatter)
    addStaticNPC(E, "npc_mcrn_armor",   51.5, 30.0, "MCRN GATE SENTRY", "CHECKPOINT ALPHA",
        "Keep your transponder hot and weapons stowed past the gate, spacer. Welcome to Olympus Dome.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   60.5, 30.0, "MCRN GATE SENTRY", "CHECKPOINT ALPHA",
        "If you're here for salvage work, keep clear of the Parade Spine during cadet drills.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   21.5, 42.5, "MCRN COMMAND GUARD", "NAVAL COMMAND",
        "Cmdr. Lind takes contract briefings inside. Stand clear of the tactical wall map.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   30.5, 42.5, "MCRN COMMAND GUARD", "NAVAL COMMAND",
        "Zero tolerance for unregistered weapons inside the red concrete, earther.", 6)
    addStaticNPC(E, "npc_mcrn_armor",   80.5, 72.8, "SILO GUARD", "SUB-SURFACE SILO",
        "Live ordnance shafts below. Don't drop down that hatch unless you're cleared and armored.", 6)
    addStaticNPC(E, "npc_mcrn_officer", 26.0, 43.3, "LT. VARGAS", "DUTY OFFICER",
        "Anti-OPA patrols are pulling double shifts. Someone's smuggling railgun capacitors out of the south grid.", 6)
    addStaticNPC(E, "npc_mess_steward", 30.0, 58.6, "MESS RUNNER", "WAR COLLEGE MESS",
        "Coffee shop across the walk serves better brew, but Steward Reyes has the freshest crew leads.", 3)
    addStaticNPC(E, "npc_foundry_tech", 82.0, 40.8, "BAY TECHNICIAN", "LOGISTICS DEPOT",
        "Quartermaster Voss keeps the best legal railgun mounts on Mars. Pricy, but zero recoil drift.", 5)
    addStaticNPC(E, "npc_foundry_tech", 13.0, 74.2, "GRID ENGINEER", "POWER SUBSTATION",
        "Three voltage dips this week right behind that rusted lockup. Somebody's tapping our capacitor bus.", 5)
    addStaticNPC(E, "npc_foundry_tech", 77.5, 70.2, "SILO TECH", "HAZARD APRON",
        "Field clinic's right behind us if those automated sentry drones chew up your plates.", 5)
    addStaticNPC(E, "npc_dust_runner",  27.5, 73.8, "VALLEY INFORMANT", "UTILITY RIM",
        "Keep your voice down. That shed's full of hot OPA railgun capacitors -- walk in loaded.", 2)
    addStaticNPC(E, "npc_dust_runner",  79.0, 54.4, "MARINER COMMUTER", "MAG-LEV PLATFORM",
        "Next train drops into Mariner Valley Foundry in four minutes. Better bring dust goggles.", 2)
    addStaticNPC(E, "npc_dust_runner",  18.2, 59.2, "NOODLE REGULAR", "RAMEN STRIP",
        "Best synth-broth under the dome. Half the off-shift mechanics eat here before hitting the yards.", 3)
    addStaticNPC(E, "npc_mcrn_cadet",   36.5, 42.6, "MCRN CADET", "ACADEMY DETAIL",
        "Obelisk rings go gold every dawn cycle. First time seeing Mars from inside the dome?", 6)

    -- PATROLLING WALKERS (parade spine cadets, commuters, techs)
    E.walkers = {}
    local crowdRoutes = {
        {52.5, 51.2, 52.5, 69.5, 3, 6, "MCRN Cadet"},
        {59.5, 69.5, 59.5, 51.2, 3, 6, "MCRN Cadet"},
        {56.0, 59.0, 56.0, 72.0, 3, 6, "Parade Officer"},
        {14.0, 46.5, 42.0, 46.5, 4, 5, "Med-Clinic Aide"},
        {70.0, 46.5, 96.0, 46.5, 0, 3, "Mag-Lev Commuter"},
        {32.0, 25.0, 78.0, 25.0, 4, 5, "Deck Crew Tech"},
        {18.0, 60.5, 42.0, 60.5, 2, 3, "Cafe Patron"}
    }
    for idx, r in ipairs(crowdRoutes) do
        local sx = (r[1] + (r[3] - r[1]) * 0.5) * TS
        local sy = (r[2] + (r[4] - r[2]) * 0.5) * TS
        table.insert(E.walkers, {
            x = sx, y = sy, ax = r[1] * TS, ay = r[2] * TS, bx = r[3] * TS, by = r[4] * TS,
            toB = (idx % 2 == 0), spd = 34 + (idx % 3) * 7, pause_t = 0.8,
            dx = 0, dy = 1, moving = false, npc_idx = r[5], portrait_idx = r[6],
            name = r[7], role = "OLYMPUS CITIZEN", line_idx = idx
        })
    end

    if opts.spawn_x and opts.spawn_y then
        E.player.x, E.player.y = opts.spawn_x, opts.spawn_y
        E.player.dx, E.player.dy = 0, 1
    else
        E.player.x = 67.5 * TS
        E.player.y = 18.8 * TS
        E.player.dx, E.player.dy = 0, 1
    end
end

return MarsHub
