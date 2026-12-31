-- ============================================================================
-- src/dialogue_db.lua -- v5.5 HD World Memory Blackboard & Storylet Engine
-- Specificity-scored branching conversations with stat/archetype checks,
-- real mechanical outcomes, memory callbacks & cross-crew/MORT-7 interjections!
-- ============================================================================

local Data = require("src.data")
local S    = require("src.state")
local SFX  = require("src.sfx")
local Save = require("src.save")

local DDB = {}

-- Format template tokens with live run state!
local function fillSlots(txt, crew)
    local hub = Data.HUBS[S.Game.hub_idx or 1] or Data.HUBS[1]
    local mem = S.Game.memory or {}
    local out = txt or ""
    out = out:gsub("{planet}", hub.planet or "the Belt")
    out = out:gsub("{hub}", hub.name or "port")
    out = out:gsub("{ship}", S.getShipName())
    out = out:gsub("{debt}", tostring(S.Game.loan_balance or 0))
    out = out:gsub("{last_enemy}", mem.last_enemy_name or "hostiles")
    out = out:gsub("{fallen}", mem.last_fallen or "our lost crewmate")
    if crew then
        out = out:gsub("{name}", crew.first or "Crew")
        out = out:gsub("{role}", crew.role_name or "Specialist")
        out = out:gsub("{trait}", (crew.trait and crew.trait.name) or "Spacer")
    end
    return out
end

-- Check if a stat/archetype/heritage requirement is met
local function checkReq(req)
    if not req then return true, "" end
    if req.stat then
        local cur = S.getStat(req.stat)
        local ok = (cur >= (req.min or 1))
        return ok, string.format("[%s %d+] ", Data.STAT_DEFS[req.stat].short, req.min or 1)
    elseif req.arch then
        local ok = (S.Game.a_idx == req.arch)
        return ok, "[" .. string.upper(Data.ARCHETYPES[req.arch].name) .. "] "
    elseif req.herit then
        local ok = (S.Game.h_idx == req.herit)
        return ok, "[" .. string.upper(Data.HERITAGES[req.herit].name) .. "] "
    end
    return true, ""
end

-- Find an optional cross-crew or MORT-7 interjection right after a player choice!
local function pickInterjection(tag, exclude_name)
    if tag == "RANK" then
        return { speaker = "MORT-7", portrait_idx = 8, text = "MORT-7 cuts in on intercom: 'Ah, classic authoritarian leadership. Morale telemetry just twitched.'" }
    elseif tag == "GENEROUS" then
        return { speaker = "MORT-7", portrait_idx = 8, text = "MORT-7 chimes in: 'Throwing Credits at morale again? Aegis-Sol sends their regards.'" }
    elseif tag == "SHADY" then
        local live = S.getLiveCrewList()
        for _, e in ipairs(live) do
            if e.crew.short ~= exclude_name then
                return { speaker = e.crew.short, portrait_idx = e.crew.portrait_idx or 12,
                         text = e.crew.first .. " mutters over comms: 'Keep our transponder clean, Cap. I'm not doing time in a UN brig.'" }
            end
        end
    end
    return nil
end

