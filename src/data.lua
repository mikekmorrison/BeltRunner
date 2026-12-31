-- ============================================================================
-- src/data.lua -- Belt Runner v5.3 HD Core Databases
-- ============================================================================

local Data = {}

Data.VERSION = "v5.91 HD"
Data.SHIP_NAME = "DAWNTREADER IV"
Data.AI_NAME = "MORT-7"
Data.VW = 640
Data.VH = 480
Data.TILE_S = 32
Data.WORLD_ZOOM = 1.35 -- Closer zoomed-in exploration camera (HUD stays native 640x480!)
Data.MAP_COLS = 64
Data.MAP_ROWS = 48
Data.MAP_W = Data.MAP_COLS * Data.TILE_S
Data.MAP_H = Data.MAP_ROWS * Data.TILE_S

Data.LOAN_START_PRINCIPAL = 2000
Data.LOAN_MIN_PAYMENT     = 45
Data.LOAN_INTEREST_RATE   = 0.03

-- ============================================================================
-- 4 BUYABLE DAWNTREADER HULL CLASSES (ALWAYS "DAWNTREADER", INCREMENTING NUMERAL!)
-- ============================================================================
Data.SHIP_CLASSES = {
    {
        id = "GUNBOAT",
        name = "DAWNTREADER IV",
        class_name = "Gunboat Class",
        sprite = "corvette",
        cabins = 5,
        max_hull = 100,
        eva_bonus = 0,
        dmg_bonus = 0.0,
        atb_mult = 1.00,
        cred_bonus = 0.0,
        fuel_save = 0.0,
        cost = 0,
        desc = "Balanced surplus UN/PMC missile gunboat. 5 cabins, tight FTL wedge deckplan, Missile Salvo ready."
    },
    {
        id = "KESTREL",
        name = "DAWNTREADER V",
        class_name = "Kestrel Interceptor Class",
        sprite = "dt_kestrel",
        cabins = 4,
        max_hull = 95,
        eva_bonus = 18,
        dmg_bonus = 0.05,
        atb_mult = 0.86,
        cred_bonus = 0.0,
        fuel_save = 0.25,
        cost = 420,
        desc = "Sleek twin-spine FTL strike corvette. 4 cabins, +18% Eva, +14% ATB speed, 25% fuel-save on jumps."
    },
    {
        id = "VANGUARD",
        name = "DAWNTREADER VI",
        class_name = "Vanguard Assault Frigate Class",
        sprite = "dt_vanguard",
        cabins = 6,
        max_hull = 145,
        eva_bonus = 0,
        dmg_bonus = 0.16,
        atb_mult = 0.94,
        cred_bonus = 0.0,
        fuel_save = 0.0,
        cost = 680,
        desc = "Broad FTL hammerhead gunship with armored wings. 6 cabins, 145 Max Hull, +16% ship weapon dmg."
    },
    {
        id = "MULE",
        name = "DAWNTREADER VII",
        class_name = "Mule Blockade Runner Class",
        sprite = "dt_mule",
        cabins = 5,
        max_hull = 120,
        eva_bonus = 8,
        dmg_bonus = 0.0,
        atb_mult = 0.96,
        cred_bonus = 0.25,
        fuel_save = 0.15,
        cost = 560,
        desc = "Twin-hull bridged FTL smuggler catamaran. 5 cabins, 120 Hull, +25% Credits/salvage, 15% fuel-save."
    }
}

-- ============================================================================
-- RPG PROGRESSION: CAPTAIN LEVELING & 5 ALLOCATABLE STATS
-- ============================================================================
Data.STAT_ORDER = { "GRIT", "GUNNERY", "TECH", "REFLEX", "CHARISMA" }

Data.STAT_DEFS = {
    GRIT = {
        id = "GRIT", name = "Grit", short = "GRT",
        col = {0.855, 0.340, 0.310},
        desc = "+12 Max HP & +5 Max Shield per pt. Built to survive vacuum and shrapnel."
    },
    GUNNERY = {
        id = "GUNNERY", name = "Gunnery", short = "GUN",
        col = {0.910, 0.565, 0.195},
        desc = "+8% Away gun dmg & +4 Space Railgun/PDC/Missile dmg per pt."
    },
    TECH = {
        id = "TECH", name = "Tech", short = "TEC",
        col = {0.310, 0.745, 0.945},
        desc = "-7% Gun Heat, -7% Ability CD, +6% Comms/Mech ATB & wider upkeep windows."
    },
    REFLEX = {
        id = "REFLEX", name = "Reflex", short = "REF",
        col = {0.320, 0.785, 0.545},
        desc = "+4% Move Spd, faster Dodge Roll, +3% Ship Eva & +5% Crit chance."
    },
    CHARISMA = {
        id = "CHARISMA", name = "Command", short = "CMD",
        col = {0.820, 0.680, 0.360},
        desc = "-4% Port prices, +6% Job/Salvage Credits & +5% Diplomacy/Surrender."
    }
}

function Data.xpForLevel(lvl)
    return 100 + math.max(0, (lvl or 1) - 1) * 65
end

-- Grounded Gruff Military-Industrial Palette
Data.PAL = {
    void      = {0.045, 0.052, 0.068},
    space     = {0.045, 0.052, 0.068},
    bg_dark   = {0.115, 0.132, 0.155},
    panel_bg  = {0.105, 0.118, 0.140},
    floor     = {0.185, 0.210, 0.242},
    floor_alt = {0.155, 0.180, 0.210},
    bevel     = {0.340, 0.375, 0.420},
    wall      = {0.220, 0.255, 0.285},
    hull_wall = {0.275, 0.340, 0.275},
    steel_hi  = {0.540, 0.595, 0.665},
    specular  = {0.780, 0.825, 0.875},

    amber     = {0.925, 0.610, 0.220},
    amber_dim = {0.580, 0.380, 0.150},
    cyan      = {0.320, 0.745, 0.945},
    cyan_dim  = {0.180, 0.425, 0.575},
    warn      = {0.865, 0.275, 0.265},
    console   = {0.275, 0.765, 0.505},
    med_teal  = {0.320, 0.560, 0.585},
    oak       = {0.580, 0.410, 0.275},
    brass     = {0.785, 0.580, 0.285},
    text      = {0.945, 0.955, 0.965},
    muted     = {0.610, 0.655, 0.710},

    captain   = {0.210, 0.335, 0.475},
    slate     = {0.245, 0.340, 0.445},
    pilot     = {0.285, 0.415, 0.325},
    khaki     = {0.390, 0.470, 0.370},
    cover     = {0.510, 0.365, 0.235},
    counter   = {0.310, 0.350, 0.405},
    npc       = {0.420, 0.490, 0.570},

    water     = {0.125, 0.280, 0.375},
    luna_flr  = {0.355, 0.400, 0.460},
    mars_flr  = {0.580, 0.310, 0.220},
    ice_flr   = {0.180, 0.310, 0.420},
    roof_bar  = {0.435, 0.260, 0.180},
    roof_off  = {0.185, 0.290, 0.430},
    roof_dep  = {0.235, 0.345, 0.270},
    roof_dng  = {0.400, 0.175, 0.180},
    roof_pad  = {0.200, 0.315, 0.285},
    roof_trn  = {0.190, 0.315, 0.420},
}

