-- ============================================================================
-- BELT RUNNER v5.81 HD: DAWNTREADER FLEET -- FTL & GRUFF RPG EDITION
-- Targets: Anbernic RG35XX SP (muOS/PortMaster LOVE 11.5) | Desktop | Android
-- ============================================================================

local Data   = require("src.data")
local S      = require("src.state")
local SFX    = require("src.sfx")
local Save   = require("src.save")
local World  = require("src.world")
local AI     = require("src.ai")
local Combat = require("src.combat")
local Assets = require("src.assets")
local UI     = require("src.ui")
local DDB    = require("src.dialogue_db")

local VW, VH, TS = Data.VW, Data.VH, Data.TILE_S
local canvas
local game_ox, game_oy, game_scale = 0, 0, 1

local Input = {
    pressed = {},
    touch_down = { up=false, down=false, left=false, right=false, a=false, b=false, l=false, r=false, y=false, stim=false, start=false },
    aim_latch = false,
    show_touch = (love.system.getOS() == "Android" or love.system.getOS() == "iOS"),
    buttons = {}
}

function Input.setupTouchZones(ww, wh)
    local r = math.min(ww, wh) * 0.10
    local cx, cy = r * 2.0, wh - r * 1.9
    local bx, by = ww - r * 2.0, wh - r * 1.7
    Input.buttons = {
        up    = { x = cx,            y = cy - r * 0.95, r = r * 0.65, label = "U" },
        down  = { x = cx,            y = cy + r * 0.95, r = r * 0.65, label = "D" },
        left  = { x = cx - r * 0.95, y = cy,            r = r * 0.65, label = "L" },
        right = { x = cx + r * 0.95, y = cy,            r = r * 0.65, label = "R" },
        a     = { x = bx + r * 0.65, y = by - r * 0.25, r = r * 0.76, label = "FIRE" },
        b     = { x = bx - r * 0.75, y = by + r * 0.45, r = r * 0.76, label = "ROLL" },
        r     = { x = bx + r * 0.35, y = r * 1.15,      r = r * 0.62, label = "ABIL" },
        l     = { x = cx - r * 0.35, y = r * 1.15,      r = r * 0.62, label = "KIT" },
        stim  = { x = cx + r * 1.35, y = r * 1.15,      r = r * 0.56, label = "STIM" },
        start = { x = ww * 0.5,      y = wh - r * 0.55, r = r * 0.55, label = "MENU" }
    }
end

function Input.updateTouchState()
    if not love.touch then return end
    local prev = {}
    for k, v in pairs(Input.touch_down) do prev[k] = v; Input.touch_down[k] = false end
    local touches = love.touch.getTouches()
    if #touches > 0 then Input.show_touch = true end
    for _, id in ipairs(touches) do
        local tx, ty = love.touch.getPosition(id)
        for k, btn in pairs(Input.buttons) do
            if S.dist2d(tx, ty, btn.x, btn.y) <= btn.r * 1.30 then Input.touch_down[k] = true end
        end
    end
    for k, is_now in pairs(Input.touch_down) do
        if is_now and not prev[k] then
            Input.pressed[k] = true
            if k == "y" then Input.aim_latch = not Input.aim_latch end
        end
    end
end

function Input.clear() Input.pressed = {} end

function Input.isDown(act)
    if Input.touch_down[act] then return true end
    if act == "y" and Input.aim_latch then return true end
    local k = love.keyboard.isDown
    local g = function(btn)
        local js = love.joystick.getJoysticks()
        if #js > 0 then
            if js[1]:isGamepadDown(btn) then return true end
            local ax, ay = js[1]:getGamepadAxis("leftx"), js[1]:getGamepadAxis("lefty")
            if btn == "dpup" and ay < -0.55 then return true end
            if btn == "dpdown" and ay > 0.55 then return true end
            if btn == "dpleft" and ax < -0.55 then return true end
            if btn == "dpright" and ax > 0.55 then return true end
        end
        return false
    end
    if act == "up"    then return k("up", "w")    or g("dpup") end
    if act == "down"  then return k("down", "s")  or g("dpdown") end
    if act == "left"  then return k("left", "a")  or g("dpleft") end
    if act == "right" then return k("right", "d") or g("dpright") end
    if act == "a"     then return k("z", "j", "space") or g("a") end
    if act == "b"     then return k("x", "k", "backspace") or g("b") end
    if act == "roll"  then return k("x", "k", "backspace") or g("b") end
    if act == "abil"  then return k("e", "lshift") or g("leftshoulder") end
    if act == "lock"  then return k("c", "rshift") or g("rightshoulder") end
    if act == "kit"   then return k("q", "tab") or g("x") end
    if act == "stim"  then return k("h") or g("y") or g("back") end
    if act == "start" then return k("return", "p") or g("start") end
    -- Legacy aliases
    if act == "l"     then return k("q", "tab") or g("x") end
    if act == "r"     then return k("e", "lshift") or g("leftshoulder") end
    if act == "y"     then return k("c", "rshift") or g("rightshoulder") end
    return false
end

function Input.drawTouchOverlay()
    if not Input.show_touch then return end
    for k, btn in pairs(Input.buttons) do
        local active = Input.isDown(k)
        love.graphics.setColor(0.09, 0.12, 0.15, active and 0.80 or 0.40); love.graphics.circle("fill", btn.x, btn.y, btn.r)
        love.graphics.setColor(0.78, 0.58, 0.28, active and 0.95 or 0.55); love.graphics.circle("line", btn.x, btn.y, btn.r)
        love.graphics.setColor(0.94, 0.95, 0.97, active and 1.0 or 0.75)
        love.graphics.printf(btn.label, btn.x - btn.r, btn.y - 6, btn.r * 2, "center")
    end
end

local function openTitleScreen()
    S.clearComms(); S.PauseUI.active = false; S.Transition.active = false
    S.DialogModal.active = false; S.PartySelect.active = false
    S.TitleUI.cursor = 1; Save.loadFromDisk(); S.Game.scene = "TITLE"
end

