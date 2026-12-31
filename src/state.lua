-- ============================================================================
-- src/state.lua -- Shared Runtime State, Credits, Ship Classes & Smart Comms (v5.3)
-- ============================================================================

local Data = require("src.data")

local S = {
    global_time = 0,
    shake_t = 0,
    shake_mag = 0,
    flash_t = 0,
    flash_col = {1, 1, 1},
    hitstop_t = 0,

    InputMode = "gamepad",

    Records = {
        runs_played = 0,
        best_contracts = 0,
        best_threat = 1,
        best_credits = 0,
        total_crew_lost = 0,
        total_bosses = 0
    },

    Profile = {
        tutorial_done = false,
        has_saved_run = false
    },

    Game = {},
    Checkpoint = nil,

    TitleUI = { cursor = 1 },
    Tutorial = { active = false },
    CharCreate = { step = 1, h_idx = 2, c_idx = 1, a_idx = 1, pool = {}, picked = {}, draft_cur = 1 },
    IntroUI = { page = 1, pages = {} },
    ShipReturn = { x = nil, y = nil, dx = nil, dy = nil },
    HazardGauntlet = {},
    FuelAlert = { active = false, msg = "" },
    PauseUI = { active = false, cursor = 1, tab = "MENU" },
    StatsUI = { cursor = 1 },
    StarChartUI = { cursor = 1 },
    FailUI = { title = "", desc = "", cursor = 1, lock_t = 0 },
    Explore = {},
    HubModal = { active = false, title = "", desc = "", items = {}, cursor = 1, portrait_idx = 1, show_credits = false },
    DialogModal = {
        active = false,
        speaker = "", role = "", text = "",
        portrait_idx = 8, left_portrait = 0, left_name = "CAPTAIN", active_side = "RIGHT",
        choices = nil, cursor = 1
    },
    -- Smart Bottom Comms Strip (MORT-7 & Crew Chatter -- instantly cleared on menus!)
    Radio = { active = false, speaker = "MORT-7", portrait_idx = 8, text = "", timer = 0, max_t = 4.2, cd = 0, last_line = "" },
    PartySelect = { active = false, cursor = 1, selected = {}, on_confirm = nil, title = "" },
    LoadoutUI = { cursor = 1 },
    MapUI = { options = {}, sel = 1 },
    EventUI = { node = nil, choice = 1 },
    Minigame = {},
    HailUI = {},
    SpaceCombat = {},
    AmbientParticles = {},

    Transition = {
        active = false, phase = "NONE", timer = 0, fade = 0,
        door_ref = nil, step_dx = 0, step_dy = 0, on_midpoint = nil
    },

    HubMemory = { hub_idx = nil, district_idx = nil, return_x = nil, return_y = nil, return_door_id = nil },

    Fonts = {},
    Hooks = {}
}

function S.clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function S.deepcopy(orig)
    if type(orig) ~= "table" then return orig end
    local copy = {}
    for k, v in pairs(orig) do
        if type(v) ~= "function" then copy[k] = S.deepcopy(v) end
    end
    return copy
end