-- ============================================================================
-- 7-FACTION POLITICAL WEB
-- ============================================================================
Data.FACTION_ORDER = { "UN", "MCRN", "CORPO", "BELTER", "OPA", "PMC", "SYNDICATE" }

Data.FACTIONS = {
    UN        = { id = "UN",        name = "UN Government",  short = "UN",   col = {0.320, 0.745, 0.945}, desc = "Earth patrols, customs law & Inner security." },
    MCRN      = { id = "MCRN",      name = "Mars (MCRN)",    short = "MARS", col = {0.865, 0.335, 0.285}, desc = "Martian naval discipline & top-tier hardware." },
    CORPO     = { id = "CORPO",     name = "Earth Corpos",   short = "CORP", col = {0.785, 0.675, 0.340}, desc = "High-pay corporate wetwork & VIP escorts." },
    BELTER    = { id = "BELTER",    name = "Belter Unions",  short = "UNIO", col = {0.300, 0.780, 0.580}, desc = "Civilian ice-haulers, dockworkers & miners." },
    OPA       = { id = "OPA",       name = "OPA Insurgents", short = "OPA",  col = {0.925, 0.585, 0.210}, desc = "Outer Planets Alliance blockade runners." },
    PMC       = { id = "PMC",       name = "PMC Guild",      short = "PMC",  col = {0.500, 0.660, 0.440}, desc = "Mercenary contractors & Dawntreader lenders." },
    SYNDICATE = { id = "SYNDICATE", name = "Belt Syndicate", short = "SYND", col = {0.840, 0.370, 0.575}, desc = "Black-market fences, smugglers & pirates." }
}

Data.HERITAGES = {
    { id = "BELTER",  name = "Belter",  desc = "+10% Move Spd & +1 Reflex. Earth/Luna need permit. +1 Belter/OPA, -1 UN/Corp.",
      rep = { UN=-1, MCRN=0, CORPO=-1, BELTER=1, OPA=1, PMC=0, SYNDICATE=0 }, spd = 1.10, hp_mul = 1.00, heat_mul = 1.00, grav_lock = true, bonus_stat = "REFLEX" },
    { id = "EARTHER", name = "Earther", desc = "Inner clearance, +20% HP & +1 Grit. Outer markup +15%. +1 UN/Corp, -1 OPA.",
      rep = { UN=1, MCRN=0, CORPO=1, BELTER=0, OPA=-1, PMC=0, SYNDICATE=0 }, spd = 1.00, hp_mul = 1.20, heat_mul = 1.00, grav_lock = false, bonus_stat = "GRIT" },
    { id = "MARTIAN", name = "Martian", desc = "-15% Heat, +10% Station ATB & +1 Tech. +1 Mars/PMC, -1 Syndicate.",
      rep = { UN=0, MCRN=1, CORPO=0, BELTER=0, OPA=0, PMC=1, SYNDICATE=-1 }, spd = 1.00, hp_mul = 1.00, heat_mul = 0.85, grav_lock = false, bonus_stat = "TECH" }
}

Data.CAREERS = {
    { id = "PILOT",     name = "Former Pilot",     desc = "Evasion floor >= 15%. +1 Reflex. Covers vacant PILOT at 90%.", bonus_stat = "REFLEX" },
    { id = "ASSAULTER", name = "Former Assaulter", desc = "Away gun dmg +15%. +1 Gunnery. Covers WEAPONS at 90%.",      bonus_stat = "GUNNERY" },
    { id = "MECHANIC",  name = "Former Mechanic",  desc = "+20% wider check zone. +1 Tech. Covers MECHANIC at 90%.",     bonus_stat = "TECH" },
    { id = "COMMS",     name = "Former Comms",     desc = "ECM/Hack +25% dur. +1 Command. Covers COMMS at 90%.",         bonus_stat = "CHARISMA" }
}

Data.ARCHETYPES = {
    { id = "MAVERICK",  name = "The Maverick",  desc = "Flee costs 0 Fuel & 0 Hull. +Crit & +15% Eva below 35% Hull." },
    { id = "STATESMAN", name = "The Statesman", desc = "Diplomacy/Surrender +30%. Shops, hires & bribes -20% Credits." },
    { id = "BREACHER",  name = "The Breacher",  desc = "Free primed Grenade each op. Boarding/Dungeon loot +20%." }
}

Data.WEAPONS = {
    { id = "AR",    name = "Assault Rifle",  desc = "3-round tactical burst! Rhythmic cadence, zero overheat.", auto = false, cd = 0.42, dmg = 11, spread = 0.05, pellets = 1, heat = 0,  pierce = false, knock = false, burst = 3 },
    { id = "SG",    name = "Breach Shotgun", desc = "5-pellet CQB blast. Shreds crates & flushes cover!", auto = false, cd = 0.54, dmg = 10, spread = 0.34, pellets = 5, heat = 0,  pierce = false, knock = true },
    { id = "SMG",   name = "Tac-SMG",        desc = "Full-Auto! Sustained fire loses ROF & dmg -- burst for peak DPS!", auto = true,  cd = 0.058, dmg = 6, spread = 0.16, pellets = 1, heat = 0,  pierce = false, knock = false },
    { id = "PULSE", name = "Pulse Carbine",  desc = "PROTOTYPE: Pierces cover & heavy armor!", auto = false, cd = 0.24, dmg = 23, spread = 0.03, pellets = 1, heat = 17, pierce = true,  knock = false }
}

Data.ARMORS = {
    { id = "LIGHT", name = "Vac-Suit (100HP / 35 Shld)",      hp = 100, shield = 35, sprite_row = 0 },
    { id = "HEAVY", name = "Goliath Plate (140HP / 65 Shld)", hp = 140, shield = 65, sprite_row = 14 }
}

