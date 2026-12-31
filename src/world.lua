-- ============================================================================
-- src/world.lua -- v5.4 HD Unique Hubs, Biome Dungeons & Ship-Matched Boarding
-- ============================================================================

local Data = require("src.data")
local S = require("src.state")
local SFX = require("src.sfx")
local EarthHub = require("src.hubs.earth")
local MarsHub = require("src.hubs.mars")
local MarsD2Hub = require("src.hubs.mars_d2")

local World = {}

local function fillRect(map, rows, cols, r1, c1, r2, c2, tile)
    for r = math.max(1, r1), math.min(rows, r2) do
        for c = math.max(1, c1), math.min(cols, c2) do
            map[r][c] = tile
        end
    end
end

local function strokeRect(map, rows, cols, r1, c1, r2, c2, tile)
    for r = math.max(1, r1), math.min(rows, r2) do
        for c = math.max(1, c1), math.min(cols, c2) do
            if r == r1 or r == r2 or c == c1 or c == c2 then map[r][c] = tile end
        end
    end
end

local function buildRoom(map, rows, cols, r1, c1, r2, c2, floor_tile, wall_tile)
    fillRect(map, rows, cols, r1, c1, r2, c2, floor_tile or 14)
    strokeRect(map, rows, cols, r1, c1, r2, c2, wall_tile or 1)
end

local function placeDoor(map, r, c, horiz)
    map[r][c] = horiz and 36 or 37
end

local function addExteriorBuilding(E, cfg)
    local r1, c1, r2, c2 = cfg.r1, cfg.c1, cfg.r2, cfg.c2
    fillRect(E.map, E.rows, E.cols, r1, c1, r2, c2, 16)
    local dc = cfg.door_c
    local dr = r2
    E.map[dr][dc] = 19
    for ar = dr + 1, math.min(E.rows - 1, dr + 3) do
        for ac = math.max(2, dc - 1), math.min(E.cols - 1, dc + 1) do
            if E.map[ar][ac] == 0 or E.map[ar][ac] == 15 then E.map[ar][ac] = 14 end
        end
    end

    local b = {
        id = cfg.id,
        r1 = r1, c1 = c1, r2 = r2, c2 = c2,
        door_r = dr, door_c = dc,
        door_x = (dc - 0.5) * Data.TILE_S,
        door_y = (dr - 0.5) * Data.TILE_S,
        sign = cfg.sign,
        sub = cfg.sub or "",
        roof_col = cfg.roof_col,
        accent_col = cfg.accent_col,
        target = cfg.target,
        open_amt = 0.0
    }
    table.insert(E.buildings, b)
    return b
end

function World.getTile(px, py)
    local E = S.Explore
    if not E or not E.map then return 1 end
    local c = math.floor(px / Data.TILE_S) + 1
    local r = math.floor(py / Data.TILE_S) + 1
    if r < 1 or r > E.rows or c < 1 or c > E.cols then return 1 end
    return E.map[r][c]
end

function World.isSolid(px, py)
    local t = World.getTile(px, py)
    return t == 0 or t == 1 or t == 2 or t == 15 or t == 16 or t == 17 or t == 18
        or t == 20 or t == 23 or t == 29 or t == 31 or t == 32 or t == 33 or t == 34 or t == 35
        or t == 38 or t == 39
end

-- On HUB_TOWN, tile 0 is walkable outdoor ground EXCEPT on Phobos/Wild Space where tile 0 is void/rock chasm!
function World.isSolidForWalk(px, py)
    local t = World.getTile(px, py)
    if S.Game.map_id == "HUB_TOWN" and t == 0 then
        local hub = Data.HUBS[S.Game.hub_idx]
        if hub and (hub.id == "PHOBOS" or hub.id == "WILD_HAVEN") then
            return true
        end
        return false
    end
    return World.isSolid(px, py)
end

function World.isInCover(tx, ty, bx, by)
    local ang = math.atan2(by - ty, bx - tx)
    local t = World.getTile(tx + math.cos(ang) * 28, ty + math.sin(ang) * 28)
    return t == 2 or t == 17
end

function World.getCurrentRoomName()
    local E = S.Explore
    local p = E and E.player
    if not p then return S.getShipName() end
    local mid = S.Game.map_id
    local dist = Data.getDistrict(S.Game.hub_idx, S.Game.district_idx)

    if mid == "INT_CANTINA" then return dist.cantina
    elseif mid == "INT_OFFICE" then return dist.office
    elseif mid == "INT_DEPOT" then return dist.depot
    elseif mid == "INT_EMBASSY" then return "MARTIAN EMBASSY // MCRN"
    elseif mid == "INT_SLUM_SHOP" then return "SLUMS CONTRABAND & MUSCLE"
    elseif mid == "SLUM_HIDEOUT" then return "SLUM GANG HIDEOUT"
    elseif mid == "INT_MCRN_CMD" then return "MCRN NAVAL COMMAND"
    elseif mid == "INT_WAR_MESS" then return "WAR COLLEGE MESS"
    elseif mid == "INT_MCRN_DEPOT" then return "MCRN LOGISTICS DEPOT"
    elseif mid == "MARS_LOCKUP" then return "OPA CAPACITOR LOCKUP"
    elseif mid == "INT_MARS_CANTEEN" then return "RED DUST CANTEEN"
    elseif mid == "INT_MARS_FRONTIER" then return "MCRN FRONTIER OFFICE"
    elseif mid == "INT_VALLIS_YARD" then return "VALLIS SHIPYARD"
    elseif mid == "MARS_SHAFT" then return "SMUGGLER ORE SHAFT"
    elseif mid == "HUB_TOWN" then return dist.name
    elseif mid == "HUB_DUNGEON" then return dist.dungeon
    elseif mid == "BOARDING" then
        local bc = S.Game.board_ship_class or "FRIGATE"
        return "BOARDING // " .. bc .. " HULL"
    elseif mid == "SHIP" then
        local c = math.floor(p.x / Data.TILE_S) + 1
        local r = math.floor(p.y / Data.TILE_S) + 1
        for _, rm in ipairs(E.ship_rooms or {}) do
            if r >= rm.r1 and r <= rm.r2 and c >= rm.c1 and c <= rm.c2 then
                return rm.name
            end
        end
        return S.getShipName()
    end
    return S.getShipName()
end

function World.initAmbientParticles(mode)
    S.AmbientParticles = {}
    local count = (mode == "SHIP" or mode == "BOARDING") and 34 or 30
    for i = 1, count do
        table.insert(S.AmbientParticles, {
            x = math.random(0, Data.VW),
            y = math.random(0, Data.VH),
            spd = 14 + math.random() * 40,
            sz = (math.random() < 0.72) and 1 or 2,
            phase = math.random() * 6.28
        })
    end
end

function World.getAwaySquadFromSelection()
    local sq = {}
    if S.Game.map_id == "SHIP" then return sq end
    local picks = S.Game.away_cabins or {}
    local cmdBonus = 1.0 + S.getStat("CHARISMA") * 0.05
    local maxCab = S.getCabinCount()
    for _, cabIdx in ipairs(picks) do
        if cabIdx <= maxCab then
            local cab = S.Game.cabins and S.Game.cabins[cabIdx]
            if cab and cab.state == "OCCUPIED" and cab.crew and cab.crew.alive and #sq < 2 then
                local c = cab.crew
                local effMax = math.floor(c.max_hp * cmdBonus)
                local effHp  = c.injured and math.floor(effMax * 0.7) or math.min(effMax, math.floor(c.hp * cmdBonus))
                table.insert(sq, {
                    cabin_idx = cabIdx,
                    station = c.station, role_id = c.role_id, sprite_row = c.sprite_row,
                    ref = c, name = c.short, role = c.away_role,
                    x = 1000, y = 640, tx = 1000, ty = 640,
                    linger = 0, stuck_t = 0, dx = 0, dy = 1, moving = false,
                    hp = effHp, max_hp = effMax,
                    cd = 0, util_cd = 2.5, pop_timer = 0,
                    bleedout = 0, dead_in_op = false, color = c.color
                })
            end
        end
    end
    if #sq == 0 and (S.Game.away_cabins == nil) then
        for _, entry in ipairs(S.getLiveCrewList()) do
            if #sq < 2 then
                local c = entry.crew
                local effMax = math.floor(c.max_hp * cmdBonus)
                table.insert(sq, {
                    cabin_idx = entry.cabin_idx,
                    station = c.station, role_id = c.role_id, sprite_row = c.sprite_row,
                    ref = c, name = c.short, role = c.away_role,
                    x = 1000, y = 640, tx = 1000, ty = 640,
                    linger = 0, stuck_t = 0, dx = 0, dy = 1, moving = false,
                    hp = c.injured and math.floor(effMax * 0.7) or effMax, max_hp = effMax,
                    cd = 0, util_cd = 2.5, pop_timer = 0,
                    bleedout = 0, dead_in_op = false, color = c.color
                })
            end
        end
    end
    return sq
end

function World.startDoorTransition(building, target_mode, custom_msg, is_exit)
    local T = S.Transition
    if T.active then return end

    S.clearComms()
    SFX.play("door")
    T.active = true
    T.is_exit = is_exit or false
    T.door_ref = building
    T.step_dx = 0
    T.step_dy = is_exit and 1 or -1
    T.fade = 0
    T.timer = 0
    T.phase = is_exit and "FADE_OUT" or "DOOR_OPEN"

    if S.Game.map_id == "HUB_TOWN" and not is_exit and building then
        S.HubMemory.hub_idx = S.Game.hub_idx
        S.HubMemory.district_idx = S.Game.district_idx
        S.HubMemory.return_x = building.door_x
        S.HubMemory.return_y = building.door_y + Data.TILE_S + 8
        S.HubMemory.return_door_id = building.id
    end

    T.on_midpoint = function()
        if target_mode == "TRANSIT_MODAL" or target_mode == "MODAL_SLUM_SHOP" or target_mode == "MODAL_EMBASSY" then
            if S.Explore and S.Explore.player and S.HubMemory.return_x and S.HubMemory.return_y then
                S.Explore.player.x = S.HubMemory.return_x
                S.Explore.player.y = S.HubMemory.return_y
                S.Explore.player.dx, S.Explore.player.dy = 0, 1
                S.Explore.door_cooldown = 0.65
            end
            local mk = (target_mode == "TRANSIT_MODAL") and "TRANSIT" or ((target_mode == "MODAL_SLUM_SHOP") and "SLUM_SHOP" or "MARTIAN_EMBASSY")
            if S.Hooks.openBuildingModal then S.Hooks.openBuildingModal(mk) end
        elseif target_mode == "SLUM_HIDEOUT" then
            if S.Hooks.saveCheckpoint then S.Hooks.saveCheckpoint() end
            World.loadMap("SLUM_HIDEOUT", "BREACHED 1-ROOM GANG HIDEOUT! Clear the thugs!")
        elseif target_mode == "MARS_LOCKUP" then
            if S.Hooks.saveCheckpoint then S.Hooks.saveCheckpoint() end
            World.loadMap("MARS_LOCKUP", "BREACHED OPA CAPACITOR LOCKUP! Clear the smugglers!")
        elseif target_mode == "MARS_SHAFT" then
            if S.Hooks.saveCheckpoint then S.Hooks.saveCheckpoint() end
            World.loadMap("MARS_SHAFT", "BREACHED SMUGGLER ORE SHAFT! Clear the salvage crew!")
        elseif target_mode == "HUB_DUNGEON" then
            if S.Hooks.saveCheckpoint then S.Hooks.saveCheckpoint() end
            World.loadMap("HUB_DUNGEON", "")
        elseif target_mode == "HUB_TOWN_RETURN" then
            World.loadMap("HUB_TOWN", custom_msg or "", {
                spawn_x = S.HubMemory.return_x,
                spawn_y = S.HubMemory.return_y,
                open_door_id = S.HubMemory.return_door_id
            })
        else
            World.loadMap(target_mode, custom_msg)
        end
    end
end