function S.dist2d(x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    return math.sqrt(dx * dx + dy * dy)
end

function S.addShake(mag, dur)
    if mag > S.shake_mag then S.shake_mag = mag end
    if dur > S.shake_t then S.shake_t = dur end
end

function S.addFlash(col, dur)
    S.flash_col = col
    S.flash_t = math.max(S.flash_t, dur or 0.08)
end

function S.addHitstop(dur)
    S.hitstop_t = math.max(S.hitstop_t, dur or 0.03)
end

function S.keyName(act)
    local kb = (S.InputMode == "keyboard")
    if act == "move"   then return kb and "Arrows/WASD" or "D-Pad" end
    if act == "a"      then return kb and "Space" or "A" end
    if act == "b"      then return kb and "X/Bksp" or "B" end
    if act == "roll"   then return kb and "X/Bksp" or "B" end
    if act == "abil"   then return kb and "E/LShift" or "L" end
    if act == "lock"   then return kb and "C/RShift" or "R" end
    if act == "kit"    then return kb and "Q/Tab" or "X" end
    if act == "stim"   then return kb and "H" or "Y/SEL" end
    if act == "start"  then return kb and "Enter" or "START" end
    -- Legacy aliases
    if act == "l"      then return kb and "Q/Tab" or "X" end
    if act == "r"      then return kb and "E/LShift" or "L" end
    if act == "y"      then return kb and "C/RShift" or "R" end
    return act
end

-- ============================================================================
-- ACTIVE DAWNTREADER CLASS HELPERS
-- ============================================================================
function S.getRetrofit(id)
    if not S.Game or not S.Game.retrofits then return 1 end
    return S.Game.retrofits[id] or 1
end

function S.getSpaceFOVZoom()
    local tech = S.getStat("TECH") or 0
    local ord = S.getRetrofit("ordnance") or 1
    local crewBonus = (S.getCrewByRole("COMMS") and 0.10 or 0) + (S.getCrewByRole("MECHANIC") and 0.06 or 0)
    -- Base 1.0 zoom; better sensors zoom OUT down to 0.68 for wider tactical awareness!
    return S.clamp(1.0 - (tech * 0.025) - ((ord - 1) * 0.06) - crewBonus, 0.68, 1.0)
end

function S.getShipMaxHull()
    local hLvl = S.getRetrofit("hull")
    return 220 + (hLvl - 1) * 55
end

function S.getShipMaxShield()
    local oLvl = S.getRetrofit("ordnance")
    return 110 + (oLvl - 1) * 65
end

function S.recordFact(k, v)
    if not S.Game then return end
    S.Game.memory = S.Game.memory or {}
    S.Game.memory[k] = v
end

function S.openBranchingDialog(speaker, role, text, portrait_idx, choices)
    S.clearComms()
    S.HubModal.active = false
    S.DialogModal.active = true
    S.DialogModal.speaker = speaker or Data.AI_NAME
    S.DialogModal.role = role or ""
    S.DialogModal.text = text or ""
    S.DialogModal.portrait_idx = portrait_idx or 8
    S.DialogModal.left_portrait = 0
    S.DialogModal.left_name = "CAPTAIN"
    S.DialogModal.active_side = "RIGHT"
    S.DialogModal.choices = choices
    S.DialogModal.cursor = 1
end

function S.getShipClass()
    local idx = (S.Game and S.Game.ship_class_idx) or 1
    return Data.SHIP_CLASSES[idx] or Data.SHIP_CLASSES[1]
end

function S.getShipName()
    return S.getShipClass().name
end

function S.getCabinCount()
    return (S.getRetrofit("hull") >= 3) and 6 or 5
end

function S.getActiveFaultCount()
    local cnt = 0
    for _, f in ipairs((S.Game and S.Game.ship_faults) or {}) do
        if not f.repaired then cnt = cnt + 1 end
    end
    return cnt
end

function S.isInMissionTransit()
    if not S.Game then return false end
    return (S.Game.active_contract ~= nil) and ((S.Game.in_mission_transit == true) or ((S.Game.tier or 1) > 1))
end

function S.setStatusMsg(txt, lock_sec)
    if not S.Explore then return end
    S.Explore.msg = txt or ""
    if lock_sec and lock_sec > 0 then S.Explore.msg_lock = lock_sec end
end

function S.setProximityMsg(txt)
    if not S.Explore then return end
    if (S.Explore.msg_lock or 0) <= 0 then S.Explore.msg = txt or "" end
end

function S.clearComms()
    S.Radio.active = false
    S.Radio.timer = 0
end

function S.openDialog(speaker, role, text, portrait_idx, active_side)
    S.clearComms()
    S.HubModal.active = false
    S.DialogModal.active = true
    S.DialogModal.speaker = speaker or Data.AI_NAME
    S.DialogModal.role = role or ""
    S.DialogModal.text = text or ""
    S.DialogModal.portrait_idx = portrait_idx or 8
    S.DialogModal.left_portrait = 0
    S.DialogModal.left_name = "CAPTAIN"
    S.DialogModal.active_side = active_side or "RIGHT"
    S.DialogModal.choices = nil
    S.DialogModal.cursor = 1
end

function S.pickQuip(cat)
    local pool = Data.AI_QUIPS[cat]
    if not pool or #pool == 0 then return "MORT-7: Telemetry nominal." end
    return pool[math.random(#pool)]
end

-- Smart Bottom-Screen Comms (MORT-7 or Crewmate) -- low-frequency, no repeats, non-distracting!
function S.triggerComms(speaker, portrait_idx, txt, dur, force)
    if not txt or #txt == 0 then return end
    if S.HubModal.active or S.DialogModal.active or S.PauseUI.active or S.PartySelect.active then return end
    if not force and ((S.Radio.cd or 0) > 0 or txt == S.Radio.last_line) then return end
    S.Radio.active = true
    S.Radio.speaker = speaker or Data.AI_NAME
    S.Radio.portrait_idx = portrait_idx or 8
    S.Radio.text = txt
    S.Radio.last_line = txt
    S.Radio.max_t = dur or 4.0
    S.Radio.timer = S.Radio.max_t
    S.Radio.cd = force and 14.0 or 42.0 -- Long cooldown so pings never spam!
end

function S.triggerRadio(txt, dur, force)
    S.triggerComms(Data.AI_NAME, 8, txt, dur, force)
end

-- Strictly Context-Aware MORT-7 Ping (Checks live Corpsman, Cabins, Faults, Loan, Stats!)
function S.triggerContextMORT(force)
    local candidates = {}
    local faults = S.getActiveFaultCount()
    local hasDoc = (S.getCrewByRole("CORPSMAN") ~= nil)
    local liveCnt = #S.getLiveCrewList()
    local maxCab = S.getCabinCount()

    if faults > 0 and S.Game.map_id == "SHIP" then
        table.insert(candidates, string.format("Warning: %d subsystem fault(s) sparking on deck. Patch them before our next burn.", faults))
    end
    if (S.Game.stat_points or 0) > 0 then
        table.insert(candidates, string.format("Reminder: You have %d unspent RPG Stat Points waiting in Pause or Kit.", S.Game.stat_points))
    end
    if not hasDoc and liveCnt < maxCab then
        table.insert(candidates, "Note: Still no Corpsman aboard. Hiring one makes Medbay surgery free.")
    end
    if not S.Game.loan_paid_off and (S.Game.loan_missed or 0) > 0 then
        table.insert(candidates, "Aegis-Sol Financing logged a late payment. Pay principal at the Galley Ledger soon.")
    end
    if S.Game.map_id == "SHIP" and not S.Game.active_contract then
        table.insert(candidates, "CIC Helm now charts interplanetary jumps too -- or step off the Airlock for local jobs.")
    elseif S.Game.map_id == "HUB_TOWN" then
        table.insert(candidates, "The local Mag-Lev links both districts on this planet. Each district has its own dungeon.")
    end
    if (S.Game.credits or 0) >= 420 and (S.Game.ship_class_idx or 1) == 1 then
        table.insert(candidates, "Budget update: You have enough Credits to inspect upgraded Dawntreader hulls at any Drydock.")
    end

    -- Filter out last line so MORT-7 never repeats himself!
    local filtered = {}
    for _, line in ipairs(candidates) do
        if line ~= S.Radio.last_line then table.insert(filtered, line) end
    end
    if #filtered > 0 then
        S.triggerComms(Data.AI_NAME, 8, filtered[math.random(#filtered)], 4.4, force)
    end
end

-- Occasional Organic Crew Chatter (with matching Role Portrait!)
function S.triggerCrewChatter()
    local live = S.getLiveCrewList()
    if #live == 0 then return end
    local pick = live[math.random(#live)].crew
    local pool = Data.CREW_CHATTER[pick.role_id]
    if not pool or #pool == 0 then return end
    local line = pool[math.random(#pool)]
    if line == S.Radio.last_line then return end
    local rdef = Data.ROLE_DEFS[pick.role_id]
    S.triggerComms(pick.short .. " (" .. pick.role_name .. ")", pick.portrait_idx or (rdef and rdef.portrait_idx) or 12, line, 4.4, false)
end

function S.updateRadio(dt)
    if S.Radio.cd and S.Radio.cd > 0 then
        S.Radio.cd = math.max(0, S.Radio.cd - dt)
    end
    if S.Radio.active then
        S.Radio.timer = S.Radio.timer - dt
        if S.Radio.timer <= 0 then
            S.Radio.active = false
            S.Radio.timer = 0
        end
    end
end

-- ============================================================================
-- RPG STAT ALLOCATION & LEVELING ENGINE
-- ============================================================================
function S.getStat(stat_id)
    if not S.Game or not S.Game.stats then return 0 end
    return S.Game.stats[stat_id] or 0
end

function S.getCaptainMaxHP()
    local h = Data.HERITAGES[S.Game.h_idx or 2]
    local arm = Data.ARMORS[S.Game.armor_idx or 1]
    return math.floor(arm.hp * h.hp_mul) + S.getStat("GRIT") * 12
end

function S.getCaptainMaxShield()
    local arm = Data.ARMORS[S.Game.armor_idx or 1]
    return arm.shield + (S.hasRelic("TRAUMA") and 25 or 0) + S.getStat("GRIT") * 5
end

function S.recalcCaptainVitals()
    local maxHp = S.getCaptainMaxHP()
    local maxSh = S.getCaptainMaxShield()
    if S.Explore and S.Explore.player then
        local hpDiff = maxHp - (S.Explore.player.max_hp or maxHp)
        local shDiff = maxSh - (S.Explore.player.max_shield or maxSh)
        S.Explore.player.max_hp = maxHp
        S.Explore.player.max_shield = maxSh
        if hpDiff > 0 then S.Explore.player.hp = math.min(maxHp, S.Explore.player.hp + hpDiff) end
        if shDiff > 0 then S.Explore.player.shield = math.min(maxSh, S.Explore.player.shield + shDiff) end
        S.Explore.player.hp = S.clamp(S.Explore.player.hp, 1, maxHp)
        S.Game.captain_hp = S.Explore.player.hp
    end
end

function S.grantXP(amount, reason)
    if not amount or amount <= 0 then return false end
    local G = S.Game
    G.level = G.level or 1
    G.xp = (G.xp or 0) + amount
    G.stat_points = G.stat_points or 0

    local leveled = false
    while G.xp >= Data.xpForLevel(G.level) do
        G.xp = G.xp - Data.xpForLevel(G.level)
        G.level = G.level + 1
        G.stat_points = G.stat_points + 2
        leveled = true
        if S.Explore and S.Explore.player then
            S.Explore.player.hp = math.min(S.Explore.player.max_hp, S.Explore.player.hp + 25)
            S.Game.captain_hp = S.Explore.player.hp
        end
    end

    if leveled then
        if S.Hooks.addFloatText and S.Explore and S.Explore.player then
            S.Hooks.addFloatText(S.Explore.player.x, S.Explore.player.y - 24, "LEVEL " .. G.level .. "! +2 PTS", Data.PAL.amber)
        end
        S.setStatusMsg(string.format("LEVEL UP -> LV.%d! (+2 RPG Stat Points in Pause or Kit!)", G.level), 4.0)
    elseif reason and S.Hooks.addFloatText and S.Explore and S.Explore.player then
        S.Hooks.addFloatText(S.Explore.player.x, S.Explore.player.y - 22, "+" .. amount .. " XP", Data.PAL.cyan)
    end
    return leveled
end

-- ============================================================================
-- DYNAMIC 4..6 CABIN CREW HELPERS (SCALES WITH DAWNTREADER CLASS!)
-- ============================================================================
function S.getLiveCrewList()
    local list = {}
    if not S.Game.cabins then return list end
    local n = S.getCabinCount()
    for i = 1, n do
        local cab = S.Game.cabins[i]
        if cab and cab.state == "OCCUPIED" and cab.crew and cab.crew.alive then
            table.insert(list, { cabin_idx = i, crew = cab.crew })
        end
    end
    return list
end

function S.getCrewByRole(role_id)
    for _, entry in ipairs(S.getLiveCrewList()) do
        if entry.crew.role_id == role_id then return entry.crew, entry.cabin_idx end
    end
    return nil, nil
end

function S.getCrewForStation(station_id)
    for _, entry in ipairs(S.getLiveCrewList()) do
        if entry.crew.role_id == station_id then return entry.crew, entry.cabin_idx end
    end
    for _, entry in ipairs(S.getLiveCrewList()) do
        if entry.crew.station == station_id then return entry.crew, entry.cabin_idx end
    end
    return nil, nil
end

function S.hasCrewTrait(trait_id)
    for _, entry in ipairs(S.getLiveCrewList()) do
        if entry.crew.trait and entry.crew.trait.id == trait_id then return entry.crew end
    end
    return nil
end

function S.getFirstOpenCabin()
    if not S.Game.cabins then return nil end
    local n = S.getCabinCount()
    for i = 1, n do
        local cab = S.Game.cabins[i]
        if not cab or cab.state ~= "OCCUPIED" then return i end
    end
    return nil
end

function S.getTotalCrewSalary()
    local total = 0
    for _, entry in ipairs(S.getLiveCrewList()) do
        total = total + (entry.crew.salary or 12)
    end
    return total
end

function S.getUsedNamesAndCalls()
    local uf, uc = {}, {}
    if S.Game.cabins then
        for i = 1, 6 do
            local cab = S.Game.cabins[i]
            if cab and cab.crew then
                if cab.crew.first then uf[cab.crew.first] = true end
                if cab.crew.callsign then uc[cab.crew.callsign] = true end
            end
        end
    end
    if S.Game.fallen then
        for _, f in ipairs(S.Game.fallen) do
            if f.first then uf[f.first] = true end
        end
    end
    return uf, uc
end

function S.getUsedWithRecruits()
    local uf, uc = S.getUsedNamesAndCalls()
    if S.Game.hub_recruits then
        for _, r in ipairs(S.Game.hub_recruits) do
            if r.first then uf[r.first] = true end
            if r.callsign then uc[r.callsign] = true end
        end
    end
    return uf, uc
end

function S.getRep(fid)
    if not S.Game.rep then return 0 end
    return S.Game.rep[fid] or 0
end

function S.applyRepDelta(delta)
    if not delta or not S.Game.rep then return end
    for fid, amt in pairs(delta) do
        local cur = S.Game.rep[fid] or 0
        S.Game.rep[fid] = S.clamp(cur + amt, -3, 3)
    end
end

function S.hasRelic(id)
    if not S.Game.relics then return false end
    for _, r in ipairs(S.Game.relics) do
        if r.id == id then return true end
    end
    return false
end

function S.grantRelic(r)
    if S.hasRelic(r.id) then
        S.Game.credits = S.Game.credits + 40
        return "Duplicate mod sold for +40 CR!"
    end
    table.insert(S.Game.relics, S.deepcopy(r))
    if r.id == "TRAUMA" then S.recalcCaptainVitals() end
    if r.id == "MEDGEL" then
        for _, entry in ipairs(S.getLiveCrewList()) do
            entry.crew.max_hp = entry.crew.max_hp + 15
            entry.crew.hp = math.min(entry.crew.max_hp, entry.crew.hp + 15)
        end
    end
    return "INSTALLED MOD: " .. r.name .. "!"
end

function S.grantRandomRelic()
    local avail = {}
    for _, r in ipairs(Data.RELIC_POOL) do
        if not S.hasRelic(r.id) then table.insert(avail, r) end
    end
    if #avail == 0 then
        S.Game.credits = S.Game.credits + 50
        return "All mods owned! Sold for +50 CR!"
    end
    return S.grantRelic(avail[math.random(#avail)])
end

function S.getPriceMult()
    local mult = (S.Game.a_idx == 2) and 0.80 or 1.0
    if S.hasRelic("SPOOFER") then mult = mult * 0.85 end
    if S.getCrewByRole("BROKER") then mult = mult * 0.85 end
    mult = mult * math.max(0.65, 1.0 - S.getStat("CHARISMA") * 0.04)
    if S.Game.h_idx == 2 and S.Game.hub_idx >= 5 then mult = mult * 1.15 end
    local hub = Data.HUBS[S.Game.hub_idx]
    if hub and hub.primary_faction then
        local rep = S.getRep(hub.primary_faction)
        if rep >= 2 then mult = mult * 0.90
        elseif rep <= -2 then mult = mult * 1.25 end
    end
    return mult
end

function S.getSalvageMult()
    local m = (S.Game.a_idx == 3) and 1.20 or 1.00
    if S.hasRelic("MAGNET") then m = m + 0.25 end
    if S.hasCrewTrait("SCAVENGER") then m = m + 0.15 end
    if S.getCrewByRole("BROKER") then m = m + 0.18 end
    m = m + (S.getShipClass().cred_bonus or 0)
    m = m + S.getStat("CHARISMA") * 0.06
    return m
end

function S.getStationEffectiveCd(st_def)
    local h_idx, c_idx = S.Game.h_idx, S.Game.c_idx
    local sc = S.getShipClass()
    local faultPenalty = 1.0 + S.getActiveFaultCount() * 0.08
    local baseMult = ((h_idx == 3) and 0.90 or 1.00) * ((c_idx == 3) and 0.92 or 1.00) * (sc.atb_mult or 1.0) * faultPenalty
    local crew = S.getCrewForStation(st_def.id)
    local cd = st_def.base_cd * baseMult
    if st_def.id == "PILOT" and c_idx == 1 then cd = cd * 0.82 end
    if st_def.id == "COMMS" and c_idx == 4 then cd = cd * 0.85 end
    if st_def.id == "MECHANIC" and c_idx == 3 then cd = cd * 0.85 end
    if st_def.id == "COMMS" or st_def.id == "MECHANIC" then
        cd = cd * math.max(0.62, 1.0 - S.getStat("TECH") * 0.06)
    elseif st_def.id == "PILOT" then
        cd = cd * math.max(0.68, 1.0 - S.getStat("REFLEX") * 0.04)
    end

    local capCovers = (st_def.id == "PILOT" and c_idx == 1)
        or (st_def.id == "WEAPONS" and c_idx == 2)
        or (st_def.id == "MECHANIC" and c_idx == 3)
        or (st_def.id == "COMMS" and c_idx == 4)

    if crew and crew.alive then
        cd = cd * (crew.spd_mult or 1.0)
        if crew.injured then cd = cd * (capCovers and 1.10 or 1.38) end
    else
        cd = cd * (capCovers and 1.12 or 1.75)
    end
    return cd
end

-- Spawn a localized ship fault after combat/jumps if fewer than 2 active
function S.maybeSpawnShipFault(chance)
    S.Game.ship_faults = S.Game.ship_faults or {}
    if S.getActiveFaultCount() >= 2 then return false end
    if math.random() >= (chance or 0.35) then return false end
    local kinds = {
        { kind = "WIRING",  name = "Sparking Conduit",   minigame = "BREAKERS" },
        { kind = "COOLANT", name = "Hissing Coolant Pipe",minigame = "PRESSURE" },
        { kind = "PANEL",   name = "Smoking Relay Panel", minigame = "CALIBRATE" }
    }
    local k = kinds[math.random(#kinds)]
    local slot = (S.getActiveFaultCount() == 0) and 1 or 2
    table.insert(S.Game.ship_faults, {
        id = "FLT_" .. tostring(math.random(1000, 9999)),
        slot = slot,
        kind = k.kind,
        name = k.name,
        minigame = k.minigame,
        repaired = false
    })
    return true
end

function S.refreshHubStock()
    S.Game.hub_recruits = {}
    local uf, uc = S.getUsedNamesAndCalls()
    local pool = {}
    for _, r in ipairs(Data.ROLE_ORDER) do table.insert(pool, r) end
    for i = 1, 4 do
        local pickIdx = math.random(#pool)
        local role_id = table.remove(pool, pickIdx)
        table.insert(S.Game.hub_recruits, Data.generateCrewMember(role_id, S.Game.threat_lvl, uf, uc))
    end

    S.Game.hub_relics = {}
    local rpool = {}
    for _, r in ipairs(Data.RELIC_POOL) do
        if not S.hasRelic(r.id) then table.insert(rpool, r) end
    end
    for i = 1, math.min(2, #rpool) do
        local pick = table.remove(rpool, math.random(#rpool))
        table.insert(S.Game.hub_relics, S.deepcopy(pick))
    end
end

return S