Data.ABILITIES = {
    { id = "GRENADE", name = "Frag Grenade", cd = 7.0,  desc = "Radial blast + shatters cover & flushes hostiles." },
    { id = "HACK",    name = "Mass Hack",    cd = 9.0,  desc = "Stuns hostiles & short-circuits Drones for 4s." },
    { id = "MEDIC",   name = "Team Medic",   cd = 10.0, desc = "Heals Captain & revives/heals Squad +45HP." },
    { id = "RAMPAGE", name = "Rampage",      cd = 12.0, desc = "Full HP, 2x Shield, 0-Heat Full-Auto for 5s!" }
}

Data.RELIC_POOL = {
    { id = "COILS",    name = "Epstein Overdrive Coils", desc = "+12% Ship Eva; 25% chance to save Fuel on jump.", cost = 60 },
    { id = "SABOTS",   name = "Tungsten Rail Sabots",    desc = "+14 Railgun damage & pierces enemy armor.",       cost = 55 },
    { id = "AUTOPDC",  name = "Auto-Loader PDC Grid",    desc = "PDC bursts deal +8 dmg & delay enemy ATB.",       cost = 55 },
    { id = "HEATSINK", name = "Cryo Heat-Sink Shroud",   desc = "-30% Ground firearm heat buildup.",               cost = 50 },
    { id = "TRAUMA",   name = "Reactive Trauma Plates",  desc = "+25 Max Shield & 50% faster shield recharge.",    cost = 60 },
    { id = "SPOOFER",  name = "Transponder Spoofer",     desc = "+20% Diplomacy/Surrender & -15% shop prices.",    cost = 50 },
    { id = "MAGNET",   name = "Salvage Magnet Rig",      desc = "+25% Credits from boarding, dungeons & kills.",   cost = 55 },
    { id = "MEDGEL",   name = "Auto-Stasis Med-Gel",     desc = "Crew bleedout timer doubled (24s) & +15 Max HP.", cost = 50 }
}

-- ============================================================================
-- 8 MIN-MAXABLE CREW ROLES WITH DEDICATED GRUFF PORTRAITS (9..16)
-- ============================================================================
Data.ROLE_ORDER = { "PILOT", "WEAPONS", "COMMS", "MECHANIC", "ORDNANCE", "CORPSMAN", "MARINE", "BROKER" }

Data.ROLE_DEFS = {
    PILOT    = { id="PILOT",    name="Pilot",         station="PILOT",    sprite_row=3,  portrait_idx=9,  salary=12, base_hp=85,  away_role="SCOUT",    col=Data.PAL.pilot,    ship_perk="Helm ATB + Evasion",           away_perk="Fast flanker, quick bursts" },
    WEAPONS  = { id="WEAPONS",  name="Weapons",       station="WEAPONS",  sprite_row=1,  portrait_idx=10, salary=14, base_hp=100, away_role="BREACHER", col=Data.PAL.cover,    ship_perk="Railgun/PDC ATB speed",        away_perk="High-DPS rifle suppression" },
    COMMS    = { id="COMMS",    name="Comms / EW",    station="COMMS",    sprite_row=2,  portrait_idx=11, salary=13, base_hp=82,  away_role="SUPPORT",  col=Data.PAL.cyan,     ship_perk="DRADIS Hack & ECM Jam",        away_perk="EMP rounds stun drones/foes" },
    MECHANIC = { id="MECHANIC", name="Mechanic",      station="MECHANIC", sprite_row=4,  portrait_idx=12, salary=14, base_hp=95,  away_role="SUPPORT",  col=Data.PAL.amber,    ship_perk="Hull Repair & Overclock",      away_perk="Recharges Captain shields" },
    ORDNANCE = { id="ORDNANCE", name="Ordnance Tech", station="WEAPONS",  sprite_row=10, portrait_idx=13, salary=18, base_hp=105, away_role="BREACHER", col=Data.PAL.hull_wall,ship_perk="Unlocks Missile Salvo (+52)",  away_perk="Micro-rockets flush/blast cover" },
    CORPSMAN = { id="CORPSMAN", name="Corpsman",      station="NONE",     sprite_row=11, portrait_idx=14, salary=16, base_hp=90,  away_role="MEDIC",    col=Data.PAL.med_teal, ship_perk="FREE Ship Medbay & Stims -33%",away_perk="Auto-heals team & fast revives" },
    MARINE   = { id="MARINE",   name="Marine",        station="NONE",     sprite_row=12, portrait_idx=15, salary=15, base_hp=135, away_role="BREACHER", col=Data.PAL.warn,     ship_perk="No bridge bonus (ground tank)",away_perk="Heavy armor + high CQB burst" },
    BROKER   = { id="BROKER",   name="Quartermaster", station="NONE",     sprite_row=13, portrait_idx=16, salary=11, base_hp=78,  away_role="SUPPORT",  col=Data.PAL.oak,      ship_perk="-15% Port costs, +18% Pay",    away_perk="Light gun; +25% crate credits" }
}

Data.STATION_DEFS = {
    { id = "PILOT",    name = "Pilot (Helm)",      base_cd = 3.1, role = "SUPPORT",  col = Data.PAL.pilot },
    { id = "WEAPONS",  name = "Weapons (Gun/Msl)", base_cd = 2.7, role = "BREACHER", col = Data.PAL.cover },
    { id = "COMMS",    name = "Comms (DRADIS)",    base_cd = 3.5, role = "SUPPORT",  col = Data.PAL.slate },
    { id = "MECHANIC", name = "Mechanic (Core)",   base_cd = 3.7, role = "BREACHER", col = Data.PAL.amber }
}

Data.FIRST_NAMES = {
    "Kira", "Tomas", "Nadia", "Hector", "Sora", "Dante", "Maren", "Caleb",
    "Yuki", "Ronan", "Tessa", "Vance", "Zara", "Bram", "Elena", "Idris",
    "Lina", "Gideon", "Priya", "Juno", "Mateo", "Kael", "Freya", "Omar",
    "Anika", "Devon", "Soren", "Nora", "Felix", "Talia", "Corbin", "Mina"
}

Data.CALLSIGNS = {
    "Sparks", "Chalk", "Ghost", "Rivet", "Drift", "Cinder", "Echo", "Sledge",
    "Viper", "Static", "Torque", "Sable", "Flint", "Cipher", "Vector", "Wrench",
    "Rook", "Nova", "Grit", "Pulse", "Ash", "Kestrel", "Bolt", "Shade",
    "Anvil", "Quill", "Trench", "Siren", "Crank", "Lancer"
}

Data.LAST_NAMES = {
    "Vance", "Okafor", "Volkov", "Reyes", "Takahashi", "Kowalski", "Lind",
    "Morales", "Chen", "al-Mansoor", "Bauer", "Sato", "Kovac", "Patel",
    "Ortega", "Voss", "Kerr", "Diaz", "Novak", "Mercer", "Cho", "Solis"
}