function World.updateTransition(dt)
    local T = S.Transition
    if not T.active then return false end
    local p = S.Explore.player
    T.timer = T.timer + dt

    if T.phase == "DOOR_OPEN" then
        local dur = 0.16
        if T.door_ref then T.door_ref.open_amt = S.clamp(T.timer / dur, 0, 1) end
        if T.timer >= dur then T.phase = "STEP_IN"; T.timer = 0 end
    elseif T.phase == "STEP_IN" then
        local dur = 0.14
        if p then
            p.dx, p.dy = T.step_dx, T.step_dy
            p.x = p.x + T.step_dx * 108 * dt
            p.y = p.y + T.step_dy * 108 * dt
        end
        if T.timer >= dur then T.phase = "FADE_OUT"; T.timer = 0 end
    elseif T.phase == "FADE_OUT" then
        local dur = 0.15
        T.fade = S.clamp(T.timer / dur, 0, 1)
        if T.timer >= dur then
            T.fade = 1
            if T.on_midpoint then T.on_midpoint() end
            T.phase = "FADE_IN"; T.timer = 0; T.close_door_ref = nil
            if T.is_exit and S.Explore.buildings and S.HubMemory.return_door_id then
                for _, b in ipairs(S.Explore.buildings) do
                    if b.id == S.HubMemory.return_door_id then
                        b.open_amt = 1.0; T.close_door_ref = b; break
                    end
                end
            end
        end
    elseif T.phase == "FADE_IN" then
        local dur = 0.18
        T.fade = 1 - S.clamp(T.timer / dur, 0, 1)
        if T.close_door_ref then T.close_door_ref.open_amt = 1 - S.clamp(T.timer / dur, 0, 1) end
        if T.timer >= dur then
            T.fade = 0
            if T.close_door_ref then T.close_door_ref.open_amt = 0 end
            T.active = false; T.phase = "NONE"; T.door_ref = nil; T.close_door_ref = nil; T.on_midpoint = nil
            if S.Explore then S.Explore.door_cooldown = 0.45 end
        end
    end
    return true
end

-- Update smooth sliding bulkhead door leaves when Captain/Squad walk nearby!
function World.updateSlidingDoors(dt)
    local E = S.Explore
    if not E or not E.door_open or not E.player then return end
    local p = E.player
    for key, st in pairs(E.door_open) do
        local near = (S.dist2d(p.x, p.y, st.x, st.y) < 54)
        if not near then
            for _, sq in ipairs(E.squad or {}) do
                if not sq.dead_in_op and S.dist2d(sq.x, sq.y, st.x, st.y) < 48 then near = true; break end
            end
        end
        local target = near and 1.0 or 0.0
        st.open = st.open + (target - st.open) * math.min(1, dt * 11)
    end
end

local function registerShipDoors(E)
    E.door_open = {}
    for r = 1, E.rows do
        for c = 1, E.cols do
            local t = E.map[r][c]
            if t == 36 or t == 37 then
                E.door_open[r .. "_" .. c] = {
                    r = r, c = c, horiz = (t == 36),
                    x = (c - 0.5) * Data.TILE_S,
                    y = (r - 0.5) * Data.TILE_S,
                    open = 0.0
                }
            end
        end
    end
end

local function populateCabin(E, cs)
    local cab = S.Game.cabins and S.Game.cabins[cs.idx]
    local isOcc = (cab and cab.state == "OCCUPIED" and cab.crew and cab.crew.alive)
    local isKia = (cab and cab.state == "KIA")
    local flr = isOcc and 26 or 14
    buildRoom(E.map, E.rows, E.cols, cs.r1, cs.c1, cs.r2, cs.c2, flr, 1)
    placeDoor(E.map, cs.door_r, cs.door_c, cs.door_h)
    table.insert(E.ship_rooms, { r1=cs.r1, c1=cs.c1, r2=cs.r2, c2=cs.c2, name="CREW CABIN " .. cs.idx })

    if isOcc then
        E.map[cs.bunk_r][cs.bunk_c] = 31
        E.map[cs.desk_r][cs.desk_c] = 34
        local c = cab.crew
        local rdef = Data.ROLE_DEFS[c.role_id] or Data.ROLE_DEFS.WEAPONS
        local pIdx = c.portrait_idx or rdef.portrait_idx or 12
        table.insert(E.npcs, {
            x = cs.npc_c * Data.TILE_S, y = cs.npc_r * Data.TILE_S,
            name = c.short, role = c.role_name .. " (Cabin " .. cs.idx .. " | R" .. (c.rank or 1) .. ")",
            is_crew = true, crew_ref = c, sprite_row = c.sprite_row, portrait_idx = pIdx,
            chatter = string.format("%s Salary: %d CR/job. Trait: %s (%s). Status: %s.",
                rdef.away_perk .. ".", c.salary, c.trait.name, c.trait.desc,
                c.injured and "INJURED -- Need Medbay!" or "Fit for duty")
        })
    elseif isKia then E.map[cs.bunk_r][cs.bunk_c] = 33
    else E.map[cs.bunk_r][cs.bunk_c] = 32 end
end