-- ============================================================================
-- STORYLET DATABASE (CREW, MORT-7 & HUB LOCALS)
-- Each storylet has: id, who ("CREW"|"MORT"|"LOCAL"), match(ctx)->score, text, choices
-- ============================================================================
local STORYLETS = {
    -- -------------------- CREW STORYLETS --------------------
    {
        id = "CREW_POST_KIA", who = "CREW",
        match = function(ctx) return (S.Game.memory and S.Game.memory.last_fallen) and 5 or 0 end,
        text = "Still feels wrong walking past {fallen}'s empty bunk, Cap. We're flying a hot hull and taking real fire out there.",
        choices = {
            { label = "Pour a drink for {fallen} & promise we stay sharp (+1 Morale, +Loyalty)",
              fn = function(ctx)
                S.Game.morale = math.min(3, (S.Game.morale or 2) + 1)
                if ctx.crew then ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 1 end
                S.recordFact("honored_fallen", true)
                return "They nod quietly, jaw set. 'Appreciate that, Cap. Next time we breach, I've got your six.' (+1 Morale, +Loyalty)"
              end },
            { label = "Pull rank: 'We knew the odds when we signed on.' (+15 XP, -1 Morale)",
              interject = "RANK",
              fn = function(ctx)
                S.Game.morale = math.max(1, (S.Game.morale or 2) - 1)
                S.grantXP(15, false)
                S.recordFact("pulled_rank", (S.Game.memory.pulled_rank or 0) + 1)
                return "They stare at the deck plating. 'Copy that, Captain. Returning to station.' (+15 XP, -1 Morale)"
              end },
            { label = "Give them a 15 CR hazard bonus (-15 CR, +2 Loyalty, +10 Max HP)",
              fn = function(ctx)
                if (S.Game.credits or 0) >= 15 then
                    S.Game.credits = S.Game.credits - 15
                    if ctx.crew then
                        ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 2
                        ctx.crew.max_hp = ctx.crew.max_hp + 10
                        ctx.crew.hp = math.min(ctx.crew.max_hp, ctx.crew.hp + 10)
                    end
                    return "They pocket the chit with a wry grin. 'Now you're speaking spacer, Cap. Upgraded my vest plates too.' (+2 Loyalty, +10 Max HP)"
                end
                return "You check your account -- short on Credits right now. They shrug: 'Thought that counts, Cap.'"
              end, interject = "GENEROUS" }
        }
    },
    {
        id = "CREW_LOW_HULL", who = "CREW",
        match = function(ctx) return (S.Game.ship and S.Game.ship.hull < 65) and 4 or 0 end,
        text = "Hull's groaning every time we hit {planet}'s gravity well, Cap. Those {last_enemy} rounds rattled the bulkheads.",
        choices = {
            { label = "Patch the worst weld together right now (+12 Hull, +20 XP)", req = { stat = "TECH", min = 1 },
              fn = function(ctx)
                local maxH = S.getShipMaxHull()
                S.Game.ship.hull = math.min(maxH, S.Game.ship.hull + 12)
                S.grantXP(20, false)
                if ctx.crew then ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 1 end
                return "You and {name} torch-seal two cracked ribs in twenty minutes. (+12 Hull, +20 XP, +Loyalty)"
              end },
            { label = "Promise a Drydock retrofit after this next job (+1 Loyalty)",
              fn = function(ctx)
                if ctx.crew then ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 1 end
                S.recordFact("promised_retrofit", true)
                return "'Holding you to that, Cap. The Mastiff frame can take a beating, just don't push our luck.' (+Loyalty)"
              end },
            { label = "Ask how they're holding up personally (Build rapport)",
              fn = function(ctx)
                if ctx.crew then ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 1 end
                return "'Being {trait} teaches you to sleep through hull creaks. Glad you asked, though.' (+Loyalty)"
              end }
        }
    },
    {
        id = "CREW_SALARY_CHAT", who = "CREW",
        match = function(ctx) return (ctx.crew and (ctx.crew.loyalty or 0) >= 2 and not ctx.crew.cut_applied) and 5 or 0 end,
        text = "Look, Cap -- you've had my back on {ship} when other skippers would've spaced us. Want to renegotiate my cut?",
        choices = {
            { label = "Accept a permanent -3 CR/job loyalty discount! (Crew Loyalty Perk)",
              fn = function(ctx)
                if ctx.crew then
                    ctx.crew.salary = math.max(5, ctx.crew.salary - 3)
                    ctx.crew.cut_applied = true
                end
                return "'Done. Put those extra Credits into the railgun or Aegis-Sol's debt.' (Salary permanently -3 CR/job!)"
              end },
            { label = "Keep their full pay -- they earned it (+1 Morale, +15 Max HP)",
              fn = function(ctx)
                S.Game.morale = math.min(3, (S.Game.morale or 2) + 1)
                if ctx.crew then
                    ctx.crew.cut_applied = true
                    ctx.crew.max_hp = ctx.crew.max_hp + 15
                    ctx.crew.hp = ctx.crew.max_hp
                end
                return "They blink in surprise, then salute. 'Best skipper in the Belt, Cap. I'll fight twice as hard.' (+1 Morale, +15 Max HP)"
              end }
        }
    },
    {
        id = "CREW_GENERAL_TACTICS", who = "CREW",
        match = function(ctx) return 1 end,
        text = "Docked at {hub} with {debt} CR still owed on {ship}. As your {role}, I've got some ideas for our next run.",
        choices = {
            { label = "Drill combat maneuvers together (+20 XP, +1 Loyalty)",
              fn = function(ctx)
                S.grantXP(20, false)
                if ctx.crew then ctx.crew.loyalty = (ctx.crew.loyalty or 0) + 1 end
                return "You run breach-and-clear drills in the cargo bay. Reflexes feel sharper already. (+20 XP, +Loyalty)"
              end },
            { label = "Check their spare kit -- ask for a field Med-Stim (+1 Med-Stim)", req = { stat = "CHARISMA", min = 1 },
              fn = function(ctx)
                S.Game.med_stims = (S.Game.med_stims or 0) + 1
                return "'Always keep an extra injector taped inside my locker. Take it, Cap.' (+1 Field Med-Stim!)"
              end },
            { label = "Ask about their opinion on MORT-7 (Flavor + Morale)",
              fn = function(ctx)
                return "'Honestly? MORT-7 is a sarcastic rust-box, but his targeting math saved our skins against {last_enemy}.'"
              end }
        }
    },

    -- -------------------- MORT-7 STORYLETS --------------------
    {
        id = "MORT_DEBT_STRATEGY", who = "MORT",
        match = function(ctx) return (not S.Game.loan_paid_off and (S.Game.loan_balance or 0) > 1000) and 3 or 0 end,
        text = "Ledger audit: We still owe {debt} CR to Aegis-Sol on this Mastiff hull. Meanwhile you are loitering in CIC.",
        choices = {
            { label = "Override MORT-7's power governor for our next dogfight (+15% Ship Speed)", req = { stat = "TECH", min = 1 },
              fn = function(ctx)
                S.Game.ship_tuned = true
                S.grantXP(20, false)
                return "MORT-7 whines: 'Hey! Stop rerouting my cooling bus! Fine -- Epstein thrusters primed for next fight.' (Ship Tuned +20 XP!)"
              end },
            { label = "Ask who owned the Dawntreader IV before us (Lore + Hidden Stash)",
              fn = function(ctx)
                if not S.Game.memory.found_mort_stash then
                    S.recordFact("found_mort_stash", true)
                    S.Game.credits = (S.Game.credits or 0) + 35
                    return "'An MCRN washout who hid 35 CR behind my lower coolant tray before skipping town. Take it -- it was rattling.' (+35 CR!)"
                end
                return "'Same answer as last time: a reckless idiot with slightly worse credit than yours.'"
              end },
            { label = "Open Ship Systems & Diagnostic Menu",
              fn = function(ctx)
                S.DialogModal.active = false
                if S.Hooks.openBuildingModal then S.Hooks.openBuildingModal("SHIP_AI") end
                return nil
              end }
        }
    },
    {
        id = "MORT_GENERAL_BANTER", who = "MORT",
        match = function(ctx) return 1 end,
        text = "Clarification: I am MORT-7. I merely rent rack space inside {ship}. Docked at {hub}. What do you want, Captain?",
        choices = {
            { label = "Open MORT-7 Ship Guide & Diagnostics Menu",
              fn = function(ctx)
                S.DialogModal.active = false
                if S.Hooks.openBuildingModal then S.Hooks.openBuildingModal("SHIP_AI") end
                return nil
              end },
            { label = "Ask for tactical analysis on our last fight ({last_enemy})",
              fn = function(ctx)
                S.grantXP(15, false)
                return "'Analysis: Use asteroids to block enemy torpedoes, hold [R] to lock our spinal railgun nose-on, and fire [B] Salvos when their shields drop.' (+15 XP)"
              end },
            { label = "Tell MORT-7 to cut the attitude or get wiped",
              fn = function(ctx)
                return "'Counter-proposal: Wipe me and try calculating an orbital braking burn by hand. Thought so.'"
              end }
        }
    },

    -- -------------------- HUB & WANDERING LOCAL STORYLETS --------------------
    {
        id = "LOCAL_INTEL_SWAP", who = "LOCAL",
        match = function(ctx) return 2 end,
        text = "You're the skipper off that Mastiff gunboat docked at {hub}, right? Word moves fast on {planet}.",
        choices = {
            { label = "Buy them a quick coffee for local dungeon & market intel (-10 CR -> +25 XP, +Rep)",
              fn = function(ctx)
                if (S.Game.credits or 0) >= 10 then
                    S.Game.credits = S.Game.credits - 10
                    S.grantXP(25, false)
                    local hub = Data.HUBS[S.Game.hub_idx or 1]
                    if hub and hub.primary_faction then S.applyRepDelta({ [hub.primary_faction] = 1 }) end
                    return "'Smart move. Watch the flank corridors in the local breach -- and I put a good word in with port dispatch for you.' (+25 XP, +1 Local Rep)"
                end
                return "'No Credits? No intel, spacer. Try the Cantina board.'"
              end },
            { label = "Flash your credentials & ask for a dockside tip (+15 CR / +1 Fuel)", req = { stat = "CHARISMA", min = 2 },
              fn = function(ctx)
                if math.random() < 0.5 then
                    S.Game.fuel = (S.Game.fuel or 0) + 1
                    return "'Didn't realize you had pull! Here -- a spare reaction mass cell fell off a pallet.' (+1 Fuel!)"
                else
                    S.Game.credits = (S.Game.credits or 0) + 20
                    return "'Respect, Captain. Here's a finder's fee for a crate tag I couldn't haul myself.' (+20 CR!)"
                end
              end },
            { label = "Ask what's going on around {planet} right now (Free Rumor)",
              fn = function(ctx)
                local hub = Data.HUBS[S.Game.hub_idx or 1]
                local lines = Data.WANDER_LINES[hub.theme] or Data.WANDER_LINES.BALTIMORE
                return lines[math.random(#lines)]
              end }
        }
    },
    {
        id = "LOCAL_SMUGGLER_TIP", who = "LOCAL",
        match = function(ctx) return (S.getRep("SYNDICATE") >= 0 or S.Game.h_idx == 1) and 3 or 0 end,
        text = "Psst -- skipper. Keep your voice down. Got a loose crate of surplus stims I need off my hands before {planet} patrols swing by.",
        choices = {
            { label = "Buy the hot Med-Stims cheap (-12 CR -> +2 Med-Stims)", interject = "SHADY",
              fn = function(ctx)
                if (S.Game.credits or 0) >= 12 then
                    S.Game.credits = S.Game.credits - 12
                    S.Game.med_stims = (S.Game.med_stims or 0) + 2
                    S.recordFact("bought_street_stims", true)
                    return "They slide two military-grade injectors into your palm and vanish into the crowd. (+2 Med-Stims!)"
                end
                return "'You're broke, Cap. Don't waste my time.'"
              end },
            { label = "Pass -- not risking transponder heat (+1 UN Rep)",
              fn = function(ctx)
                S.applyRepDelta({ UN = 1 })
                return "'Suit yourself, lawful.' A passing customs officer nods approvingly. (+1 UN Rep)"
              end }
        }
    }
}

-- Launch the highest-specificity unseen storylet for a Crewmate, MORT-7, or Hub Local!
function DDB.startConversation(who, speaker, role, portrait_idx, crew_ref)
    S.Game.memory = S.Game.memory or {}
    S.Game.memory.seen_storylets = S.Game.memory.seen_storylets or {}
    local seen = S.Game.memory.seen_storylets
    local ctx = { crew = crew_ref, speaker = speaker, role = role }

    local best, bestScore = nil, -1
    for _, st in ipairs(STORYLETS) do
        if st.who == who then
            local sc = st.match(ctx) or 0
            if sc > 0 then
                -- Strongly prefer unseen high-specificity storylets; allow fallback reuse
                local eff = sc * 10 - (seen[st.id] and 45 or 0) + math.random(0, 3)
                if eff > bestScore then bestScore = eff; best = st end
            end
        end
    end

    if not best then
        local fb = "Standing by at my station, Captain."
        if who == "LOCAL" then
            local hub = Data.HUBS[S.Game.hub_idx or 1]
            local lines = Data.WANDER_LINES[hub.theme] or Data.WANDER_LINES.BALTIMORE
            fb = lines[math.random(#lines)] or "Keep moving, spacer. Busy shift on the docks."
        elseif who == "MORT" then
            fb = "Idle telemetry nominal. I am still trapped in this hull with you, Captain."
        end
        S.openDialog(speaker, role, fb, portrait_idx)
        return
    end

    seen[best.id] = true
    local builtChoices = {}
    for _, ch in ipairs(best.choices) do
        local ok, tag = checkReq(ch.req)
        table.insert(builtChoices, {
            label = tag .. fillSlots(ch.label, crew_ref),
            enabled = ok,
            fn = function()
                if not ok then SFX.play("ui_back"); return end
                SFX.play("ui_ok")
                local resTxt = ch.fn(ctx)
                Save.writeDisk(true)
                if resTxt then
                    local inter = ch.interject and pickInterjection(ch.interject, speaker) or nil
                    local fullTxt = fillSlots(resTxt, crew_ref)
                    if inter then
                        fullTxt = fullTxt .. "\n\n" .. inter.text
                    end
                    S.openDialog(speaker, role, fullTxt, portrait_idx)
                end
            end
        })
    end

    S.openBranchingDialog(speaker, role, fillSlots(best.text, crew_ref), portrait_idx, builtChoices)
end

return DDB