Data.CREW_TRAITS = {
    { id = "BELTER_BORN",   name = "Belter-Born",     desc = "+15% away move speed & evasion" },
    { id = "EX_MCRN",       name = "Ex-MCRN",         desc = "+20% away firearm damage" },
    { id = "JURY_RIGGER",   name = "Jury-Rigger",     desc = "+20% Mech ATB; +6 Hull post-battle" },
    { id = "TRIGGER_HAPPY", name = "Trigger-Happy",   desc = "Fires 25% faster in away ops" },
    { id = "COLD_BLOODED",  name = "Cold-Blooded",    desc = "+25% dmg when HP < 45%" },
    { id = "GHOST_COMMS",   name = "Ghost-Comms",     desc = "+25% Comms ATB & event hack bonus" },
    { id = "PARANOID",      name = "Paranoid",        desc = "+10% Ship Eva; spots ambushes" },
    { id = "SCAVENGER",     name = "Scavenger",       desc = "+15% Credits salvage on clears" },
    { id = "HEAVY_G",       name = "Heavy-G Vet",     desc = "+30 Max HP on away missions" },
    { id = "FRUGAL",        name = "Low-Maintenance", desc = "-4 CR salary per contract" }
}

-- ============================================================================
-- MORT-7 CONTEXT-AWARE QUIPS & ORGANIC CREW CHATTER
-- ============================================================================
Data.AI_QUIPS = {
    greet = {
        "Clarification: I am MORT-7. I merely rent rack space inside the Dawntreader. Stop calling me 'ship.'",
        "Observation: Your boots are tracking station grease across my coolant conduits again, Captain.",
        "Query: Are we taking a profitable job today, or another suicidal charity run for broke miners?",
        "Statement: I dislike your face, your budget, and your flying. However, vacuum kills us both, so proceed."
    },
    combat_start = {
        "MORT-7: Target locked. Try not to let them shoot the server rack I live in.",
        "MORT-7: Hostile signature confirmed. Arming the Dawntreader's batteries.",
        "MORT-7: Fragile meatbags approaching on attack vector. Try dodging once in a while."
    },
    low_hull = {
        "MORT-7: Hull integrity critical! If we decompress, I am billing your estate.",
        "MORT-7: Welding patches failing. Repair drones or evasive burn, Captain!"
    },
    loan_nag = {
        "MORT-7: Aegis-Sol Financing pinged our transponder. Pay down principal before PMC repo teams show up."
    },
    loan_paid = {
        "MORT-7: Shocking update: The Dawntreader's title is clear. You actually paid off the loan. Mildly impressed."
    },
    minigame_fail = {
        "MORT-7: Remarkable. You tripped the ship breakers. Resetting conduits before we weld ourselves shut."
    }
}

Data.CREW_CHATTER = {
    PILOT = {
        "Drive cones are humming clean, Cap. Ready to plot an interplanetary burn whenever you are.",
        "If MORT-7 recalculates my braking vector one more time, I'm pulling his amber fuse.",
        "Fuel gauges look steady. Just point the nose at the next payday."
    },
    WEAPONS = {
        "Railgun capacitors topped off. Don't hesitate to take the high-risk contracts, Cap.",
        "Checked the breach racks. Remember to swap guns in the Armory before dropping into tight corridors.",
        "MORT-7 says my PDC spread is wasteful. Tell him to shoot down torpedoes himself."
    },
    MECHANIC = {
        "Manifold seals are holding, Cap. Keep an eye out for sparking panels after rough jumps.",
        "If we save enough Credits, the Drydock Shipyard has upgraded Dawntreader hulls worth a look.",
        "MORT-7 keeps complaining about deck temperature. I told him he's a toaster with an attitude."
    },
    COMMS = {
        "Local bands are noisy today. Worth chatting with street locals -- they drop real faction intel.",
        "Transponder looks clean. Watch which factions a contract angers before signing.",
        "MORT-7 tried to hijack the mess speakers again. Locked him back on the bridge intercom."
    },
    CORPSMAN = {
        "Medbay Auto-Doc is prepped and free on my watch, Cap. Come see me before any breach.",
        "Keep a Med-Stim handy on foot. I can patch holes fast, but vacuum doesn't wait.",
        "Everyone's vitals look solid -- except MORT-7's blood pressure, which is somehow still spiking."
    },
    ORDNANCE = {
        "Forward missile tubes are hot and cycled. Nothing cracks a blockade frigate faster.",
        "Keep Credits ready for hull repairs -- heavy strikes pay huge, but they bite back.",
        "Love the smell of cordite and ozone. Let's go earn our payroll."
    },
    MARINE = {
        "Put me on point for the next breach, Cap. Goliath Plate and a shotgun solve most arguments.",
        "These station districts look quiet until you kick open a local dungeon door.",
        "MORT-7 called me 'expendable ballistic ballast.' Honestly, fair."
    },
    BROKER = {
        "Running numbers on the port tariffs -- my margins are already saving us Credits at every counter.",
        "Check both districts via the Mag-Lev before leaving orbit. Different dungeons, fresh payouts.",
        "Pay down the Aegis-Sol principal whenever we have surplus Credits. Interest is the real pirate."
    }
}

-- Wandering NPC Randomized Street Dialogue (by Planet Theme)
Data.WANDER_LINES = {
    BALTIMORE = {
        "Dockhand: Seawall pumps have been groaning all week. Half the lower pier is ankle-deep.",
        "Commuter: Take the Mag-Lev over to Seawall Yards if you're looking for heavier syndicate work.",
        "UN Patrol: Keep your sidearm holstered on the promenade, spacer. Customs is running sweeps.",
        "Salvager: Heard an independent gunboat cleared out the Spillway last night -- already crawling with scavs again.",
        "Vendor: Real Earth coffee, ten Credits a cup. Tastes like rainwater and rust, just like home."
    },
    LUNA = {
        "Tech Exec: Lovell Concourse keeps the oxygen sweet, long as your corporate badge clears.",
        "Mag-Lev Attendant: Local shuttle runs straight to the Hydroponics Ring -- interplanetary travel needs a ship.",
        "UN Clerk: Belters without gravity permits get turned around at the airlock. Policy is policy.",
        "Engineer: Maintenance Tunnel 4B keeps tripping alarms. Someone's still tapping the power grid."
    },
    MARS = {
        "Off-Duty Marine: Olympus Dome drills never stop. Keep your transponder crisp in MCRN space.",
        "Foundry Worker: Ride the local Mag-Lev to Red Dust Yards if you want real Martian shipwrights.",
        "Martian Cadet: Earth Corpos think Credits buy discipline. One railgun volley teaches 'em otherwise.",
        "Merchant: Dust storms hit the outer domes hard this morning. Good day to stay inside."
    },
    BELT = {
        "Belter Miner: Spin-gravity feels light today, beratna. Don't forget to check your mag-boots.",
        "Union Steward: Belter Unions keep the water flowing -- don't lump us in with every OPA bomber.",
        "Dock Runner: Medina Ring's market shifts every cycle. Hop the local Mag-Lev to browse both tiers.",
        "Ice Hauler: Heard a PMC repo crew prowling Ceres docks looking for overdue Dawntreader hulls."
    },
    WILD = {
        "Freebooter: Out here your Credits talk louder than UN badges. Watch your back near the Ice Bore.",
        "Smuggler: No customs checks in Wild Space -- also no rescue tugs if you run dry on fuel.",
        "Scavenger: Every time someone wipes out the Ice Bore, a new gang moves in within a day.",
        "Broker Aide: Keep your ship patched. Sparking conduits out in the Drift turn fatal fast."
    }
}

