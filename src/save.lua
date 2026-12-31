-- ============================================================================
-- src/save.lua -- love.filesystem Persistent Save & Records Serializer (v5.3)
-- ============================================================================

local Data = require("src.data")
local S = require("src.state")

local Save = {}
local SAVE_FILE = "save_data.lua"

local function serializeVal(v, depth)
    depth = depth or 0
    if depth > 14 then return "nil" end
    local tv = type(v)
    if tv == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "0" end
        return tostring(v)
    elseif tv == "boolean" then
        return v and "true" or "false"
    elseif tv == "string" then
        return string.format("%q", v)
    elseif tv == "table" then
        local parts = {}
        local isArr = true
        local maxIdx = 0
        local count = 0
        for k, _ in pairs(v) do
            count = count + 1
            if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then isArr = false
            elseif k > maxIdx then maxIdx = k end
        end
        if isArr and count == maxIdx then
            for i = 1, maxIdx do table.insert(parts, serializeVal(v[i], depth + 1)) end
        else
            for k, val in pairs(v) do
                if type(val) ~= "function" and type(val) ~= "userdata" then
                    local keyStr
                    if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then keyStr = k .. "="
                    else keyStr = "[" .. serializeVal(k, depth + 1) .. "]=" end
                    table.insert(parts, keyStr .. serializeVal(val, depth + 1))
                end
            end
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "nil"
end

local function loadLuaTable(filename)
    local ok, res = pcall(function()
        if not love.filesystem.getInfo(filename) then return nil end
        local raw = love.filesystem.read(filename)
        if not raw or #raw == 0 then return nil end
        local loader = loadstring or load
        local fn = loader(raw)
        if not fn then return nil end
        if setfenv then setfenv(fn, {}) end
        local tbl = fn()
        if type(tbl) == "table" then return tbl end
        return nil
    end)
    if ok then return res end
    return nil
end

local function extractVisitedIds(graph)
    if not graph then return {} end
    local vis = {}
    for _, tier in ipairs(graph) do
        for _, node in ipairs(tier) do
            if node.visited then vis[node.id] = true end
        end
    end
    return vis
end

function Save.buildRunSnapshot()
    local G = S.Game
    if not G or not G.h_idx then return nil end
    return S.deepcopy({
        version = Data.VERSION,
        ship_class_idx = 1,
        retrofits = G.retrofits or { hull=1, drives=1, weapons=1, ordnance=1 },
        memory = G.memory or {},
        h_idx = G.h_idx, c_idx = G.c_idx, a_idx = G.a_idx,
        hub_idx = G.hub_idx,
        district_idx = G.district_idx or 1,
        map_id = (G.map_id == "HUB_TOWN" or G.map_id == "SHIP") and G.map_id or "SHIP",
        level = G.level or 1, xp = G.xp or 0, stat_points = G.stat_points or 0,
        stats = G.stats or { GRIT=0, GUNNERY=0, TECH=0, REFLEX=0, CHARISMA=0 },
        credits = G.credits or 90,
        total_credits_earned = G.total_credits_earned or G.credits or 90,
        fuel = G.fuel,
        med_stims = G.med_stims or 2,
        trauma_kits = G.trauma_kits or 0,
        loan_balance = G.loan_balance or 0,
        loan_missed = G.loan_missed or 0,
        loan_paid_off = G.loan_paid_off or false,
        weapon_idx = G.weapon_idx,
        weapon_mk = G.weapon_mk,
        pulse_unlocked = G.pulse_unlocked or false,
        armor_idx = G.armor_idx,
        ability_idx = G.ability_idx,
        captain_hp = G.captain_hp,
        morale = G.morale,
        inner_permit = G.inner_permit,
        rep = G.rep,
        hull = G.ship and G.ship.hull or 100,
        ship_tuned = G.ship_tuned or false,
        ship_faults = G.ship_faults or {},
        dungeon_seeds = G.dungeon_seeds or {},
        conflict_active = G.conflict_active or false,
        active_contract = G.active_contract,
        in_mission_transit = G.in_mission_transit or false,
        contract_seed = G.contract_seed,
        tier = G.tier or 1, node_idx = G.node_idx or 1,
        visited_nodes = extractVisitedIds(G.sector_graph),
        cabins = G.cabins,
        away_cabins = G.away_cabins or {1, 2},
        fallen = G.fallen or {},
        relics = G.relics or {},
        threat_lvl = G.threat_lvl or 1,
        contracts_done = G.contracts_done or 0,
        bosses_downed = G.bosses_downed or 0
    })
end

function Save.writeDisk(include_run)
    if include_run == nil then include_run = true end
    local runData = nil
    if include_run then runData = Save.buildRunSnapshot() or S.Checkpoint end
    local payload = {
        version = Data.VERSION,
        tutorial_done = S.Profile.tutorial_done,
        records = S.Records,
        active_run = runData,
        checkpoint = S.Checkpoint
    }
    S.Profile.has_saved_run = (runData ~= nil)
    pcall(function() love.filesystem.write(SAVE_FILE, "return " .. serializeVal(payload)) end)
end

function Save.saveCheckpoint()
    local snap = Save.buildRunSnapshot()
    if snap then S.Checkpoint = snap; Save.writeDisk(true) end
end

function Save.updateHighScores()
    local G = S.Game
    if G and G.contracts_done then
        if G.contracts_done > S.Records.best_contracts then S.Records.best_contracts = G.contracts_done end
        if (G.threat_lvl or 1) > S.Records.best_threat then S.Records.best_threat = G.threat_lvl end
        if (G.total_credits_earned or 0) > S.Records.best_credits then S.Records.best_credits = G.total_credits_earned end
    end
    Save.writeDisk(S.Profile.has_saved_run)
end

function Save.loadFromDisk()
    local tbl = loadLuaTable(SAVE_FILE)
    if not tbl then
        S.Profile.tutorial_done = false
        S.Profile.has_saved_run = false
        return nil
    end
    if tbl.tutorial_done then S.Profile.tutorial_done = true end
    if type(tbl.records) == "table" then
        for k, v in pairs(tbl.records) do
            local key = (k == "best_scrap") and "best_credits" or k
            if S.Records[key] ~= nil and type(v) == "number" then
                S.Records[key] = math.max(S.Records[key], v)
            end
        end
    end
    if type(tbl.checkpoint) == "table" and tbl.checkpoint.h_idx and tbl.checkpoint.cabins then
        S.Checkpoint = tbl.checkpoint
    end
    if type(tbl.active_run) == "table" and tbl.active_run.h_idx and tbl.active_run.cabins then
        S.Profile.has_saved_run = true
        S.SavedPreview = tbl.active_run
    else
        S.Profile.has_saved_run = false
        S.SavedPreview = nil
    end
    return tbl
end

return Save