-- ============================================================================
-- 4 FTL-INSPIRED DAWNTREADER DECKPLANS
-- ============================================================================
local function buildShipInterior(E)
    local sc = S.getShipClass()
    local rows, cols = E.rows, E.cols
    local faultSpots = {}
    E.ship_rooms = {}

    if sc.id == "KESTREL" then
        fillRect(E.map, rows, cols, 2, 13, 6, 19, 29)
        fillRect(E.map, rows, cols, 6, 10, 12, 22, 29)
        fillRect(E.map, rows, cols, 12, 7, 22, 25, 29)
        fillRect(E.map, rows, cols, 22, 9, 27, 23, 29)

        buildRoom(E.map, rows, cols, 3, 14, 7, 18, 14, 1)
        E.map[4][15] = 3; E.map[4][16] = 3; E.map[4][17] = 3
        table.insert(E.decals, { r=6, c=16, tc=4, tr=9 })
        table.insert(E.ship_rooms, { r1=3, c1=14, r2=7, c2=18, name="KESTREL CIC HELM" })

        buildRoom(E.map, rows, cols, 7, 13, 15, 19, 25, 1)
        placeDoor(E.map, 7, 16, true)
        E.map[9][14] = 21; E.map[9][18] = 24; E.map[12][16] = 6
        table.insert(E.decals, { r=10, c=18, tc=3, tr=6 })
        table.insert(E.ship_rooms, { r1=7, c1=13, r2=15, c2=19, name="GALLEY & MORT-7" })

        buildRoom(E.map, rows, cols, 15, 13, 21, 19, 28, 1)
        placeDoor(E.map, 15, 16, true)
        E.map[17][14] = 7; E.map[18][14] = 7; E.map[17][18] = 23
        fillRect(E.map, rows, cols, 20, 15, 20, 17, 8)
        table.insert(E.decals, { r=17, c=16, tc=6, tr=9 })
        table.insert(E.ship_rooms, { r1=15, c1=13, r2=21, c2=19, name="ARMORY & AIRLOCK" })

        local cabins = {
            { idx=1, r1=12, c1=8,  r2=16, c2=13, door_r=14, door_c=13, door_h=false, bunk_r=13, bunk_c=9,  desk_r=13, desk_c=11, npc_r=14.6, npc_c=10.5 },
            { idx=2, r1=17, c1=8,  r2=21, c2=13, door_r=19, door_c=13, door_h=false, bunk_r=18, bunk_c=9,  desk_r=18, desk_c=11, npc_r=19.6, npc_c=10.5 },
            { idx=3, r1=12, c1=19, r2=16, c2=24, door_r=14, door_c=19, door_h=false, bunk_r=13, bunk_c=23, desk_r=13, desk_c=21, npc_r=14.6, npc_c=21.5 },
            { idx=4, r1=17, c1=19, r2=21, c2=24, door_r=19, door_c=19, door_h=false, bunk_r=18, bunk_c=23, desk_r=18, desk_c=21, npc_r=19.6, npc_c=21.5 },
        }
        for _, cs in ipairs(cabins) do populateCabin(E, cs) end

        buildRoom(E.map, rows, cols, 7, 19, 12, 24, 27, 1)
        placeDoor(E.map, 10, 19, false)
        E.map[8][22] = 22; E.map[8][23] = 35
        table.insert(E.decals, { r=10, c=21, tc=5, tr=9 })
        table.insert(E.ship_rooms, { r1=7, c1=19, r2=12, c2=24, name="MEDBAY AUTO-DOC" })

        buildRoom(E.map, rows, cols, 21, 10, 26, 22, 30, 1)
        placeDoor(E.map, 21, 16, true)
        E.map[24][12] = 5; E.map[24][13] = 5; E.map[24][19] = 5; E.map[24][20] = 5
        table.insert(E.decals, { r=23, c=16, tc=7, tr=9 })
        table.insert(E.ship_rooms, { r1=21, c1=10, r2=26, c2=22, name="RACING EPSTEIN DRIVES" })

        faultSpots = { {r=23, c=14}, {r=11, c=15}, {r=6, c=15} }
        E.player.x, E.player.y = 16 * Data.TILE_S, 10.5 * Data.TILE_S

    elseif sc.id == "VANGUARD" then
        fillRect(E.map, rows, cols, 2, 11, 7, 25, 29)
        fillRect(E.map, rows, cols, 7, 5, 22, 31, 29)
        fillRect(E.map, rows, cols, 22, 8, 27, 28, 29)

        buildRoom(E.map, rows, cols, 3, 12, 8, 24, 14, 1)
        E.map[4][17] = 3; E.map[4][18] = 3; E.map[4][19] = 3
        E.map[4][13] = 23; E.map[5][13] = 23; E.map[4][23] = 23; E.map[5][23] = 23
        E.map[7][14] = 21; E.map[7][22] = 24
        table.insert(E.decals, { r=6, c=18, tc=4, tr=9 })
        table.insert(E.ship_rooms, { r1=3, c1=12, r2=8, c2=24, name="VANGUARD WAR CIC" })

        buildRoom(E.map, rows, cols, 8, 13, 15, 23, 25, 1)
        placeDoor(E.map, 8, 18, true)
        E.map[11][18] = 6
        table.insert(E.decals, { r=10, c=15, tc=3, tr=6 }); table.insert(E.decals, { r=10, c=21, tc=3, tr=6 })
        table.insert(E.ship_rooms, { r1=8, c1=13, r2=15, c2=23, name="FRIGATE GALLEY" })

        buildRoom(E.map, rows, cols, 15, 13, 22, 23, 28, 1)
        placeDoor(E.map, 15, 18, true)
        E.map[17][14] = 7; E.map[18][14] = 7; E.map[19][14] = 7
        fillRect(E.map, rows, cols, 21, 17, 21, 19, 8)
        table.insert(E.decals, { r=17, c=18, tc=6, tr=9 })
        table.insert(E.ship_rooms, { r1=15, c1=13, r2=22, c2=23, name="HEAVY ARMORY & AIRLOCK" })

        local cabins = {
            { idx=1, r1=8,  c1=6,  r2=12, c2=13, door_r=10, door_c=13, door_h=false, bunk_r=9,  bunk_c=7,  desk_r=9,  desk_c=10, npc_r=10.6, npc_c=9.5 },
            { idx=2, r1=12, c1=6,  r2=16, c2=13, door_r=14, door_c=13, door_h=false, bunk_r=13, bunk_c=7,  desk_r=13, desk_c=10, npc_r=14.6, npc_c=9.5 },
            { idx=3, r1=16, c1=6,  r2=21, c2=13, door_r=18, door_c=13, door_h=false, bunk_r=17, bunk_c=7,  desk_r=17, desk_c=10, npc_r=18.6, npc_c=9.5 },
            { idx=4, r1=8,  c1=23, r2=12, c2=30, door_r=10, door_c=23, door_h=false, bunk_r=9,  bunk_c=29, desk_r=9,  desk_c=26, npc_r=10.6, npc_c=26.5 },
            { idx=5, r1=12, c1=23, r2=16, c2=30, door_r=14, door_c=23, door_h=false, bunk_r=13, bunk_c=29, desk_r=13, desk_c=26, npc_r=14.6, npc_c=26.5 },
            { idx=6, r1=16, c1=23, r2=21, c2=30, door_r=18, door_c=23, door_h=false, bunk_r=17, bunk_c=29, desk_r=17, desk_c=26, npc_r=18.6, npc_c=26.5 },
        }
        for _, cs in ipairs(cabins) do populateCabin(E, cs) end

        buildRoom(E.map, rows, cols, 22, 9, 26, 16, 27, 1)
        placeDoor(E.map, 22, 14, true)
        E.map[24][11] = 22; E.map[24][10] = 35
        table.insert(E.decals, { r=24, c=13, tc=5, tr=9 })
        table.insert(E.ship_rooms, { r1=22, c1=9, r2=26, c2=16, name="FRIGATE MEDBAY" })

        buildRoom(E.map, rows, cols, 22, 16, 26, 27, 30, 1)
        placeDoor(E.map, 22, 20, true)
        E.map[25][19] = 5; E.map[25][20] = 5; E.map[25][24] = 5; E.map[25][25] = 5
        table.insert(E.decals, { r=24, c=22, tc=7, tr=9 })
        table.insert(E.ship_rooms, { r1=22, c1=16, r2=26, c2=27, name="DUAL REACTOR BAY" })

        faultSpots = { {r=24, c=18}, {r=13, c=16}, {r=6, c=16} }
        E.player.x, E.player.y = 18 * Data.TILE_S, 12.5 * Data.TILE_S

    elseif sc.id == "MULE" then
        fillRect(E.map, rows, cols, 3, 6, 25, 14, 29)
        fillRect(E.map, rows, cols, 3, 22, 25, 30, 29)
        fillRect(E.map, rows, cols, 9, 13, 21, 23, 29)

        buildRoom(E.map, rows, cols, 4, 23, 9, 29, 14, 1)
        E.map[5][25] = 3; E.map[5][26] = 3; E.map[5][27] = 3
        table.insert(E.decals, { r=7, c=26, tc=4, tr=9 })
        table.insert(E.ship_rooms, { r1=4, c1=23, r2=9, c2=29, name="STARBOARD COCKPIT" })

        buildRoom(E.map, rows, cols, 4, 7, 9, 13, 28, 1)
        E.map[5][9] = 23; E.map[5][11] = 23; E.map[7][8] = 7
        table.insert(E.decals, { r=7, c=10, tc=6, tr=9 })
        table.insert(E.ship_rooms, { r1=4, c1=7, r2=9, c2=13, name="PORT SMUGGLER ARMORY" })

        buildRoom(E.map, rows, cols, 10, 13, 20, 23, 25, 1)
        placeDoor(E.map, 12, 13, false); placeDoor(E.map, 12, 23, false)
        E.map[11][16] = 21; E.map[11][20] = 24; E.map[14][18] = 6
        fillRect(E.map, rows, cols, 19, 17, 19, 19, 8)
        table.insert(E.decals, { r=12, c=18, tc=3, tr=6 })
        table.insert(E.ship_rooms, { r1=10, c1=13, r2=20, c2=23, name="CENTRAL CARGO & GALLEY" })

        local cabins = {
            { idx=1, r1=9,  c1=7,  r2=13, c2=13, door_r=9,  door_c=10, door_h=true,  bunk_r=10, bunk_c=8,  desk_r=12, desk_c=8,  npc_r=11.5, npc_c=10.5 },
            { idx=2, r1=13, c1=7,  r2=17, c2=13, door_r=15, door_c=13, door_h=false, bunk_r=14, bunk_c=8,  desk_r=16, desk_c=8,  npc_r=15.5, npc_c=10.5 },
            { idx=3, r1=17, c1=7,  r2=21, c2=13, door_r=17, door_c=10, door_h=true,  bunk_r=18, bunk_c=8,  desk_r=20, desk_c=8,  npc_r=19.5, npc_c=10.5 },
            { idx=4, r1=9,  c1=23, r2=13, c2=29, door_r=9,  door_c=26, door_h=true,  bunk_r=10, bunk_c=28, desk_r=12, desk_c=28, npc_r=11.5, npc_c=25.5 },
            { idx=5, r1=13, c1=23, r2=17, c2=29, door_r=15, door_c=23, door_h=false, bunk_r=14, bunk_c=28, desk_r=16, desk_c=28, npc_r=15.5, npc_c=25.5 },
        }
        for _, cs in ipairs(cabins) do populateCabin(E, cs) end
        placeDoor(E.map, 11, 13, false); placeDoor(E.map, 11, 23, false)

        buildRoom(E.map, rows, cols, 17, 23, 21, 29, 27, 1)
        placeDoor(E.map, 17, 26, true)
        E.map[19][27] = 22; E.map[19][28] = 35
        table.insert(E.decals, { r=19, c=25, tc=5, tr=9 })
        table.insert(E.ship_rooms, { r1=17, c1=23, r2=21, c2=29, name="STARBOARD MEDBAY" })

        buildRoom(E.map, rows, cols, 21, 7, 24, 13, 30, 1); placeDoor(E.map, 21, 10, true)
        E.map[23][9] = 5; E.map[23][11] = 5
        buildRoom(E.map, rows, cols, 21, 23, 24, 29, 30, 1); placeDoor(E.map, 21, 26, true)
        E.map[23][25] = 5; E.map[23][27] = 5
        table.insert(E.ship_rooms, { r1=21, c1=7,  r2=24, c2=13, name="PORT ENGINE POD" })
        table.insert(E.ship_rooms, { r1=21, c1=23, r2=24, c2=29, name="STBD ENGINE POD" })

        faultSpots = { {r=16, c=15}, {r=22, c=10}, {r=7, c=25} }
        E.player.x, E.player.y = 18 * Data.TILE_S, 15.5 * Data.TILE_S

    else
        fillRect(E.map, rows, cols, 2, 13, 6, 21, 29)
        fillRect(E.map, rows, cols, 6, 11, 11, 23, 29)
        fillRect(E.map, rows, cols, 11, 6, 23, 28, 29)
        fillRect(E.map, rows, cols, 23, 8, 28, 16, 29)
        fillRect(E.map, rows, cols, 23, 18, 28, 26, 29)
        fillRect(E.map, rows, cols, 23, 15, 26, 19, 29)

        buildRoom(E.map, rows, cols, 3, 14, 9, 20, 14, 1)
        E.map[4][16] = 3; E.map[4][17] = 3; E.map[4][18] = 3
        E.map[5][15] = 23; E.map[5][19] = 23; E.map[7][15] = 21
        table.insert(E.decals, { r=6, c=17, tc=4, tr=9 })
        table.insert(E.ship_rooms, { r1=3, c1=14, r2=9, c2=20, name="CIC BRIDGE & MORT-7" })

        buildRoom(E.map, rows, cols, 9, 13, 16, 21, 25, 1)
        placeDoor(E.map, 9, 17, true)
        E.map[13][17] = 6; E.map[11][20] = 24
        table.insert(E.decals, { r=11, c=14, tc=3, tr=6 })
        table.insert(E.ship_rooms, { r1=9, c1=13, r2=16, c2=21, name="GALLEY & MESS" })

        buildRoom(E.map, rows, cols, 16, 13, 23, 21, 28, 1)
        placeDoor(E.map, 16, 17, true)
        E.map[18][14] = 7; E.map[19][14] = 7; E.map[18][20] = 2
        fillRect(E.map, rows, cols, 22, 16, 22, 18, 8)
        table.insert(E.decals, { r=18, c=17, tc=6, tr=9 })
        table.insert(E.ship_rooms, { r1=16, c1=13, r2=23, c2=21, name="ARMORY & AIRLOCK" })

        local cabins = {
            { idx=1, r1=11, c1=7,  r2=15, c2=13, door_r=13, door_c=13, door_h=false, bunk_r=12, bunk_c=8,  desk_r=12, desk_c=10, npc_r=13.5, npc_c=9.8 },
            { idx=2, r1=15, c1=7,  r2=19, c2=13, door_r=17, door_c=13, door_h=false, bunk_r=16, bunk_c=8,  desk_r=16, desk_c=10, npc_r=17.5, npc_c=9.8 },
            { idx=3, r1=19, c1=7,  r2=23, c2=13, door_r=21, door_c=13, door_h=false, bunk_r=20, bunk_c=8,  desk_r=20, desk_c=10, npc_r=21.5, npc_c=9.8 },
            { idx=4, r1=11, c1=21, r2=15, c2=27, door_r=13, door_c=21, door_h=false, bunk_r=12, bunk_c=26, desk_r=12, desk_c=24, npc_r=13.5, npc_c=24.2 },
            { idx=5, r1=15, c1=21, r2=19, c2=27, door_r=17, door_c=21, door_h=false, bunk_r=16, bunk_c=26, desk_r=16, desk_c=24, npc_r=17.5, npc_c=24.2 },
        }
        for _, cs in ipairs(cabins) do populateCabin(E, cs) end

        buildRoom(E.map, rows, cols, 19, 21, 23, 27, 27, 1)
        placeDoor(E.map, 21, 21, false)
        E.map[20][25] = 22; E.map[20][26] = 35
        table.insert(E.decals, { r=21, c=24, tc=5, tr=9 })
        table.insert(E.ship_rooms, { r1=19, c1=21, r2=23, c2=27, name="SHIP MEDBAY" })

        buildRoom(E.map, rows, cols, 23, 9,  27, 15, 30, 1)
        buildRoom(E.map, rows, cols, 23, 19, 27, 25, 30, 1)
        buildRoom(E.map, rows, cols, 23, 15, 25, 19, 30, 1)
        placeDoor(E.map, 23, 17, true); placeDoor(E.map, 24, 15, false); placeDoor(E.map, 24, 19, false)
        E.map[26][11] = 5; E.map[26][12] = 5; E.map[26][22] = 5; E.map[26][23] = 5
        table.insert(E.decals, { r=25, c=12, tc=7, tr=9 }); table.insert(E.decals, { r=25, c=22, tc=7, tr=9 })
        table.insert(E.ship_rooms, { r1=23, c1=9, r2=27, c2=25, name="EPSTEIN ENGINEERING" })

        faultSpots = { {r=24, c=17}, {r=12, c=15}, {r=7, c=18} }
        E.player.x, E.player.y = 17 * Data.TILE_S, 11.5 * Data.TILE_S
    end

    registerShipDoors(E)

    E.fault_nodes = {}
    for _, flt in ipairs(S.Game.ship_faults or {}) do
        if not flt.repaired then
            local sp = faultSpots[((flt.slot or 1) - 1) % #faultSpots + 1]
            table.insert(E.fault_nodes, {
                ref = flt, x = (sp.c - 0.5) * Data.TILE_S, y = (sp.r - 0.5) * Data.TILE_S,
                kind = flt.kind, name = flt.name, minigame = flt.minigame
            })
        end
    end
    if S.ShipReturn and S.ShipReturn.x and S.ShipReturn.y then
        E.player.x, E.player.y = S.ShipReturn.x, S.ShipReturn.y
        E.player.dx, E.player.dy = S.ShipReturn.dx or 0, S.ShipReturn.dy or 1
        S.ShipReturn.x, S.ShipReturn.y = nil, nil
    end
end

-- ============================================================================
-- 7 GENUINELY DIFFERENTIATED PLANETARY & STATION HUB TOPOLOGIES!
-- ============================================================================
local function buildUniqueHub(E, hub, dist, opts)
    local rows, cols = E.rows, E.cols
    local PAL = Data.PAL
    local alt = (dist.layout == 2)
    local bPos = {} -- { DOCK, CANTINA, DEPOT, OFFICE, TRANSIT, DUNGEON }
    local routes = {}

    if hub.id == "BALTIMORE" then
        -- BALTIMORE: Flooded Coastal Canals with East-West Pier Bridges!
        fillRect(E.map, rows, cols, 15, 22, 46, 42, 15) -- Deep central harbor canal!
        -- Pier 1 (West) & Pier 2 (East) concrete decks
        fillRect(E.map, rows, cols, 13, 6,  45, 21, 14)
        fillRect(E.map, rows, cols, 13, 43, 45, 58, 14)
        -- Two heavy concrete bridges spanning the flooded canal!
        fillRect(E.map, rows, cols, 14, 21, 17, 43, 14)
        fillRect(E.map, rows, cols, 31, 21, 34, 43, 14)
        if alt then fillRect(E.map, rows, cols, 42, 21, 45, 43, 14) end
        -- Benches, lamps & kiosks along the harbor railings
        E.map[13][28] = 20; E.map[13][36] = 20; E.map[18][28] = 38; E.map[18][36] = 38
        E.map[30][28] = 39; E.map[30][36] = 39; E.map[35][28] = 20; E.map[35][36] = 20
        bPos = {
            DOCK    = { r1=5,  c1=7,  r2=12, c2=20, door_c=14 },
            OFFICE  = { r1=5,  c1=43, r2=12, c2=58, door_c=50 },
            CANTINA = { r1=19, c1=6,  r2=27, c2=20, door_c=14 },
            TRANSIT = { r1=19, c1=44, r2=27, c2=58, door_c=50 },
            DEPOT   = { r1=35, c1=6,  r2=42, c2=21, door_c=14 },
            DUNGEON = { r1=35, c1=43, r2=42, c2=58, door_c=50 }
        }
        routes = {
            {14,15.5, 50,15.5, 0,1,"Dockhand"}, {14,32.5, 50,32.5, 2,3,"Spacer"},
            {14,16, 14,43, 4,5,"Deck Tech"}, {50,16, 50,43, 3,4,"UN Patrol"},
            {24,15.5, 40,15.5, 1,2,"Broker Runner"}, {24,32.5, 40,32.5, 0,1,"Seawall Guard"}
        }

    elseif hub.id == "LUNA" then
        -- LUNA LOVELL CITY: Pressurized Central Octagonal Dome Plaza with 4 Radial Concourses!
        fillRect(E.map, rows, cols, 17, 20, 35, 44, 14) -- Central plaza
        fillRect(E.map, rows, cols, 13, 10, 17, 54, 14) -- North promenade
        fillRect(E.map, rows, cols, 35, 10, 39, 54, 14) -- South promenade
        fillRect(E.map, rows, cols, 14, 29, 44, 35, 14) -- Central N-S spine
        fillRect(E.map, rows, cols, 24, 8,  28, 56, 14) -- Central E-W spine
        -- Hydroponic garden planters & sleek benches in the Dome Center!
        for _, pt in ipairs({ {21,25}, {21,39}, {31,25}, {31,39} }) do
            table.insert(E.decals, { r=pt[1], c=pt[2], tc=3, tr=6 })
        end
        E.map[20][32] = 39; E.map[32][32] = 39; E.map[26][23] = 38; E.map[26][41] = 38
        bPos = {
            DOCK    = { r1=5,  c1=25, r2=12, c2=38, door_c=32 },
            OFFICE  = { r1=5,  c1=43, r2=12, c2=58, door_c=50 },
            CANTINA = { r1=5,  c1=6,  r2=12, c2=20, door_c=13 },
            TRANSIT = { r1=28, c1=45, r2=34, c2=58, door_c=51 },
            DEPOT   = { r1=28, c1=6,  r2=34, c2=20, door_c=13 },
            DUNGEON = { r1=40, c1=24, r2=46, c2=40, door_c=32 }
        }
        routes = {
            {14,15, 50,15, 3,4,"UN Clerk"}, {22,26, 42,26, 1,2,"Corpo Exec"},
            {32,14, 32,38, 2,3,"Dome Tourist"}, {14,37, 50,37, 4,5,"Hydro Tech"},
            {22,20, 42,20, 0,1,"Shuttle Aide"}, {22,32, 42,32, 3,4,"Lunar Security"}
        }

    elseif hub.id == "MARS_OLYMPUS" then
        -- MARS OLYMPUS: Militarized MCRN Central Parade Spine with Fortified Bunkers!
        fillRect(E.map, rows, cols, 12, 26, 45, 38, 14) -- Wide central military boulevard!
        fillRect(E.map, rows, cols, 14, 10, 18, 54, 14)
        fillRect(E.map, rows, cols, 27, 10, 31, 54, 14)
        fillRect(E.map, rows, cols, 41, 10, 45, 54, 14)
        -- Military checkpoints, supply crates & parade lamps flanking boulevard
        for _, r_i in ipairs({19, 25, 34, 39}) do
            E.map[r_i][25] = 20; E.map[r_i][39] = 20
        end
        E.map[22][29] = 2; E.map[22][35] = 2; E.map[36][29] = 38; E.map[36][35] = 39
        bPos = {
            OFFICE  = { r1=4,  c1=24, r2=11, c2=40, door_c=32 },
            DOCK    = { r1=6,  c1=7,  r2=13, c2=20, door_c=14 },
            TRANSIT = { r1=6,  c1=44, r2=13, c2=57, door_c=50 },
            CANTINA = { r1=19, c1=7,  r2=26, c2=21, door_c=14 },
            DEPOT   = { r1=19, c1=43, r2=26, c2=57, door_c=50 },
            DUNGEON = { r1=33, c1=43, r2=40, c2=58, door_c=50 }
        }
        routes = {
            {32,14, 32,43, 3,4,"MCRN Marine"}, {29,16, 29,42, 3,4,"MCRN Cadet"},
            {14,16, 50,16, 4,5,"Foundry Tech"}, {14,29, 50,29, 0,1,"Mess Steward"},
            {14,43, 50,43, 2,3,"Dust Runner"}, {35,20, 35,38, 1,2,"Logistics Aide"}
        }

    elseif hub.id == "PHOBOS" then
        -- PHOBOS FOUNDRY: Zero-G Elevated Industrial Catwalks over Open Space/Slag Chasms!
        -- Note: tile 0 is SOLID void chasm on Phobos -- you walk strictly on steel catwalks (14)!
        fillRect(E.map, rows, cols, 13, 12, 16, 52, 14) -- North gantry catwalk
        fillRect(E.map, rows, cols, 28, 12, 31, 52, 14) -- Mid gantry catwalk
        fillRect(E.map, rows, cols, 42, 12, 45, 52, 14) -- South gantry catwalk
        fillRect(E.map, rows, cols, 13, 13, 45, 17, 14) -- West crane spine
        fillRect(E.map, rows, cols, 13, 31, 45, 34, 14) -- Central smelter bridge
        fillRect(E.map, rows, cols, 13, 47, 45, 51, 14) -- East crane spine
        E.map[13][24] = 20; E.map[28][24] = 39; E.map[28][40] = 38; E.map[42][24] = 20
        bPos = {
            DOCK    = { r1=5,  c1=8,  r2=12, c2=21, door_c=15 },
            OFFICE  = { r1=5,  c1=41, r2=12, c2=56, door_c=49 },
            CANTINA = { r1=20, c1=18, r2=27, c2=30, door_c=24 },
            TRANSIT = { r1=20, c1=36, r2=27, c2=48, door_c=42 },
            DEPOT   = { r1=34, c1=8,  r2=41, c2=22, door_c=15 },
            DUNGEON = { r1=34, c1=41, r2=41, c2=56, door_c=49 }
        }
        routes = {
            {15,14.5, 49,14.5, 4,5,"Crane Operator"}, {15,29.5, 49,29.5, 0,1,"Smelter Hand"},
            {15,15, 15,43, 2,3,"PMC Merc"}, {49,15, 49,43, 3,4,"Foundry Guard"},
            {32.5,15, 32.5,43, 1,2,"Ore Broker"}, {15,43.5, 49,43.5, 4,5,"Gantry Welder"}
        }

    elseif hub.id == "CERES" then
        -- CERES CENTRAL DOCKS: Hollowed-Out Asteroid Tunnel Shaft & Medina Ring Bazaar!
        fillRect(E.map, rows, cols, 19, 8,  26, 56, 14) -- Wide main hollowed rock promenade!
        fillRect(E.map, rows, cols, 12, 12, 43, 18, 14) -- Spinward west tunnel
        fillRect(E.map, rows, cols, 12, 46, 43, 52, 14) -- Antispin east tunnel
        fillRect(E.map, rows, cols, 36, 12, 41, 52, 14) -- Lower market alley
        -- Bazaar stalls, crates & glowing kiosks along Medina Promenade
        E.map[21][24] = 39; E.map[21][32] = 38; E.map[21][40] = 39
        E.map[25][28] = 2;  E.map[25][36] = 2
        bPos = {
            DOCK    = { r1=11, c1=19, r2=18, c2=32, door_c=26 },
            CANTINA = { r1=11, c1=34, r2=18, c2=47, door_c=40 },
            OFFICE  = { r1=28, c1=20, r2=35, c2=35, door_c=28 },
            DEPOT   = { r1=28, c1=37, r2=35, c2=51, door_c=44 },
            TRANSIT = { r1=4,  c1=44, r2=11, c2=57, door_c=49 },
            DUNGEON = { r1=4,  c1=6,  r2=11, c2=19, door_c=14 }
        }
        routes = {
            {12,22.5, 52,22.5, 2,3,"Belter Miner"}, {14,24, 50,24, 0,1,"Market Hawker"},
            {15,13, 15,39, 1,2,"OPA Lookout"}, {49,13, 49,39, 4,5,"Dock Runner"},
            {16,38.5, 48,38.5, 2,3,"Union Steward"}, {22,22, 44,22, 3,4,"Spin Patrol"}
        }

    elseif hub.id == "TYCHO" then
        -- TYCHO CONSTRUCTION RING: Wide Curved Orbital Drum & Central Engineering Core!
        fillRect(E.map, rows, cols, 12, 10, 16, 54, 14) -- Outer rim north
        fillRect(E.map, rows, cols, 38, 10, 42, 54, 14) -- Outer rim south
        fillRect(E.map, rows, cols, 12, 10, 42, 15, 14) -- Rim west curve
        fillRect(E.map, rows, cols, 12, 49, 42, 54, 14) -- Rim east curve
        fillRect(E.map, rows, cols, 23, 15, 28, 49, 14) -- Central spindle gantry!
        E.map[24][25] = 39; E.map[24][39] = 39; E.map[27][32] = 38
        table.insert(E.decals, { r=14, c=32, tc=3, tr=6 }); table.insert(E.decals, { r=40, c=32, tc=3, tr=6 })
        bPos = {
            DOCK    = { r1=4,  c1=12, r2=11, c2=25, door_c=19 },
            OFFICE  = { r1=4,  c1=38, r2=11, c2=53, door_c=45 },
            DEPOT   = { r1=16, c1=19, r2=22, c2=33, door_c=26 },
            CANTINA = { r1=16, c1=35, r2=22, c2=48, door_c=41 },
            TRANSIT = { r1=30, c1=18, r2=37, c2=31, door_c=25 },
            DUNGEON = { r1=30, c1=34, r2=37, c2=48, door_c=41 }
        }
        routes = {
            {12,14, 52,14, 4,5,"Ring Engineer"}, {12,40, 52,40, 2,3,"Union Welder"},
            {12,15, 12,40, 0,1,"Mess Crew"}, {51,15, 51,40, 3,4,"Ops Inspector"},
            {16,25.5, 48,25.5, 4,5,"Spindle Tech"}, {20,26.5, 44,26.5, 1,2,"Contractor"}
        }

    else
        -- WILD SPACE SOMNAMBULIST HAVEN: Winding Excavated Ice-Cavern Tunnels!
        -- Tile 0 is solid frozen rock outside the carved tunnels!
        fillRect(E.map, rows, cols, 13, 10, 17, 36, 14)
        fillRect(E.map, rows, cols, 13, 32, 30, 38, 14)
        fillRect(E.map, rows, cols, 26, 14, 31, 52, 14)
        fillRect(E.map, rows, cols, 28, 14, 43, 20, 14)
        fillRect(E.map, rows, cols, 39, 14, 44, 50, 14)
        fillRect(E.map, rows, cols, 13, 46, 43, 52, 14)
        E.map[14][24] = 20; E.map[27][28] = 2; E.map[27][42] = 39; E.map[40][32] = 20
        bPos = {
            DOCK    = { r1=5,  c1=10, r2=12, c2=23, door_c=16 },
            CANTINA = { r1=18, c1=14, r2=25, c2=28, door_c=21 },
            OFFICE  = { r1=5,  c1=40, r2=12, c2=55, door_c=48 },
            TRANSIT = { r1=18, c1=40, r2=25, c2=53, door_c=48 },
            DEPOT   = { r1=32, c1=22, r2=38, c2=36, door_c=29 },
            DUNGEON = { r1=32, c1=39, r2=38, c2=54, door_c=48 }
        }
        routes = {
            {12,15, 34,15, 1,2,"Freebooter"}, {16,28.5, 50,28.5, 2,3,"Smuggler"},
            {35,15, 35,28, 0,1,"Ice Miner"}, {49,15, 49,41, 1,2,"Corsair Scout"},
            {17,41.5, 48,41.5, 4,5,"Salvage Tech"}, {17,30, 17,41, 2,3,"Drifter"}
        }
    end

    -- Place the 6 Buildings at this Planet's Unique Coordinates!
    local dockName = alt and ("LOCAL SHUTTLE (" .. S.getShipName() .. ")") or ("DOCK PAD (" .. S.getShipName() .. ")")
    local defs = {
        { id="DOCK",    pos=bPos.DOCK,    sign=dockName,            sub="BOARD " .. S.getShipName(), roof_col=PAL.roof_pad, accent_col=PAL.console, target="SHIP" },
        { id="CANTINA", pos=bPos.CANTINA, sign=dist.cantina,        sub="CREW & FIXERS",             roof_col=PAL.roof_bar, accent_col=PAL.amber,   target="INT_CANTINA" },
        { id="DEPOT",   pos=bPos.DEPOT,   sign=dist.depot,          sub="SHIPYARD, MEDS & MODS",     roof_col=PAL.roof_dep, accent_col=PAL.cyan,    target="INT_DEPOT" },
        { id="OFFICE",  pos=bPos.OFFICE,  sign=dist.office,         sub="FACTION JOBS & LOAN",       roof_col=PAL.roof_off, accent_col=PAL.cyan,    target="INT_OFFICE" },
        { id="TRANSIT", pos=bPos.TRANSIT, sign=hub.planet.." MAG-LEV", sub="LOCAL DISTRICTS ONLY",   roof_col=PAL.roof_trn, accent_col=PAL.cyan,    target="TRANSIT_MODAL" },
        { id="DUNGEON", pos=bPos.DUNGEON, sign=dist.dungeon,        sub="RANDOMIZED BREACH",         roof_col=PAL.roof_dng, accent_col=PAL.warn,    target="HUB_DUNGEON" }
    }
    local dockB = nil
    for _, d in ipairs(defs) do
        local b = addExteriorBuilding(E, {
            id=d.id, r1=d.pos.r1, c1=d.pos.c1, r2=d.pos.r2, c2=d.pos.c2, door_c=d.pos.door_c,
            sign=d.sign, sub=d.sub, roof_col=d.roof_col, accent_col=d.accent_col, target=d.target
        })
        if d.id == "DOCK" then dockB = b end
    end

    -- Spawn Wandering NPCs along this planet's actual streets!
    local lines = Data.WANDER_LINES[hub.theme] or Data.WANDER_LINES.BALTIMORE
    for idx, wr in ipairs(routes) do
        local x1, y1, x2, y2, n_idx, p_idx, nm = wr[1], wr[2], wr[3], wr[4], wr[5], wr[6], wr[7]
        local sx = (x1 + (x2 - x1) * math.random()) * Data.TILE_S
        local sy = (y1 + (y2 - y1) * math.random()) * Data.TILE_S
        table.insert(E.walkers, {
            x = sx, y = sy,
            ax = x1 * Data.TILE_S, ay = y1 * Data.TILE_S,
            bx = x2 * Data.TILE_S, by = y2 * Data.TILE_S,
            toB = (math.random() < 0.5), spd = 38 + math.random() * 16,
            pause_t = math.random() * 1.8, dx = 0, dy = 1, moving = false,
            npc_idx = n_idx, portrait_idx = p_idx,
            name = nm, role = dist.name .. " LOCAL",
            line_idx = ((idx - 1) % #lines) + 1
        })
    end

    if opts.spawn_x and opts.spawn_y then
        E.player.x, E.player.y = opts.spawn_x, opts.spawn_y
        E.player.dx, E.player.dy = 0, 1
    elseif dockB then
        E.player.x = dockB.door_x
        E.player.y = dockB.door_y + Data.TILE_S + 10
        E.player.dx, E.player.dy = 0, 1
    end
end

-- ============================================================================
-- HELPER: SPAWN ENEMIES, COVER, BARRELS & CRATES INSIDE ROOM LIST
-- ============================================================================
local function populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
    local threat = S.Game.threat_lvl or 1
    for rIdx, rm in ipairs(rooms) do
        local numCover = rm.cover or 4
        for k = 1, numCover do
            if rm.r2 - rm.r1 >= 4 and rm.c2 - rm.c1 >= 4 then
                local cr = math.random(rm.r1 + 1, rm.r2 - 2)
                local cc = math.random(rm.c1 + 1, rm.c2 - 2)
                local tx, ty = (cc - 0.5) * Data.TILE_S, (cr - 0.5) * Data.TILE_S
                if E.map[cr][cc] == 14 and S.dist2d(tx, ty, spawnPos[1], spawnPos[2]) > 84
                   and S.dist2d(tx, ty, vaultPos[1], vaultPos[2]) > 72 then
                    E.map[cr][cc] = 2; E.cover_hp[cr .. "_" .. cc] = 45
                    if cc + 1 < rm.c2 and E.map[cr][cc + 1] == 14 then
                        E.map[cr][cc + 1] = 2; E.cover_hp[cr .. "_" .. (cc + 1)] = 45
                    end
                end
            end
        end
        if rIdx >= 2 then
            local br = math.random(rm.r1 + 1, math.max(rm.r1 + 1, rm.r2 - 1))
            local bc = math.random(rm.c1 + 1, math.max(rm.c1 + 1, rm.c2 - 1))
            if E.map[br][bc] == 14 then
                table.insert(E.barrels, { x = (bc - 0.5) * Data.TILE_S, y = (br - 0.5) * Data.TILE_S, hp = 14 })
            end
            local lr = math.random(rm.r1 + 1, math.max(rm.r1 + 1, rm.r2 - 1))
            local lc = math.random(rm.c1 + 1, math.max(rm.c1 + 1, rm.c2 - 1))
            if E.map[lr][lc] == 14 then
                local kinds = {"CREDITS", "MEDSTIM", "CREDITS", "RELIC"}
                local kind = (rIdx == #rooms - 1 and math.random() < 0.35) and "RELIC" or kinds[math.random(3)]
                table.insert(E.crates, { x = (lc - 0.5) * Data.TILE_S, y = (lr - 0.5) * Data.TILE_S, kind = kind, opened = false })
            end
        end
    end

    local types = {"GRUNT", "BRUISER", "SNIPER", "DRONE"}
    for i, sp in ipairs(enemySpots) do
        local etype = sp[3] or ((i == #enemySpots) and "BOSS" or types[math.random(#types)])
        local hp = 46 + threat * 10
        local spd = 56; local fire_cd = 1.35; local dmg = 9 + math.floor(threat * 1.5)
        if etype == "BRUISER" then hp = hp + 32; spd = 40; fire_cd = 1.55; dmg = dmg + 3
        elseif etype == "SNIPER" then hp = hp - 10; spd = 32; fire_cd = 2.1; dmg = dmg + 7
        elseif etype == "DRONE" then hp = hp - 12; spd = 92; fire_cd = 1.05; dmg = math.max(7, dmg - 2)
        elseif etype == "BOSS" then hp = hp * 2 + 40; spd = 48; fire_cd = 1.15; dmg = dmg + 4 end
        table.insert(E.enemies, {
            x = sp[1], y = sp[2], etype = etype, hp = hp, max_hp = hp,
            cd = 0.7 + math.random() * 0.7, base_cd = fire_cd, dmg = dmg,
            vx = (math.random() < 0.5) and spd or -spd,
            vy = (etype == "DRONE") and ((math.random() < 0.5) and 48 or -48) or 0,
            dx = 0, dy = 1, stun_timer = 0, exposed_timer = 0,
            telegraph = 0, aim_ang = 0, hit_flash = 0, pattern_flip = 0
        })
    end
end

-- ============================================================================
-- 3 SHIP-CLASS-MATCHED ENEMY BOARDING DUNGEONS (ACTUAL FTL WARSHIPS IN SPACE!)
-- ============================================================================
local function buildShipBoardingDungeon(E)
    local rows, cols = E.rows, E.cols
    -- Pure deep-space void background (tile 0)
    fillRect(E.map, rows, cols, 1, 1, rows, cols, 0)
    local bClass = string.upper(S.Game.board_ship_class or "FRIGATE")
    local rooms, enemySpots, spawnPos, vaultPos

    if bClass == "RAIDER" or bClass == "INTERCEPTOR" then
        -- CRAMPED ASYMMETRIC PIRATE RAIDER HULL (Breach Stern -> Cargo -> Flank Gun Bay -> Nose Cockpit!)
        fillRect(E.map, rows, cols, 28, 22, 42, 38, 29)
        fillRect(E.map, rows, cols, 14, 14, 30, 44, 29)
        fillRect(E.map, rows, cols, 5,  22, 16, 36, 29)

        buildRoom(E.map, rows, cols, 30, 24, 40, 36, 30, 1) -- Stern Drive Breach
        buildRoom(E.map, rows, cols, 16, 16, 29, 28, 14, 1) -- Port Smuggler Hold
        buildRoom(E.map, rows, cols, 16, 28, 29, 42, 28, 1) -- Starboard Gun Deck
        buildRoom(E.map, rows, cols, 7,  24, 16, 34, 14, 1) -- Forward Raider Bridge
        placeDoor(E.map, 30, 30, true); placeDoor(E.map, 22, 28, false)
        placeDoor(E.map, 16, 29, true); placeDoor(E.map, 16, 25, true)
        E.map[38][26] = 5; E.map[38][34] = 5; E.map[9][26] = 23; E.map[9][32] = 23
        fillRect(E.map, rows, cols, 9, 28, 10, 30, 4) -- Bridge Vault Core!

        spawnPos = { 30 * Data.TILE_S, 36 * Data.TILE_S }
        vaultPos = { 29 * Data.TILE_S, 9.5 * Data.TILE_S }
        rooms = { {r1=31,c1=25,r2=39,c2=35,cover=3}, {r1=17,c1=17,r2=28,c2=27,cover=4},
                  {r1=17,c1=29,r2=28,c2=41,cover=4}, {r1=8,c1=25,r2=15,c2=33,cover=2} }
        enemySpots = {
            {27*32, 33*32, "GRUNT"}, {33*32, 33*32, "GRUNT"},
            {21*32, 22*32, "BRUISER"}, {24*32, 25*32, "GRUNT"},
            {34*32, 22*32, "SNIPER"}, {37*32, 25*32, "DRONE"},
            {29*32, 12*32, "BOSS"}
        }

    elseif bClass == "DREADNOUGHT" then
        -- MASSIVE ARMORED MULTI-WING BATTLESHIP (Stern Hangar -> Twin Reactors -> Broadside Wings -> Command Bridge!)
        fillRect(E.map, rows, cols, 32, 20, 45, 44, 29)
        fillRect(E.map, rows, cols, 16, 6,  34, 58, 29)
        fillRect(E.map, rows, cols, 4,  18, 18, 46, 29)

        buildRoom(E.map, rows, cols, 34, 22, 43, 42, 14, 1) -- Stern Breach Hangar
        buildRoom(E.map, rows, cols, 18, 8,  32, 22, 28, 1) -- Port Broadside Battery
        buildRoom(E.map, rows, cols, 18, 22, 34, 42, 30, 1) -- Central Twin Reactor Spine
        buildRoom(E.map, rows, cols, 18, 42, 32, 56, 28, 1) -- Starboard Broadside Battery
        buildRoom(E.map, rows, cols, 6,  20, 18, 44, 14, 1) -- Forward Dreadnought Command CIC
        placeDoor(E.map, 34, 32, true); placeDoor(E.map, 25, 22, false); placeDoor(E.map, 25, 42, false)
        placeDoor(E.map, 18, 32, true); placeDoor(E.map, 18, 24, true); placeDoor(E.map, 18, 40, true)
        E.map[24][28] = 5; E.map[24][36] = 5; E.map[8][23] = 23; E.map[8][41] = 23
        fillRect(E.map, rows, cols, 8, 31, 9, 33, 4) -- Command Vault Core!

        spawnPos = { 32 * Data.TILE_S, 40 * Data.TILE_S }
        vaultPos = { 32 * Data.TILE_S, 8.5 * Data.TILE_S }
        rooms = { {r1=35,c1=23,r2=42,c2=41,cover=4}, {r1=19,c1=9,r2=31,c2=21,cover=5},
                  {r1=19,c1=23,r2=33,c2=41,cover=5}, {r1=19,c1=43,r2=31,c2=55,cover=5},
                  {r1=7,c1=21,r2=17,c2=43,cover=4} }
        enemySpots = {
            {27*32, 37*32, "GRUNT"}, {37*32, 37*32, "BRUISER"},
            {14*32, 23*32, "SNIPER"}, {16*32, 28*32, "GRUNT"},
            {29*32, 27*32, "DRONE"}, {35*32, 27*32, "BRUISER"},
            {48*32, 23*32, "SNIPER"}, {50*32, 28*32, "DRONE"},
            {26*32, 13*32, "BRUISER"}, {38*32, 13*32, "SNIPER"}, {32*32, 11*32, "BOSS"}
        }

    else
        -- NAVAL FRIGATE / CORVETTE (Twin-Corridor Warship: Aft Drive -> Port/Stbd Gun Bays -> Central CIC -> Bridge!)
        fillRect(E.map, rows, cols, 30, 18, 44, 46, 29)
        fillRect(E.map, rows, cols, 14, 12, 32, 52, 29)
        fillRect(E.map, rows, cols, 5,  20, 16, 44, 29)

        buildRoom(E.map, rows, cols, 32, 20, 42, 44, 30, 1) -- Aft Engineering Breach
        buildRoom(E.map, rows, cols, 16, 14, 30, 26, 28, 1) -- Port Gun Battery
        buildRoom(E.map, rows, cols, 16, 26, 32, 38, 14, 1) -- Central Tactical CIC
        buildRoom(E.map, rows, cols, 16, 38, 30, 50, 28, 1) -- Starboard Gun Battery
        buildRoom(E.map, rows, cols, 7,  22, 16, 42, 14, 1) -- Forward Bridge
        placeDoor(E.map, 32, 32, true); placeDoor(E.map, 23, 26, false); placeDoor(E.map, 23, 38, false)
        placeDoor(E.map, 16, 32, true); placeDoor(E.map, 30, 20, true); placeDoor(E.map, 30, 44, true)
        E.map[39][24] = 5; E.map[39][40] = 5; E.map[9][25] = 23; E.map[9][39] = 23
        fillRect(E.map, rows, cols, 9, 31, 10, 33, 4) -- Forward Bridge Vault Core!

        spawnPos = { 32 * Data.TILE_S, 38 * Data.TILE_S }
        vaultPos = { 32 * Data.TILE_S, 9.5 * Data.TILE_S }
        rooms = { {r1=33,c1=21,r2=41,c2=43,cover=4}, {r1=17,c1=15,r2=29,c2=25,cover=4},
                  {r1=17,c1=27,r2=31,c2=37,cover=3}, {r1=17,c1=39,r2=29,c2=49,cover=4},
                  {r1=8,c1=23,r2=15,c2=41,cover=3} }
        enemySpots = {
            {27*32, 35*32, "GRUNT"}, {37*32, 35*32, "GRUNT"},
            {19*32, 22*32, "BRUISER"}, {21*32, 26*32, "GRUNT"},
            {32*32, 24*32, "DRONE"}, {43*32, 22*32, "SNIPER"},
            {45*32, 26*32, "GRUNT"}, {32*32, 12*32, "BOSS"}
        }
    end

    registerShipDoors(E)
    populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
    E.player.x, E.player.y = spawnPos[1], spawnPos[2]
    E.player.dx, E.player.dy = 0, -1
end

-- ============================================================================
-- 4 GENUINELY DIFFERENTIATED PLANET DUNGEON BIOMES (RE-RANDOMIZED ON CLEAR!)
-- ============================================================================
local function buildBiomeDungeon(E, hub, dist)
    local rows, cols = E.rows, E.cols
    local dngId = dist.dungeon_id
    S.Game.dungeon_seeds = S.Game.dungeon_seeds or {}
    if not S.Game.dungeon_seeds[dngId] then
        S.Game.dungeon_seeds[dngId] = math.random(1000, 99999)
    end
    E.dungeon_id = dngId
    local seed = S.Game.dungeon_seeds[dngId]
    local flip = (seed % 2 == 1)
    local rooms, enemySpots, spawnPos, vaultPos

    if hub.theme == "BALTIMORE" then
        -- BALTIMORE: FLOODED SPILLWAY SEWER TRENCHES (Water canals + narrow choke bridges!)
        fillRect(E.map, rows, cols, 6, 6, 44, 58, 15) -- Flooded basin!
        strokeRect(E.map, rows, cols, 5, 5, 45, 59, 1)
        buildRoom(E.map, rows, cols, 32, 8,  43, 22, 14, 1) -- Entry Sluice Gate
        buildRoom(E.map, rows, cols, 10, 8,  22, 24, 14, 1) -- North Pump Room
        buildRoom(E.map, rows, cols, 10, 38, 22, 56, 14, 1) -- East Turbine Bay
        buildRoom(E.map, rows, cols, 30, 38, 43, 56, 14, 1) -- Spillway Vault Basin
        -- Narrow raised catwalk bridges spanning water!
        fillRect(E.map, rows, cols, 22, 14, 32, 17, 14)
        fillRect(E.map, rows, cols, 14, 24, 18, 38, 14)
        fillRect(E.map, rows, cols, 22, 46, 30, 49, 14)
        if flip then fillRect(E.map, rows, cols, 35, 22, 38, 38, 14) end
        fillRect(E.map, rows, cols, 39, 49, 40, 51, 4)

        spawnPos = { 15 * 32, 39 * 32 }
        vaultPos = { 50 * 32, 39.5 * 32 }
        rooms = { {r1=33,c1=9,r2=42,c2=21,cover=3}, {r1=11,c1=9,r2=21,c2=23,cover=4},
                  {r1=11,c1=39,r2=21,c2=55,cover=5}, {r1=31,c1=39,r2=42,c2=55,cover=4} }
        enemySpots = {
            {15*32, 34*32, "GRUNT"}, {14*32, 16*32, "BRUISER"}, {20*32, 14*32, "GRUNT"},
            {44*32, 15*32, "SNIPER"}, {51*32, 18*32, "DRONE"}, {45*32, 35*32, "BRUISER"}, {50*32, 37*32, "BOSS"}
        }

    elseif hub.theme == "LUNA" then
        -- LUNA / TYCHO: CIRCULAR PRESSURIZED REACTOR HUB (Central Octagonal Ring + 4 Radial Chambers!)
        buildRoom(E.map, rows, cols, 17, 21, 33, 43, 14, 1) -- Central Reactor Ring!
        fillRect(E.map, rows, cols, 23, 29, 27, 35, 1)      -- Solid armored core pillar in center!
        buildRoom(E.map, rows, cols, 35, 24, 44, 40, 14, 1) -- South Entry Airlock
        buildRoom(E.map, rows, cols, 6,  24, 15, 40, 14, 1) -- North Vault Chamber
        buildRoom(E.map, rows, cols, 19, 7,  31, 19, 14, 1) -- West Scrubber Wing
        buildRoom(E.map, rows, cols, 19, 45, 31, 57, 14, 1) -- East Coolant Wing
        -- Connect all 4 radial spokes!
        fillRect(E.map, rows, cols, 33, 30, 35, 34, 14)
        fillRect(E.map, rows, cols, 15, 30, 17, 34, 14)
        fillRect(E.map, rows, cols, 23, 19, 27, 21, 14)
        fillRect(E.map, rows, cols, 23, 43, 27, 45, 14)
        fillRect(E.map, rows, cols, 8, 31, 9, 33, 4)

        spawnPos = { 32 * 32, 41 * 32 }
        vaultPos = { 32 * 32, 8.5 * 32 }
        rooms = { {r1=36,c1=25,r2=43,c2=39,cover=3}, {r1=18,c1=22,r2=32,c2=42,cover=5},
                  {r1=20,c1=8,r2=30,c2=18,cover=4}, {r1=20,c1=46,r2=30,c2=56,cover=4},
                  {r1=7,c1=25,r2=14,c2=39,cover=3} }
        enemySpots = {
            {28*32, 31*32, "GRUNT"}, {36*32, 31*32, "DRONE"},
            {13*32, 25*32, "SNIPER"}, {51*32, 25*32, "BRUISER"},
            {26*32, 20*32, "GRUNT"}, {38*32, 20*32, "DRONE"},
            {32*32, 11*32, "BOSS"}
        }

    elseif hub.theme == "MARS" then
        -- MARS / PHOBOS: FORTIFIED MILITARY MISSILE-SILO COMPLEX (Long firing lanes & flanking tunnels!)
        buildRoom(E.map, rows, cols, 35, 10, 44, 54, 14, 1) -- South Staging Trench
        buildRoom(E.map, rows, cols, 20, 18, 33, 46, 28, 1) -- Central Kill-Zone Firing Range
        buildRoom(E.map, rows, cols, 18, 6,  35, 15, 14, 1) -- West Flanking Tunnel
        buildRoom(E.map, rows, cols, 18, 49, 35, 58, 14, 1) -- East Flanking Tunnel
        buildRoom(E.map, rows, cols, 6,  14, 17, 50, 14, 1) -- North Missile Silo Vault
        fillRect(E.map, rows, cols, 33, 30, 35, 34, 14)
        fillRect(E.map, rows, cols, 34, 11, 36, 13, 14); fillRect(E.map, rows, cols, 34, 51, 36, 53, 14)
        fillRect(E.map, rows, cols, 25, 15, 28, 18, 14); fillRect(E.map, rows, cols, 25, 46, 28, 49, 14)
        fillRect(E.map, rows, cols, 17, 30, 20, 34, 14)
        if flip then fillRect(E.map, rows, cols, 17, 14, 19, 15, 14) else fillRect(E.map, rows, cols, 17, 49, 19, 50, 14) end
        E.map[8][18] = 23; E.map[8][46] = 23
        fillRect(E.map, rows, cols, 8, 31, 9, 33, 4)

        spawnPos = { 32 * 32, 41 * 32 }
        vaultPos = { 32 * 32, 8.5 * 32 }
        rooms = { {r1=36,c1=11,r2=43,c2=53,cover=4}, {r1=21,c1=19,r2=32,c2=45,cover=6},
                  {r1=19,c1=7,r2=34,c2=14,cover=2}, {r1=19,c1=50,r2=34,c2=57,cover=2},
                  {r1=7,c1=15,r2=16,c2=49,cover=4} }
        enemySpots = {
            {26*32, 29*32, "BRUISER"}, {38*32, 29*32, "BRUISER"}, {32*32, 24*32, "SNIPER"},
            {10*32, 24*32, "GRUNT"}, {53*32, 24*32, "GRUNT"},
            {24*32, 12*32, "SNIPER"}, {40*32, 12*32, "DRONE"}, {32*32, 11*32, "BOSS"}
        }

    else
        -- BELT / WILD SPACE: WINDING EXCAVATED ASTEROID / ICE-BORE CAVERNS!
        buildRoom(E.map, rows, cols, 34, 8,  44, 24, 14, 1) -- Bore Entry Cavern
        buildRoom(E.map, rows, cols, 22, 18, 33, 36, 14, 1) -- Staggered Ore Pocket
        buildRoom(E.map, rows, cols, 8,  10, 20, 28, 14, 1) -- Northwest Ice Gallery
        buildRoom(E.map, rows, cols, 10, 38, 25, 56, 14, 1) -- Northeast Smuggler Cache
        buildRoom(E.map, rows, cols, 30, 40, 43, 56, 14, 1) -- Deep Core Vault
        fillRect(E.map, rows, cols, 32, 19, 35, 22, 14)
        fillRect(E.map, rows, cols, 20, 21, 22, 24, 14)
        fillRect(E.map, rows, cols, 14, 28, 17, 38, 14)
        fillRect(E.map, rows, cols, 25, 46, 30, 49, 14)
        if flip then fillRect(E.map, rows, cols, 26, 36, 29, 40, 14) end
        fillRect(E.map, rows, cols, 39, 49, 40, 51, 4)

        spawnPos = { 14 * 32, 40 * 32 }
        vaultPos = { 50 * 32, 39.5 * 32 }
        rooms = { {r1=35,c1=9,r2=43,c2=23,cover=3}, {r1=23,c1=19,r2=32,c2=35,cover=5},
                  {r1=9,c1=11,r2=19,c2=27,cover=4}, {r1=11,c1=39,r2=24,c2=55,cover=5},
                  {r1=31,c1=41,r2=42,c2=55,cover=4} }
        enemySpots = {
            {24*32, 28*32, "GRUNT"}, {31*32, 26*32, "BRUISER"},
            {17*32, 14*32, "DRONE"}, {23*32, 16*32, "GRUNT"},
            {46*32, 16*32, "SNIPER"}, {51*32, 20*32, "GRUNT"},
            {47*32, 36*32, "BOSS"}
        }
    end

    populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
    E.player.x, E.player.y = spawnPos[1], spawnPos[2]
    E.player.dx, E.player.dy = 0, -1
end

-- ============================================================================
-- MASTER MAP LOADER
-- ============================================================================
function World.loadMap(mode, customMsg, opts)
    opts = opts or {}
    S.Game.scene = "EXPLORE"
    S.Game.map_id = mode
    S.HubModal.active = false
    S.DialogModal.active = false
    S.PartySelect.active = false
    World.initAmbientParticles(mode)

    local isInterior = (mode == "INT_CANTINA" or mode == "INT_OFFICE" or mode == "INT_DEPOT" or mode == "INT_EMBASSY" or mode == "INT_SLUM_SHOP" or mode == "INT_MCRN_CMD" or mode == "INT_WAR_MESS" or mode == "INT_MCRN_DEPOT" or mode == "INT_MARS_CANTEEN" or mode == "INT_MARS_FRONTIER" or mode == "INT_VALLIS_YARD")
    local isShip = (mode == "SHIP")
    local sc = S.getShipClass()
    local isEarthD1 = (mode == "HUB_TOWN" and S.Game.hub_idx == 1 and (S.Game.district_idx or 1) == 1)
    local isMarsD1  = (mode == "HUB_TOWN" and S.Game.hub_idx == 3 and (S.Game.district_idx or 1) == 1)
    local isMarsD2  = (mode == "HUB_TOWN" and S.Game.hub_idx == 3 and (S.Game.district_idx or 1) == 2)
    local isHideout = (mode == "SLUM_HIDEOUT" or mode == "MARS_LOCKUP" or mode == "MARS_SHAFT")
    local rows = isInterior and 18 or (isHideout and 18 or (isEarthD1 and EarthHub.ROWS or (isMarsD1 and MarsHub.ROWS or (isMarsD2 and MarsD2Hub.ROWS or (isShip and 29 or Data.MAP_ROWS)))))
    local cols = isInterior and 24 or (isHideout and 24 or (isEarthD1 and EarthHub.COLS or (isMarsD1 and MarsHub.COLS or (isMarsD2 and MarsD2Hub.COLS or (isShip and ((sc.id == "VANGUARD" or sc.id == "MULE") and 36 or 34) or Data.MAP_COLS)))))
    local map_w = cols * Data.TILE_S
    local map_h = rows * Data.TILE_S

    local maxHp = S.getCaptainMaxHP()
    local maxShld = S.getCaptainMaxShield()
    S.Game.captain_hp = S.clamp(S.Game.captain_hp or maxHp, 25, maxHp)

    local E = {
        rows = rows, cols = cols, map_w = map_w, map_h = map_h,
        map = {}, cover_hp = {}, labels = {}, buildings = {},
        npcs = {}, walkers = {}, decals = {}, ship_rooms = {}, fault_nodes = {}, door_open = {},
        interact_target = nil,
        cam = { x = 0, y = 0 },
        breadcrumbs = {},
        door_cooldown = 0.35,
        msg_lock = (customMsg and #customMsg > 0) and 3.2 or 0,
        player = {
            x = map_w * 0.5, y = map_h * 0.5, dx = 0, dy = -1,
            hp = S.Game.captain_hp, max_hp = maxHp,
            shield = maxShld, max_shield = maxShld, shield_delay = 0,
            cd = 0, heat = 0, overheated = false,
            ability_cd = 0, rampage_timer = 0,
            free_grenade = (S.Game.a_idx == 3),
            hit_flash = 0, moving = false, step_t = 0,
            roll_t = 0, roll_dur = 0.34, roll_cd = 0, roll_dx = 0, roll_dy = 0,
            muzzle_t = 0, recoil_t = 0
        },
        squad = World.getAwaySquadFromSelection(),
        enemies = {}, barrels = {}, crates = {},
        bullets = {}, casings = {}, sparks = {}, dust = {}, float_txt = {},
        msg = customMsg or ""
    }
    S.Explore = E

    for r = 1, rows do
        E.map[r] = {}
        for c = 1, cols do
            E.map[r][c] = (not isShip and (r == 1 or r == rows or c == 1 or c == cols)) and 1 or 0
        end
    end

    local hub = Data.HUBS[S.Game.hub_idx]
    local dist = Data.getDistrict(S.Game.hub_idx, S.Game.district_idx)

    if mode == "SHIP" then
        buildShipInterior(E)
        E.player.dx, E.player.dy = 0, -1

    elseif mode == "HUB_TOWN" then
        if S.Game.hub_idx == 1 and (S.Game.district_idx or 1) == 1 then
            EarthHub.build(E, hub, dist, opts)
        elseif S.Game.hub_idx == 3 and (S.Game.district_idx or 1) == 1 then
            MarsHub.build(E, hub, dist, opts)
        elseif S.Game.hub_idx == 3 and (S.Game.district_idx or 1) == 2 then
            MarsD2Hub.build(E, hub, dist, opts)
        else
            buildUniqueHub(E, hub, dist, opts)
        end
    elseif mode == "SLUM_HIDEOUT" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 14, 1)
        E.map[4][12] = 4; E.map[4][13] = 4
        local spawnPos = { 12.5 * Data.TILE_S, 14.2 * Data.TILE_S }
        local vaultPos = { 12.5 * Data.TILE_S, 4.0 * Data.TILE_S }
        local rooms = { { r1 = 3, c1 = 3, r2 = 15, c2 = 22, cover = 6 } }
        local enemySpots = {
            { 6.5 * Data.TILE_S, 7.5 * Data.TILE_S, "GRUNT" },
            { 10.5 * Data.TILE_S, 6.5 * Data.TILE_S, "BRUISER" },
            { 15.5 * Data.TILE_S, 6.5 * Data.TILE_S, "GRUNT" },
            { 18.5 * Data.TILE_S, 8.5 * Data.TILE_S, "SNIPER" }
        }
        populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
        E.player.x, E.player.y = spawnPos[1], spawnPos[2]
        E.player.dx, E.player.dy = 0, -1

    elseif mode == "MARS_LOCKUP" then
        -- Surprise 1-room breach tying into the existing OPA railgun-capacitor smuggling rumor!
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        E.map[4][12] = 4; E.map[4][13] = 4
        local spawnPos = { 12.5 * Data.TILE_S, 14.2 * Data.TILE_S }
        local vaultPos = { 12.5 * Data.TILE_S, 4.0 * Data.TILE_S }
        local rooms = { { r1 = 3, c1 = 3, r2 = 15, c2 = 22, cover = 7 } }
        local enemySpots = {
            { 5.5 * Data.TILE_S, 6.8 * Data.TILE_S, "GRUNT" },
            { 9.5 * Data.TILE_S, 5.8 * Data.TILE_S, "BRUISER" },
            { 14.5 * Data.TILE_S, 6.5 * Data.TILE_S, "GRUNT" },
            { 18.5 * Data.TILE_S, 7.2 * Data.TILE_S, "SNIPER" },
            { 12.5 * Data.TILE_S, 8.5 * Data.TILE_S, "GRUNT" }
        }
        populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
        E.player.x, E.player.y = spawnPos[1], spawnPos[2]
        E.player.dx, E.player.dy = 0, -1

    elseif mode == "MARS_SHAFT" then
        -- 1-room canyon ore shaft breach below Mariner Valley Foundry!
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        E.map[4][12] = 4; E.map[4][13] = 4
        local spawnPos = { 12.5 * Data.TILE_S, 14.2 * Data.TILE_S }
        local vaultPos = { 12.5 * Data.TILE_S, 4.0 * Data.TILE_S }
        local rooms = { { r1 = 3, c1 = 3, r2 = 15, c2 = 22, cover = 7 } }
        local enemySpots = {
            { 5.5 * Data.TILE_S, 6.5 * Data.TILE_S, "GRUNT" },
            { 9.0 * Data.TILE_S, 5.5 * Data.TILE_S, "BRUISER" },
            { 15.0 * Data.TILE_S, 6.0 * Data.TILE_S, "DRONE" },
            { 18.5 * Data.TILE_S, 7.5 * Data.TILE_S, "SNIPER" },
            { 12.5 * Data.TILE_S, 8.2 * Data.TILE_S, "GRUNT" }
        }
        populateCombatRooms(E, rooms, spawnPos, vaultPos, enemySpots)
        E.player.x, E.player.y = spawnPos[1], spawnPos[2]
        E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_MARS_FRONTIER" then
        buildRoom(E.map, rows, cols, 2, 3, 16, 22, 14, 1)
        fillRect(E.map, rows, cols, 6, 6, 6, 19, 17)
        E.map[9][5] = 18; E.map[12][5] = 18; E.map[9][20] = 18; E.map[12][20] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.decals, { r = 3, c = 5, tc = 3, tr = 6 }); table.insert(E.decals, { r = 3, c = 20, tc = 3, tr = 6 })
        table.insert(E.npcs, { x = 9.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.officer, role = "FRONTIER DISPATCH (JOBS)", modal = "OFFICE_JOBS", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 15.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Survey Officer", role = "PERMITS, LOANS & REP", modal = "OFFICE_PERMITS", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 5.5 * Data.TILE_S,  y = 13.5 * Data.TILE_S, name = "Frontier Sentry", role = "MCRN OUTPOST GUARD", chatter = "Dust storm rolled in off the rift wall. Keep your transponder hot.", npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_MARS_CANTEEN" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 25, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 19, 17)
        E.map[10][5] = 18; E.map[10][6] = 18; E.map[13][5] = 18; E.map[13][6] = 18
        E.map[10][18] = 18; E.map[10][19] = 18; E.map[13][18] = 18; E.map[13][19] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.npcs, { x = 8.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.bartender, role = "CANTEEN KEEPER (MORALE & RUMORS)", modal = "CANTINA_BAR", npc_idx = 0, portrait_idx = 1 })
        table.insert(E.npcs, { x = 12.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = hub.fixer, role = "YARD FIXER (CONTRACTS)", modal = "CANTINA_JOBS", npc_idx = 1, portrait_idx = 2 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Shift Foreman", role = "FOUNDRY CREW (8 ROLES)", modal = "CANTINA_HIRE", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 4.5 * Data.TILE_S,  y = 11.5 * Data.TILE_S, name = "Off-Duty Miner", role = "PATRON", chatter = "Heard drilling rigs stopped near the abandoned ore shaft. Somebody's running contraband down there.", npc_idx = 2, portrait_idx = 3 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_VALLIS_YARD" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 18, 17)
        fillRect(E.map, rows, cols, 9, 20, 11, 21, 7)
        E.map[11][5] = 2; E.map[12][5] = 2; E.map[13][19] = 2
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.npcs, { x = 7.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.mechanic, role = "YARD DRYDOCK (REPAIRS & FUEL)", modal = "DEPOT_SERVICE", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 12.0 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Railgun Machinist", role = "FOUNDRY MODS & GEAR", modal = "DEPOT_MODS", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Salvage Broker", role = "SHIPYARD (WORKHORSE HULLS)", modal = "DEPOT_SHIPYARD", npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_MCRN_CMD" then
        buildRoom(E.map, rows, cols, 2, 3, 16, 22, 14, 1)
        fillRect(E.map, rows, cols, 6, 6, 6, 19, 17)
        E.map[9][5] = 18; E.map[12][5] = 18; E.map[9][20] = 18; E.map[12][20] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.decals, { r = 3, c = 5, tc = 3, tr = 6 }); table.insert(E.decals, { r = 3, c = 20, tc = 3, tr = 6 })
        table.insert(E.npcs, { x = 9.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.officer, role = "MCRN NAVAL COMMAND (JOBS)", modal = "OFFICE_JOBS", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 15.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Provost Marshal", role = "PERMITS, LOANS & REP", modal = "OFFICE_PERMITS", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 5.5 * Data.TILE_S,  y = 13.5 * Data.TILE_S, name = "MCRN Marine", role = "COMMAND SENTRY", chatter = "State your hull ID at the desk, spacer. Command doesn't wait.", npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_WAR_MESS" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 25, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 19, 17)
        E.map[10][5] = 18; E.map[10][6] = 18; E.map[13][5] = 18; E.map[13][6] = 18
        E.map[10][18] = 18; E.map[10][19] = 18; E.map[13][18] = 18; E.map[13][19] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.npcs, { x = 8.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.bartender, role = "STEWARD (MORALE & RUMORS)", modal = "CANTINA_BAR", npc_idx = 0, portrait_idx = 1 })
        table.insert(E.npcs, { x = 12.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = hub.fixer, role = "FIXER (TACTICAL CONTRACTS)", modal = "CANTINA_JOBS", npc_idx = 1, portrait_idx = 2 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Ex-MCRN Recruiter", role = "DISCIPLINED CREW (8 ROLES)", modal = "CANTINA_HIRE", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 4.5 * Data.TILE_S,  y = 11.5 * Data.TILE_S, name = "Off-Duty Marine", role = "PATRON", chatter = hub.rumor, npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_MCRN_DEPOT" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 18, 17)
        fillRect(E.map, rows, cols, 9, 20, 11, 21, 7)
        E.map[11][5] = 2; E.map[12][5] = 2; E.map[13][19] = 2
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.npcs, { x = 7.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.mechanic, role = "DRYDOCK (REPAIRS, FUEL & STIMS)", modal = "DEPOT_SERVICE", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 12.0 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Ordnance Chief", role = "RAILGUN & ARMOR MODS", modal = "DEPOT_MODS", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Fleet Broker", role = "SHIPYARD (LEGAL HULLS)", modal = "DEPOT_SHIPYARD", npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_EMBASSY" then
        buildRoom(E.map, rows, cols, 2, 3, 16, 22, 14, 1)
        fillRect(E.map, rows, cols, 6, 6, 6, 19, 17)
        E.map[9][5] = 18; E.map[12][5] = 18; E.map[9][20] = 18; E.map[12][20] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.decals, { r = 3, c = 5, tc = 3, tr = 6 }); table.insert(E.decals, { r = 3, c = 20, tc = 3, tr = 6 })
        table.insert(E.npcs, { x = 9.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = "Consul Kovar", role = "MCRN EMBASSY (FIX REP & HIRE)", modal = "MARTIAN_EMBASSY", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 15.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Attache Lind", role = "MCRN DISPATCH (CONTRACTS)", modal = "OFFICE_JOBS", npc_idx = 3, portrait_idx = 6 })
        table.insert(E.npcs, { x = 5.5 * Data.TILE_S,  y = 13.5 * Data.TILE_S, name = "MCRN Marine", role = "EMBASSY SENTRY", chatter = "State your business at the desk, spacer. Keep it brief.", npc_idx = 3, portrait_idx = 6 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_SLUM_SHOP" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 18, 17)
        E.map[10][5] = 2; E.map[11][5] = 2; E.map[10][19] = 2; E.map[11][19] = 2
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.npcs, { x = 9.0 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = "Fence 'Slick' Marlow", role = "CONTRABAND & EARTHER MUSCLE", modal = "SLUM_SHOP", npc_idx = 1, portrait_idx = 2 })
        table.insert(E.npcs, { x = 15.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Fixer 'Viper'", role = "SHADY STREET JOBS", modal = "CANTINA_JOBS", npc_idx = 2, portrait_idx = 3 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_CANTINA" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 25, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 19, 17)
        E.map[10][5] = 18; E.map[10][6] = 18; E.map[13][5] = 18; E.map[13][6] = 18
        E.map[10][18] = 18; E.map[10][19] = 18; E.map[13][18] = 18; E.map[13][19] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        for _, sc_c in ipairs({7, 10, 14, 17}) do table.insert(E.decals, { r = 2, c = sc_c, tc = 5, tr = 6 }) end
        for _, bc in ipairs({7, 9, 11, 13, 15, 17}) do table.insert(E.decals, { r = 7, c = bc, tc = 5, tr = 5 }) end
        table.insert(E.decals, { r = 14, c = 4, tc = 6, tr = 6 })

        table.insert(E.npcs, { x = 8.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.bartender, role = "BARKEEP (MORALE & RUMORS)", modal = "CANTINA_BAR",  npc_idx = 0, portrait_idx = 1 })
        table.insert(E.npcs, { x = 12.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = hub.fixer,     role = "FIXER (OPA & SYNDICATE JOBS)", modal = "CANTINA_JOBS", npc_idx = 1, portrait_idx = 2 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Crew Broker", role = "RECRUITER (8 ROLES)", modal = "CANTINA_HIRE", npc_idx = 2, portrait_idx = 3 })
        table.insert(E.npcs, { x = 4.5 * Data.TILE_S,  y = 11.5 * Data.TILE_S, name = "Off-Duty Belter", role = "PATRON", chatter = hub.rumor, npc_idx = 2, portrait_idx = 3 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_OFFICE" then
        buildRoom(E.map, rows, cols, 2, 3, 16, 22, 14, 1)
        fillRect(E.map, rows, cols, 6, 7, 6, 17, 17)
        E.map[9][5] = 18; E.map[12][5] = 18; E.map[9][19] = 18; E.map[12][19] = 18
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.decals, { r = 3, c = 4, tc = 3, tr = 6 }); table.insert(E.decals, { r = 3, c = 21, tc = 3, tr = 6 })
        table.insert(E.decals, { r = 14, c = 5, tc = 3, tr = 6 }); table.insert(E.decals, { r = 14, c = 20, tc = 3, tr = 6 })

        table.insert(E.npcs, { x = 10.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = hub.officer, role = "DISPATCH (FACTION JOBS)", modal = "OFFICE_JOBS", npc_idx = 3, portrait_idx = 4 })
        table.insert(E.npcs, { x = 15.0 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Finance & Customs", role = "LOAN, PERMITS & HEAT", modal = "OFFICE_PERMITS", npc_idx = 3, portrait_idx = 4 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "INT_DEPOT" then
        buildRoom(E.map, rows, cols, 2, 2, 16, 23, 28, 1)
        fillRect(E.map, rows, cols, 6, 5, 6, 18, 17)
        fillRect(E.map, rows, cols, 9, 20, 11, 21, 7)
        E.map[11][5] = 2; E.map[12][5] = 2; E.map[13][19] = 2
        fillRect(E.map, rows, cols, 15, 11, 15, 13, 8); E.map[16][12] = 8
        table.insert(E.decals, { r = 9, c = 8, tc = 2, tr = 6 }); table.insert(E.decals, { r = 12, c = 14, tc = 0, tr = 6 })
        table.insert(E.decals, { r = 2, c = 18, tc = 7, tr = 6 }); table.insert(E.decals, { r = 14, c = 4, tc = 6, tr = 6 })

        table.insert(E.npcs, { x = 7.5 * Data.TILE_S,  y = 4.6 * Data.TILE_S, name = hub.mechanic, role = "DRYDOCK (REPAIRS, FUEL & STIMS)", modal = "DEPOT_SERVICE", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 12.0 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Tech Quartermaster", role = "WEAPON UPGRADES & MODS", modal = "DEPOT_MODS", npc_idx = 4, portrait_idx = 5 })
        table.insert(E.npcs, { x = 16.5 * Data.TILE_S, y = 4.6 * Data.TILE_S, name = "Hull Broker", role = "SHIPYARD (UPGRADE DAWNTREADER)", modal = "DEPOT_SHIPYARD", npc_idx = 3, portrait_idx = 4 })
        E.player.x, E.player.y = 12 * Data.TILE_S, 13.5 * Data.TILE_S; E.player.dx, E.player.dy = 0, -1

    elseif mode == "BOARDING" then
        buildShipBoardingDungeon(E)

    else
        buildBiomeDungeon(E, hub, dist)
    end

    for idx, s in ipairs(E.squad) do
        local off = (idx == 1) and -36 or 36
        local sx = E.player.x + off
        local sy = E.player.y + (isInterior and -16 or 28)
        if World.isSolidForWalk(sx, sy) then sx, sy = E.player.x, E.player.y end
        s.x, s.y = sx, sy; s.tx, s.ty = sx, sy
    end

    E.breadcrumbs = { { x = E.player.x, y = E.player.y } }
    local visW = Data.VW / Data.WORLD_ZOOM
    local visH = Data.VH / Data.WORLD_ZOOM
    E.cam.x = S.clamp(E.player.x - visW * 0.5, 0, math.max(0, map_w - visW))
    E.cam.y = S.clamp(E.player.y - visH * 0.5, 0, math.max(0, map_h - visH))
end

local function isInsideAnyBuilding(px, py)
    local E = S.Explore
    if not E or not E.buildings then return false end
    local TS = Data.TILE_S
    for _, b in ipairs(E.buildings) do
        local x1, y1 = (b.c1 - 1) * TS - 6, (b.r1 - 1) * TS - 6
        local x2, y2 = b.c2 * TS + 6, b.r2 * TS + 6
        if px >= x1 and px <= x2 and py >= y1 and py <= y2 then return true end
    end
    return false
end

function World.updateWalkers(dt)
    local E = S.Explore
    if not E then return end
    -- Animate ambient Dockyard ship landing & takeoff on Pad V!
    if E.dock_pads then
        for _, ds in ipairs(E.dock_pads) do
            if ds.state == "AMBIENT" then
                ds.t = (ds.t + dt) % 20.0
                if ds.t < 6.5 then ds.z = 0
                elseif ds.t < 10.5 then
                    local f = (ds.t - 6.5) / 4.0
                    ds.z = (f * f) * 520
                elseif ds.t < 15.5 then ds.z = 520
                else
                    local f = 1.0 - (ds.t - 15.5) / 4.5
                    ds.z = (f * f) * 520
                end
            end
        end
    end
    if not E.walkers then return end
    for _, w in ipairs(E.walkers) do
        if isInsideAnyBuilding(w.x, w.y) or World.isSolidForWalk(w.x, w.y) then
            if E.player then w.x = E.player.x + 28; w.y = E.player.y + 18 end
            w.ax, w.ay = w.x - 48, w.y; w.bx, w.by = w.x + 48, w.y
        end
        if w.pause_t > 0 then
            w.pause_t = w.pause_t - dt
            w.moving = false
        else
            local tx = w.toB and w.bx or w.ax
            local ty = w.toB and w.by or w.ay
            local dx, dy = tx - w.x, ty - w.y
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist < 10 then
                w.toB = not w.toB
                w.pause_t = 1.4 + math.random() * 2.2
                w.moving = false
            else
                local ndx, ndy = dx / dist, dy / dist
                w.dx, w.dy = ndx, ndy
                local nx = w.x + ndx * w.spd * dt
                local ny = w.y + ndy * w.spd * dt
                local blocked = World.isSolidForWalk(nx - 8, ny - 6) or World.isSolidForWalk(nx + 8, ny + 6)
                             or isInsideAnyBuilding(nx, ny)
                if not blocked then
                    w.x, w.y = nx, ny; w.moving = true
                else
                    w.toB = not w.toB; w.pause_t = 0.8; w.moving = false
                end
            end
        end
    end
end

return World