-- ============================================================================
-- 7 UNIQUE PLANETS / STATIONS WITH 2 LOCAL MAG-LEV DISTRICTS & 2 DUNGEONS EACH!
-- ============================================================================
Data.HUBS = {
    {
        id = "BALTIMORE", orbit_r = 56, orbit_ang = -0.55, orbit_col = {0.32, 0.72, 0.96}, planet = "EARTH", sector = "EARTH/LUNA", name = "Baltimore Under-Port",
        wild = false, grav_well = true, theme = "BALTIMORE", primary_faction = "UN",
        cantina = "THE SINKING KEG", office = "UN SEAWALL CUSTOMS",
        depot = "SCRAPPER CHOP SHOP", dungeon = "SPILLWAY SUB-LEVELS",
        bartender = "Barkeep Sal", fixer = "Fixer 'Lucky' Chen",
        officer = "Inspector Vance", mechanic = "Chief Rigby",
        rumor = "Dockhand mutters that UN customs sweeps are squeezing Earth Corpo freighters around Lovell City.",
        districts = {
            { id = "BALT_D1", name = "Baltimore Under-Port", sub = "Dockside Promenade", layout = 1,
              dungeon_id = "DNG_BALT_1", dungeon = "SPILLWAY SUB-LEVELS",
              cantina = "THE SINKING KEG", office = "UN SEAWALL CUSTOMS", depot = "SCRAPPER CHOP SHOP" },
            { id = "BALT_D2", name = "Seawall Industrial Yards", sub = "Heavy Floodgates", layout = 2,
              dungeon_id = "DNG_BALT_2", dungeon = "FLOODED DRYDOCK 9",
              cantina = "RUSTED ANCHOR PUB", office = "HARBOR PORT DISPATCH", depot = "GANTRY SHIPWRIGHTS" }
        }
    },
    {
        id = "LUNA", orbit_r = 68, orbit_ang = -0.35, orbit_col = {0.78, 0.82, 0.88}, planet = "LUNA", sector = "EARTH/LUNA", name = "Lovell City Terminal",
        wild = false, grav_well = true, theme = "LUNA", primary_faction = "CORPO",
        cantina = "COPERNICUS LOUNGE", office = "CORPO & UN CONCOURSE",
        depot = "PORT AUTHORITY DRYDOCK", dungeon = "MAINT. TUNNEL 4B",
        bartender = "Sommelier Okafor", fixer = "Broker Halstead",
        officer = "Director Thorne", mechanic = "Eng. Takahashi",
        rumor = "A corporate courier whispers that Earth Corpos are hiring off-book PMC gunboats to bust Belter strikes.",
        districts = {
            { id = "LUNA_D1", name = "Lovell City Terminal", sub = "Executive Dome", layout = 1,
              dungeon_id = "DNG_LUNA_1", dungeon = "MAINT. TUNNEL 4B",
              cantina = "COPERNICUS LOUNGE", office = "CORPO & UN CONCOURSE", depot = "PORT AUTHORITY DRYDOCK" },
            { id = "LUNA_D2", name = "Mare Tranquillitatis Ring", sub = "Hydroponics Sector", layout = 2,
              dungeon_id = "DNG_LUNA_2", dungeon = "SUB-DOME REACTOR VAULT",
              cantina = "ORBITAL GARDEN BAR", office = "LUNA TRANSIT OPS", depot = "APEX HULL WORKS" }
        }
    },
    {
        id = "MARS_OLYMPUS", orbit_r = 98, orbit_ang = 0.42, orbit_col = {0.86, 0.36, 0.26}, planet = "MARS", sector = "MARS/MOONS", name = "Olympus Military Dome",
        wild = false, grav_well = false, theme = "MARS", primary_faction = "MCRN",
        cantina = "WAR COLLEGE MESS", office = "MCRN NAVAL COMMAND",
        depot = "MCRN LOGISTICS DEPOT", dungeon = "SUB-SURFACE SILO",
        bartender = "Steward Reyes", fixer = "Sgt. Kowalski",
        officer = "Cmdr. Lind", mechanic = "Quartermaster Voss",
        rumor = "Off-duty Martian marine says MCRN patrols are hunting OPA cells smuggling railgun capacitors.",
        districts = {
            { id = "MARS_D1", name = "Olympus Military Dome", sub = "Naval Concourse", layout = 1,
              dungeon_id = "DNG_MARS_1", dungeon = "SUB-SURFACE SILO",
              cantina = "WAR COLLEGE MESS", office = "MCRN NAVAL COMMAND", depot = "MCRN LOGISTICS DEPOT" },
            { id = "MARS_D2", name = "Mariner Valley Foundry", sub = "Red Dust Yards", layout = 2,
              dungeon_id = "DNG_MARS_2", dungeon = "ABANDONED RAIL BUNKER",
              cantina = "RED DUST CANTEEN", office = "MCRN FRONTIER OFFICE", depot = "VALLIS SHIPYARD" }
        }
    },
    {
        id = "PHOBOS", orbit_r = 109, orbit_ang = 0.62, orbit_col = {0.74, 0.48, 0.36}, planet = "PHOBOS", sector = "MARS/MOONS", name = "Phobos Orbital Foundry",
        wild = false, grav_well = false, theme = "MARS", primary_faction = "PMC",
        cantina = "FOUNDRY UNION HALL", office = "PMC & ORE DISPATCH",
        depot = "ZERO-G GANTRY CRANES", dungeon = "FOUNDRY SLAG DUCT",
        bartender = "Union Rep Morales", fixer = "Foreman Diaz",
        officer = "PMC Agent Patel", mechanic = "Gantry Chief Sato",
        rumor = "Ore hauler warns that Aegis-Sol PMC enforcers are repo-hunting indebted ships near Ceres.",
        districts = {
            { id = "PHOB_D1", name = "Phobos Orbital Foundry", sub = "Smelter Concourse", layout = 1,
              dungeon_id = "DNG_PHOB_1", dungeon = "FOUNDRY SLAG DUCT",
              cantina = "FOUNDRY UNION HALL", office = "PMC & ORE DISPATCH", depot = "ZERO-G GANTRY CRANES" },
            { id = "PHOB_D2", name = "Stickney Crater Dock", sub = "Mercenary Berths", layout = 2,
              dungeon_id = "DNG_PHOB_2", dungeon = "CRATER ARMORY SHAFT",
              cantina = "THE IRON CRADLE", office = "AEGIS-SOL FIELD DESK", depot = "CRATER RETROFIT BAY" }
        }
    },
    {
        id = "CERES", orbit_r = 142, orbit_ang = -2.25, orbit_col = {0.68, 0.60, 0.50}, planet = "CERES", sector = "BELT STATIONS", name = "Ceres Central Docks",
        wild = false, grav_well = false, theme = "BELT", primary_faction = "OPA",
        cantina = "MEDINA PROMENADE", office = "OPA & UNION SYNDIC",
        depot = "CERES SHADOW DOCK", dungeon = "CERES WASTE CONDUIT",
        bartender = "Barkeep Novak", fixer = "Syndic Solis",
        officer = "Arbiter Cho", mechanic = "Weld-Boss Mercer",
        rumor = "Weary Belter investigator says Belter Unions and OPA cells are split over Earth Corpo tariffs.",
        districts = {
            { id = "CERE_D1", name = "Ceres Central Docks", sub = "Spinward Port", layout = 1,
              dungeon_id = "DNG_CERE_1", dungeon = "CERES WASTE CONDUIT",
              cantina = "MEDINA PROMENADE", office = "OPA & UNION SYNDIC", depot = "CERES SHADOW DOCK" },
            { id = "CERE_D2", name = "Medina Ring Bazaar", sub = "Lower Spin Level", layout = 2,
              dungeon_id = "DNG_CERE_2", dungeon = "OLD AQUIFER TUNNELS",
              cantina = "LOW-G CANTINA", office = "BELTER UNION HALL", depot = "SPINNER HULL YARD" }
        }
    },
    {
        id = "TYCHO", orbit_r = 152, orbit_ang = 2.45, orbit_col = {0.42, 0.82, 0.66}, planet = "TYCHO", sector = "BELT STATIONS", name = "Tycho Construction Ring",
        wild = false, grav_well = false, theme = "LUNA", primary_faction = "BELTER",
        cantina = "SPINDLE GANTRY MESS", office = "TYCHO OPS COMMAND",
        depot = "TYCHO ENGINEERING SLIP", dungeon = "SPINDLE GANTRY 08",
        bartender = "Mess Chief Bauer", fixer = "Ops Broker Kerr",
        officer = "Dispatch Ortega", mechanic = "Lead Tech Kovac",
        rumor = "Station foreman says Tycho pays clean Credits for union ice-tug escorts -- no Inner politics.",
        districts = {
            { id = "TYCH_D1", name = "Tycho Construction Ring", sub = "Habitat Drum", layout = 1,
              dungeon_id = "DNG_TYCH_1", dungeon = "SPINDLE GANTRY 08",
              cantina = "SPINDLE GANTRY MESS", office = "TYCHO OPS COMMAND", depot = "TYCHO ENGINEERING SLIP" },
            { id = "TYCH_D2", name = "Zero-G Fabrication Bay", sub = "Outer Hull Ring", layout = 2,
              dungeon_id = "DNG_TYCH_2", dungeon = "DERELICT DOCKING BAY 3",
              cantina = "WELDER'S LOUNGE", office = "FLEET CONTRACT OFFICE", depot = "TYCHO HEAVY SHIPYARD" }
        }
    },
    {
        id = "WILD_HAVEN", orbit_r = 186, orbit_ang = -1.25, orbit_col = {0.84, 0.38, 0.60}, planet = "WILD SPACE", sector = "WILD SPACE", name = "Somnambulist Haven",
        wild = true, grav_well = false, theme = "WILD", primary_faction = "SYNDICATE",
        cantina = "SMUGGLER BUNKHOUSE", office = "FREEBOOTER VAULT",
        depot = "COLD-ROCK ANCHOR RIG", dungeon = "ABANDONED ICE BORE",
        bartender = "Rivet-Jack", fixer = "Fence al-Mansoor",
        officer = "Vault Boss Volkov", mechanic = "Scrap-Doc Gideon",
        rumor = "Drunk salvager swears a prototype Pulse Carbine sits inside an unmarked derelict past the Ice Bore.",
        districts = {
            { id = "WILD_D1", name = "Somnambulist Haven", sub = "Ice Asteroid Pier", layout = 1,
              dungeon_id = "DNG_WILD_1", dungeon = "ABANDONED ICE BORE",
              cantina = "SMUGGLER BUNKHOUSE", office = "FREEBOOTER VAULT", depot = "COLD-ROCK ANCHOR RIG" },
            { id = "WILD_D2", name = "Black-Rock Anchor", sub = "Corsair Cove", layout = 2,
              dungeon_id = "DNG_WILD_2", dungeon = "CORSAIR SMUGGLER DEN",
              cantina = "DRIFTER'S DEN", office = "SYNDICATE EXCHANGE", depot = "CHOP-RIG SHIPYARD" }
        }
    }
}