local function rollDraftPool()
    local pool = {}
    local uf, uc = {}, {}
    local roles = {}
    for _, r in ipairs(Data.ROLE_ORDER) do table.insert(roles, r) end
    for i = 1, 6 do
        local idx = math.random(#roles)
        local r_id = table.remove(roles, idx)
        table.insert(pool, Data.generateCrewMember(r_id, 0, uf, uc))
    end
    S.CharCreate.pool = pool
    S.CharCreate.picked = {}
    S.CharCreate.draft_cur = 1
end

local function startNewGameFlow()
    S.clearComms(); S.PauseUI.active = false; S.Transition.active = false
    S.DialogModal.active = false; S.PartySelect.active = false
    S.CharCreate = { step = 1, h_idx = 2, c_idx = 1, a_idx = 1, pool = {}, picked = {}, draft_cur = 1 }
    rollDraftPool()
    S.Game.scene = "CHAR_CREATE"
end

local function initGameFromCreation(h_idx, c_idx, a_idx, is_restore, drafted_crew)
    local h = Data.HERITAGES[h_idx]
    local c = Data.CAREERS[c_idx]
    -- Randomized Heritage-aware starting port & district!
    local portPools = { [1] = {5, 6, 7}, [2] = {1, 2}, [3] = {3, 4} }
    local pPool = portPools[h_idx] or {1}
    local startHub = pPool[math.random(#pPool)]
    local startDist = math.random(1, 2)
    local scen = Data.OPENING_SCENARIOS[math.random(#Data.OPENING_SCENARIOS)]

    local initStats = { GRIT = 0, GUNNERY = 0, TECH = 0, REFLEX = 0, CHARISMA = 0 }
    if h.bonus_stat then initStats[h.bonus_stat] = initStats[h.bonus_stat] + 1 end
    if c.bonus_stat then initStats[c.bonus_stat] = initStats[c.bonus_stat] + 1 end

    local cabins = {}
    if drafted_crew and #drafted_crew > 0 then
        for i = 1, math.min(2, #drafted_crew) do
            table.insert(cabins, { state = "OCCUPIED", crew = S.deepcopy(drafted_crew[i]) })
        end
    else
        local uf, uc = {}, {}
        table.insert(cabins, { state = "OCCUPIED", crew = Data.generateCrewMember("PILOT", 0, uf, uc) })
        table.insert(cabins, { state = "OCCUPIED", crew = Data.generateCrewMember("MECHANIC", 0, uf, uc) })
    end
    for k = #cabins + 1, 6 do table.insert(cabins, { state = "EMPTY", crew = nil }) end

    S.Game = {
        scene = "EXPLORE",
        map_id = "SHIP",
        ship_class_idx = 1, -- Starts in Dawntreader IV (Gunboat Class)
        h_idx = h_idx, c_idx = c_idx, a_idx = a_idx,
        hub_idx = startHub,
        district_idx = startDist,
        retrofits = { hull = 1, drives = 1, weapons = 1, ordnance = 1 },
        memory = { scenario = scen.id, last_enemy_name = "patrol raiders" },
        inner_permit = not h.grav_lock,
        level = 1, xp = 0, stat_points = 2, stats = initStats,
        credits = scen.credits or 90,
        total_credits_earned = scen.credits or 90,
        fuel = scen.fuel or 6, med_stims = scen.stims or 2, trauma_kits = scen.kits or 0,
        loan_balance = Data.LOAN_START_PRINCIPAL, loan_missed = 0, loan_paid_off = false,
        weapon_idx = 1, weapon_mk = {1, 1, 1, 1}, pulse_unlocked = false,
        armor_idx = 1, ability_idx = 1,
        captain_hp = math.floor(100 * h.hp_mul) + initStats.GRIT * 12,
        morale = 3, rep = S.deepcopy(h.rep),
        ship_tuned = false,
        ship_faults = { { id="FLT_INIT", slot=1, kind="WIRING", name="Sparking Conduit", minigame="BREAKERS", repaired=false } },
        dungeon_seeds = {},
        conflict_active = true,
        active_contract = nil, contract_seed = nil, in_mission_transit = false,
        tier = 1, node_idx = 1, sector_graph = nil,
        threat_lvl = 1, contracts_done = 0, bosses_downed = 0,
        cabins = cabins, away_cabins = {1, 3}, fallen = {}, relics = {},
        hub_recruits = {}, hub_relics = {},
        ship = {
            hull = 100, max_hull = 100,
            evasion = (c_idx == 1) and 22 or 16,
            stations = {
                { id = "PILOT",    name = "Pilot (Helm)",      cd = 0, max_cd = 3.0 },
                { id = "WEAPONS",  name = "Weapons (Gun/Msl)", cd = 0, max_cd = 2.7 },
                { id = "COMMS",    name = "Comms (DRADIS)",    cd = 0, max_cd = 3.5 },
                { id = "MECHANIC", name = "Mechanic (Core)",   cd = 0, max_cd = 3.7 }
            }
        }
    }

    S.HubMemory = { hub_idx = nil, district_idx = nil, return_x = nil, return_y = nil, return_door_id = nil }

    if not is_restore then
        if scen.rep_delta then S.applyRepDelta(scen.rep_delta) end
        if scen.free_relic then S.grantRandomRelic() end
        if scen.weapon_mk2 then S.Game.weapon_mk[1] = 2 end
        S.Game.ship.hull = math.floor(100 * (scen.hull_pct or 1.0))
        S.Game.ship_faults = {}
        for f_i = 1, (scen.faults or 0) do S.maybeSpawnShipFault(1.0) end
        S.Records.runs_played = S.Records.runs_played + 1
        S.refreshHubStock(); Save.saveCheckpoint()

        -- Build 3-Panel Dynamic Story Intro reacting to Captain, Drafted Crew, Port & Scenario!
        local hub = Data.HUBS[S.Game.hub_idx]
        local dist = Data.getDistrict(S.Game.hub_idx, S.Game.district_idx)
        local live = S.getLiveCrewList()
        local c1 = live[1] and (live[1].crew.short .. " (" .. live[1].crew.role_name .. ")") or "your first officer"
        local c2 = live[2] and (live[2].crew.short .. " (" .. live[2].crew.role_name .. ")") or "your deck specialist"
        S.IntroUI = {
            page = 1,
            pages = {
                {
                    title = "THE VESSEL & THE DEBT",
                    body = "You signed a predatory Aegis-Sol Financing lease (2,000 CR principal) for a surplus Mastiff-class strike corvette: the DAWNTREADER IV. Bolted into CIC is MORT-7, a salvaged military AI who dislikes your face, your budget, and your flying -- but vacuum kills you both."
                },
                {
                    title = "CAPTAIN & DRAFTED CREW",
                    body = string.format("As a %s %s (%s), you drafted %s and %s at %s (%s). Build their loyalty, upgrade the Mastiff hull, and survive the 7-faction Belt.",
                        h.name, c.name, Data.ARCHETYPES[a_idx].name, c1, c2, dist.name, hub.planet)
                },
                {
                    title = "OPENING SCENARIO // " .. string.upper(scen.name),
                    body = scen.intro_line .. "\n\n" .. scen.desc
                }
            }
        }
        World.loadMap("SHIP", "")
        S.Game.scene = "INTRO"
    end
end

local function restoreRunSnapshot(snap, msg)
    if not snap or not snap.h_idx or not snap.cabins then startNewGameFlow(); return end
    local s = S.deepcopy(snap)
    initGameFromCreation(s.h_idx, s.c_idx, s.a_idx, true)
    local G = S.Game
    G.ship_class_idx = 1
    G.retrofits = s.retrofits or { hull=1, drives=1, weapons=1, ordnance=1 }
    G.memory = s.memory or {}
    G.hub_idx = s.hub_idx or G.hub_idx
    G.district_idx = s.district_idx or 1
    G.level = s.level or 1; G.xp = s.xp or 0; G.stat_points = s.stat_points or 0
    if type(s.stats) == "table" then G.stats = s.stats end
    G.credits = s.credits or s.scrap or 90
    G.total_credits_earned = s.total_credits_earned or s.total_scrap_earned or G.credits
    G.fuel = math.max(2, s.fuel or 6); G.med_stims = s.med_stims or 2; G.trauma_kits = s.trauma_kits or 0
    G.loan_balance = s.loan_balance or 0; G.loan_missed = s.loan_missed or 0; G.loan_paid_off = s.loan_paid_off or false
    G.weapon_idx = s.weapon_idx or 1; G.weapon_mk = s.weapon_mk or {1, 1, 1, 1}
    G.pulse_unlocked = s.pulse_unlocked or false; G.armor_idx = s.armor_idx or 1; G.ability_idx = s.ability_idx or 1
    G.captain_hp = s.captain_hp or S.getCaptainMaxHP()
    G.morale = math.max(2, s.morale or 3)
    G.inner_permit = (s.inner_permit ~= nil) and s.inner_permit or G.inner_permit
    G.rep = s.rep or G.rep
    local sc = S.getShipClass()
    G.ship.max_hull = sc.max_hull
    G.ship.hull = S.clamp(s.hull or sc.max_hull, 50, sc.max_hull)
    G.ship_tuned = s.ship_tuned or false
    G.ship_faults = s.ship_faults or {}
    G.dungeon_seeds = s.dungeon_seeds or {}
    G.conflict_active = (s.conflict_active ~= nil) and s.conflict_active or false
    G.active_contract = s.active_contract; G.contract_seed = s.contract_seed
    G.in_mission_transit = s.in_mission_transit or ((s.tier or 1) > 1 and s.active_contract ~= nil)
    G.tier = s.tier or 1; G.node_idx = s.node_idx or 1
    G.cabins = s.cabins or G.cabins
    for i = 1, 6 do
        if not G.cabins[i] then G.cabins[i] = { state = "EMPTY", crew = nil } end
        local cab = G.cabins[i]
        if cab and cab.crew and not cab.crew.portrait_idx then
            local rdef = Data.ROLE_DEFS[cab.crew.role_id]; cab.crew.portrait_idx = rdef and rdef.portrait_idx or 12
        end
    end
    G.away_cabins = s.away_cabins or {1, 2}; G.fallen = s.fallen or {}; G.relics = s.relics or {}
    G.threat_lvl = s.threat_lvl or 1; G.contracts_done = s.contracts_done or 0; G.bosses_downed = s.bosses_downed or 0

    if G.active_contract then G.sector_graph = Combat.buildRunGraph(G.active_contract, G.contract_seed, s.visited_nodes) end
    S.refreshHubStock(); SFX.play("dradis")
    local targetMap = (s.map_id == "HUB_TOWN") and "HUB_TOWN" or "SHIP"
    World.loadMap(targetMap, msg or ("RESUMED at " .. Data.HUBS[G.hub_idx].name))
end

local function updateTutorial()
    if Input.pressed["a"] or Input.pressed["b"] or Input.pressed["start"] then
        SFX.play("ui_ok"); S.Tutorial.active = false
        if not S.Profile.tutorial_done then S.Profile.tutorial_done = true; Save.writeDisk(S.Profile.has_saved_run) end
    end
end

local function updateDialogModal()
    local D = S.DialogModal
    if D.choices and #D.choices > 0 then
        if Input.pressed["up"] then D.cursor = (D.cursor - 2) % #D.choices + 1; SFX.play("ui_move")
        elseif Input.pressed["down"] then D.cursor = (D.cursor % #D.choices) + 1; SFX.play("ui_move")
        elseif Input.pressed["b"] then SFX.play("ui_back"); D.active = false
        elseif Input.pressed["a"] then
            local ch = D.choices[D.cursor]
            if ch and ch.fn then ch.fn() end
        end
    else
        if Input.pressed["a"] or Input.pressed["b"] or Input.pressed["start"] then SFX.play("ui_back"); D.active = false end
    end
end

local function updateStatsScreen()
    if Input.pressed["up"] then S.StatsUI.cursor = (S.StatsUI.cursor - 2) % #Data.STAT_ORDER + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] then S.StatsUI.cursor = (S.StatsUI.cursor % #Data.STAT_ORDER) + 1; SFX.play("ui_move")
    elseif Input.pressed["a"] then
        local sid = Data.STAT_ORDER[S.StatsUI.cursor]; local cur = S.getStat(sid)
        if (S.Game.stat_points or 0) > 0 and cur < 10 then
            S.Game.stats[sid] = cur + 1; S.Game.stat_points = S.Game.stat_points - 1
            S.recalcCaptainVitals(); SFX.play("fanfare"); Save.writeDisk(true)
        else SFX.play("ui_back") end
    elseif Input.pressed["b"] or Input.pressed["start"] then SFX.play("ui_back"); S.Game.scene = "EXPLORE" end
end


local function updateStarChart()
    local n = #Data.HUBS
    if Input.pressed["up"] or Input.pressed["left"] then
        S.StarChartUI.cursor = (S.StarChartUI.cursor - 2) % n + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] or Input.pressed["right"] then
        S.StarChartUI.cursor = (S.StarChartUI.cursor % n) + 1; SFX.play("ui_move")
    elseif Input.pressed["b"] then
        SFX.play("ui_back"); S.Game.scene = "EXPLORE"
    elseif Input.pressed["a"] then
        local idx = S.StarChartUI.cursor
        local dest = Data.HUBS[idx]
        if idx == S.Game.hub_idx then
            SFX.play("ui_back"); return
        end
        if S.isInMissionTransit() then
            SFX.play("alarm")
            S.Game.scene = "EXPLORE"
            S.setStatusMsg("NAV LOCKED: Complete your active contract on Sector Map before free-flying!", 3.2)
            return
        end
        if dest.grav_well and not S.Game.inner_permit then
            SFX.play("alarm")
            S.Game.scene = "EXPLORE"
            S.setStatusMsg("LOCKED: Buy Earth/Luna Gravity Permit at a Customs Desk first!", 3.2)
            return
        end
        if (S.Game.fuel or 0) <= 0 then
            SFX.play("alarm")
            S.Game.scene = "EXPLORE"
            S.setStatusMsg("No Fuel! Bunker reaction mass at a local Drydock first.", 2.8)
            return
        end
        local saveChance = (S.getShipClass().fuel_save or 0) + (S.hasRelic("COILS") and 0.25 or 0)
        local savedFuel = (math.random() < saveChance)
        if not savedFuel then S.Game.fuel = math.max(0, S.Game.fuel - 1) end
        S.Game.hub_idx = idx
        S.Game.district_idx = 1
        S.HubMemory.hub_idx = nil
        S.maybeSpawnShipFault(0.28)
        S.refreshHubStock(); Save.saveCheckpoint(); SFX.play("dradis")
        World.loadMap("SHIP", string.format("ORBIT ACHIEVED: %s (%s)%s", dest.name, dest.planet, savedFuel and " [FUEL SAVED!]" or ""))
    end
end

local function updatePartySelect()
    local PS = S.PartySelect; local live = S.getLiveCrewList(); local totalRows = #live + 1
    if Input.pressed["up"] then PS.cursor = (PS.cursor - 2) % totalRows + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] then PS.cursor = (PS.cursor % totalRows) + 1; SFX.play("ui_move")
    elseif Input.pressed["b"] then PS.active = false; SFX.play("ui_back")
    elseif Input.pressed["a"] then
        if PS.cursor <= #live then
            local cabIdx = live[PS.cursor].cabin_idx
            if PS.selected[cabIdx] then PS.selected[cabIdx] = nil; SFX.play("ui_back")
            else
                local cnt = 0; for _ in pairs(PS.selected) do cnt = cnt + 1 end
                if cnt < 2 then PS.selected[cabIdx] = true; SFX.play("ui_ok") else SFX.play("alarm") end
            end
        else
            local chosen = {}
            for _, entry in ipairs(live) do if PS.selected[entry.cabin_idx] then table.insert(chosen, entry.cabin_idx) end end
            S.Game.away_cabins = chosen; PS.active = false; SFX.play("dradis")
            if PS.on_confirm then PS.on_confirm() end
        end
    end
end

local function updateTitle()
    local hasSave = S.Profile.has_saved_run and S.SavedPreview
    local opts = {}
    if hasSave then table.insert(opts, "CONTINUE") end
    table.insert(opts, "NEW"); table.insert(opts, "TUTORIAL")
    if Input.pressed["up"] then S.TitleUI.cursor = (S.TitleUI.cursor - 2) % #opts + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] then S.TitleUI.cursor = (S.TitleUI.cursor % #opts) + 1; SFX.play("ui_move")
    elseif Input.pressed["a"] then
        local pick = opts[S.TitleUI.cursor]; SFX.play("ui_ok")
        if pick == "CONTINUE" then restoreRunSnapshot(S.SavedPreview, "SAVED RUN LOADED // " .. Data.HUBS[S.SavedPreview.hub_idx].name)
        elseif pick == "NEW" then startNewGameFlow()
        elseif pick == "TUTORIAL" then S.Tutorial.active = true end
    end
end

local function updateCharCreate()
    local CC = S.CharCreate
    if CC.step == 4 then
        local total = #(CC.pool or {}) + 1
        if Input.pressed["up"] then CC.draft_cur = (CC.draft_cur - 2) % total + 1; SFX.play("ui_move")
        elseif Input.pressed["down"] then CC.draft_cur = (CC.draft_cur % total) + 1; SFX.play("ui_move")
        elseif Input.pressed["stim"] then SFX.play("dradis"); rollDraftPool()
        elseif Input.pressed["b"] then SFX.play("ui_back"); CC.step = 3
        elseif Input.pressed["a"] then
            if CC.draft_cur <= #(CC.pool or {}) then
                if CC.picked[CC.draft_cur] then CC.picked[CC.draft_cur] = nil; SFX.play("ui_back")
                else
                    local cnt = 0; for _ in pairs(CC.picked) do cnt = cnt + 1 end
                    if cnt < 2 then CC.picked[CC.draft_cur] = true; SFX.play("ui_ok") else SFX.play("alarm") end
                end
            else
                local drafted = {}
                for i, rec in ipairs(CC.pool or {}) do if CC.picked[i] then table.insert(drafted, rec) end end
                if #drafted == 2 then
                    SFX.play("fanfare")
                    initGameFromCreation(CC.h_idx, CC.c_idx, CC.a_idx, false, drafted)
                else SFX.play("alarm") end
            end
        end
        return
    end
    local list = (CC.step == 1) and Data.HERITAGES or ((CC.step == 2) and Data.CAREERS or Data.ARCHETYPES)
    local key = (CC.step == 1) and "h_idx" or ((CC.step == 2) and "c_idx" or "a_idx")
    if Input.pressed["up"] then CC[key] = (CC[key] - 2) % #list + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] then CC[key] = (CC[key] % #list) + 1; SFX.play("ui_move")
    elseif Input.pressed["b"] then SFX.play("ui_back"); if CC.step > 1 then CC.step = CC.step - 1 else openTitleScreen() end
    elseif Input.pressed["a"] then
        SFX.play("ui_ok")
        if CC.step < 4 then CC.step = CC.step + 1 end
    end
end

local function updateIntro()
    if Input.pressed["start"] or Input.pressed["b"] then
        SFX.play("dradis"); S.Game.scene = "EXPLORE"
        if not S.Profile.tutorial_done then S.Tutorial.active = true end
        return
    end
    if Input.pressed["a"] then
        SFX.play("ui_ok")
        if S.IntroUI.page < #S.IntroUI.pages then
            S.IntroUI.page = S.IntroUI.page + 1
        else
            S.Game.scene = "EXPLORE"
            if not S.Profile.tutorial_done then S.Tutorial.active = true end
        end
    end
end

local function findNearestInteractiveTile(p)
    local E = S.Explore
    local function isInt(t) return t == 3 or t == 4 or t == 5 or t == 6 or t == 7 or t == 8 or t == 21 or t == 22 or t == 24 end
    local probes = { {p.x, p.y}, {p.x + p.dx * 28, p.y + p.dy * 28}, {p.x, p.y - 26}, {p.x, p.y + 26}, {p.x - 26, p.y}, {p.x + 26, p.y} }
    for _, pr in ipairs(probes) do
        local c, r = math.floor(pr[1] / TS) + 1, math.floor(pr[2] / TS) + 1
        if r >= 1 and r <= E.rows and c >= 1 and c <= E.cols then
            local t = E.map[r][c]
            if isInt(t) then return t, (c - 0.5) * TS, (r - 0.5) * TS end
        end
    end
    return nil, nil, nil
end

local function updateExplore(dt)
    S.updateRadio(dt)
    for _, pt in ipairs(S.AmbientParticles) do
        pt.y = (pt.y + pt.spd * dt) % VH; pt.x = (pt.x - pt.spd * 0.15 * dt) % VW
    end

    if World.updateTransition(dt) then return end

    if S.HubModal.active then
        local M = S.HubModal
        if Input.pressed["up"] then M.cursor = (M.cursor - 2) % #M.items + 1; SFX.play("ui_move")
        elseif Input.pressed["down"] then M.cursor = (M.cursor % #M.items) + 1; SFX.play("ui_move")
        elseif Input.pressed["b"] then M.active = false; SFX.play("ui_back")
        elseif Input.pressed["a"] then if M.items[M.cursor] and M.items[M.cursor].fn then M.items[M.cursor].fn() end end
        return
    end

    if Input.pressed["l"] then S.clearComms(); SFX.play("ui_ok"); S.Game.scene = "LOADOUT"; return end
    if Input.pressed["stim"] then Combat.useMedStim() end

    local E = S.Explore; local p = E.player
    E.door_cooldown = math.max(0, (E.door_cooldown or 0) - dt)
    E.msg_lock = math.max(0, (E.msg_lock or 0) - dt)
    E.interact_target = nil
    p.hit_flash = math.max(0, p.hit_flash - dt)
    p.muzzle_t  = math.max(0, (p.muzzle_t or 0) - dt)
    p.recoil_t  = math.max(0, (p.recoil_t or 0) - dt)
    p.roll_cd   = math.max(0, (p.roll_cd or 0) - dt)

    local vx, vy = 0, 0
    if Input.isDown("left")  then vx = -1 end
    if Input.isDown("right") then vx = 1 end
    if Input.isDown("up")    then vy = -1 end
    if Input.isDown("down")  then vy = 1 end
    if vx ~= 0 and vy ~= 0 then vx = vx * 0.7071; vy = vy * 0.7071 end

    local hSpd = Data.HERITAGES[S.Game.h_idx].spd * (1.0 + S.getStat("REFLEX") * 0.04)
    local base_spd = ((p.rampage_timer > 0) and 188 or 156) * hSpd
    local move_vx, move_vy, cur_spd = vx, vy, base_spd

    if p.roll_t > 0 then
        p.roll_t = math.max(0, p.roll_t - dt)
        move_vx, move_vy = p.roll_dx, p.roll_dy; cur_spd = base_spd * 2.05
    else
        if not Input.isDown("lock") and (vx ~= 0 or vy ~= 0) then p.dx, p.dy = vx, vy end
    end

    p.moving = (move_vx ~= 0 or move_vy ~= 0)
    if p.moving and p.roll_t <= 0 then
        p.step_t = (p.step_t or 0) + dt
        if p.step_t >= 0.24 then p.step_t = 0; Combat.spawnDust(p.x, p.y) end
    end

    local nx, ny = p.x + move_vx * cur_spd * dt, p.y + move_vy * cur_spd * dt
    if not World.isSolidForWalk(nx - 8, p.y - 7) and not World.isSolidForWalk(nx + 8, p.y + 7) then p.x = nx end
    if not World.isSolidForWalk(p.x - 8, ny - 7) and not World.isSolidForWalk(p.x + 8, ny + 7) then p.y = ny end

    -- Smooth 1.35x Zoomed Camera Follow & Clamp!
    local visW, visH = VW / Data.WORLD_ZOOM, VH / Data.WORLD_ZOOM
    local maxCamX, maxCamY = math.max(0, E.map_w - visW), math.max(0, E.map_h - visH)
    E.cam.x = S.clamp(E.cam.x + (p.x - visW * 0.5 - E.cam.x) * 8 * dt, 0, maxCamX)
    E.cam.y = S.clamp(E.cam.y + (p.y - visH * 0.5 - E.cam.y) * 8 * dt, 0, maxCamY)

    AI.recordBreadcrumb()
    World.updateWalkers(dt)
    World.updateSlidingDoors(dt)

    p.cd = math.max(0, p.cd - dt); p.ability_cd = math.max(0, p.ability_cd - dt)
    p.rampage_timer = math.max(0, p.rampage_timer - dt); p.shield_delay = math.max(0, p.shield_delay - dt)
    local shldRegen = S.hasRelic("TRAUMA") and 20 or 12
    if p.shield_delay <= 0 and p.shield < p.max_shield then p.shield = math.min(p.max_shield, p.shield + shldRegen * dt) end

    local w = Data.WEAPONS[S.Game.weapon_idx]
    local firingNow = (w.auto or p.rampage_timer > 0) and Input.isDown("a") or Input.pressed["a"]
    if not Input.isDown("a") then
        p.smg_shots = math.max(0, (p.smg_shots or 0) - 22 * dt)
    end
    if (p.burst_left or 0) > 0 then
        p.burst_t = (p.burst_t or 0) - dt
        if p.burst_t <= 0 then
            p.burst_left = p.burst_left - 1
            p.burst_t = 0.068
            Combat.fireCaptainWeapon()
        end
    end
    if not Input.isDown("a") or p.overheated then
        local coolRate = p.overheated and 38 or 60
        p.heat = math.max(0, p.heat - coolRate * dt)
        if p.overheated and p.heat <= 0 then p.overheated = false; S.setStatusMsg("Weapon vented! Ready to fire.", 1.5) end
    end

    local isCombatMap = (S.Game.map_id == "HUB_DUNGEON" or S.Game.map_id == "BOARDING" or S.Game.map_id == "SLUM_HIDEOUT" or S.Game.map_id == "MARS_LOCKUP" or S.Game.map_id == "MARS_SHAFT")
    local inCombat = (isCombatMap and #E.enemies > 0)
    for idx, s in ipairs(E.squad) do AI.updateSquadMember(s, idx, dt, 156 * hSpd, inCombat) end

    for _, cr in ipairs(E.crates) do
        if not cr.opened and S.dist2d(p.x, p.y, cr.x, cr.y) < 34 then
            cr.opened = true; SFX.play("fanfare")
            if cr.kind == "CREDITS" or cr.kind == "SCRAP" then
                local amt = math.floor((20 + S.Game.threat_lvl * 6) * S.getSalvageMult())
                S.Game.credits = S.Game.credits + amt
                S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + amt
                Combat.addFloatText(cr.x, cr.y - 16, "+" .. amt .. " CR", Data.PAL.amber)
                S.setStatusMsg("Looted Supply Crate: +" .. amt .. " Credits!", 2.4)
            elseif cr.kind == "MEDSTIM" then
                S.Game.med_stims = (S.Game.med_stims or 0) + 1; p.hp = math.min(p.max_hp, p.hp + 25)
                Combat.addFloatText(cr.x, cr.y - 16, "+1 MED-STIM!", Data.PAL.console)
                S.setStatusMsg("Found Field Med-Stim (+1 Stim, +25 HP)!", 2.4)
            elseif cr.kind == "RELIC" then
                if not S.Game.pulse_unlocked and math.random() < 0.45 then
                    S.Game.pulse_unlocked = true; Combat.addFloatText(cr.x, cr.y - 16, "PULSE CARBINE!", Data.PAL.cyan)
                    S.setStatusMsg("PROTOTYPE FOUND! Pulse Carbine unlocked in Armory!", 3.0)
                else
                    local m = S.grantRandomRelic(); Combat.addFloatText(cr.x, cr.y - 16, "MOD FOUND!", Data.PAL.cyan)
                    S.setStatusMsg(m, 3.0)
                end
            end
        end
    end

    -- Low-frequency, strictly context-aware Crew Chatter or MORT-7 comms (ONLY outside combat!)
    if not isCombatMap and not S.Radio.active and (S.Radio.cd or 0) <= 0 and p.moving and math.random() < 0.0025 then
        if math.random() < 0.60 then S.triggerCrewChatter() else S.triggerContextMORT(false) end
    end

    local trig, tx, ty = findNearestInteractiveTile(p)
    local kA = S.keyName("a")

    if S.Game.map_id == "SHIP" then
        -- Check nearby active ship upkeep fault FIRST!
        local nearFault, bestFD = nil, 46
        for _, flt in ipairs(E.fault_nodes or {}) do
            if not flt.ref.repaired then
                local d = S.dist2d(p.x, p.y, flt.x, flt.y)
                if d < bestFD then bestFD = d; nearFault = flt end
            end
        end

        local nearCrew, bestD = nil, 54
        for _, npc in ipairs(E.npcs) do
            local d = S.dist2d(p.x, p.y, npc.x, npc.y)
            if d < bestD then bestD = d; nearCrew = npc end
        end

        if nearFault then
            E.interact_target = { x = nearFault.x, y = nearFault.y - 6, label = string.format("[%s] Repair %s (Upkeep Minigame -> +15 Hull, +30 XP)", kA, nearFault.name) }
            if Input.pressed["a"] then
                S.ShipReturn = { x = p.x, y = p.y, dx = p.dx, dy = p.dy }
                Combat.startMinigame(2, "UPKEEP: Fix " .. nearFault.name .. " aboard " .. S.getShipName() .. "!", function()
                    nearFault.ref.repaired = true
                    S.Game.ship.hull = math.min(S.getShipClass().max_hull, S.Game.ship.hull + 15)
                    SFX.play("fanfare"); Save.writeDisk(true)
                    World.loadMap("SHIP", "REPAIRED " .. string.upper(nearFault.name) .. "! (+15 Hull, +30 XP)")
                end, nearFault.minigame)
                return
            end
        elseif nearCrew then
            E.interact_target = { x = nearCrew.x, y = nearCrew.y - 16, label = string.format("[%s] Talk to %s -- %s", kA, nearCrew.name, nearCrew.role) }
            if Input.pressed["a"] then
                SFX.play("ui_ok"); DDB.startConversation("CREW", nearCrew.name, nearCrew.role, nearCrew.portrait_idx or 12, nearCrew.crew_ref); return
            end
        elseif trig == 3 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] CIC Helm (Contracts & Interplanetary Star Chart)" }
        elseif trig == 21 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Talk to MORT-7 (Ship Guide & Diagnostics)" }
        elseif trig == 22 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Ship Medbay Auto-Doc (Heal, Cure Injuries & Stims)" }
        elseif trig == 24 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Loan Ledger & 7-Faction Standing" }
        elseif trig == 5 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Epstein Drives (Tune Coils / View Ship Mods)" }
        elseif trig == 6 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Galley Mess Table (Crew Roster / Mess Dispute)" }
        elseif trig == 7 then E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Armory Locker (Swap Armor/Guns & RPG Stats)" }
        elseif trig == 8 then
            if S.isInMissionTransit() then
                E.interact_target = { x=tx, y=ty, label="AIRLOCK SEALED: In deep-space mission transit! Use CIC Helm to continue." }
            else
                E.interact_target = { x=tx, y=ty, label="[" .. kA .. "] Airlock Ramp (Deploy Away Team -> " .. Data.getDistrict(S.Game.hub_idx, S.Game.district_idx).name .. ")" }
            end
        end

        if Input.pressed["a"] and trig then
            if trig == 3 then Combat.openBuildingModal("SHIP_HELM")
            elseif trig == 21 then SFX.play("ui_ok"); DDB.startConversation("MORT", Data.AI_NAME, "SHIP AI CORE", 8, nil)
            elseif trig == 22 then Combat.openBuildingModal("SHIP_MEDBAY")
            elseif trig == 24 then Combat.openBuildingModal("SHIP_LOAN")
            elseif trig == 5 then
                if S.Game.ship_tuned then S.clearComms(); S.PauseUI.active = true; S.PauseUI.tab = "RELICS"; S.PauseUI.cursor = 1
                else
                    S.ShipReturn = { x = p.x, y = p.y, dx = p.dx, dy = p.dy }
                    Combat.startMinigame(2, "ENGINEERING: Synchronize Epstein Drive Coils!", function()
                        S.Game.ship_tuned = true; S.Game.fuel = S.Game.fuel + 1; SFX.play("fanfare"); Save.writeDisk(true)
                        World.loadMap("SHIP", "COILS TUNED! +1 Fuel, +30 XP & +10% Evasion!")
                    end)
                end
            elseif trig == 6 then
                if S.Game.conflict_active then Combat.openCrewConflictDialog()
                else S.clearComms(); S.PauseUI.active = true; S.PauseUI.tab = "ROSTER"; S.PauseUI.cursor = 1 end
            elseif trig == 7 then S.clearComms(); SFX.play("ui_ok"); S.Game.scene = "LOADOUT"
            elseif trig == 8 then
                if S.isInMissionTransit() then
                    SFX.play("alarm")
                    S.openDialog(Data.AI_NAME, "AIRLOCK INTERLOCK ENGAGED",
                        "Warning: Hard vacuum outside the hull, Captain! We departed port on our active contract -- finish the mission via CIC Helm before stepping onto a planetary dock.", 8)
                else
                    Combat.openPartySelect("AWAY TEAM FOR " .. string.upper(Data.getDistrict(S.Game.hub_idx, S.Game.district_idx).name), function()
                        Save.saveCheckpoint(); World.startDoorTransition(nil, "HUB_TOWN", "", false)
                    end)
                end
            end
        end

    elseif S.Game.map_id == "HUB_TOWN" then
        local nearDoor, steppedDoor = nil, nil
        for _, b in ipairs(E.buildings) do
            local d = S.dist2d(p.x, p.y, b.door_x, b.door_y)
            if d < 24 then steppedDoor = b; break
            elseif d < 58 then nearDoor = b end
        end

        local nearWalk, bestWD = nil, 46
        local nearStatic, bestSD = nil, 54
        for _, sn in ipairs(E.static_npcs or {}) do
            local d = S.dist2d(p.x, p.y, sn.x, sn.y)
            if d < bestSD then
                bestSD = d
                nearStatic = sn
            end
        end
        for _, wk in ipairs(E.walkers or {}) do
            local d = S.dist2d(p.x, p.y, wk.x, wk.y)
            if d < bestWD then bestWD = d; nearWalk = wk end
        end

        if nearDoor then
            E.interact_target = { x = nearDoor.door_x, y = nearDoor.door_y - 6, label = string.format("[%s] Enter %s (%s)", kA, nearDoor.sign, nearDoor.sub) }
        elseif nearStatic then
            E.interact_target = { x = nearStatic.x, y = nearStatic.y - 26, label = string.format("[%s] Talk to %s (%s)", kA, nearStatic.name, nearStatic.role) }
            if Input.pressed["a"] then
                SFX.play("ui_ok")
                S.openDialog(nearStatic.name, nearStatic.role, "\"" .. (nearStatic.chatter or "Move along, spacer.") .. "\"", nearStatic.portrait_idx or 3)
                return
            end
        elseif nearWalk then
            E.interact_target = { x = nearWalk.x, y = nearWalk.y - 16, label = string.format("[%s] Chat with %s (%s)", kA, nearWalk.name, nearWalk.role) }
            if Input.pressed["a"] then
                SFX.play("ui_ok"); DDB.startConversation("LOCAL", nearWalk.name, nearWalk.role, nearWalk.portrait_idx or 3, nil); return
            end
        end

        local enterB = nil
        if steppedDoor and E.door_cooldown <= 0 then enterB = steppedDoor
        elseif nearDoor and Input.pressed["a"] and E.door_cooldown <= 0 then enterB = nearDoor end

        if enterB then
            local msg = ""
            if enterB.target == "SHIP" then Save.saveCheckpoint(); msg = "Aboard " .. S.getShipName() .. ". Auto-saved." end
            World.startDoorTransition(enterB, enterB.target, msg, false); return
        end

    elseif S.Game.map_id == "INT_CANTINA" or S.Game.map_id == "INT_OFFICE" or S.Game.map_id == "INT_DEPOT" or S.Game.map_id == "INT_EMBASSY" or S.Game.map_id == "INT_SLUM_SHOP" or S.Game.map_id == "INT_MCRN_CMD" or S.Game.map_id == "INT_WAR_MESS" or S.Game.map_id == "INT_MCRN_DEPOT" or S.Game.map_id == "INT_MARS_CANTEEN" or S.Game.map_id == "INT_MARS_FRONTIER" or S.Game.map_id == "INT_VALLIS_YARD" then
        if World.getTile(p.x, p.y) == 8 and E.door_cooldown <= 0 then
            World.startDoorTransition(nil, "HUB_TOWN_RETURN", nil, true); return
        end

        local nearNPC, bestD = nil, 72
        for _, npc in ipairs(E.npcs) do
            local d = S.dist2d(p.x, p.y, npc.x, npc.y)
            if d < bestD then bestD = d; nearNPC = npc end
        end

        if nearNPC then
            E.interact_target = { x = nearNPC.x, y = nearNPC.y - 16, label = string.format("[%s] Talk to %s (%s)", kA, nearNPC.name, nearNPC.role) }
            if Input.pressed["a"] then
                if nearNPC.modal then Combat.openBuildingModal(nearNPC.modal)
                elseif nearNPC.chatter then SFX.play("ui_ok"); S.openDialog(nearNPC.name, nearNPC.role, "\"" .. nearNPC.chatter .. "\"", nearNPC.portrait_idx or 3) end
            end
        elseif trig == 7 then
            E.interact_target = { x = tx, y = ty, label = "[" .. kA .. "] Open Armory, Field Kit & RPG Stats" }
            if Input.pressed["a"] then S.clearComms(); SFX.play("ui_ok"); S.Game.scene = "LOADOUT" end
        elseif trig == 8 then
            E.interact_target = { x = tx, y = ty, label = "Step south to Exit back to " .. Data.getDistrict(S.Game.hub_idx, S.Game.district_idx).name }
        end

    else
        if firingNow and p.cd <= 0 then Combat.fireCaptainWeapon() end
        if Input.pressed["roll"] then Combat.startDodgeRoll(vx, vy) end
        if Input.pressed["abil"] then Combat.triggerCaptainAbility() end

        if trig == 4 then
            if #E.enemies == 0 then E.interact_target = { x = tx, y = ty, label = "[" .. kA .. "] Extract Vault Core & Complete Breach!" }
            else E.interact_target = { x = tx, y = ty, label = string.format("Vault locked! %d hostiles remaining!", #E.enemies) } end
        end

        if Input.pressed["a"] and trig == 4 and #E.enemies == 0 then
            S.Game.captain_hp = p.hp
            for _, s in ipairs(E.squad) do
                if not s.dead_in_op then
                    if s.bleedout > 0 then AI.killCrewPermanently(s.ref, "Left behind in breach")
                    else s.ref.hp = math.max(15, math.floor(s.hp)) end
                end
            end
            -- Re-randomize this dungeon's seed so future runs generate a brand-new layout!
            if E.dungeon_id and S.Game.dungeon_seeds then
                S.Game.dungeon_seeds[E.dungeon_id] = math.random(1000, 99999)
            end
            SFX.play("fanfare")
            local rew = math.floor((55 + S.Game.threat_lvl * 16) * S.getSalvageMult())
            S.Game.credits = S.Game.credits + rew
            S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + rew
            S.Game.bosses_downed = (S.Game.bosses_downed or 0) + 1
            S.Records.total_bosses = S.Records.total_bosses + 1
            S.grantXP(75, false); Save.updateHighScores()

            local bonusTxt = ""
            if math.random() < 0.35 then bonusTxt = " + " .. S.grantRandomRelic() end

            if S.Game.map_id == "HUB_DUNGEON" or S.Game.map_id == "SLUM_HIDEOUT" or S.Game.map_id == "MARS_LOCKUP" or S.Game.map_id == "MARS_SHAFT" then
                Save.saveCheckpoint()
                World.loadMap("HUB_TOWN", string.format("BREACH CLEAR! +%d CR & +75 XP! Dungeon re-seeded!%s", rew, bonusTxt), {
                    spawn_x = S.HubMemory.return_x, spawn_y = S.HubMemory.return_y
                })
            elseif S.Game.tier >= 4 then
                Combat.completeContractRun(string.format("OBJECTIVE SECURED! +%d CR!%s", rew, bonusTxt))
            else
                Save.saveCheckpoint()
                World.loadMap("SHIP", string.format("DERELICT CLEARED! +%d CR & +75 XP!%s", rew, bonusTxt))
            end
            return
        end

        AI.updateEnemies(dt)
    end

    Combat.updateBulletsAndFX(dt)
end

local function updateLoadout()
    if Input.pressed["up"] then S.LoadoutUI.cursor = (S.LoadoutUI.cursor - 2) % 6 + 1; SFX.play("ui_move") end
    if Input.pressed["down"] then S.LoadoutUI.cursor = (S.LoadoutUI.cursor % 6) + 1; SFX.play("ui_move") end

    if S.LoadoutUI.cursor == 4 then
        if Input.pressed["a"] then if Combat.useMedStim() then S.Game.scene = "EXPLORE" end end
    elseif S.LoadoutUI.cursor == 5 then
        if Input.pressed["a"] then if Combat.useTraumaKit() then S.Game.scene = "EXPLORE" end end
    elseif S.LoadoutUI.cursor == 6 then
        if Input.pressed["a"] then SFX.play("ui_ok"); S.StatsUI.cursor = 1; S.Game.scene = "STATS" end
    else
        local step = Input.pressed["right"] and 1 or (Input.pressed["left"] and -1 or (Input.pressed["a"] and 1 or 0))
        if step ~= 0 then
            SFX.play("ui_ok")
            if S.LoadoutUI.cursor == 1 then
                repeat S.Game.weapon_idx = (S.Game.weapon_idx - 1 + step) % #Data.WEAPONS + 1
                until S.Game.weapon_idx ~= 4 or S.Game.pulse_unlocked
            elseif S.LoadoutUI.cursor == 2 then S.Game.armor_idx = (S.Game.armor_idx - 1 + step) % #Data.ARMORS + 1
            elseif S.LoadoutUI.cursor == 3 then S.Game.ability_idx = (S.Game.ability_idx - 1 + step) % #Data.ABILITIES + 1 end
            S.recalcCaptainVitals(); Save.writeDisk(true)
        end
    end
    if Input.pressed["b"] or Input.pressed["l"] then SFX.play("ui_back"); S.Game.scene = "EXPLORE" end
end

local function updateSectorMap()
    if S.FuelAlert and S.FuelAlert.active then
        if Input.pressed["b"] then S.FuelAlert.active = false; SFX.play("ui_back")
        elseif Input.pressed["a"] then
            if (S.Game.credits or 0) >= 20 then
                S.Game.credits = S.Game.credits - 20; S.Game.fuel = (S.Game.fuel or 0) + 2
                S.FuelAlert.active = false; SFX.play("fanfare"); Save.writeDisk(true)
            else
                SFX.play("alarm"); S.FuelAlert.active = false
                Combat.checkSystemicFuelFails("")
            end
        end
        return
    end
    if Input.pressed["left"] or Input.pressed["up"] then S.MapUI.sel = (S.MapUI.sel - 2) % #S.MapUI.options + 1; SFX.play("ui_move")
    elseif Input.pressed["right"] or Input.pressed["down"] then S.MapUI.sel = (S.MapUI.sel % #S.MapUI.options) + 1; SFX.play("ui_move")
    elseif Input.pressed["b"] then SFX.play("ui_back"); S.Game.scene = "EXPLORE"
    elseif Input.pressed["a"] then
        if (S.Game.fuel or 0) <= 0 then
            SFX.play("alarm")
            S.FuelAlert = {
                active = true,
                msg = string.format("You have 0 Fuel to burn to this node (Credits: %d CR). Purchase an Emergency Refuel pod right now, or return to the Bridge to dock at a Drydock or abandon the contract.", S.Game.credits or 0)
            }
            return
        end
        local nextIdx = S.MapUI.options[S.MapUI.sel]
        S.Game.tier = S.Game.tier + 1; S.Game.node_idx = nextIdx; S.Game.in_mission_transit = true
        local targetNode = S.Game.sector_graph[S.Game.tier][S.Game.node_idx]; targetNode.visited = true
        local saveChance = (S.getShipClass().fuel_save or 0) + (S.hasRelic("COILS") and 0.25 or 0)
        if math.random() >= saveChance then S.Game.fuel = math.max(0, S.Game.fuel - 1) end
        Save.writeDisk(true); SFX.play("dradis")
        S.Game.scene = "EVENT_DECISION"; S.EventUI = { node = targetNode, choice = 1 }
    end
end

local function updateEventDecision()
    local n = #S.EventUI.node.choices
    if Input.pressed["up"] then S.EventUI.choice = (S.EventUI.choice - 2) % n + 1; SFX.play("ui_move")
    elseif Input.pressed["down"] then S.EventUI.choice = (S.EventUI.choice % n) + 1; SFX.play("ui_move")
    elseif Input.pressed["a"] then SFX.play("ui_ok"); S.EventUI.node.choices[S.EventUI.choice].fn() end
end

-- Update all 3 Randomized Ship Upkeep Minigames (CALIBRATE, BREAKERS, PRESSURE!)
local function updateMinigame(dt)
    local MG = S.Minigame
    if MG.kind == "BREAKERS" then
        MG.seq_time = MG.seq_time - dt
        if MG.seq_time <= 0 then
            SFX.play("alarm"); S.Game.ship.hull = math.max(10, S.Game.ship.hull - 6)
            World.loadMap("SHIP", S.pickQuip("minigame_fail")); return
        end
        local dirs = {"up", "down", "left", "right"}
        for _, d in ipairs(dirs) do
            if Input.pressed[d] then
                if d == MG.seq[MG.seq_idx] then
                    SFX.play("ui_ok"); MG.seq_idx = MG.seq_idx + 1
                    if MG.seq_idx > #MG.seq then MG.onPass(); return end
                else
                    SFX.play("alarm"); S.addShake(2.5, 0.12); MG.seq_idx = 1; MG.strikes = MG.strikes + 1
                    if MG.strikes >= 2 then
                        S.Game.ship.hull = math.max(10, S.Game.ship.hull - 6)
                        World.loadMap("SHIP", S.pickQuip("minigame_fail")); return
                    end
                end
                break
            end
        end

    elseif MG.kind == "PRESSURE" then
        MG.press_time = MG.press_time - dt
        if MG.press_time <= 0 then
            SFX.play("alarm"); S.Game.ship.hull = math.max(10, S.Game.ship.hull - 6)
            World.loadMap("SHIP", S.pickQuip("minigame_fail")); return
        end
        if Input.isDown("a") then MG.pressure = MG.pressure + 0.52 * dt
        else MG.pressure = MG.pressure - 0.36 * dt end
        MG.pressure = S.clamp(MG.pressure, 0.02, 0.98)
        if MG.pressure >= MG.winStart and MG.pressure <= MG.winEnd then
            MG.press_prog = MG.press_prog + dt
            if MG.press_prog >= MG.press_need then MG.onPass(); return end
        end

    else
        MG.needle = (MG.needle + (1.36 + S.Game.threat_lvl * 0.06) * dt) % 1.0
        if Input.pressed["a"] then
            if MG.needle >= MG.winStart and MG.needle <= MG.winEnd then
                SFX.play("ui_ok"); MG.locks = MG.locks - 1
                if MG.locks <= 0 then MG.onPass() end
            else
                SFX.play("alarm"); S.addShake(3, 0.15)
                S.Game.ship.hull = math.max(10, S.Game.ship.hull - 8); MG.strikes = MG.strikes + 1
                if MG.strikes >= 2 then World.loadMap("SHIP", S.pickQuip("minigame_fail")) end
            end
        end
    end
end

local function updatePauseMenu()
    if S.PauseUI.tab ~= "MENU" then
        if Input.pressed["b"] or Input.pressed["a"] or Input.pressed["start"] then S.PauseUI.tab = "MENU"; SFX.play("ui_back") end
        return
    end
    if Input.pressed["up"] then S.PauseUI.cursor = (S.PauseUI.cursor - 2) % 9 + 1; SFX.play("ui_move") end
    if Input.pressed["down"] then S.PauseUI.cursor = (S.PauseUI.cursor % 9) + 1; SFX.play("ui_move") end
    if Input.pressed["b"] or Input.pressed["start"] then S.PauseUI.active = false; SFX.play("ui_back")
    elseif Input.pressed["a"] then
        SFX.play("ui_ok")
        if S.PauseUI.cursor == 1 then S.PauseUI.active = false
        elseif S.PauseUI.cursor == 2 then S.PauseUI.active = false; S.StatsUI.cursor = 1; S.Game.scene = "STATS"
        elseif S.PauseUI.cursor == 3 then S.PauseUI.tab = "ROSTER"
        elseif S.PauseUI.cursor == 4 then S.PauseUI.tab = "FACTIONS"
        elseif S.PauseUI.cursor == 5 then S.PauseUI.tab = "RELICS"
        elseif S.PauseUI.cursor == 6 then S.PauseUI.active = false; S.Tutorial.active = true
        elseif S.PauseUI.cursor == 7 then SFX.enabled = not SFX.enabled
        elseif S.PauseUI.cursor == 8 then S.PauseUI.active = false; restoreRunSnapshot(S.Checkpoint, "CHECKPOINT RELOADED.")
        elseif S.PauseUI.cursor == 9 then Save.writeDisk(true); openTitleScreen() end
    end
end

local function updateFailState(dt)
    if (S.FailUI.lock_t or 0) > 0 then S.FailUI.lock_t = math.max(0, S.FailUI.lock_t - dt); return end
    if Input.pressed["up"] or Input.pressed["down"] or Input.pressed["left"] or Input.pressed["right"] then
        S.FailUI.cursor = (S.FailUI.cursor == 1) and 2 or 1; SFX.play("ui_move")
    elseif Input.pressed["a"] then
        SFX.play("ui_ok")
        if S.FailUI.cursor == 1 then restoreRunSnapshot(S.Checkpoint, "CHECKPOINT RELOADED.") else openTitleScreen() end
    elseif Input.pressed["b"] then SFX.play("ui_back"); openTitleScreen() end
end

function love.load()
    math.randomseed(os.time())
    pcall(function() love.filesystem.setIdentity("BeltRunner") end)
    pcall(function() love.window.setTitle("Belt Runner " .. Data.VERSION .. " // Dawntreader Fleet") end)

    local os_name = love.system.getOS()
    if os_name == "Windows" or os_name == "OS X" then
        S.InputMode = "keyboard"; love.window.setMode(960, 720, { resizable = true })
    else
        S.InputMode = "gamepad"
        if os_name == "Linux" then
            local ww, wh = love.graphics.getDimensions()
            if ww == 0 or wh == 0 then pcall(function() love.window.setMode(640, 480, { fullscreen = true }) end) end
        end
    end

    love.graphics.setDefaultFilter("nearest", "nearest")
    love.graphics.setLineStyle("rough")
    canvas = love.graphics.newCanvas(VW, VH)

    S.Fonts.lg   = love.graphics.newFont(19)
    S.Fonts.main = love.graphics.newFont(15)
    S.Fonts.sm   = love.graphics.newFont(13)
    S.Fonts.xs   = love.graphics.newFont(11)
    love.graphics.setFont(S.Fonts.main)

    local ww, wh = love.graphics.getDimensions()
    if ww == 0 or wh == 0 then ww, wh = 640, 480 end
    Input.setupTouchZones(ww, wh)

    S.Hooks.saveCheckpoint = Save.saveCheckpoint
    S.Hooks.saveHighScores = Save.updateHighScores
    S.Hooks.openBuildingModal = Combat.openBuildingModal
    S.Hooks.addFloatText = Combat.addFloatText

    Assets.init(); SFX.init(); Save.loadFromDisk(); openTitleScreen()
    if not S.Profile.tutorial_done then S.Tutorial.active = true end
end

function love.resize(w, h) Input.setupTouchZones(w, h) end

function love.keypressed(key)
    S.InputMode = "keyboard"
    if key == "up" or key == "w" then Input.pressed["up"] = true end
    if key == "down" or key == "s" then Input.pressed["down"] = true end
    if key == "left" or key == "a" then Input.pressed["left"] = true end
    if key == "right" or key == "d" then Input.pressed["right"] = true end
    if key == "z" or key == "j" or key == "space" then Input.pressed["a"] = true end
    if key == "x" or key == "k" or key == "backspace" then Input.pressed["b"] = true; Input.pressed["roll"] = true end
    if key == "e" or key == "lshift" then Input.pressed["abil"] = true end
    if key == "c" or key == "rshift" then Input.pressed["lock"] = true end
    if key == "q" or key == "tab" then Input.pressed["kit"] = true; Input.pressed["l"] = true end
    if key == "h" then Input.pressed["stim"] = true end
    if key == "return" or key == "p" then Input.pressed["start"] = true end
    if key == "escape" then
        if S.Game.scene ~= "TITLE" and S.Game.scene ~= "CHAR_CREATE" then Save.writeDisk(true) end
        love.event.quit()
    end
end

function love.gamepadpressed(_, btn)
    S.InputMode = "gamepad"; Input.show_touch = false
    if btn == "dpup" then Input.pressed["up"] = true end
    if btn == "dpdown" then Input.pressed["down"] = true end
    if btn == "dpleft" then Input.pressed["left"] = true end
    if btn == "dpright" then Input.pressed["right"] = true end
    if btn == "a" then Input.pressed["a"] = true end
    if btn == "b" then Input.pressed["b"] = true; Input.pressed["roll"] = true end
    if btn == "leftshoulder" then Input.pressed["abil"] = true end
    if btn == "rightshoulder" then Input.pressed["lock"] = true end
    if btn == "x" then Input.pressed["kit"] = true; Input.pressed["l"] = true end
    if btn == "y" or btn == "back" then Input.pressed["stim"] = true end
    if btn == "start" then Input.pressed["start"] = true end
end

function love.update(dt)
    dt = math.min(dt, 0.05)
    S.global_time = S.global_time + dt
    if S.shake_t > 0 then S.shake_t = math.max(0, S.shake_t - dt) else S.shake_mag = 0 end
    if S.flash_t > 0 then S.flash_t = math.max(0, S.flash_t - dt) end
    Input.updateTouchState()

    if S.hitstop_t > 0 then S.hitstop_t = math.max(0, S.hitstop_t - dt); Input.clear(); return end
    if S.Tutorial.active then updateTutorial(); Input.clear(); return end
    if S.DialogModal.active then updateDialogModal(); Input.clear(); return end
    if S.PartySelect.active then updatePartySelect(); Input.clear(); return end

    if S.Game.scene ~= "TITLE" and S.Game.scene ~= "CHAR_CREATE" and S.Game.scene ~= "FAIL_STATE" and S.Game.scene ~= "STATS" and S.Game.scene ~= "STAR_CHART" and S.Game.scene ~= "INTRO"
       and Input.pressed["start"] and not S.PauseUI.active and not S.Transition.active then
        S.clearComms(); S.PauseUI.active = true; S.PauseUI.tab = "MENU"; S.PauseUI.cursor = 1
        SFX.play("ui_ok"); Input.clear(); return
    end

    if S.PauseUI.active then updatePauseMenu()
    elseif S.Game.scene == "TITLE" then updateTitle()
    elseif S.Game.scene == "CHAR_CREATE" then updateCharCreate()
    elseif S.Game.scene == "INTRO" then updateIntro()
    elseif S.Game.scene == "FAIL_STATE" then updateFailState(dt)
    elseif S.Game.scene == "EXPLORE" then updateExplore(dt)
    elseif S.Game.scene == "LOADOUT" then updateLoadout()
    elseif S.Game.scene == "STATS" then updateStatsScreen()
    elseif S.Game.scene == "STAR_CHART" then updateStarChart()
    elseif S.Game.scene == "SECTOR_MAP" then updateSectorMap()
    elseif S.Game.scene == "EVENT_DECISION" then updateEventDecision()
    elseif S.Game.scene == "MINIGAME" then updateMinigame(dt)
    elseif S.Game.scene == "COMMS_HAIL" then Combat.updateCommsHail(Input)
    elseif S.Game.scene == "SPACE_COMBAT" then Combat.updateSpaceCombat(dt, Input)
    elseif S.Game.scene == "HAZARD_GAUNTLET" then Combat.updateHazardGauntlet(dt, Input) end

    Input.clear()
end

function love.draw()
    love.graphics.setCanvas(canvas)
    love.graphics.clear(Data.PAL.void[1], Data.PAL.void[2], Data.PAL.void[3], 1)

    if S.shake_t > 0 then
        love.graphics.push()
        love.graphics.translate((math.random() - 0.5) * S.shake_mag * 2, (math.random() - 0.5) * S.shake_mag * 2)
    end

    if S.Game.scene == "TITLE" then UI.drawTitle()
    elseif S.Game.scene == "CHAR_CREATE" then if S.CharCreate.step == 4 then UI.drawCrewDraft() else UI.drawCharCreate() end
    elseif S.Game.scene == "INTRO" then UI.drawIntro()
    elseif S.Game.scene == "FAIL_STATE" then UI.drawFailState()
    elseif S.Game.scene == "EXPLORE" then UI.drawExplore(Input)
    elseif S.Game.scene == "LOADOUT" then UI.drawLoadout()
    elseif S.Game.scene == "STATS" then UI.drawStatsScreen()
    elseif S.Game.scene == "STAR_CHART" then UI.drawStarChart()
    elseif S.Game.scene == "SECTOR_MAP" then UI.drawSectorMap()
    elseif S.Game.scene == "EVENT_DECISION" then UI.drawEventDecision()
    elseif S.Game.scene == "MINIGAME" then UI.drawMinigame()
    elseif S.Game.scene == "COMMS_HAIL" then UI.drawCommsHail()
    elseif S.Game.scene == "SPACE_COMBAT" then UI.drawSpaceCombat()
    elseif S.Game.scene == "HAZARD_GAUNTLET" then UI.drawHazardGauntlet() end

    if S.shake_t > 0 then love.graphics.pop() end
    if S.flash_t > 0 then
        love.graphics.setColor(S.flash_col[1], S.flash_col[2], S.flash_col[3], 0.25)
        love.graphics.rectangle("fill", 0, 0, VW, VH)
    end

    UI.drawRadioBanner()
    UI.drawTransitionOverlay()
    if S.PartySelect.active then UI.drawPartySelect() end
    if S.PauseUI.active then UI.drawPauseMenu() end
    if S.DialogModal.active then UI.drawDialogModal() end
    if S.Tutorial.active then UI.drawTutorial() end

    love.graphics.setCanvas()

    love.graphics.setColor(1, 1, 1)
    local ww, wh = love.graphics.getDimensions()
    if ww == 0 or wh == 0 then ww, wh = 640, 480 end
    game_scale = math.min(ww / VW, wh / VH)
    game_ox = (ww - VW * game_scale) / 2
    game_oy = (wh - VH * game_scale) / 2
    love.graphics.draw(canvas, math.floor(game_ox), math.floor(game_oy), 0, game_scale, game_scale)
    Input.drawTouchOverlay()
end