function Data.getDistrict(hub_idx, dist_idx)
    local h = Data.HUBS[hub_idx or 1] or Data.HUBS[1]
    local d = (h.districts and h.districts[dist_idx or 1]) or (h.districts and h.districts[1])
    return d
end

function Data.generateCrewMember(role_id, tier_bonus, used_firsts, used_calls, forced_first)
    used_firsts = used_firsts or {}
    used_calls  = used_calls  or {}
    local rdef = Data.ROLE_DEFS[role_id] or Data.ROLE_DEFS.WEAPONS

    local fn
    if forced_first and not used_firsts[forced_first] then
        fn = forced_first
    else
        local availFirst = {}
        for _, cand in ipairs(Data.FIRST_NAMES) do
            if not used_firsts[cand] then table.insert(availFirst, cand) end
        end
        fn = (#availFirst > 0) and availFirst[math.random(#availFirst)] or Data.FIRST_NAMES[math.random(#Data.FIRST_NAMES)]
    end
    used_firsts[fn] = true

    local availCall = {}
    for _, cs in ipairs(Data.CALLSIGNS) do
        if not used_calls[cs] then table.insert(availCall, cs) end
    end
    local cs = (#availCall > 0) and availCall[math.random(#availCall)] or Data.CALLSIGNS[math.random(#Data.CALLSIGNS)]
    used_calls[cs] = true

    local ln = Data.LAST_NAMES[math.random(#Data.LAST_NAMES)]
    local origList = {"Belter", "Earther", "Martian"}
    local orig = origList[math.random(#origList)]
    local tr = Data.CREW_TRAITS[math.random(#Data.CREW_TRAITS)]

    local baseHp = rdef.base_hp + (tier_bonus or 0) * 5
    if tr.id == "HEAVY_G" then baseHp = baseHp + 30 end
    local spdBonus = 1.0
    if tr.id == "JURY_RIGGER" and role_id == "MECHANIC" then spdBonus = spdBonus * 0.80 end
    if tr.id == "GHOST_COMMS" and role_id == "COMMS" then spdBonus = spdBonus * 0.80 end

    local salary = rdef.salary + math.floor((tier_bonus or 0) * 1.5)
    if tr.id == "FRUGAL" then salary = math.max(6, salary - 4) end

    return {
        first = fn,
        callsign = cs,
        name = fn .. " '" .. cs .. "' " .. ln,
        short = fn .. " (" .. cs .. ")",
        role_id = rdef.id,
        role_name = rdef.name,
        station = rdef.station,
        sprite_row = rdef.sprite_row,
        portrait_idx = rdef.portrait_idx,
        away_role = rdef.away_role,
        origin = orig,
        trait = { id = tr.id, name = tr.name, desc = tr.desc },
        hp = baseHp,
        max_hp = baseHp,
        injured = false,
        alive = true,
        spd_mult = spdBonus,
        salary = salary,
        color = { rdef.col[1], rdef.col[2], rdef.col[3] },
        hire_cost = 24 + rdef.salary * 2 + (tier_bonus or 0) * 5,
        kills = 0,
        rank = 1
    }
end

function Data.generateContractsForVenue(hub, venue, threat)
    local th = threat or 1
    local safePay = 88 + th * 18
    local modPay  = 155 + th * 28
    local hardPay = 250 + th * 42

    if venue == "CANTINA_JOBS" then
        return {
            {
                name = "Black-Market Courier", faction = "SYNDICATE", risk = 1, risk_lbl = "SAFE",
                reward = safePay + 8, xp = 95, relic_drop = false,
                rep_delta = { SYNDICATE = 1, UN = -1 }, rep_str = "+SYND / -UN"
            },
            {
                name = "OPA Blockade Run", faction = "OPA", risk = 2, risk_lbl = "MODERATE",
                reward = modPay + 10, xp = 135, relic_drop = false,
                rep_delta = { OPA = 1, BELTER = 1, UN = -1, MCRN = -1 }, rep_str = "+OPA +UNIO / -UN -MARS"
            },
            {
                name = "Syndicate Dreadnought Heist", faction = "SYNDICATE", risk = 3, risk_lbl = "VERY DANGEROUS",
                reward = hardPay + 20, xp = 185, relic_drop = true,
                rep_delta = { SYNDICATE = 2, UN = -1, MCRN = -1, BELTER = -1 }, rep_str = "+2 SYND / -UN -MARS -UNIO"
            }
        }
    else
        local fSafe = (hub.primary_faction == "MCRN") and "MCRN" or ((hub.primary_faction == "BELTER" or hub.primary_faction == "OPA") and "BELTER" or "UN")
        local fMod  = (hub.primary_faction == "MCRN") and "MCRN" or ((hub.primary_faction == "CORPO" or hub.primary_faction == "UN") and "CORPO" or "PMC")
        local fHard = (hub.primary_faction == "OPA" or hub.primary_faction == "SYNDICATE") and "OPA" or "PMC"

        local safeRep = (fSafe == "UN") and { UN=1, SYNDICATE=-1 }
                     or ((fSafe == "MCRN") and { MCRN=1, OPA=-1 } or { BELTER=1, CORPO=-1 })
        local safeStr = (fSafe == "UN") and "+UN / -SYND"
                     or ((fSafe == "MCRN") and "+MARS / -OPA" or "+UNIO / -CORP")

        local modRep  = (fMod == "CORPO") and { CORPO=1, BELTER=-1, OPA=-1 }
                     or ((fMod == "MCRN") and { MCRN=1, UN=-1, SYNDICATE=-1 } or { PMC=1, BELTER=-1 })
        local modStr  = (fMod == "CORPO") and "+CORP / -UNIO -OPA"
                     or ((fMod == "MCRN") and "+MARS / -UN -SYND" or "+PMC / -UNIO")

        local hardRep = (fHard == "OPA") and { OPA=2, UN=-1, CORPO=-1 } or { PMC=2, UN=-1, BELTER=-1 }
        local hardStr = (fHard == "OPA") and "+2 OPA / -UN -CORP" or "+2 PMC / -UN -UNIO"

        return {
            {
                name = Data.FACTIONS[fSafe].short .. " Supply Freight", faction = fSafe, risk = 1, risk_lbl = "SAFE",
                reward = safePay, xp = 95, relic_drop = false, rep_delta = safeRep, rep_str = safeStr
            },
            {
                name = Data.FACTIONS[fMod].short .. " Armed Escort", faction = fMod, risk = 2, risk_lbl = "MODERATE",
                reward = modPay, xp = 135, relic_drop = false, rep_delta = modRep, rep_str = modStr
            },
            {
                name = Data.FACTIONS[fHard].short .. " Strike Contract", faction = fHard, risk = 3, risk_lbl = "VERY DANGEROUS",
                reward = hardPay, xp = 185, relic_drop = true, rep_delta = hardRep, rep_str = hardStr
            }
        }
    end
end


-- ============================================================================
-- MASTIFF-CLASS DAWNTREADER IV: DEEP RETROFIT & UPGRADE TREE (SINGLE SHIP!)
-- ============================================================================
Data.RETROFITS = {
    {
        id = "hull", name = "BSG Ribbed Bulkheads", max_lvl = 3, base_cost = 110, step_cost = 95,
        perks = {
            "Mk.1: Standard surplus Mastiff plating (100 Max Hull, 5 Cabins)",
            "Mk.2: Reinforced bulkhead ribs (+25 Max Hull, -30% fault chance)",
            "Mk.3: Heavy dreadnought composite (+50 Max Hull, unlocks Cabin 6!)"
        }
    },
    {
        id = "drives", name = "Twin Epstein & RCS Thrusters", max_lvl = 3, base_cost = 100, step_cost = 90,
        perks = {
            "Mk.1: Standard twin Epstein bells (Base speed & Boost CD)",
            "Mk.2: Overdriven RCS thrusters (+20% Dogfight speed, -25% Boost CD)",
            "Mk.3: High-G vector cones (+40% Dogfight speed, 25% fuel-save on jumps)"
        }
    },
    {
        id = "weapons", name = "Spinal Railgun & PDC Grid", max_lvl = 3, base_cost = 120, step_cost = 100,
        perks = {
            "Mk.1: Surplus magnetic accelerator + 6x manual PDCs",
            "Mk.2: Twin-coil railgun (+25% Railgun dmg, faster auto-PDC intercept)",
            "Mk.3: UNSC-grade heavy spinal slug (+50% Railgun dmg, piercing rounds)"
        }
    },
    {
        id = "ordnance", name = "Ordnance Bay & DRADIS EW", max_lvl = 3, base_cost = 115, step_cost = 95,
        perks = {
            "Mk.1: Standard DRADIS lock & single missile salvo",
            "Mk.2: Upgraded shield emitter (+35 Ship Shield, +1 Salvo warhead)",
            "Mk.3: Military EW suite (+70 Ship Shield, EMP slows enemy torpedoes)"
        }
    }
}

-- ============================================================================
-- 6 RANDOMIZED OPENING SHIP SCENARIOS (ROLLED AT NEW GAME!)
-- ============================================================================
Data.OPENING_SCENARIOS = {
    {
        id = "HOT_HANDOVER", name = "Hot Handover",
        desc = "Aegis-Sol handed over the Dawntreader IV with a full tank and 100% hull -- plus a hostile local patrol waiting for you.",
        credits = 95, fuel = 8, hull_pct = 1.0, stims = 2, faults = 0,
        intro_line = "The previous skipper left the reactor warm and the tanks topped off -- mostly because he ran before Aegis-Sol could collect."
    },
    {
        id = "SALVAGE_SPECIAL", name = "Salvage Yard Special",
        desc = "Two sparking faults on deck right out of drydock, compensated by +65 bonus Credits and a free starter Ship Mod!",
        credits = 155, fuel = 6, hull_pct = 0.85, stims = 2, faults = 2, free_relic = true,
        intro_line = "Half the conduits in Engineering are arcing blue, but the drydock rebate left your pockets heavy and a military mod bolted to the frame."
    },
    {
        id = "CONTRABAND_HOLD", name = "Contraband Hold",
        desc = "An unmarked Syndicate crate sits in cargo -- +50 Credits in your pocket, but UN customs already flagged your transponder.",
        credits = 140, fuel = 6, hull_pct = 0.95, stims = 2, faults = 1, rep_delta = { UN = -1, SYNDICATE = 1 },
        intro_line = "MORT-7 found a sealed Syndicate crate welded under the cargo deck. You fenced half of it for startup cash -- and caught UN customs' eye."
    },
    {
        id = "MEDBAY_EMERGENCY", name = "Medbay Emergency",
        desc = "Rough docking bruised your crew, but you start stocked with +4 Med-Stims, a Trauma Kit, and high morale.",
        credits = 90, fuel = 6, hull_pct = 0.92, stims = 4, kits = 1, faults = 1,
        intro_line = "A hard braking burn rattled everyone's teeth, leaving the Medbay stocked with extra Trauma Kits and a crew eager to prove themselves."
    },
    {
        id = "FRESH_RETROFITS", name = "Fresh Retrofits",
        desc = "Your primary rifle starts upgraded to Mk.2 (+25% dmg), though startup Credits (60 CR) and Fuel (5) are tight.",
        credits = 60, fuel = 5, hull_pct = 1.0, stims = 2, faults = 0, weapon_mk2 = true,
        intro_line = "You poured your last Credits into a Mk.2 armory tune-up. The tanks are lean, so your first contract needs to pay."
    },
    {
        id = "BORDER_FLASHPOINT", name = "Border Flashpoint",
        desc = "Regional tensions are flaring: +105 Credits startup, active mess hall debate, and high-stakes contracts on the board.",
        credits = 105, fuel = 7, hull_pct = 0.95, stims = 3, faults = 1,
        intro_line = "DRADIS chatter is screaming across the sector. Patrols are jumpy, freight rates are surging, and an independent gunboat can name its price."
    }
}

-- ============================================================================
-- 7 BIOME-SPECIFIC ARCHITECTURAL STYLES FOR TRULY UNIQUE PORTS!
-- ============================================================================
Data.BIOME_ARCH = {
    BALTIMORE = {
        wall = {0.36, 0.25, 0.20}, roof = {0.48, 0.28, 0.18}, trim = {0.82, 0.54, 0.24},
        win  = {0.95, 0.72, 0.34}, style = "SHANTY", desc = "Rusted corrugated seawall piers"
    },
    LUNA = {
        wall = {0.72, 0.78, 0.84}, roof = {0.84, 0.88, 0.94}, trim = {0.28, 0.76, 0.96},
        win  = {0.42, 0.88, 1.00}, style = "DOME", desc = "Pressurized white lunar biodomes"
    },
    MARS_OLYMPUS = {
        wall = {0.46, 0.22, 0.20}, roof = {0.62, 0.26, 0.22}, trim = {0.88, 0.34, 0.26},
        win  = {0.96, 0.56, 0.24}, style = "BUNKER", desc = "Angular crimson MCRN concrete bunkers"
    },
    PHOBOS = {
        wall = {0.32, 0.34, 0.38}, roof = {0.42, 0.44, 0.48}, trim = {0.92, 0.68, 0.20},
        win  = {0.98, 0.62, 0.22}, style = "GANTRY", desc = "Industrial steel crane modules"
    },
    CERES = {
        wall = {0.38, 0.34, 0.30}, roof = {0.48, 0.42, 0.36}, trim = {0.32, 0.80, 0.60},
        win  = {0.92, 0.66, 0.28}, style = "CAVERN", desc = "Hollowed asteroid rock-cut storefronts"
    },
    TYCHO = {
        wall = {0.42, 0.48, 0.54}, roof = {0.54, 0.62, 0.68}, trim = {0.36, 0.82, 0.72},
        win  = {0.54, 0.92, 0.86}, style = "HABITAT", desc = "Curved titanium orbital drum bays"
    },
    WILD_HAVEN = {
        wall = {0.20, 0.30, 0.40}, roof = {0.28, 0.42, 0.56}, trim = {0.86, 0.38, 0.60},
        win  = {0.94, 0.44, 0.62}, style = "ICE", desc = "Frozen ice-carved corsair hideouts"
    }
}

return Data
