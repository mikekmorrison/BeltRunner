-- ============================================================================
-- src/ui.lua -- v5.4 HD Gruff Tactical Renderer
-- 16-Frame 4-Way Stardew Walk, Directional Dodge Rolls, Combat-Only Hand-Held
-- Guns, Ground Aim Chevron, Retracting FTL Doors, Live Sol Star Chart &
-- Auto-Expanding Text Boxes Everywhere!
-- ============================================================================

local Data   = require("src.data")
local S      = require("src.state")
local SFX    = require("src.sfx")
local Combat = require("src.combat")
local World  = require("src.world")
local Assets = require("src.assets")

local UI = {}
local PAL = Data.PAL
local VW, VH, TS = Data.VW, Data.VH, Data.TILE_S

local function setFont(kind)
    local f = S.Fonts and S.Fonts[kind]
    if f then love.graphics.setFont(f) end
end

local function wrapHeight(fontKind, text, limit)
    local f = (S.Fonts and S.Fonts[fontKind]) or love.graphics.getFont()
    if not f or not text or #text == 0 then return 16, 1 end
    local _, lines = f:getWrap(text, math.max(40, limit))
    local n = math.max(1, #lines)
    return n * f:getHeight(), n
end

local function drawPanel(x, y, w, h, borderCol, alpha)
    love.graphics.setColor(PAL.panel_bg[1], PAL.panel_bg[2], PAL.panel_bg[3], alpha or 0.95)
    love.graphics.rectangle("fill", x, y, w, h)
    love.graphics.setColor(PAL.void)
    love.graphics.rectangle("line", x - 0.5, y - 0.5, w + 1, h + 1)
    love.graphics.setColor(borderCol or PAL.bevel)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
    love.graphics.setColor(PAL.brass)
    love.graphics.line(x + 1, y + 9, x + 1, y + 1, x + 9, y + 1)
    love.graphics.line(x + w - 9, y + 1, x + w - 1, y + 1, x + w - 1, y + 9)
    love.graphics.line(x + 1, y + h - 9, x + 1, y + h - 1, x + 9, y + h - 1)
    love.graphics.line(x + w - 9, y + h - 1, x + w - 1, y + h - 1, x + w - 1, y + h - 9)
    love.graphics.rectangle("fill", x + 4, y + 4, 2, 2)
    love.graphics.rectangle("fill", x + w - 6, y + 4, 2, 2)
    love.graphics.rectangle("fill", x + 4, y + h - 6, 2, 2)
    love.graphics.rectangle("fill", x + w - 6, y + h - 6, 2, 2)
end

-- Determine cardinal direction base column in 16-col Stardew sheet:
-- DOWN=0..3, UP=4..7, RIGHT=8..11, LEFT=12..15
local function getDirBaseCol(dx, dy)
    local adx, ady = math.abs(dx or 0), math.abs(dy or 0)
    if adx > ady + 0.12 then
        return ((dx or 0) >= 0) and 8 or 12
    elseif (dy or 0) < -0.15 then
        return 4
    else
        return 0
    end
end

-- Full 16-Frame 4-Direction Stardew-Style Character Renderer (All Humans, Crew, Enemies!)
local function drawCharSprite(row_idx, x, y, dx, dy, moving, isDowned, isFlash, isStunned, isRampage, isDrone)
    local px, py = math.floor(x), math.floor(y)
    if Assets.chars and Assets.char_quads[row_idx] then
        local col_idx
        if isDrone then
            col_idx = math.floor(S.global_time * 6) % 2
        elseif isDowned then
            col_idx = 0
        else
            local base = getDirBaseCol(dx, dy)
            local phase = moving and (math.floor(S.global_time * 9.5) % 4) or 0
            col_idx = base + phase
        end

        if isFlash then love.graphics.setColor(1, 0.88, 0.82, 1)
        elseif isStunned then love.graphics.setColor(0.45, 0.88, 1.0, 1)
        elseif isRampage then love.graphics.setColor(1.0, 0.86, 0.48, 1)
        elseif isDowned then love.graphics.setColor(0.95, 0.35, 0.35, 0.95)
        else love.graphics.setColor(1, 1, 1, 1) end

        local q = Assets.char_quads[row_idx][col_idx] or Assets.char_quads[row_idx][0]
        if isDowned then
            love.graphics.draw(Assets.chars, q, px, py + 4, math.pi * 0.5, 1, 1, 16, 32)
        else
            love.graphics.draw(Assets.chars, q, px, py, 0, 1, 1, 16, 36)
        end
        return
    end
    love.graphics.setColor(PAL.captain)
    love.graphics.rectangle("fill", px - 10, py - 24, 20, 30)
end

-- Full 16-Frame 4-Direction Stardew-Style Hub & Wandering NPC Renderer!
local function drawNpcSprite(npc_row, x, y, dx, dy, moving)
    local px, py = math.floor(x), math.floor(y)
    local r = npc_row or 0
    if Assets.npcs and Assets.npc_quads[r] then
        local base = getDirBaseCol(dx, dy)
        local phase = moving and (math.floor(S.global_time * 8.0) % 4) or 0
        local q = Assets.npc_quads[r][base + phase] or Assets.npc_quads[r][0]
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(Assets.npcs, q, px, py, 0, 1, 1, 16, 36)
    end
end

-- Distinct 4-Way Directional Dodge Roll Animation (Down dive, Up tuck, Right/Left shoulder roll!)
local function drawRollingCaptain(row_idx, p)
    local dur = p.roll_dur or 0.34
    local prog = S.clamp(1.0 - (p.roll_t / dur), 0, 1)
    local rdx, rdy = p.roll_dx or p.dx or 0, p.roll_dy or p.dy or 1
    local adx, ady = math.abs(rdx), math.abs(rdy)
    local dirCol = getDirBaseCol(rdx, rdy) + 1
    local q = (Assets.char_quads[row_idx] and Assets.char_quads[row_idx][dirCol]) or Assets.char_quads[0][0]
    local px, py = math.floor(p.x), math.floor(p.y)

    -- Ground dive shadow stretched along travel vector
    love.graphics.setColor(0.04, 0.05, 0.07, 0.55)
    love.graphics.ellipse("fill", px, py + 4, (adx > ady) and 13 or 9, (adx > ady) and 5 or 7)

    -- 2 Translucent Motion Afterimages trailing behind roll vector!
    for g = 2, 1, -1 do
        local gx = px - rdx * (g * 9)
        local gy = py - rdy * (g * 9)
        love.graphics.setColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.24 / g)
        love.graphics.draw(Assets.chars, q, gx, gy - 8, 0, 0.90, 0.72, 16, 26)
    end

    -- Distinct directional roll silhouette!
    local rot, sx, sy, oy = 0, 1, 1, -10
    if adx > ady + 0.12 then
        -- LEFT / RIGHT: Low horizontal diving shoulder roll!
        local sign = (rdx >= 0) and 1 or -1
        rot = sign * (prog * math.pi * 2.0)
        sx = 1.08
        sy = 0.72
        oy = -8 - math.sin(prog * math.pi) * 6
    elseif rdy < 0 then
        -- UP: Away-diving shoulder lunge tuck showing back/boots!
        rot = math.sin(prog * math.pi) * 0.35
        sx = 0.84
        sy = 0.68 + 0.14 * math.abs(math.cos(prog * math.pi))
        oy = -10 - math.sin(prog * math.pi) * 8
    else
        -- DOWN: Forward somersault tuck diving toward camera!
        rot = math.sin(prog * math.pi) * -0.42
        sx = 0.96 + math.sin(prog * math.pi) * 0.16
        sy = 0.62 + 0.20 * math.abs(math.cos(prog * math.pi))
        oy = -6 - math.sin(prog * math.pi) * 5
    end

    love.graphics.setColor(0.86, 0.96, 1.0, 0.96)
    love.graphics.draw(Assets.chars, q, px, py + oy, rot, sx, sy, 16, 24)
end

-- Ground Directional Aim Chevron / Arc (Replaces blue laser line -- crisp brass/amber around feet!)
local function drawAimChevron(x, y, dx, dy, locked)
    local ang = math.atan2(dy or 0, dx or 1)
    local cx, cy = math.floor(x), math.floor(y - 1)
    local rx, ry = locked and 16 or 15, locked and 10 or 9
    local arcHalf = locked and 0.44 or 0.36
    local col = locked and PAL.amber or PAL.brass
    local alpha = locked and 0.96 or 0.66

    love.graphics.setColor(col[1], col[2], col[3], alpha)
    love.graphics.setLineWidth(locked and 2.5 or 1.8)
    local segs = 10
    local pts = {}
    for i = 0, segs do
        local a = (ang - arcHalf) + (arcHalf * 2) * (i / segs)
        table.insert(pts, cx + math.cos(a) * rx)
        table.insert(pts, cy + math.sin(a) * ry)
    end
    love.graphics.line(pts)

    -- Sharp pointed chevron tip extending cleanly along aim heading!
    local tipX = cx + math.cos(ang) * (rx + (locked and 7 or 5))
    local tipY = cy + math.sin(ang) * (ry + (locked and 5 or 3.5))
    local wing1X = cx + math.cos(ang - 0.24) * (rx + 1)
    local wing1Y = cy + math.sin(ang - 0.24) * (ry + 0.5)
    local wing2X = cx + math.cos(ang + 0.24) * (rx + 1)
    local wing2Y = cy + math.sin(ang + 0.24) * (ry + 0.5)
    love.graphics.polygon("fill", tipX, tipY, wing1X, wing1Y, wing2X, wing2Y)

    -- Extra crisp lock brackets when Aim Lock (Y / Shift) is engaged!
    if locked then
        local pulse = 0.70 + 0.30 * math.sin(S.global_time * 10)
        love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], pulse)
        for _, side in ipairs({-0.52, 0.52}) do
            local a = ang + side
            love.graphics.line(
                cx + math.cos(a) * (rx - 2), cy + math.sin(a) * (ry - 1.5),
                cx + math.cos(a) * (rx + 3), cy + math.sin(a) * (ry + 2)
            )
        end
    end
    love.graphics.setLineWidth(1)
end

-- True Hand-Gripped Firearm (Anchored directly to the sprite's hand, NEVER floating out front!)
local function drawHeldWeapon(x, y, dx, dy, weapon_idx, recoil_t, muzzle_t)
    local w = Data.WEAPONS[weapon_idx or 1]
    if not w then return end
    local ang = math.atan2(dy or 0, dx or 1)
    local kick = (recoil_t and recoil_t > 0) and (recoil_t / 0.11) * 3.0 or 0
    local adx, ady = math.abs(dx or 0), math.abs(dy or 0)

    -- Anchor grip directly onto the character's actual hand position for each direction!
    local handX, handY
    if adx > ady + 0.12 then
        handX = x + ((dx >= 0) and 3 or -3) - (dx or 0) * kick
        handY = y - 12 - (dy or 0) * kick
    elseif (dy or 0) < -0.15 then
        handX = x + 6 - (dx or 0) * kick
        handY = y - 14 - (dy or 0) * kick
    else
        handX = x + 5 - (dx or 0) * kick
        handY = y - 11 - (dy or 0) * kick
    end

    local flipY = (math.cos(ang) < 0) and -1 or 1
    love.graphics.push()
    love.graphics.translate(math.floor(handX), math.floor(handY))
    love.graphics.rotate(ang)
    love.graphics.scale(1, flipY)

    -- Tiny gloved hand gripping receiver so weapon physically connects to character!
    if w.id == "AR" then
        love.graphics.setColor(PAL.void);      love.graphics.rectangle("fill", -5, -3, 17, 6)
        love.graphics.setColor(PAL.wall);      love.graphics.rectangle("fill", -4, -2, 11, 4)
        love.graphics.setColor(PAL.steel_hi);  love.graphics.rectangle("fill", 6, -1, 5, 2)
        love.graphics.setColor(PAL.amber_dim); love.graphics.rectangle("fill", 1, 2, 3, 3)
    elseif w.id == "SG" then
        love.graphics.setColor(PAL.void);      love.graphics.rectangle("fill", -5, -3, 16, 6)
        love.graphics.setColor(PAL.oak);       love.graphics.rectangle("fill", -4, -1, 5, 3)
        love.graphics.setColor(PAL.steel_hi);  love.graphics.rectangle("fill", 1, -2, 9, 3)
        love.graphics.setColor(PAL.cover);     love.graphics.rectangle("fill", 3, 1, 5, 2)
    elseif w.id == "SMG" then
        love.graphics.setColor(PAL.void);      love.graphics.rectangle("fill", -3, -3, 11, 5)
        love.graphics.setColor(PAL.bevel);     love.graphics.rectangle("fill", -2, -2, 8, 3)
        love.graphics.setColor(PAL.amber);     love.graphics.rectangle("fill", 2, 1, 2, 3)
    else
        love.graphics.setColor(PAL.void);      love.graphics.rectangle("fill", -5, -3, 17, 6)
        love.graphics.setColor(PAL.steel_hi);  love.graphics.rectangle("fill", -4, -2, 14, 4)
        love.graphics.setColor(PAL.cyan);      love.graphics.rectangle("fill", 0, -1, 9, 2)
        love.graphics.setColor(PAL.text);      love.graphics.rectangle("fill", 9, -1, 3, 2)
    end
    -- Gloved hand pixel wrap over grip!
    love.graphics.setColor(0.22, 0.18, 0.16, 1)
    love.graphics.rectangle("fill", -2, 0, 3, 3)

    if muzzle_t and muzzle_t > 0 then
        local mcol = (w.id == "PULSE") and PAL.cyan or ((w.id == "SG") and PAL.warn or PAL.amber)
        love.graphics.setColor(mcol); love.graphics.circle("fill", 13, 0, (w.id == "SG") and 6.5 or 4.5)
        love.graphics.setColor(PAL.text); love.graphics.circle("fill", 12, 0, 2.2)
    end
    love.graphics.pop()
end

local function getEnemySpriteRow(etype)
    if etype == "BRUISER" then return 6
    elseif etype == "SNIPER" then return 7
    elseif etype == "DRONE" then return 8
    elseif etype == "BOSS" then return 9 end
    return 5
end

-- ============================================================================
-- 1. TITLE / MAIN MENU SCREEN
-- ============================================================================
function UI.drawTitle()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(16, 12, 608, 456, PAL.brass, 0.97)
    if Assets.title_art then love.graphics.setColor(1, 1, 1, 1); love.graphics.draw(Assets.title_art, 24, 20) end

    love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.86); love.graphics.rectangle("fill", 30, 26, 338, 56)
    love.graphics.setColor(PAL.brass); love.graphics.rectangle("line", 30, 26, 338, 56)
    setFont("lg"); love.graphics.setColor(PAL.amber); love.graphics.printf("BELT RUNNER // " .. Data.VERSION, 40, 30, 320, "left")
    setFont("sm"); love.graphics.setColor(PAL.specular); love.graphics.printf("DAWNTREADER FLEET -- GRUFF SCI-FI RPG", 40, 56, 320, "left")

    setFont("main")
    local hasSave = S.Profile.has_saved_run and S.SavedPreview
    if hasSave then
        local sp = S.SavedPreview
        local hname = (Data.HUBS[sp.hub_idx] and Data.HUBS[sp.hub_idx].name) or "Belt Sector"
        local sc = Data.SHIP_CLASSES[sp.ship_class_idx or 1] or Data.SHIP_CLASSES[1]
        love.graphics.setColor(PAL.floor); love.graphics.rectangle("fill", 32, 158, 576, 60)
        love.graphics.setColor(PAL.bevel); love.graphics.rectangle("line", 32, 158, 576, 60)
        Assets.drawPortrait(0, 38, 163, 0.78)
        love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("%s (%s) | Lv.%d | T%d", sc.name, hname, sp.level or 1, sp.threat_lvl or 1), 98, 165, 500, "left")
        setFont("sm"); love.graphics.setColor(PAL.text)
        local debtTxt = sp.loan_paid_off and "DEBT FREE!" or ("Debt:" .. (sp.loan_balance or 0) .. " CR")
        local crVal = sp.credits or sp.scrap or 0
        love.graphics.printf(string.format("Jobs:%d | Credits:%d CR | Fuel:%d | Hull:%d | %s",
            sp.contracts_done or 0, crVal, sp.fuel or 0, sp.hull or 100, debtTxt), 98, 190, 500, "left")
    else
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 32, 158, 576, 54)
        love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 32, 158, 576, 54)
        setFont("sm"); love.graphics.setColor(PAL.specular)
        love.graphics.printf("Command Dawntreader IV, upgrade through 4 FTL hull classes, explore 7 unique worlds, and pay off Aegis-Sol.", 44, 168, 552, "center")
    end

    setFont("main")
    local opts = {}
    if hasSave then table.insert(opts, { label = "CONTINUE SAVED RUN" }) end
    table.insert(opts, { label = "NEW ENDLESS RUN" })
    table.insert(opts, { label = "CONTROLS & BUTTON SCHEMATIC" })

    for i, o in ipairs(opts) do
        local y = 230 + (i - 1) * 48; local sel = (S.TitleUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 56, y, 528, 40)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 56, y, 528, 40)
        love.graphics.setColor(sel and PAL.amber or PAL.text);    love.graphics.printf((sel and ">  " or "   ") .. o.label, 68, y + 10, 504, "left")
    end

    love.graphics.setColor(PAL.bevel); love.graphics.line(32, 390, 608, 390)
    setFont("sm"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(string.format("RECORDS: Best %d Jobs | Peak T%d | %d Credits | %d Crew KIA",
        S.Records.best_contracts, S.Records.best_threat, S.Records.best_credits, S.Records.total_crew_lost), 28, 402, 584, "center")
    love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Move  |  [%s]: Confirm  |  Mode: %s",
        S.keyName("move"), S.keyName("a"), string.upper(S.InputMode)), 28, 434, 584, "center")
    setFont("main")
end

-- ============================================================================
-- 2. CONTROLS BRIEFING & 3. CHARACTER CREATION
-- ============================================================================
function UI.drawTutorial()
    love.graphics.setColor(0.03, 0.04, 0.05, 0.90); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(18, 12, 604, 456, PAL.brass, 0.98)
    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf("FLIGHT DECK CONTROLS (" .. string.upper(S.InputMode) .. ")", 30, 22, 580, "center")
    love.graphics.setColor(PAL.bevel); love.graphics.line(34, 50, 606, 50)

    local rows = {
        { key = S.keyName("move"),  col = PAL.cyan,     desc = "Move Captain / Thrust Ship / Navigate Menus" },
        { key = S.keyName("a"),     col = PAL.console,  desc = "Fire Weapon & Railgun / Interact / Confirm" },
        { key = S.keyName("roll"),  col = PAL.amber,    desc = "Dodge Roll (Ground) / Boost (Space) / Back" },
        { key = S.keyName("abil"),  col = PAL.warn,     desc = "Tactical Ability (Grenade) / Space Salvo" },
        { key = S.keyName("lock"),  col = PAL.cyan,     desc = "HOLD to Lock Aim (Ground) / Target Lock (Space)" },
        { key = S.keyName("kit"),   col = PAL.specular, desc = "Armory (Swap Armor/Guns), Kit & RPG Stats" },
        { key = S.keyName("stim"),  col = PAL.console,  desc = "Quick-Use Field Med-Stim (+55 HP & Revive)" },
        { key = S.keyName("start"), col = PAL.amber,    desc = "Pause, RPG Stats, Cabins, 7 Factions & Loan" }
    }
    setFont("sm")
    for i, r in ipairs(rows) do
        local y = 58 + (i - 1) * 39
        love.graphics.setColor(PAL.floor); love.graphics.rectangle("fill", 32, y, 114, 32)
        love.graphics.setColor(r.col);     love.graphics.rectangle("line", 32, y, 114, 32)
        love.graphics.printf(r.key, 32, y + 8, 114, "center")
        love.graphics.setColor(PAL.text);  love.graphics.printf(r.desc, 156, y + 8, 450, "left")
    end

    local tipTxt = "TRAVEL: Local Mag-Lev links districts on the SAME planet. Fly between planets on the Sol Star Chart at CIC Helm! Guns stay holstered in safe zones."
    local tipH = math.max(46, wrapHeight("sm", tipTxt, 556) + 14)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 32, 372, 576, tipH)
    love.graphics.setColor(PAL.brass);   love.graphics.rectangle("line", 32, 372, 576, tipH)
    love.graphics.setColor(PAL.specular); love.graphics.printf(tipTxt, 42, 379, 556, "left")

    setFont("main"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("PRESS [%s] OR [%s] TO CONTINUE", S.keyName("a"), S.keyName("b")), 32, 438, 576, "center")
end

function UI.drawCharCreate()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(16, 14, 608, 452, PAL.brass, 0.97)
    local titles = {
        "PILLAR 1/3: HERITAGE (Perks, Bonus Stat & Factions)",
        "PILLAR 2/3: CAREER (Station Floor & Bonus Stat)",
        "PILLAR 3/3: ARCHETYPE (Command Leverage)"
    }
    local CC = S.CharCreate
    local list = (CC.step == 1) and Data.HERITAGES or ((CC.step == 2) and Data.CAREERS or Data.ARCHETYPES)
    local cur = (CC.step == 1) and CC.h_idx or ((CC.step == 2) and CC.c_idx or CC.a_idx)

    setFont("lg"); love.graphics.setColor(PAL.amber); love.graphics.printf("CAPTAIN DOSSIER // DAWNTREADER IV", 32, 24, 464, "left")
    setFont("main"); love.graphics.setColor(PAL.cyan); love.graphics.printf(titles[CC.step], 32, 52, 464, "left")
    Assets.drawPortrait(0, 542, 24, 1.0)

    local y = 96
    for i, item in ipairs(list) do
        local dh = wrapHeight("sm", item.desc, 542)
        local cardH = math.max(66, 38 + dh)
        local sel = (i == cur)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 32, y, 576, cardH)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 32, y, 576, cardH)
        setFont("main"); love.graphics.setColor(sel and PAL.amber or PAL.text)
        love.graphics.printf((sel and ">  " or "   ") .. item.name, 42, y + 8, 556, "left")
        setFont("sm"); love.graphics.setColor(PAL.specular); love.graphics.printf(item.desc, 52, y + 32, 542, "left")
        y = y + cardH + 8
    end

    setFont("sm"); love.graphics.setColor(PAL.text)
    love.graphics.printf(string.format("BUILD: %s  |  %s  |  %s",
        Data.HERITAGES[CC.h_idx].name, Data.CAREERS[CC.c_idx].name, Data.ARCHETYPES[CC.a_idx].name), 32, 404, 576, "left")
    love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Select  |  [%s]: Confirm  |  [%s]: Back",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 32, 434, 576, "center")
    setFont("main")
end

-- STEP 4: RANDOMIZED STARTING CREW DRAFT (PICK 2 FROM 6 CANDIDATES + RE-ROLL!)
function UI.drawCrewDraft()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(14, 12, 612, 456, PAL.brass, 0.98)
    local CC = S.CharCreate
    local cnt = 0; for _ in pairs(CC.picked or {}) do cnt = cnt + 1 end

    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf("PILLAR 4/4: DRAFT STARTING CREW (PICK 2)", 28, 20, 440, "left")
    setFont("main"); love.graphics.setColor(PAL.cyan)
    love.graphics.printf(string.format("DRAFTED: %d / 2", cnt), 472, 23, 138, "right")

    local viewX, viewY, viewW, viewH = 26, 54, 588, 332
    local rowMeta = {}
    local totalH = 0
    for i, rec in ipairs(CC.pool or {}) do
        local rdef = Data.ROLE_DEFS[rec.role_id]
        local hdr = string.format("%s [%s] -- %d CR/job | %s", rec.short, rdef.name, rec.salary, rec.trait.name)
        local sub = rdef.ship_perk .. "  |  " .. rdef.away_perk
        local h1 = wrapHeight("sm", hdr, 412)
        local h2 = wrapHeight("xs", sub, 412)
        local rh = math.max(54, h1 + h2 + 16)
        rowMeta[i] = { hdr = hdr, sub = sub, h1 = h1, rh = rh, y = totalH }
        totalH = totalH + rh + 6
    end

    local curIdx = math.min(CC.draft_cur or 1, #(CC.pool or {}))
    local scrollY = 0
    if rowMeta[curIdx] then
        local rm = rowMeta[curIdx]
        if rm.y + rm.rh > viewH then scrollY = (rm.y + rm.rh) - viewH end
    end
    scrollY = S.clamp(scrollY, 0, math.max(0, totalH - viewH))

    love.graphics.setScissor(viewX, viewY, viewW, viewH)
    for i, rec in ipairs(CC.pool or {}) do
        local rdef = Data.ROLE_DEFS[rec.role_id]
        local rm = rowMeta[i]
        local y = viewY + rm.y - scrollY
        local cur = (CC.draft_cur == i)
        local picked = (CC.picked[i] == true)
        love.graphics.setColor(picked and {0.16, 0.27, 0.23} or (cur and PAL.floor or PAL.bg_dark))
        love.graphics.rectangle("fill", viewX, y, viewW - 10, rm.rh)
        love.graphics.setColor(cur and PAL.amber or (picked and PAL.console or PAL.bevel))
        love.graphics.rectangle("line", viewX, y, viewW - 10, rm.rh)

        Assets.drawPortrait(rec.portrait_idx or rdef.portrait_idx or 12, viewX + 6, y + 4, 0.70)
        setFont("sm"); love.graphics.setColor(picked and PAL.console or (cur and PAL.amber or PAL.text))
        love.graphics.printf(rm.hdr, viewX + 58, y + 5, 412, "left")
        setFont("xs"); love.graphics.setColor(PAL.specular)
        love.graphics.printf(rm.sub, viewX + 58, y + 9 + rm.h1, 412, "left")
        love.graphics.setColor(picked and PAL.console or PAL.muted)
        love.graphics.printf(picked and "[HIRED]" or "[HIRE]", viewX + 478, y + math.floor(rm.rh * 0.5) - 7, 90, "right")
    end
    love.graphics.setScissor()

    if totalH > viewH then
        local sbX = viewX + viewW - 6
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", sbX, viewY, 5, viewH)
        local thumbH = math.max(24, viewH * (viewH / totalH))
        local thumbY = viewY + (viewH - thumbH) * (scrollY / math.max(1, totalH - viewH))
        love.graphics.setColor(PAL.amber); love.graphics.rectangle("fill", sbX, thumbY, 5, thumbH)
    end

    local lSel = (CC.draft_cur == #(CC.pool or {}) + 1)
    love.graphics.setColor((cnt == 2 and lSel) and PAL.console or PAL.bg_dark)
    love.graphics.rectangle("fill", 140, 396, 360, 36)
    love.graphics.setColor((cnt == 2) and PAL.console or PAL.bevel)
    love.graphics.rectangle("line", 140, 396, 360, 36)
    setFont("main"); love.graphics.setColor((cnt == 2 and lSel) and PAL.void or ((cnt == 2) and PAL.console or PAL.muted))
    love.graphics.printf(cnt == 2 and ">>  LAUNCH DAWNTREADER IV  <<" or "SELECT 2 CREW TO LAUNCH", 140, 405, 360, "center")

    setFont("xs"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Browse | [%s]: Hire/Launch | [%s]: Re-Roll Pool | [%s]: Back",
        S.keyName("move"), S.keyName("a"), S.keyName("stim"), S.keyName("b")), 28, 442, 584, "center")
    setFont("main")
end

-- 3-PANEL DYNAMIC STORY INTRODUCTION (CHOICE-REACTIVE OPENING!)
function UI.drawIntro()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(18, 16, 604, 448, PAL.brass, 0.98)
    local pg = S.IntroUI.pages[S.IntroUI.page] or S.IntroUI.pages[1]
    if not pg then return end

    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(pg.title or "BELT RUNNER", 36, 30, 568, "center")
    love.graphics.setColor(PAL.brass); love.graphics.line(36, 60, 604, 60)

    -- Illustrated Visual Centerpiece per Beat
    if S.IntroUI.page == 1 and Assets.ships.corvette then
        local sw, sh = Assets.ships.corvette:getDimensions()
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(Assets.ships.corvette, 320, 148, 0, 1.8, 1.8, sw * 0.5, sh * 0.5)
    elseif S.IntroUI.page == 2 then
        -- Show Captain + both drafted Crewmates!
        Assets.drawPortrait(0, 176, 92, 1.5)
        local live = S.getLiveCrewList()
        if live[1] then Assets.drawPortrait(live[1].crew.portrait_idx or 9, 286, 92, 1.5) end
        if live[2] then Assets.drawPortrait(live[2].crew.portrait_idx or 10, 396, 92, 1.5) end
    else
        Assets.drawPortrait(8, 272, 92, 1.5)
    end

    drawPanel(36, 224, 568, 184, PAL.bevel, 0.96)
    setFont("main"); love.graphics.setColor(PAL.text)
    love.graphics.printf(pg.body or "", 52, 240, 536, "left")

    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("BEAT %d / %d  |  [%s]: Continue  |  [%s]: Skip Intro",
        S.IntroUI.page, #S.IntroUI.pages, S.keyName("a"), S.keyName("start")), 36, 426, 568, "center")
    setFont("main")
end

-- ============================================================================
-- INTERACTIVE VISUAL SOL SYSTEM STAR CHART (LIVE ORBITAL MAP AS YOU CYCLE!)
-- ============================================================================
function UI.drawStarChart()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(10, 8, 620, 464, PAL.brass, 0.98)

    local curIdx = S.Game.hub_idx or 1
    local selIdx = S.StarChartUI.cursor or curIdx
    local curHub = Data.HUBS[curIdx]
    local selHub = Data.HUBS[selIdx]

    -- Top Header Bar
    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf("SOL SYSTEM STAR CHART // " .. S.getShipName(), 24, 18, 390, "left")
    setFont("sm"); love.graphics.setColor(PAL.cyan)
    love.graphics.printf(string.format("FUEL: %d  |  CREDITS: %d CR", S.Game.fuel or 0, S.Game.credits or 0), 400, 22, 214, "right")
    love.graphics.setColor(PAL.brass); love.graphics.line(22, 46, 618, 46)

    -- LEFT PANE: LIVE VISUAL SOL SYSTEM ORBITAL MAP (356 x 350)!
    local mx, my, mw, mh = 22, 54, 354, 352
    love.graphics.setColor(0.025, 0.032, 0.048, 1); love.graphics.rectangle("fill", mx, my, mw, mh)
    love.graphics.setColor(PAL.cyan_dim); love.graphics.rectangle("line", mx, my, mw, mh)

    -- Subtle starfield inside orbital chart
    for i = 1, 44 do
        local sx = mx + 6 + ((i * 73) % (mw - 12))
        local sy = my + 6 + ((i * 41) % (mh - 12))
        love.graphics.setColor(0.45, 0.52, 0.64, (i % 3 == 0) and 0.65 or 0.30)
        love.graphics.rectangle("fill", sx, sy, 1, 1)
    end

    local cx, cy = mx + mw * 0.5, my + mh * 0.5
    -- Glowing Sol Sun at center!
    love.graphics.setColor(0.95, 0.62, 0.18, 0.22); love.graphics.circle("fill", cx, cy, 24)
    love.graphics.setColor(0.98, 0.76, 0.26, 0.55); love.graphics.circle("fill", cx, cy, 14)
    love.graphics.setColor(1.00, 0.94, 0.72, 1.00); love.graphics.circle("fill", cx, cy, 8)

    -- Orbital rings (scaled to fit nicely in 354x352!)
    local rScale = 0.84
    local drawnR = {}
    for _, h in ipairs(Data.HUBS) do
        local rr = math.floor((h.orbit_r or 60) * rScale)
        if not drawnR[rr] then
            drawnR[rr] = true
            local isSelRing = (selHub and math.floor((selHub.orbit_r or 60) * rScale) == rr)
            love.graphics.setColor(isSelRing and PAL.amber or PAL.cyan_dim[1], isSelRing and PAL.amber[2] or PAL.cyan_dim[2], isSelRing and PAL.amber[3] or PAL.cyan_dim[3], isSelRing and 0.55 or 0.28)
            love.graphics.circle("line", cx, cy, rr)
        end
    end

    local function hubXY(h)
        local r = (h.orbit_r or 60) * rScale
        local a = (h.orbit_ang or 0) + S.global_time * 0.015
        return cx + math.cos(a) * r, cy + math.sin(a) * r
    end

    local curX, curY = hubXY(curHub)
    local selX, selY = hubXY(selHub)

    -- Glowing curved Epstein Burn Arc from Current Orbit -> Highlighted Destination!
    if selIdx ~= curIdx then
        local locked = (selHub.grav_well and not S.Game.inner_permit)
        local arcCol = locked and PAL.warn or PAL.amber
        local midX = (curX + selX) * 0.5 + (curY - selY) * 0.18
        local midY = (curY + selY) * 0.5 + (selX - curX) * 0.18
        love.graphics.setColor(arcCol[1], arcCol[2], arcCol[3], 0.85)
        love.graphics.setLineWidth(2)
        for s = 0, 15 do
            if s % 2 == 0 then
                local t0, t1 = s / 16, (s + 0.7) / 16
                local x0 = (1-t0)*(1-t0)*curX + 2*(1-t0)*t0*midX + t0*t0*selX
                local y0 = (1-t0)*(1-t0)*curY + 2*(1-t0)*t0*midY + t0*t0*selY
                local x1 = (1-t1)*(1-t1)*curX + 2*(1-t1)*t1*midX + t1*t1*selX
                local y1 = (1-t1)*(1-t1)*curY + 2*(1-t1)*t1*midY + t1*t1*selY
                love.graphics.line(x0, y0, x1, y1)
            end
        end
        love.graphics.setLineWidth(1)
    end

    -- Draw all 7 Sol System Nodes!
    setFont("xs")
    for idx, h in ipairs(Data.HUBS) do
        local hx, hy = hubXY(h)
        local isCur = (idx == curIdx)
        local isSel = (idx == selIdx)
        local locked = (h.grav_well and not S.Game.inner_permit)
        local col = h.orbit_col or PAL.cyan

        if isSel then
            local pr = 10 + math.sin(S.global_time * 6) * 2
            love.graphics.setColor(locked and PAL.warn or PAL.amber)
            love.graphics.circle("line", hx, hy, pr)
        end
        if isCur then
            love.graphics.setColor(PAL.console)
            love.graphics.circle("line", hx, hy, 9)
        end

        love.graphics.setColor(col)
        love.graphics.circle("fill", hx, hy, isSel and 6 or 4.5)
        love.graphics.setColor(PAL.void)
        love.graphics.circle("line", hx, hy, isSel and 6 or 4.5)

        -- Crisp node label
        love.graphics.setColor(PAL.void)
        love.graphics.print(h.planet, math.floor(hx + 8) + 1, math.floor(hy - 6) + 1)
        love.graphics.setColor(isSel and PAL.amber or (isCur and PAL.console or PAL.specular))
        love.graphics.print(h.planet, math.floor(hx + 8), math.floor(hy - 6))
    end

    -- Small live Dawntreader icon right beside Current Orbit!
    local pShip = Assets.getPlayerShipSprite(S.getShipClass().sprite)
    if pShip then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(pShip, curX - 18, curY - 12, 0, 0.22, 0.22)
    end

    -- RIGHT PANE: DESTINATION SELECTOR LIST (236 x 352)!
    local lx, ly, lw = 384, 54, 234
    for idx, h in ipairs(Data.HUBS) do
        local ry = ly + (idx - 1) * 48
        local isCur = (idx == curIdx)
        local isSel = (idx == selIdx)
        local locked = (h.grav_well and not S.Game.inner_permit)
        local fShort = Data.FACTIONS[h.primary_faction].short

        love.graphics.setColor(isSel and PAL.floor or PAL.bg_dark)
        love.graphics.rectangle("fill", lx, ry, lw, 44)
        love.graphics.setColor(isSel and (locked and PAL.warn or PAL.amber) or (isCur and PAL.console or PAL.bevel))
        love.graphics.rectangle("line", lx, ry, lw, 44)

        setFont("sm")
        love.graphics.setColor(isSel and PAL.amber or (isCur and PAL.console or PAL.text))
        love.graphics.printf((isSel and "> " or "  ") .. h.name, lx + 6, ry + 4, lw - 12, "left")
        setFont("xs")
        local tag = isCur and "CURRENT ORBIT" or (locked and "PERMIT REQUIRED" or (h.planet .. " | " .. fShort .. " | -1 Fuel"))
        love.graphics.setColor(locked and PAL.warn or (isCur and PAL.console or PAL.muted))
        love.graphics.printf(tag, lx + 14, ry + 24, lw - 20, "left")
    end

    -- BOTTOM DETAIL & ACTION BAR (Auto-sized!)
    local infoTxt = string.format("TARGET: %s (%s) -- 2 Local Districts & 2 Dungeons | Primary Faction: %s",
        selHub.name, selHub.planet, Data.FACTIONS[selHub.primary_faction].name)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 22, 412, 596, 50)
    love.graphics.setColor(PAL.brass);   love.graphics.rectangle("line", 22, 412, 596, 50)
    setFont("xs"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(infoTxt, 30, 417, 580, "left")
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Cycle Planet  |  [%s]: Engage Epstein Burn (-1 Fuel)  |  [%s]: Back to CIC",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 30, 437, 580, "center")
    setFont("main")
end

-- ============================================================================
-- 4. ZOOMED-IN (1.35x) EXPLORATION RENDERER + RETRACTING FTL DOORS!
-- ============================================================================
local function drawCornerRadarOrLocation()
    local E = S.Explore
    local mid = S.Game.map_id
    if mid == "SHIP" or mid == "INT_CANTINA" or mid == "INT_OFFICE" or mid == "INT_DEPOT" or mid == "INT_EMBASSY" or mid == "INT_SLUM_SHOP" or mid == "INT_MCRN_CMD" or mid == "INT_WAR_MESS" or mid == "INT_MCRN_DEPOT" or mid == "INT_MARS_CANTEEN" or mid == "INT_MARS_FRONTIER" or mid == "INT_VALLIS_YARD" then
        local roomTxt = World.getCurrentRoomName()
        drawPanel(VW - 236, 48, 228, 28, PAL.brass, 0.90)
        setFont("sm"); love.graphics.setColor(PAL.amber); love.graphics.printf(roomTxt, VW - 232, 54, 220, "center")
        setFont("main"); return
    end

    local rx, ry, rw, rh = VW - 106, 48, 98, 72
    love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.90); love.graphics.rectangle("fill", rx, ry, rw, rh)
    love.graphics.setColor(PAL.brass); love.graphics.rectangle("line", rx, ry, rw, rh)
    local sx, sy = rw / E.map_w, rh / E.map_h
    if E.buildings then
        for _, b in ipairs(E.buildings) do
            love.graphics.setColor(b.accent_col or PAL.cyan)
            love.graphics.rectangle("fill", rx + b.door_x * sx - 2, ry + b.door_y * sy - 2, 4, 4)
        end
    end
    love.graphics.setColor(PAL.warn)
    for _, e in ipairs(E.enemies) do love.graphics.rectangle("fill", rx + e.x * sx - 1, ry + e.y * sy - 1, 3, 3) end
    love.graphics.setColor(PAL.amber)
    for _, cr in ipairs(E.crates) do if not cr.opened then love.graphics.rectangle("fill", rx + cr.x * sx - 1, ry + cr.y * sy - 1, 2, 2) end end
    love.graphics.setColor(PAL.text)
    love.graphics.rectangle("fill", rx + E.player.x * sx - 2, ry + E.player.y * sy - 2, 4, 4)
end

local function getHubAssets(E)
    if E and E.asset_ns == "mars" then return Assets.mars end
    if E and E.asset_ns == "mars2" then return Assets.mars2 end
    return Assets.earth
end

-- 7 Biome-Specific Building Facades locked 1:1 to exact tile collision & door coordinates!
local function drawBuildingExterior(b)
    if b.skip_draw then return end
    local x, y = (b.c1 - 1) * TS, (b.r1 - 1) * TS
    local w, h = (b.c2 - b.c1 + 1) * TS, (b.r2 - b.r1 + 1) * TS
    local hset = getHubAssets(S.Explore)
    if b.sprite_key and hset and hset[b.sprite_key] then
        local img = hset[b.sprite_key]
        local iw, ih = img:getDimensions()
        local sc = w / iw
        local drawH = ih * sc
        local drawY = (y + h) - drawH
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(img, math.floor(x), math.floor(drawY), 0, sc, sc)
        if not b.hide_sign and b.sign then
            local sw = math.min(w - 8, 176)
            local sx = math.floor(x + (w - sw) * 0.5)
            local sy = math.floor(drawY - 16)
            love.graphics.setColor(0.06, 0.08, 0.11, 0.88)
            love.graphics.rectangle("fill", sx, sy, sw, 15)
            love.graphics.setColor(b.accent_col or PAL.amber)
            love.graphics.rectangle("line", sx, sy, sw, 15)
            setFont("xs"); love.graphics.printf(b.sign, sx, sy + 2, sw, "center")
        end
        return
    end
    local dx, dy = (b.door_c - 1) * TS, (b.door_r - 1) * TS
    local hub = Data.HUBS[S.Game.hub_idx or 1]
    local arch = Data.BIOME_ARCH[hub.id] or Data.BIOME_ARCH.BALTIMORE
    local accent = b.accent_col or arch.trim

    -- Building roof + structural facade matching exact (x, y, w, h)!
    local wallH = 68
    local roofH = math.max(32, h - wallH)
    love.graphics.setColor(arch.roof); love.graphics.rectangle("fill", x, y, w, roofH)
    love.graphics.setColor(arch.wall); love.graphics.rectangle("fill", x, y + roofH, w, wallH)
    love.graphics.setColor(PAL.void);  love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
    love.graphics.setColor(accent);    love.graphics.rectangle("fill", x + 2, y + roofH - 4, w - 4, 4)

    -- Biome-specific roof & architectural detail!
    if arch.style == "DOME" or arch.style == "HABITAT" then
        -- Pressurized curved dome ribs & skylights!
        love.graphics.setColor(arch.trim[1], arch.trim[2], arch.trim[3], 0.45)
        for rx = x + 24, x + w - 24, 36 do
            love.graphics.line(rx, y + 4, rx, y + roofH - 6)
        end
        love.graphics.setColor(arch.win[1], arch.win[2], arch.win[3], 0.35)
        love.graphics.rectangle("fill", x + 16, y + 12, w - 32, math.max(12, roofH - 36))
    elseif arch.style == "BUNKER" or arch.style == "GANTRY" then
        -- Heavy armored bunker ribs & hazard stripes!
        love.graphics.setColor(PAL.void)
        for rx = x + 18, x + w - 18, 28 do
            love.graphics.rectangle("fill", rx, y + 6, 8, roofH - 14)
        end
        love.graphics.setColor(arch.trim)
        love.graphics.rectangle("fill", x + 4, y + 4, w - 8, 5)
    elseif arch.style == "ICE" or arch.style == "CAVERN" then
        -- Jagged rock/ice roof facets!
        love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.35)
        for rx = x + 10, x + w - 30, 42 do
            love.graphics.polygon("fill", rx, y + roofH - 6, rx + 20, y + 8, rx + 40, y + roofH - 6)
        end
    else
        -- Corrugated seawall shanty ribs!
        love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.28)
        for ry = y + 8, y + roofH - 10, 8 do love.graphics.line(x + 4, ry, x + w - 4, ry) end
    end

    -- Glowing biome windows along front facade (skipping doorway column!)
    for wx = x + 14, x + w - 42, 40 do
        if math.abs((wx + 12) - (dx + 16)) > 26 then
            love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", wx - 1, y + roofH + 10, 26, 18)
            love.graphics.setColor(arch.win); love.graphics.rectangle("fill", wx, y + roofH + 11, 24, 16)
            love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], 0.45)
            love.graphics.line(wx + 3, y + roofH + 14, wx + 18, y + roofH + 14)
        end
    end

    -- Crisp aligned Doorway at exact (dx, dy) tile!
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", dx - 2, dy - 8, TS + 4, TS + 8)
    love.graphics.setColor(accent);   love.graphics.rectangle("line", dx - 2, dy - 8, TS + 4, TS + 8)
    if b.open_amt > 0.04 then
        love.graphics.setColor(accent[1], accent[2], accent[3], 0.55 * b.open_amt)
        love.graphics.rectangle("fill", dx + 2, dy - 4, TS - 4, TS + 2)
    end
    local slide = math.floor(b.open_amt * 14)
    love.graphics.setColor(1, 1, 1, 1)
    if Assets.tileset then Assets.drawTile(6, 5, dx - slide, dy); Assets.drawTile(7, 5, dx + slide, dy) end

    -- Crisp Building Sign mounted cleanly above doorway
    local signW = math.min(w - 16, 340)
    local signX = x + math.floor((w - signW) * 0.5)
    local signY = y + roofH - 30
    love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.92); love.graphics.rectangle("fill", signX, signY, signW, 22)
    love.graphics.setColor(accent); love.graphics.rectangle("line", signX + 0.5, signY + 0.5, signW - 1, 21)
    setFont("xs"); love.graphics.setColor(PAL.text); love.graphics.printf(b.sign, signX + 4, signY + 4, signW - 8, "center")
end

-- Draw Animated Retracting Sliding Bulkhead Door Leaves on top of FTL door frames!
local function drawSlidingDoorLeaves(E, r, c, x, y, horiz)
    local st = E.door_open and E.door_open[r .. "_" .. c]
    local openAmt = st and st.open or 0.0
    local closedFrac = 1.0 - S.clamp(openAmt, 0, 1)
    if closedFrac <= 0.05 then return end

    if horiz then
        -- Door leaves slide left/right into the vertical door jambs!
        local leafW = math.max(1, math.floor(11 * closedFrac))
        love.graphics.setColor(0.24, 0.28, 0.34, 0.95)
        love.graphics.rectangle("fill", x + 5, y + 7, leafW, 18)
        love.graphics.rectangle("fill", x + 27 - leafW, y + 7, leafW, 18)
        love.graphics.setColor(PAL.cyan)
        love.graphics.rectangle("line", x + 5, y + 7, leafW, 18)
        love.graphics.rectangle("line", x + 27 - leafW, y + 7, leafW, 18)
    else
        -- Door leaves slide up/down into the horizontal door jambs!
        local leafH = math.max(1, math.floor(11 * closedFrac))
        love.graphics.setColor(0.24, 0.28, 0.34, 0.95)
        love.graphics.rectangle("fill", x + 7, y + 5, 18, leafH)
        love.graphics.rectangle("fill", x + 7, y + 27 - leafH, 18, leafH)
        love.graphics.setColor(PAL.cyan)
        love.graphics.rectangle("line", x + 7, y + 5, 18, leafH)
        love.graphics.rectangle("line", x + 7, y + 27 - leafH, 18, leafH)
    end
end

local function drawWorldTile(E, r, c, t, x, y, hub, anim2)
    local map_id = S.Game.map_id
    love.graphics.setColor(1, 1, 1, 1)
    if E.ground_grid and E.ground_grid[r] and E.ground_grid[r][c] and (t == 0 or t == 14 or t == 16 or t == 19) then
        local hset = getHubAssets(E)
        local gimg = hset and hset[E.ground_grid[r][c]]
        if gimg then love.graphics.draw(gimg, x, y); return end
    end

    if t == 0 then
        if map_id == "SHIP" or map_id == "BOARDING" or map_id == "HUB_DUNGEON" or map_id == "SLUM_HIDEOUT" or map_id == "MARS_LOCKUP" or map_id == "MARS_SHAFT" or (map_id == "HUB_TOWN" and hub.id == "PHOBOS") then
            Assets.drawTile(7, 0, x, y)
        elseif hub.theme == "BALTIMORE" then Assets.drawTile(((r + c) % 2 == 0) and 0 or 1, 1, x, y)
        elseif hub.theme == "LUNA" then Assets.drawTile(((r + c) % 2 == 0) and 4 or 5, 1, x, y)
        elseif hub.theme == "MARS" then Assets.drawTile(((r + c) % 2 == 0) and 6 or 7, 1, x, y)
        elseif hub.theme == "WILD" then Assets.drawTile(((r + c) % 2 == 0) and 2 or 3, 2, x, y)
        else Assets.drawTile(((r + c) % 2 == 0) and 0 or 1, 2, x, y) end
        return
    end
    if t == 16 then return end
    if t == 29 then Assets.drawTile(6, 8, x, y); return end
    if t == 36 then Assets.drawTile(0, 9, x, y); drawSlidingDoorLeaves(E, r, c, x, y, true);  return end
    if t == 37 then Assets.drawTile(1, 9, x, y); drawSlidingDoorLeaves(E, r, c, x, y, false); return end

    if t == 25 then Assets.drawTile(0, 7, x, y); return
    elseif t == 26 then Assets.drawTile(1, 7, x, y); return
    elseif t == 27 then Assets.drawTile(2, 7, x, y); return
    elseif t == 28 then Assets.drawTile(3, 7, x, y); return
    elseif t == 30 then Assets.drawTile(4, 7, x, y); return end

    if t ~= 1 and t ~= 15 then
        if map_id == "HUB_TOWN" then Assets.drawTile(((r * 3 + c) % 5 == 0) and 4 or 3, 0, x, y)
        elseif map_id == "INT_CANTINA" then Assets.drawTile(0, 7, x, y)
        elseif map_id == "INT_OFFICE" then Assets.drawTile(2, 0, x, y)
        elseif map_id == "INT_DEPOT" or map_id == "INT_SLUM_SHOP" then Assets.drawTile(3, 7, x, y)
        elseif map_id == "INT_MCRN_CMD" then
            if Assets.mars and Assets.mars.tile_command then love.graphics.draw(Assets.mars.tile_command, x, y) else Assets.drawTile(2, 0, x, y) end
        elseif map_id == "INT_WAR_MESS" then
            if Assets.mars and Assets.mars.tile_parade then love.graphics.draw(Assets.mars.tile_parade, x, y) else Assets.drawTile(0, 7, x, y) end
        elseif map_id == "INT_MCRN_DEPOT" then
            if Assets.mars and Assets.mars.tile_service then love.graphics.draw(Assets.mars.tile_service, x, y) else Assets.drawTile(3, 7, x, y) end
        elseif map_id == "INT_MARS_FRONTIER" or map_id == "INT_VALLIS_YARD" then
            if Assets.mars2 and Assets.mars2.tile_foundry_plate then love.graphics.draw(Assets.mars2.tile_foundry_plate, x, y) else Assets.drawTile(3, 7, x, y) end
        elseif map_id == "INT_MARS_CANTEEN" then
            if Assets.mars2 and Assets.mars2.tile_civ_concrete then love.graphics.draw(Assets.mars2.tile_civ_concrete, x, y) else Assets.drawTile(0, 7, x, y) end
        elseif map_id == "INT_EMBASSY" then
            if Assets.earth and Assets.earth.tile_embassy then love.graphics.draw(Assets.earth.tile_embassy, x, y) else Assets.drawTile(2, 0, x, y) end
        elseif map_id == "SHIP" then
            if t == 22 or t == 35 then Assets.drawTile(2, 7, x, y)
            elseif t == 31 or t == 34 then Assets.drawTile(1, 7, x, y)
            elseif t == 6 or t == 24 then Assets.drawTile(0, 7, x, y)
            elseif t == 7 or t == 23 then Assets.drawTile(3, 7, x, y)
            elseif t == 5 then Assets.drawTile(4, 7, x, y)
            else Assets.drawTile(((r + c) % 3 == 0) and 1 or 0, 0, x, y) end
        else Assets.drawTile(((r + c) % 3 == 0) and 1 or 0, 0, x, y) end
    end

    if t == 1 then
        local southWalkable = (r < E.rows and E.map[r + 1][c] ~= 1 and E.map[r + 1][c] ~= 0 and E.map[r + 1][c] ~= 16 and E.map[r + 1][c] ~= 29)
        if map_id == "SHIP" or map_id == "BOARDING" then Assets.drawTile(southWalkable and 5 or 4, 2, x, y)
        elseif map_id == "INT_CANTINA" and southWalkable then Assets.drawTile(2, 5, x, y)
        elseif map_id == "INT_DEPOT" and southWalkable then Assets.drawTile(3, 5, x, y)
        elseif (map_id == "INT_MCRN_CMD" or map_id == "INT_WAR_MESS" or map_id == "INT_MCRN_DEPOT" or map_id == "MARS_LOCKUP") and southWalkable then
            love.graphics.setColor(0.76, 0.36, 0.34, 1); Assets.drawTile(7, 2, x, y); love.graphics.setColor(1, 1, 1, 1)
        elseif map_id == "INT_MCRN_CMD" or map_id == "INT_WAR_MESS" or map_id == "INT_MCRN_DEPOT" or map_id == "MARS_LOCKUP" then
            love.graphics.setColor(0.56, 0.28, 0.26, 1); Assets.drawTile(6, 2, x, y); love.graphics.setColor(1, 1, 1, 1)
        elseif (map_id == "INT_MARS_CANTEEN" or map_id == "INT_MARS_FRONTIER" or map_id == "INT_VALLIS_YARD" or map_id == "MARS_SHAFT") and southWalkable then
            love.graphics.setColor(0.68, 0.42, 0.34, 1); Assets.drawTile(7, 2, x, y); love.graphics.setColor(1, 1, 1, 1)
        elseif map_id == "INT_MARS_CANTEEN" or map_id == "INT_MARS_FRONTIER" or map_id == "INT_VALLIS_YARD" or map_id == "MARS_SHAFT" then
            love.graphics.setColor(0.46, 0.30, 0.26, 1); Assets.drawTile(6, 2, x, y); love.graphics.setColor(1, 1, 1, 1)
        else Assets.drawTile(southWalkable and 7 or 6, 2, x, y) end
    elseif t == 2 then Assets.drawTile(7, 3, x, y)
    elseif t == 3 then Assets.drawTile(0, 3, x, y)
    elseif t == 4 then Assets.drawTile((anim2 == 0) and 5 or 6, 3, x, y)
    elseif t == 5 then Assets.drawTile((anim2 == 0) and 1 or 2, 3, x, y)
    elseif t == 6 then Assets.drawTile((map_id == "SHIP") and 3 or 4, (map_id == "SHIP") and 8 or 3, x, y)
    elseif t == 7 then Assets.drawTile(3, 3, x, y)
    elseif t == 8 then Assets.drawTile(6, 0, x, y)
    elseif t == 15 then Assets.drawTile((anim2 == 0) and 2 or 3, 1, x, y)
    elseif t == 17 then
        local leftSame  = (c > 1 and E.map[r][c - 1] == 17)
        local rightSame = (c < E.cols and E.map[r][c + 1] == 17)
        if not leftSame and rightSame then Assets.drawTile(1, 4, x, y)
        elseif leftSame and not rightSame then Assets.drawTile(2, 4, x, y)
        else Assets.drawTile(0, 4, x, y) end
    elseif t == 18 then Assets.drawTile((map_id == "INT_OFFICE" or map_id == "SHIP") and 4 or 3, 4, x, y)
    elseif t == 20 then Assets.drawTile(4, 5, x, y)
    elseif t == 21 then Assets.drawTile(1, 8, x, y)
    elseif t == 22 then Assets.drawTile(0, 8, x, y)
    elseif t == 23 then Assets.drawTile(2, 8, x, y)
    elseif t == 24 then Assets.drawTile(4, 8, x, y)
    elseif t == 31 then Assets.drawTile(5, 7, x, y)
    elseif t == 32 then Assets.drawTile(6, 7, x, y)
    elseif t == 33 then Assets.drawTile(7, 7, x, y)
    elseif t == 34 then Assets.drawTile(5, 8, x, y)
    elseif t == 35 then Assets.drawTile(7, 8, x, y)
    elseif t == 38 then Assets.drawTile(2, 9, x, y)
    elseif t == 39 then Assets.drawTile(3, 9, x, y)
    end
end

local function drawShipFaults(E)
    if not E.fault_nodes then return end
    local t = S.global_time
    for _, flt in ipairs(E.fault_nodes) do
        if not flt.ref.repaired then
            local fx, fy = math.floor(flt.x), math.floor(flt.y)
            local pulse = 0.55 + 0.45 * math.sin(t * 9.0)
            love.graphics.setColor(PAL.warn[1], PAL.warn[2], PAL.warn[3], 0.38 + 0.35 * pulse)
            love.graphics.circle("line", fx, fy, 16 + pulse * 5)
            love.graphics.setColor(PAL.amber[1], PAL.amber[2], PAL.amber[3], 0.90)
            love.graphics.circle("fill", fx, fy, 6)
            local sy = fy - ((t * 24) % 22)
            love.graphics.setColor(0.84, 0.88, 0.92, 0.60)
            love.graphics.circle("fill", fx + math.sin(t * 6) * 5, sy, 5)
            love.graphics.setColor(PAL.cyan)
            love.graphics.line(fx - 8, fy - 4, fx + math.random(-4, 4), fy - 11, fx + 8, fy + 3)
            setFont("xs"); love.graphics.setColor(PAL.warn)
            love.graphics.printf("! FAULT !", fx - 32, fy - 27, 64, "center")
        end
    end
end

local function drawInteractBadge(tx, ty)
    local bob = math.floor(math.sin(S.global_time * 6.5) * 3.0)
    local pulse = 0.78 + 0.22 * math.sin(S.global_time * 8.0)
    local bx, by = math.floor(tx), math.floor(ty - 24 + bob)
    local keyStr = "[" .. S.keyName("a") .. "]"
    local bw = (S.InputMode == "keyboard") and 48 or 24
    local bh = 18

    love.graphics.setColor(PAL.amber[1], PAL.amber[2], PAL.amber[3], 0.38 * pulse)
    love.graphics.ellipse("line", bx, math.floor(ty + 4), 14 + pulse * 2, 8 + pulse * 1.5)
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", bx - bw / 2 - 1, by - 1, bw + 2, bh + 2)
    love.graphics.setColor(PAL.panel_bg); love.graphics.rectangle("fill", bx - bw / 2, by, bw, bh)
    love.graphics.setColor(PAL.amber[1], PAL.amber[2], PAL.amber[3], pulse)
    love.graphics.rectangle("line", bx - bw / 2 + 0.5, by + 0.5, bw - 1, bh - 1)
    love.graphics.polygon("fill", bx - 3, by + bh, bx + 3, by + bh, bx, by + bh + 4)

    setFont("xs"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(keyStr, bx - bw / 2, by + 2, bw, "center")
end

function UI.drawExplore(Input)
    local E = S.Explore
    local hub = Data.HUBS[S.Game.hub_idx]
    local zoom = Data.WORLD_ZOOM
    local visW, visH = VW / zoom, VH / zoom
    local camX, camY = math.floor(E.cam.x), math.floor(E.cam.y)
    local anim2 = math.floor(S.global_time * 3.0) % 2

    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)

    love.graphics.push()
    love.graphics.scale(zoom, zoom)
    love.graphics.translate(-camX, -camY)

    local c_start = math.max(1, math.floor(camX / TS))
    local c_end   = math.min(E.cols, math.ceil((camX + visW) / TS) + 1)
    local r_start = math.max(1, math.floor(camY / TS))
    local r_end   = math.min(E.rows, math.ceil((camY + visH) / TS) + 1)

    for r = r_start, r_end do
        for c = c_start, c_end do
            drawWorldTile(E, r, c, E.map[r][c], (c - 1) * TS, (r - 1) * TS, hub, anim2)
        end
    end

    if E.decals then
        love.graphics.setColor(1, 1, 1, 1)
        for _, d in ipairs(E.decals) do
            local dx, dy = (d.c - 1) * TS, (d.r - 1) * TS
            if dx >= camX - 48 and dx <= camX + visW + 48 and dy >= camY - 48 and dy <= camY + visH + 48 then
                Assets.drawTile(d.tc, d.tr, dx, dy)
            end
        end
    end

    -- v5.9 HD: Painted ground markings for Olympus Military Dome (MARS_D1)
    if E.hub_style == "MARS_D1" then
        love.graphics.setColor(0.32, 0.35, 0.38, 1); love.graphics.setLineWidth(12)
        love.graphics.rectangle("line", 4 * TS, 3 * TS, 104 * TS, 77 * TS)
        love.graphics.setColor(0.61, 0.19, 0.16, 1); love.graphics.setLineWidth(4)
        love.graphics.rectangle("line", 4 * TS, 3 * TS, 104 * TS, 77 * TS)
        love.graphics.setLineWidth(1)
        -- Crimson Parade Spine border stripes (broken cleanly around Obelisk Plaza)
        love.graphics.setColor(0.61, 0.19, 0.16, 0.84)
        love.graphics.rectangle("fill", 48 * TS + 6, 28 * TS, TS - 12, 11 * TS)
        love.graphics.rectangle("fill", 63 * TS + 6, 28 * TS, TS - 12, 11 * TS)
        love.graphics.rectangle("fill", 48 * TS + 6, 55 * TS, TS - 12, 22 * TS)
        love.graphics.rectangle("fill", 63 * TS + 6, 55 * TS, TS - 12, 22 * TS)
        -- Subtle boulevard lane dashes
        love.graphics.setColor(0.84, 0.67, 0.35, 0.52)
        for ry = 30 * TS, 37 * TS, 64 do love.graphics.rectangle("fill", 56 * TS - 4, ry, 8, 30) end
        for ry = 56 * TS, 75 * TS, 64 do love.graphics.rectangle("fill", 56 * TS - 4, ry, 8, 30) end
        -- Obelisk Plaza crimson frame & Silo hazard yard border
        love.graphics.setColor(0.61, 0.19, 0.16, 0.70); love.graphics.setLineWidth(5)
        love.graphics.rectangle("line", 42 * TS, 38 * TS, 27 * TS, 17 * TS)
        love.graphics.setColor(0.82, 0.61, 0.18, 0.78); love.graphics.setLineWidth(4)
        love.graphics.rectangle("line", 69 * TS, 57 * TS, 37 * TS, 21 * TS)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(0.82, 0.61, 0.18, 0.65)
        love.graphics.rectangle("fill", 15 * TS, 27 * TS, 81 * TS, 6)
        love.graphics.setColor(1, 1, 1, 1)
    end

    -- v6.0 HD: Painted hazard rails & twin-track railgun spine for Mariner Valley Foundry (MARS_D2)
    if E.hub_style == "MARS_D2" then
        love.graphics.setColor(0.82, 0.61, 0.18, 0.72)
        love.graphics.rectangle("fill", 6 * TS, 27 * TS, 100 * TS, 6)
        love.graphics.rectangle("fill", 6 * TS, 40 * TS, 100 * TS, 6)
        love.graphics.setLineWidth(4)
        love.graphics.rectangle("line", 67 * TS, 41 * TS, 39 * TS, 31 * TS)
        -- Civilian atmospheric processor plaza teal border
        love.graphics.setColor(0.24, 0.62, 0.64, 0.72)
        love.graphics.rectangle("line", 36 * TS, 44 * TS, 30 * TS, 26 * TS)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(1, 1, 1, 1)
        local railImg = Assets.mars2 and Assets.mars2.rail_track_seg
        if railImg then
            local ry = 33 * TS
            if ry + 64 >= camY - 32 and ry <= camY + visH + 32 then
                for rx = 4 * TS, 108 * TS - 1, 192 do
                    if rx + 192 >= camX - 32 and rx <= camX + visW + 32 then
                        love.graphics.draw(railImg, rx, ry)
                    end
                end
            end
        end
    end

    -- v5.8/v5.9 HD: Elevated Starship Landing Pads (Solid Platforms + True-Scale Ships!)
    if E.dock_pads then
        local hset = getHubAssets(E)
        local padImg = hset and hset[E.pad_sprite or "landing_pad"]
        for _, pd in ipairs(E.dock_pads) do
            local px = (pd.c1 - 1) * TS
            local py = (pd.r1 - 1) * TS
            local pw = (pd.c2 - pd.c1 + 1) * TS
            local ph = (pd.r2 - pd.r1 + 1) * TS
            if px + pw >= camX - 80 and px <= camX + visW + 80 and py + ph >= camY - 120 and py <= camY + visH + 120 then
                if padImg then
                    local iw, ih = padImg:getDimensions()
                    local sc = pw / iw
                    local drawH = (E.pad_sprite == "mars_pad") and 214 or (ih * sc)
                    local scY = (E.pad_sprite == "mars_pad") and (drawH / ih) or sc
                    love.graphics.setColor(1, 1, 1, 1)
                    love.graphics.draw(padImg, math.floor(px), math.floor(py + ph - drawH), 0, sc, scY)
                end
                setFont("xs"); love.graphics.setColor(PAL.amber)
                love.graphics.printf("PAD " .. pd.pad .. (pd.is_player and " // BOARD" or ""), math.floor(px), math.floor(py + ph + 2), pw, "center")
                local sImg = Assets.ships[pd.sprite]
                if sImg and (pd.z or 0) < 500 then
                    local sw, sh = sImg:getDimensions()
                    local shipX = px + pw * 0.5
                    local deckY = py + ph * 0.36
                    local scSh = S.clamp(1.0 - (pd.z or 0) / 360, 0.2, 1.0)
                    love.graphics.setColor(0, 0, 0, 0.45 * scSh)
                    love.graphics.ellipse("fill", shipX, deckY + 12, (sw * pd.scale * 0.44) * scSh, (sh * pd.scale * 0.36) * scSh)
                    if (pd.z or 0) > 2 then
                        love.graphics.setColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.85)
                        love.graphics.circle("fill", shipX - 24, deckY - pd.z + 20, 11 + math.sin(S.global_time * 28) * 3)
                        love.graphics.circle("fill", shipX + 24, deckY - pd.z + 20, 11 + math.sin(S.global_time * 28) * 3)
                    end
                    love.graphics.setColor(1, 1, 1, 1)
                    love.graphics.draw(sImg, shipX, deckY - (pd.z or 0), 0, pd.scale, pd.scale, sw * 0.5, sh * 0.5)
                end
            end
        end
    end

    for _, d in ipairs(E.dust or {}) do
        local a = S.clamp(d.life / (d.max_l or 0.25), 0, 1) * 0.55
        love.graphics.setColor(0.75, 0.72, 0.66, a); love.graphics.circle("fill", d.x, d.y, 2.5 * a + 1)
    end
    for _, cs in ipairs(E.casings or {}) do
        love.graphics.setColor(PAL.amber); love.graphics.rectangle("fill", math.floor(cs.x), math.floor(cs.y), 3, 2)
    end

    if E.buildings then for _, b in ipairs(E.buildings) do local bx=(b.c1-1)*TS; local by=(b.r1-1)*TS; if bx+480>=camX and bx-64<=camX+visW and by+420>=camY and by-120<=camY+visH then drawBuildingExterior(b) end end end
    if S.Game.map_id == "SHIP" then drawShipFaults(E) end

    love.graphics.setColor(1, 1, 1, 1)
    for _, br in ipairs(E.barrels) do Assets.drawTile(5, 4, math.floor(br.x - 16), math.floor(br.y - 16)) end
    for _, cr in ipairs(E.crates) do
        local cx, cy = math.floor(cr.x - 16), math.floor(cr.y - 16)
        if cr.opened then Assets.drawTile(1, 5, cx, cy)
        elseif cr.kind == "RELIC" then Assets.drawTile(0, 5, cx, cy)
        elseif cr.kind == "MEDSTIM" then Assets.drawTile(7, 4, cx, cy)
        else Assets.drawTile(6, 4, cx, cy) end
    end

    local actors = {}
    local p = E.player
    table.insert(actors, { y = p.y, kind = "PLAYER", ref = p })
    for _, s in ipairs(E.squad) do if not s.dead_in_op then table.insert(actors, { y = s.y, kind = "SQUAD", ref = s }) end end
    for _, npc in ipairs(E.npcs or {}) do table.insert(actors, { y = npc.y, kind = "NPC", ref = npc }) end
    for _, wk in ipairs(E.walkers or {}) do table.insert(actors, { y = wk.y, kind = "WALKER", ref = wk }) end
    for _, e in ipairs(E.enemies) do table.insert(actors, { y = e.y, kind = "ENEMY", ref = e }) end
    for _, pr in ipairs(E.props or {}) do
        if pr.x >= camX - 240 and pr.x <= camX + visW + 240 and pr.y >= camY - 220 and pr.y <= camY + visH + 280 then
            table.insert(actors, { y = pr.y, kind = "PROP", ref = pr })
        end
    end
    for _, sn in ipairs(E.static_npcs or {}) do
        if sn.x >= camX - 80 and sn.x <= camX + visW + 80 and sn.y >= camY - 80 and sn.y <= camY + visH + 80 then
            table.insert(actors, { y = sn.y, kind = "STATIC_NPC", ref = sn })
        end
    end
    table.sort(actors, function(a, b) return a.y < b.y end)

    local capRow = (Data.ARMORS[S.Game.armor_idx] and Data.ARMORS[S.Game.armor_idx].sprite_row) or 0
    local isCombatMap = (S.Game.map_id == "HUB_DUNGEON" or S.Game.map_id == "BOARDING" or S.Game.map_id == "SLUM_HIDEOUT" or S.Game.map_id == "MARS_LOCKUP" or S.Game.map_id == "MARS_SHAFT")
    local hset = getHubAssets(E)

    for _, act in ipairs(actors) do
        if act.kind == "PROP" then
            local pr = act.ref
            local img = hset and hset[pr.sprite_key]
            if img then
                local iw, ih = img:getDimensions()
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.draw(img, math.floor(pr.x), math.floor(pr.y), 0, 1, 1, math.floor(iw * 0.5), ih)
            end
        elseif act.kind == "STATIC_NPC" then
            local sn = act.ref
            local img = hset and hset[sn.sprite_key]
            if img then
                local iw, ih = img:getDimensions()
                love.graphics.setColor(0, 0, 0, 0.35); love.graphics.ellipse("fill", math.floor(sn.x), math.floor(sn.y), 12, 5)
                love.graphics.setColor(1, 1, 1, 1)
                love.graphics.draw(img, math.floor(sn.x), math.floor(sn.y), 0, 1, 1, math.floor(iw * 0.5), ih - 2)
            end
        elseif act.kind == "NPC" then
            local npc = act.ref
            if npc.is_crew and npc.sprite_row then
                drawCharSprite(npc.sprite_row, npc.x, npc.y, 0, 1, false, false, false, false, false, false)
            else
                drawNpcSprite(npc.npc_idx or 0, npc.x, npc.y, 0, 1, false)
            end
        elseif act.kind == "WALKER" then
            local wk = act.ref
            drawNpcSprite(wk.npc_idx or 0, wk.x, wk.y, wk.dx, wk.dy, wk.moving)
        elseif act.kind == "SQUAD" then
            local s = act.ref
            local popY = (s.pop_timer > 0) and -4 or 0
            drawCharSprite(s.sprite_row or 1, s.x, s.y + popY, s.dx, s.dy, s.moving, s.bleedout > 0, false, false, false, false)
            if s.bleedout > 0 then
                setFont("xs"); love.graphics.setColor(PAL.warn)
                love.graphics.printf(string.format("SAVE %ds!", math.ceil(s.bleedout)), math.floor(s.x - 36), math.floor(s.y - 44), 72, "center")
            elseif isCombatMap then
                love.graphics.setColor(PAL.void);    love.graphics.rectangle("fill", s.x - 12, s.y - 40, 24, 3)
                love.graphics.setColor(PAL.console); love.graphics.rectangle("fill", s.x - 12, s.y - 40, 24 * (s.hp / s.max_hp), 3)
            end
        elseif act.kind == "PLAYER" then
            if isCombatMap and p.roll_t <= 0 then
                drawAimChevron(p.x, p.y, p.dx, p.dy, Input.isDown("lock"))
            end

            if p.roll_t > 0 then
                drawRollingCaptain(capRow, p)
            else
                if p.shield > 0 and isCombatMap then
                    local shCol = (p.rampage_timer > 0) and PAL.amber or PAL.cyan
                    love.graphics.setColor(shCol[1], shCol[2], shCol[3], 0.34)
                    love.graphics.ellipse("line", math.floor(p.x), math.floor(p.y - 12), 15, 19)
                end
                if isCombatMap and Assets.captain_armed then
                    -- Draw dedicated weapon-holding armed sprite (arms physically grip gun!)
                    local armRow = ((S.Game.armor_idx == 2) and 4 or 0) + ((S.Game.weapon_idx or 1) - 1)
                    local baseC = getDirBaseCol(p.dx, p.dy)
                    local phase = p.moving and (math.floor(S.global_time * 9.5) % 4) or 0
                    local q = Assets.armed_quads[armRow] and Assets.armed_quads[armRow][baseC + phase]
                    if p.hit_flash > 0 then love.graphics.setColor(1, 0.88, 0.82, 1)
                    elseif p.rampage_timer > 0 then love.graphics.setColor(1.0, 0.86, 0.48, 1)
                    else love.graphics.setColor(1, 1, 1, 1) end
                    if q then love.graphics.draw(Assets.captain_armed, q, math.floor(p.x), math.floor(p.y), 0, 1, 1, 16, 36) end
                    if p.muzzle_t > 0 then
                        local w = Data.WEAPONS[S.Game.weapon_idx or 1]
                        local mcol = (w.id == "PULSE") and PAL.cyan or ((w.id == "SG") and PAL.warn or PAL.amber)
                        love.graphics.setColor(mcol); love.graphics.circle("fill", p.x + p.dx * 16, p.y - 12 + p.dy * 14, (w.id == "SG") and 7 or 4.5)
                        love.graphics.setColor(PAL.text); love.graphics.circle("fill", p.x + p.dx * 15, p.y - 12 + p.dy * 13, 2.2)
                    end
                else
                    drawCharSprite(capRow, p.x, p.y, p.dx, p.dy, p.moving, false, p.hit_flash > 0, false, p.rampage_timer > 0, false)
                end
            end
        elseif act.kind == "ENEMY" then
            local e = act.ref
            if e.telegraph > 0 then
                love.graphics.setColor(PAL.warn[1], PAL.warn[2], PAL.warn[3], 0.85); love.graphics.setLineWidth(1.5)
                love.graphics.line(e.x, e.y - 14, e.x + math.cos(e.aim_ang) * 280, e.y - 14 + math.sin(e.aim_ang) * 280)
                love.graphics.setLineWidth(1)
            end
            local edx = (e.etype == "SNIPER" and e.telegraph > 0) and math.cos(e.aim_ang) or (e.dx or e.vx or 0)
            local edy = (e.etype == "SNIPER" and e.telegraph > 0) and math.sin(e.aim_ang) or (e.dy or 1)
            drawCharSprite(getEnemySpriteRow(e.etype), e.x, e.y, edx, edy, e.stun_timer <= 0,
                false, e.hit_flash > 0, e.stun_timer > 0, false, e.etype == "DRONE")
            local ecol = (e.stun_timer > 0) and PAL.cyan or ((e.etype == "BOSS") and PAL.amber or PAL.warn)
            love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", e.x - 14, e.y - 42, 28, 3)
            love.graphics.setColor(ecol);     love.graphics.rectangle("fill", e.x - 14, e.y - 42, 28 * S.clamp(e.hp / e.max_hp, 0, 1), 3)
        end
    end

    if E.interact_target and not S.HubModal.active and not S.DialogModal.active then
        drawInteractBadge(E.interact_target.x, E.interact_target.y)
    end

    for _, b in ipairs(E.bullets) do
        if b.friendly then
            local col = b.pierce and PAL.cyan or (b.explosive and PAL.warn or PAL.amber)
            love.graphics.setColor(col[1], col[2], col[3], 0.55); love.graphics.setLineWidth(2)
            love.graphics.line(b.x, b.y - 10, b.x - b.vx * 0.028, b.y - 10 - b.vy * 0.028); love.graphics.setLineWidth(1)
            love.graphics.setColor(col); love.graphics.rectangle("fill", b.x - 3, b.y - 13, 6, 6)
            love.graphics.setColor(PAL.text); love.graphics.rectangle("fill", b.x - 1, b.y - 11, 2, 2)
        elseif b.orb then
            love.graphics.setColor(PAL.void);  love.graphics.circle("fill", b.x, b.y - 10, 5.5)
            love.graphics.setColor(PAL.warn);  love.graphics.circle("fill", b.x, b.y - 10, 4.2)
            love.graphics.setColor(PAL.amber); love.graphics.circle("fill", b.x, b.y - 10, 2.2)
            love.graphics.setColor(PAL.text);  love.graphics.circle("fill", b.x - 1, b.y - 11, 1.0)
        else
            love.graphics.setColor(PAL.warn); love.graphics.setLineWidth(2.5)
            love.graphics.line(b.x, b.y - 10, b.x - b.vx * 0.032, b.y - 10 - b.vy * 0.032); love.graphics.setLineWidth(1)
            love.graphics.setColor(PAL.text); love.graphics.circle("fill", b.x, b.y - 10, 2)
        end
    end

    for _, sp in ipairs(E.sparks) do love.graphics.setColor(sp.col); love.graphics.rectangle("fill", sp.x, sp.y - 10, 2.5, 2.5) end
    setFont("xs")
    for _, ft in ipairs(E.float_txt) do
        love.graphics.setColor(PAL.void); love.graphics.print(ft.text, ft.x + 1, ft.y - 12 + 1)
        love.graphics.setColor(ft.col);   love.graphics.print(ft.text, ft.x, ft.y - 12)
    end
    love.graphics.pop()

    -- NATIVE 640x480 HUD LAYER
    if S.Game.map_id == "HUB_TOWN" and hub.theme == "BALTIMORE" then
        love.graphics.setColor(0.55, 0.78, 0.96, 0.22)
        for _, pt in ipairs(S.AmbientParticles) do love.graphics.line(pt.x, pt.y, pt.x - 4, pt.y + 10) end
    elseif S.Game.map_id == "HUB_TOWN" and hub.theme == "MARS" then
        love.graphics.setColor(0.90, 0.45, 0.28, 0.24)
        for _, pt in ipairs(S.AmbientParticles) do love.graphics.rectangle("fill", pt.x, pt.y, 2, 2) end
    end

    drawPanel(8, 6, 224, 62, PAL.brass, 0.94)
    Assets.drawPortrait(0, 13, 11, 0.8125)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 70, 12, 152, 13)
    love.graphics.setColor(PAL.warn);    love.graphics.rectangle("fill", 70, 12, 152 * S.clamp(p.hp / p.max_hp, 0, 1), 13)
    love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 70, 12, 152, 13)

    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 70, 28, 152, 9)
    love.graphics.setColor(PAL.cyan);    love.graphics.rectangle("fill", 70, 28, 152 * S.clamp(p.shield / math.max(1, p.max_shield), 0, 1), 9)
    love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 70, 28, 152, 9)

    local xpNeed = Data.xpForLevel(S.Game.level or 1)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 70, 40, 152, 5)
    love.graphics.setColor(PAL.amber);   love.graphics.rectangle("fill", 70, 40, 152 * S.clamp((S.Game.xp or 0) / xpNeed, 0, 1), 5)

    setFont("sm"); love.graphics.setColor(PAL.text)
    local ptsTag = ((S.Game.stat_points or 0) > 0) and string.format(" +%dPT!", S.Game.stat_points) or ""
    love.graphics.printf(string.format("LV.%d HP %d/%d", S.Game.level or 1, math.ceil(p.hp), p.max_hp), 70, 48, 154, "left")
    if #ptsTag > 0 then
        local pulse = (math.floor(S.global_time * 4) % 2 == 0)
        love.graphics.setColor(pulse and PAL.amber or PAL.console)
        love.graphics.printf(ptsTag, 166, 48, 58, "right")
    end

    drawPanel(238, 6, 394, 36, PAL.bevel, 0.92)
    setFont("sm")
    local abId = string.sub(Data.ABILITIES[S.Game.ability_idx].id, 1, 4)
    local abTxt = (p.free_grenade and Data.ABILITIES[S.Game.ability_idx].id == "GRENADE") and "PRM"
        or ((p.ability_cd > 0) and string.format("%ds", math.ceil(p.ability_cd)) or "RDY")
    love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("CR:%d  F:%d  T%d  STM:%d | %s:%s",
        S.Game.credits or 0, S.Game.fuel, S.Game.threat_lvl, S.Game.med_stims or 0, abId, abTxt), 246, 15, 314, "left")

    if Data.WEAPONS[S.Game.weapon_idx].heat > 0 then
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 564, 15, 60, 15)
        love.graphics.setColor(p.overheated and PAL.warn or PAL.amber)
        love.graphics.rectangle("fill", 564, 15, 60 * (p.heat / 100), 15)
        love.graphics.setColor(PAL.bevel); love.graphics.rectangle("line", 564, 15, 60, 15)
    end

    drawCornerRadarOrLocation()

    -- AUTO-EXPANDING BOTTOM CONTEXTUAL TOOLTIP BAR (Expands smoothly for 2-3+ lines!)
    local showBottom = (E.interact_target ~= nil) or ((E.msg_lock or 0) > 0 and E.msg and #E.msg > 0)
    if showBottom and not S.HubModal.active and not S.DialogModal.active then
        local txt = ((E.msg_lock or 0) > 0 and E.msg and #E.msg > 0) and E.msg or E.interact_target.label
        local th = wrapHeight("main", txt, VW - 48)
        local boxH = math.max(38, th + 18)
        local boxY = VH - boxH - 6
        drawPanel(12, boxY, VW - 24, boxH, p.overheated and PAL.warn or PAL.brass, 0.96)
        setFont("main"); love.graphics.setColor(p.overheated and PAL.warn or PAL.text)
        love.graphics.printf(txt, 24, boxY + 9, VW - 48, "left")
    end

    -- ========================================================================
    -- AUTO-EXPANDING SERVICE MODAL (DYNAMIC ROW HEIGHTS -- ZERO 2-LINE CLIPPING!)
    -- ========================================================================
    if S.HubModal.active then
        local M = S.HubModal
        drawPanel(18, 16, 604, 446, PAL.brass, 0.98)
        Assets.drawPortrait(M.portrait_idx or 1, 34, 32, 1.04)

        -- Credits Balance Badge
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 456, 30, 150, 28)
        love.graphics.setColor(PAL.amber);   love.graphics.rectangle("line", 456, 30, 150, 28)
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf("CREDITS: " .. tostring(S.Game.credits or 0) .. " CR", 460, 37, 142, "center")

        setFont("lg")
        local titleH = wrapHeight("lg", M.title, 330)
        love.graphics.setColor(PAL.amber); love.graphics.printf(M.title, 114, 30, 330, "left")

        setFont("sm")
        local descY = math.max(62, 34 + titleH)
        local descH = wrapHeight("sm", M.desc, 488)
        love.graphics.setColor(PAL.specular); love.graphics.printf(M.desc, 114, descY, 488, "left")

        local divY = math.max(108, descY + descH + 8)
        love.graphics.setColor(PAL.brass); love.graphics.line(34, divY, 606, divY)

        -- Calculate dynamic wrapped height of EVERY list item so 2-3 line items NEVER clip!
        setFont("sm")
        local itemHeights = {}
        for i, item in ipairs(M.items) do
            local ih = wrapHeight("sm", "> " .. item.name, 544)
            itemHeights[i] = math.max(36, ih + 16)
        end

        local listTop = divY + 8
        local listBot = 424
        -- Scroll startIdx so M.cursor is always visible inside [listTop..listBot]
        local startIdx = 1
        while startIdx < M.cursor do
            local total = 0
            for k = startIdx, M.cursor do total = total + itemHeights[k] + 5 end
            if total <= (listBot - listTop) then break end
            startIdx = startIdx + 1
        end

        local curY = listTop
        for idx = startIdx, #M.items do
            local rh = itemHeights[idx]
            if curY + rh > listBot then break end
            local item = M.items[idx]
            local sel = (idx == M.cursor)
            love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 34, curY, 572, rh)
            love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 34, curY, 572, rh)
            love.graphics.setColor(sel and PAL.amber or PAL.text)
            love.graphics.printf((sel and "> " or "  ") .. item.name, 44, curY + 8, 548, "left")
            curY = curY + rh + 5
        end

        love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("[%s]: Browse | [%s]: Select | [%s]: Exit | Balance: %d CR",
            S.keyName("move"), S.keyName("a"), S.keyName("b"), S.Game.credits or 0), 34, 434, 572, "center")
        setFont("main")
    end
end

-- ============================================================================
-- AUTO-EXPANDING BOTTOM COMMS STRIP & DUAL-CHARACTER DIALOGUE BOX!
-- ============================================================================
function UI.drawRadioBanner()
    local R, E = S.Radio, S.Explore
    if not R or not R.active then return end
    if S.Game.scene ~= "EXPLORE" or S.HubModal.active or S.DialogModal.active or S.PauseUI.active or S.PartySelect.active then return end
    if E and ((E.enemies and #E.enemies > 0) or E.interact_target ~= nil or (E.msg_lock or 0) > 0) then return end

    local fade = math.min(1, R.timer * 2.5, (R.max_t - R.timer) * 4.0)
    local txtH = wrapHeight("sm", R.text, 522)
    local boxH = math.max(58, 30 + txtH)
    local by = VH - boxH - 8
    drawPanel(14, by, VW - 28, boxH, (R.portrait_idx == 8) and PAL.amber or PAL.cyan, 0.94 * fade)
    Assets.drawPortrait(R.portrait_idx or 8, 20, by + math.floor((boxH - 46) * 0.5), 0.718, {1, 1, 1, fade})
    local blink = (math.floor(S.global_time * 6) % 2 == 0)
    love.graphics.setColor(blink and PAL.amber or PAL.console); love.graphics.circle("fill", 76, by + 13, 3.5)
    setFont("sm")
    love.graphics.setColor(PAL.amber[1], PAL.amber[2], PAL.amber[3], fade); love.graphics.printf(R.speaker or Data.AI_NAME, 86, by + 6, 520, "left")
    love.graphics.setColor(PAL.text[1], PAL.text[2], PAL.text[3], fade); love.graphics.printf(R.text, 86, by + 24, 522, "left")
    setFont("main")
end

function UI.drawDialogModal()
    if not S.DialogModal.active then return end
    local D = S.DialogModal
    love.graphics.setColor(0.03, 0.04, 0.05, 0.72); love.graphics.rectangle("fill", 0, 0, VW, VH)

    local boxW = VW - 28
    local textW = boxW - 240
    local hdrTxt = D.speaker .. (D.role ~= "" and (" // " .. D.role) or "")
    local hdrH = wrapHeight("main", hdrTxt, textW)
    local bodyH = wrapHeight("sm", D.text, textW)

    local choiceH = 0
    local cHeights = {}
    if D.choices and #D.choices > 0 then
        for i, ch in ipairs(D.choices) do
            local chh = math.max(30, wrapHeight("xs", "> " .. ch.label, textW - 16) + 12)
            cHeights[i] = chh
            choiceH = choiceH + chh + 5
        end
        choiceH = choiceH + 8
    end

    local boxH = math.max(168, math.min(444, 52 + hdrH + bodyH + choiceH + 26))
    local boxX = 14
    local boxY = math.max(14, VH - boxH - 12)
    drawPanel(boxX, boxY, boxW, boxH, PAL.brass, 0.98)

    local leftActive, rightActive = (D.active_side == "LEFT"), (D.active_side ~= "LEFT")
    local portY = boxY + 24
    local lpX = boxX + 12
    Assets.drawPortrait(D.left_portrait or 0, lpX, portY, 1.5, leftActive and {1,1,1,1} or {0.62,0.64,0.68,1})
    love.graphics.setColor(leftActive and PAL.amber or PAL.bevel); love.graphics.rectangle("line", lpX, portY, 96, 96)
    setFont("sm"); love.graphics.setColor(leftActive and PAL.amber or PAL.muted)
    love.graphics.printf(D.left_name or "CAPTAIN", lpX - 4, portY + 102, 104, "center")

    local rpX = boxX + boxW - 108
    Assets.drawPortrait(D.portrait_idx or 8, rpX, portY, 1.5, rightActive and {1,1,1,1} or {0.62,0.64,0.68,1})
    love.graphics.setColor(rightActive and PAL.amber or PAL.bevel); love.graphics.rectangle("line", rpX, portY, 96, 96)
    love.graphics.setColor(rightActive and PAL.amber or PAL.muted)
    love.graphics.printf(string.sub(D.speaker, 1, 16), rpX - 6, portY + 102, 108, "center")

    local textX = boxX + 120
    setFont("main"); love.graphics.setColor(PAL.amber); love.graphics.printf(hdrTxt, textX, boxY + 12, textW, "left")
    local divY = boxY + 16 + hdrH
    love.graphics.setColor(PAL.bevel); love.graphics.line(textX, divY, textX + textW, divY)
    setFont("sm"); love.graphics.setColor(PAL.text); love.graphics.printf(D.text, textX, divY + 8, textW, "left")

    if D.choices and #D.choices > 0 then
        local cy = divY + 16 + bodyH
        setFont("xs")
        for i, ch in ipairs(D.choices) do
            local chh = cHeights[i]
            local sel = (D.cursor == i)
            love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", textX, cy, textW, chh)
            love.graphics.setColor(sel and (ch.enabled and PAL.amber or PAL.warn) or PAL.bevel); love.graphics.rectangle("line", textX, cy, textW, chh)
            love.graphics.setColor(not ch.enabled and PAL.muted or (sel and PAL.amber or PAL.text))
            love.graphics.printf((sel and "> " or "  ") .. ch.label, textX + 6, cy + 6, textW - 12, "left")
            cy = cy + chh + 5
        end
        love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("[%s]: Pick | [%s]: Reply | [%s]: Leave", S.keyName("move"), S.keyName("a"), S.keyName("b")), textX, boxY + boxH - 22, textW, "right")
    else
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("[%s] / [%s]: Continue", S.keyName("a"), S.keyName("b")), textX, boxY + boxH - 24, textW, "right")
    end
    setFont("main")
end

-- ============================================================================
-- RPG STATS, PARTY SELECT, ARMORY, MAP, AUTO-EXPANDING EVENTS, MINIGAMES & SPACE
-- ============================================================================
function UI.drawStatsScreen()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(16, 14, 608, 452, PAL.brass, 0.98)
    Assets.drawPortrait(0, 32, 28, 1.25)
    local lvl, xp, xpNeed, pts = S.Game.level or 1, S.Game.xp or 0, Data.xpForLevel(S.Game.level or 1), S.Game.stat_points or 0

    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("CAPTAIN LEVEL %d  //  RPG STATS", lvl), 126, 26, 480, "left")
    setFont("sm"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(string.format("%s | %s | %s",
        Data.HERITAGES[S.Game.h_idx].name, Data.CAREERS[S.Game.c_idx].name, Data.ARCHETYPES[S.Game.a_idx].name), 126, 54, 480, "left")

    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 126, 76, 300, 14)
    love.graphics.setColor(PAL.cyan);    love.graphics.rectangle("fill", 126, 76, 300 * S.clamp(xp / xpNeed, 0, 1), 14)
    love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 126, 76, 300, 14)
    love.graphics.setColor(PAL.text);    love.graphics.printf(string.format("XP: %d / %d", xp, xpNeed), 126, 94, 300, "left")

    love.graphics.setColor(pts > 0 and PAL.amber or PAL.bg_dark); love.graphics.rectangle("fill", 440, 72, 166, 34)
    love.graphics.setColor(pts > 0 and PAL.text or PAL.bevel);    love.graphics.rectangle("line", 440, 72, 166, 34)
    setFont("main"); love.graphics.setColor(pts > 0 and PAL.void or PAL.muted)
    love.graphics.printf("POINTS: " .. pts, 440, 80, 166, "center")
    love.graphics.setColor(PAL.brass); love.graphics.line(32, 120, 608, 120)

    for i, sid in ipairs(Data.STAT_ORDER) do
        local sd, val = Data.STAT_DEFS[sid], S.getStat(sid)
        local y = 130 + (i - 1) * 58
        local sel = (S.StatsUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 32, y, 576, 53)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 32, y, 576, 53)
        setFont("main"); love.graphics.setColor(sel and PAL.amber or sd.col)
        love.graphics.printf((sel and "> " or "  ") .. string.upper(sd.name), 42, y + 5, 130, "left")
        for pip = 1, 10 do
            local px = 178 + (pip - 1) * 20
            love.graphics.setColor(pip <= val and sd.col or PAL.void); love.graphics.rectangle("fill", px, y + 7, 15, 14)
            love.graphics.setColor(PAL.bevel); love.graphics.rectangle("line", px, y + 7, 15, 14)
        end
        love.graphics.setColor(PAL.text); love.graphics.printf(string.format("LVL %d", val), 388, y + 5, 70, "left")
        if sel and pts > 0 and val < 10 then
            love.graphics.setColor(PAL.console); love.graphics.printf("[" .. S.keyName("a") .. "] +1", 494, y + 5, 102, "right")
        end
        setFont("xs"); love.graphics.setColor(PAL.specular); love.graphics.printf(sd.desc, 48, y + 27, 548, "left")
    end
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Choose Stat | [%s]: Allocate +1 | [%s]: Back",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 32, 434, 576, "center")
    setFont("main")
end

function UI.drawPartySelect()
    if not S.PartySelect.active then return end
    local PS = S.PartySelect
    love.graphics.setColor(0.03, 0.04, 0.05, 0.88); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(18, 14, 604, 452, PAL.brass, 0.98)
    local selCount = 0; for _ in pairs(PS.selected) do selCount = selCount + 1 end

    setFont("lg"); love.graphics.setColor(PAL.amber); love.graphics.printf(PS.title, 34, 24, 440, "left")
    setFont("main"); love.graphics.setColor(PAL.cyan); love.graphics.printf(string.format("DEPLOY: %d / 2", selCount), 460, 27, 144, "right")

    local live = S.getLiveCrewList()
    local rowH = (#live >= 6) and 48 or 54
    for i, entry in ipairs(live) do
        local c = entry.crew; local rdef = Data.ROLE_DEFS[c.role_id]
        local y = 60 + (i - 1) * (rowH + 4)
        local cur = (PS.cursor == i); local picked = (PS.selected[entry.cabin_idx] == true)
        love.graphics.setColor(picked and {0.16, 0.27, 0.23} or (cur and PAL.floor or PAL.bg_dark))
        love.graphics.rectangle("fill", 34, y, 572, rowH)
        love.graphics.setColor(cur and PAL.amber or (picked and PAL.console or PAL.bevel))
        love.graphics.rectangle("line", 34, y, 572, rowH)
        Assets.drawPortrait(c.portrait_idx or rdef.portrait_idx or 12, 40, y + 3, (rowH - 6) / 64)
        setFont("main"); love.graphics.setColor(c.injured and PAL.warn or PAL.text)
        love.graphics.printf(string.format("[C%d] %s -- %s (R%d)", entry.cabin_idx, c.short, rdef.name, c.rank or 1), 94, y + 4, 382, "left")
        setFont("sm"); love.graphics.setColor(PAL.specular)
        love.graphics.printf(rdef.away_perk .. " | " .. (c.injured and "INJURED" or (c.hp .. "/" .. c.max_hp .. " HP")), 94, y + 25, 390, "left")
        love.graphics.setColor(picked and PAL.console or PAL.muted)
        love.graphics.printf(picked and "[DEPLOY]" or "[STANDBY]", 494, y + 14, 102, "right")
    end

    local launchY = 382
    local launchSel = (PS.cursor == #live + 1)
    love.graphics.setColor(launchSel and PAL.console or PAL.bg_dark); love.graphics.rectangle("fill", 120, launchY, 400, 38)
    love.graphics.setColor(launchSel and PAL.text or PAL.console);    love.graphics.rectangle("line", 120, launchY, 400, 38)
    setFont("main"); love.graphics.setColor(launchSel and PAL.void or PAL.console)
    love.graphics.printf(string.format(">>  DEPLOY AWAY TEAM (%d/2)  <<", selCount), 120, launchY + 9, 400, "center")
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Move | [%s]: Toggle / Launch | [%s]: Cancel",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 34, 434, 572, "center")
    setFont("main")
end

function UI.drawLoadout()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(18, 14, 604, 452, PAL.brass, 0.97)
    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("ARMORY & FIELD KIT ([%s] Back)", S.keyName("b")), 34, 24, 460, "left")
    setFont("sm"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(string.format("CAPTAIN LV.%d | Credits: %d CR | Stat Pts: %d",
        S.Game.level or 1, S.Game.credits or 0, S.Game.stat_points or 0), 34, 52, 460, "left")

    -- Live Animated Walk + Hand-Gripped Weapon + Armor Preview!
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 512, 22, 92, 64)
    love.graphics.setColor(PAL.amber);   love.graphics.rectangle("line", 512, 22, 92, 64)
    local capRow = (Data.ARMORS[S.Game.armor_idx] and Data.ARMORS[S.Game.armor_idx].sprite_row) or 0
    drawCharSprite(capRow, 550, 74, 1, 0, true, false, false, false, false, false)
    drawHeldWeapon(550, 74, 1, 0, S.Game.weapon_idx, 0, 0)

    local w = Data.WEAPONS[S.Game.weapon_idx]
    local rows = {
        { label = "WEAPON",     val = w.name .. " Mk." .. S.Game.weapon_mk[S.Game.weapon_idx], desc = w.desc },
        { label = "ARMOR",      val = Data.ARMORS[S.Game.armor_idx].name, desc = "Visibly updates Captain sprite! (+Grit bonus)." },
        { label = "ABILITY",    val = Data.ABILITIES[S.Game.ability_idx].name .. " ([" .. S.keyName("r") .. "])", desc = Data.ABILITIES[S.Game.ability_idx].desc },
        { label = "MED-STIM",   val = "USE (" .. (S.Game.med_stims or 0) .. " Owned) [Quick: " .. S.keyName("stim") .. "]", desc = "+55 Captain HP & stabilizes downed squadmates." },
        { label = "TRAUMA KIT", val = "USE (" .. (S.Game.trauma_kits or 0) .. " Owned)", desc = "Full-heals Captain & cures entire away squad!" },
        { label = "RPG STATS",  val = "ALLOCATE POINTS (" .. (S.Game.stat_points or 0) .. " Available)", desc = "Open Captain Sheet to upgrade Grit, Gunnery, Tech, Reflex & Command." }
    }
    for i, r in ipairs(rows) do
        local y = 94 + (i - 1) * 55; local sel = (S.LoadoutUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 34, y, 572, 49)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 34, y, 572, 49)
        setFont("main"); love.graphics.setColor(sel and PAL.amber or (i == 6 and PAL.cyan or (i >= 4 and PAL.console or PAL.text)))
        love.graphics.printf(string.format("%s %s: %s", sel and ">" or " ", r.label, r.val), 44, y + 5, 552, "left")
        setFont("xs"); love.graphics.setColor(PAL.specular); love.graphics.printf(r.desc, 52, y + 27, 540, "left")
    end
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Select/Cycle | [%s]: Use/Open | [%s]: Return",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 34, 434, 572, "center")
    setFont("main")
end

function UI.drawSectorMap()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    love.graphics.setColor(PAL.cyan_dim[1], PAL.cyan_dim[2], PAL.cyan_dim[3], 0.35)
    love.graphics.circle("line", 320, 240, 96); love.graphics.circle("line", 320, 240, 192); love.graphics.circle("line", 320, 240, 288)
    local ang = (S.global_time * 0.9) % (math.pi * 2)
    love.graphics.setColor(PAL.cyan[1], PAL.cyan[2], PAL.cyan[3], 0.25); love.graphics.setLineWidth(2)
    love.graphics.line(320, 240, 320 + math.cos(ang) * 288, 240 + math.sin(ang) * 288); love.graphics.setLineWidth(1)

    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 0, 0, VW, 36)
    love.graphics.setColor(PAL.brass); love.graphics.line(0, 36, VW, 36)
    setFont("main"); love.graphics.setColor(PAL.text)
    love.graphics.printf(string.format("JOB: %s | CR:%d | F:%d HULL:%d",
        S.Game.active_contract and S.Game.active_contract.name or "NONE",
        S.Game.credits or 0, S.Game.fuel, S.Game.ship.hull), 14, 8, 612, "left")

    love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], 0.88); love.graphics.rectangle("fill", 0, 37, VW, 24)
    love.graphics.setColor(PAL.bevel); love.graphics.line(0, 61, VW, 61)
    setFont("sm"); love.graphics.setColor(PAL.specular)
    love.graphics.printf("[H] Hub  [!] Event  [$] Market  [@] Anomaly  [~] Hazard  [X] Combat  [?] Derelict  [O] Goal", 8, 41, 624, "center")

    local selTargetIdx = S.MapUI.options[S.MapUI.sel]
    for t = 1, #S.Game.sector_graph - 1 do
        for idx, n in ipairs(S.Game.sector_graph[t]) do
            for _, nextIdx in ipairs(n.next) do
                local dest = S.Game.sector_graph[t + 1][nextIdx]
                local avail = (t == S.Game.tier and idx == S.Game.node_idx)
                local sel = avail and (nextIdx == selTargetIdx)
                love.graphics.setColor(sel and PAL.amber or (avail and PAL.cyan or PAL.bevel))
                love.graphics.setLineWidth(sel and 3 or 1); love.graphics.line(n.x, n.y, dest.x, dest.y)
            end
        end
    end
    love.graphics.setLineWidth(1)

    setFont("main")
    for t = 1, #S.Game.sector_graph do
        for idx, n in ipairs(S.Game.sector_graph[t]) do
            local isCur = (t == S.Game.tier and idx == S.Game.node_idx)
            local isSel = (t == S.Game.tier + 1 and idx == selTargetIdx)
            love.graphics.setColor(isCur and PAL.cyan or (isSel and PAL.amber or (n.visited and PAL.hull_wall or PAL.floor)))
            love.graphics.rectangle("fill", n.x - 24, n.y - 20, 48, 40)
            love.graphics.setColor(PAL.specular); love.graphics.rectangle("line", n.x - 24, n.y - 20, 48, 40)
            love.graphics.setColor((isCur or isSel) and PAL.void or PAL.text)
            love.graphics.printf(n.code, n.x - 24, n.y - 9, 48, "center")
        end
    end

    local target = S.Game.sector_graph[S.Game.tier + 1][selTargetIdx]
    drawPanel(16, 382, 608, 86, PAL.amber, 0.96)
    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf("VECTOR: " .. target.name .. " (" .. target.type .. ")", 28, 394, 584, "left")
    setFont("main"); love.graphics.setColor(PAL.text)
    love.graphics.printf(string.format("[%s]: Route | [%s]: Burn (-1 Fuel) | [%s]: Bridge",
        S.keyName("move"), S.keyName("a"), S.keyName("b")), 28, 430, 584, "left")
    if S.FuelAlert and S.FuelAlert.active then
        love.graphics.setColor(0.03, 0.04, 0.05, 0.72); love.graphics.rectangle("fill", 0, 0, VW, VH)
        drawPanel(88, 145, 464, 174, PAL.warn, 0.98)
        setFont("lg"); love.graphics.setColor(PAL.warn)
        love.graphics.printf("INSUFFICIENT FUEL (0 FUEL)", 106, 160, 428, "center")
        setFont("sm"); love.graphics.setColor(PAL.text)
        love.graphics.printf(S.FuelAlert.msg or "", 106, 198, 428, "left")
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("[%s]: Emergency Refuel (-20 CR -> +2 Fuel)  |  [%s]: Close", S.keyName("a"), S.keyName("b")), 106, 286, 428, "center")
    end
end

-- AUTO-EXPANDING EVENT DECISION MODAL (Never clips 3+ line descriptions or choices!)
function UI.drawEventDecision()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    local node = S.EventUI.node
    local titleH = wrapHeight("lg", node.name, 400)
    local descH  = wrapHeight("main", node.desc, 556)
    local cHeights = {}
    local totalCH = 0
    for i, c in ipairs(node.choices) do
        local ch = math.max(44, wrapHeight("sm", "> " .. c.text, 540) + 20)
        cHeights[i] = ch
        totalCH = totalCH + ch + 8
    end

    local panelH = math.min(452, 40 + titleH + descH + 22 + totalCH + 36)
    local topY = math.max(14, math.floor((VH - panelH) * 0.5))
    drawPanel(24, topY, 592, panelH, PAL.brass, 0.98)

    setFont("lg"); love.graphics.setColor(PAL.amber); love.graphics.printf(node.name, 42, topY + 16, 400, "left")
    setFont("sm"); love.graphics.setColor(PAL.amber); love.graphics.printf("CREDITS: " .. tostring(S.Game.credits or 0) .. " CR", 442, topY + 20, 156, "right")

    local descY = topY + 24 + titleH
    setFont("main"); love.graphics.setColor(PAL.text); love.graphics.printf(node.desc, 42, descY, 556, "left")

    local curY = descY + descH + 18
    for i, c in ipairs(node.choices) do
        local ch = cHeights[i]
        local sel = (S.EventUI.choice == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 40, curY, 560, ch)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 40, curY, 560, ch)
        setFont("sm"); love.graphics.setColor(sel and PAL.amber or PAL.text)
        love.graphics.printf((sel and "> " or "  ") .. c.text, 50, curY + 10, 540, "left")
        curY = curY + ch + 8
    end

    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Choose  |  [%s]: Confirm", S.keyName("move"), S.keyName("a")), 40, topY + panelH - 26, 560, "center")
    setFont("main")
end

function UI.drawMinigame()
    local MG = S.Minigame
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(36, 76, 568, 328, PAL.amber, 0.97)
    setFont("lg"); love.graphics.setColor(PAL.amber)
    local titleMap = { CALIBRATE="RELAY CALIBRATION", BREAKERS="CIRCUIT BREAKER SEQUENCE", PRESSURE="COOLANT PRESSURE VALVE" }
    love.graphics.printf(titleMap[MG.kind or "CALIBRATE"] or "SHIP UPKEEP CHECK", 56, 98, 528, "center")
    setFont("main"); love.graphics.setColor(PAL.text); love.graphics.printf(MG.prompt or "", 56, 134, 528, "center")

    if MG.kind == "BREAKERS" then
        love.graphics.setColor(PAL.cyan)
        love.graphics.printf(string.format("Input breaker directions on [%s]!  Time: %.1fs", S.keyName("move"), MG.seq_time or 0), 56, 174, 528, "center")
        local dirLbl = { up="UP", down="DOWN", left="LEFT", right="RIGHT" }
        local n, bw = #MG.seq, 76
        local startX = math.floor(320 - (n * (bw + 10) - 10) * 0.5)
        for i, d in ipairs(MG.seq) do
            local bx = startX + (i - 1) * (bw + 10)
            local done, cur = (i < MG.seq_idx), (i == MG.seq_idx)
            love.graphics.setColor(done and PAL.console or (cur and PAL.amber or PAL.floor)); love.graphics.rectangle("fill", bx, 232, bw, 56)
            love.graphics.setColor(cur and PAL.text or PAL.bevel); love.graphics.rectangle("line", bx, 232, bw, 56)
            setFont("main"); love.graphics.setColor((done or cur) and PAL.void or PAL.text)
            love.graphics.printf(dirLbl[d] or d, bx, 250, bw, "center")
        end
    elseif MG.kind == "PRESSURE" then
        love.graphics.setColor(PAL.cyan)
        love.graphics.printf(string.format("Tap/Hold [%s] to keep pressure in GREEN band!  Time: %.1fs", S.keyName("a"), MG.press_time or 0), 56, 174, 528, "center")
        love.graphics.setColor(PAL.floor);   love.graphics.rectangle("fill", 80, 224, 480, 42)
        love.graphics.setColor(PAL.console); love.graphics.rectangle("fill", 80 + 480 * MG.winStart, 224, 480 * (MG.winEnd - MG.winStart), 42)
        love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 80, 224, 480, 42)
        love.graphics.setColor(PAL.amber);   love.graphics.rectangle("fill", 80 + 480 * S.clamp(MG.pressure or 0.5, 0, 1) - 5, 216, 10, 58)
        setFont("sm"); love.graphics.setColor(PAL.specular); love.graphics.printf("SEAL PROGRESS:", 80, 294, 140, "left")
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 210, 294, 350, 18)
        love.graphics.setColor(PAL.console); love.graphics.rectangle("fill", 210, 294, 350 * S.clamp((MG.press_prog or 0) / (MG.press_need or 2.3), 0, 1), 18)
        love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 210, 294, 350, 18)
    else
        love.graphics.setColor(PAL.cyan)
        love.graphics.printf(string.format("Tap [%s] inside the GREEN zone!  Locks left: %d", S.keyName("a"), MG.locks), 56, 178, 528, "center")
        love.graphics.setColor(PAL.floor);   love.graphics.rectangle("fill", 80, 240, 480, 46)
        love.graphics.setColor(PAL.console); love.graphics.rectangle("fill", 80 + 480 * MG.winStart, 240, 480 * (MG.winEnd - MG.winStart), 46)
        love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 80, 240, 480, 46)
        love.graphics.setColor(PAL.amber);   love.graphics.rectangle("fill", 80 + 480 * MG.needle - 4, 228, 8, 70)
    end
    setFont("main")
end

function UI.drawCommsHail()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(20, 16, 600, 448, PAL.brass, 0.97)
    local pIdx = S.HailUI.cfg.wild and 6 or 7
    Assets.drawPortrait(pIdx, 38, 34, 1.06)
    setFont("lg"); love.graphics.setColor(PAL.warn); love.graphics.printf("DRADIS COMMS HAIL", 120, 30, 336, "left")
    setFont("main"); love.graphics.setColor(PAL.amber); love.graphics.printf("CONTACT: " .. S.HailUI.cfg.name, 120, 56, 336, "left")
    local msgH = wrapHeight("sm", S.HailUI.msg, 336)
    setFont("sm"); love.graphics.setColor(PAL.text); love.graphics.printf(S.HailUI.msg, 120, 80, 336, "left")
    love.graphics.setColor(PAL.amber); love.graphics.printf("CREDITS: " .. tostring(S.Game.credits or 0) .. " CR  |  FUEL: " .. tostring(S.Game.fuel), 120, 86 + msgH, 336, "left")

    local eShip = Assets.getEnemyShipSprite(S.HailUI.cfg.name, S.HailUI.cfg.isBoss)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 466, 34, 134, 78)
    love.graphics.setColor(PAL.warn);    love.graphics.rectangle("line", 466, 34, 134, 78)
    if eShip then
        local sw, sh = eShip:getDimensions(); local sc = math.min(122 / sw, 68 / sh)
        love.graphics.setColor(1, 1, 1, 1); love.graphics.draw(eShip, 533, 73, 0, sc, sc, sw * 0.5, sh * 0.5)
    end

    local bribe = math.floor((15 + S.Game.threat_lvl * 5) * S.getPriceMult())
    local opts = {
        "1. Action Stations! Lock Railgun, Missiles & PDCs",
        "2. Demand Surrender / Submit to Inspection",
        string.format("3. Negotiate / Bribe (-%d CR | Have: %d CR)", bribe, S.Game.credits or 0),
        (S.Game.a_idx == 1) and "4. Maverick Burn / Flee (0 Fuel, 0 Hull!)" or "4. Emergency Burn / Flee (-1 Fuel, -10 Hull)"
    }
    local curY = math.max(138, 114 + msgH)
    for i, o in ipairs(opts) do
        local rh = math.max(50, wrapHeight("main", "> " .. o, 540) + 22)
        local sel = (S.HailUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 38, curY, 564, rh)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 38, curY, 564, rh)
        setFont("main"); love.graphics.setColor(sel and PAL.amber or PAL.text)
        love.graphics.printf((sel and "> " or "  ") .. o, 50, curY + 12, 540, "left")
        curY = curY + rh + 10
    end
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("[%s]: Select  |  [%s]: Execute Order", S.keyName("move"), S.keyName("a")), 38, 434, 564, "center")
    setFont("main")
end

-- ============================================================================
-- 2D TOP-DOWN SPACE DOGFIGHT RENDERER (ASTEROIDS, MASTIFF, FACTION FLEETS, DRADIS!)
-- ============================================================================
-- ============================================================================
-- VERTICAL SPACE HAZARD GAUNTLET RENDERER
-- ============================================================================
function UI.drawHazardGauntlet()
    local HG = S.HazardGauntlet
    if not HG then return end
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    for i = 1, 60 do
        local sx = (i * 97) % VW
        local sy = ((i * 61) + math.floor(S.global_time * 160)) % VH
        love.graphics.setColor((i % 4 == 0) and PAL.cyan_dim or PAL.steel_hi)
        love.graphics.rectangle("fill", sx, sy, 2, 2)
    end

    for _, hz in ipairs(HG.hazards) do
        if hz.kind == "ROCK" then
            love.graphics.setColor(0.32, 0.30, 0.28, 1); love.graphics.circle("fill", hz.x, hz.y, hz.r)
            love.graphics.setColor(PAL.void); love.graphics.circle("line", hz.x, hz.y, hz.r)
        elseif hz.kind == "MINE" then
            love.graphics.setColor(PAL.warn); love.graphics.circle("fill", hz.x, hz.y, hz.r)
            love.graphics.setColor(PAL.amber); love.graphics.circle("line", hz.x, hz.y, hz.r + 3)
        else
            love.graphics.setColor(PAL.cyan); love.graphics.rectangle("fill", hz.x - 10, hz.y - 10, 20, 20)
            love.graphics.setColor(PAL.amber); love.graphics.rectangle("line", hz.x - 10, hz.y - 10, 20, 20)
        end
    end

    for _, pk in ipairs(HG.pickups) do
        local col = (pk.kind == "CR") and PAL.amber or ((pk.kind == "FUEL") and PAL.cyan or PAL.console)
        love.graphics.setColor(col); love.graphics.circle("fill", pk.x, pk.y, 9)
        setFont("xs"); love.graphics.setColor(PAL.void)
        love.graphics.printf(pk.kind == "CR" and "$" or (pk.kind == "FUEL" and "F" or "+"), pk.x - 8, pk.y - 6, 16, "center")
    end

    for _, b in ipairs(HG.bullets) do
        love.graphics.setColor(PAL.cyan); love.graphics.rectangle("fill", b.x - 2, b.y - 8, 4, 16)
    end

    local pShip = Assets.ships.corvette
    if pShip then
        local pw, ph = pShip:getDimensions()
        if HG.dodge_t > 0 then love.graphics.setColor(0.55, 0.94, 1.0, 0.90)
        elseif HG.hit_flash > 0 then love.graphics.setColor(PAL.warn)
        else love.graphics.setColor(1, 1, 1, 1) end
        love.graphics.draw(pShip, HG.px, HG.py, -math.pi * 0.5, 0.50, 0.50, pw * 0.5, ph * 0.5)
    end

    drawPanel(10, 8, VW - 20, 44, PAL.brass, 0.92)
    setFont("sm"); love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("%s  |  CLEAR IN: %.1fs", HG.title, math.max(0, HG.time_left)), 20, 14, 340, "left")
    love.graphics.setColor(PAL.cyan)
    love.graphics.printf(string.format("HULL %d | SHD %d | +%dCR +%dF",
        math.ceil(S.Game.ship.hull), math.ceil(HG.shield), HG.cr_gained, HG.fuel_gained), 360, 14, 260, "right")
    setFont("xs"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(string.format("[%s]: Strafe | [%s]: Fire Railgun | [%s]: Dodge Burn",
        S.keyName("move"), S.keyName("a"), S.keyName("roll")), 20, 32, VW - 40, "center")
    setFont("main")
end

-- ============================================================================
-- 2D TOP-DOWN SPACE DOGFIGHT RENDERER (3x ARENA, MULTI-SHIP, TURRETS, HAILS!)
-- ============================================================================
function UI.drawSpaceCombat()
    local SC = S.SpaceCombat
    if not SC or not SC.p then return end
    local p, e = SC.p, SC.enemy
    local camX, camY = math.floor(SC.cam.x), math.floor(SC.cam.y)

    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    for i = 1, 72 do
        local sx = ((i * 89) - math.floor(camX * 0.35)) % VW
        local sy = ((i * 53) - math.floor(camY * 0.35)) % VH
        love.graphics.setColor((i % 5 == 0) and PAL.cyan_dim or PAL.steel_hi)
        love.graphics.rectangle("fill", sx, sy, (i % 4 == 0) and 2 or 1, (i % 4 == 0) and 2 or 1)
    end

    local fovZ = S.getSpaceFOVZoom()
    love.graphics.push()
    love.graphics.scale(fovZ, fovZ)
    love.graphics.translate(-camX, -camY)

    love.graphics.setColor(PAL.cyan_dim[1], PAL.cyan_dim[2], PAL.cyan_dim[3], 0.20)
    love.graphics.circle("line", SC.aw * 0.5, SC.ah * 0.5, 340)
    love.graphics.circle("line", SC.aw * 0.5, SC.ah * 0.5, 680)
    love.graphics.rectangle("line", 14, 14, SC.aw - 28, SC.ah - 28)

    for _, ast in ipairs(SC.asteroids) do
        love.graphics.setColor(0.24, 0.24, 0.26, 1); love.graphics.circle("fill", ast.x, ast.y, ast.r)
        love.graphics.setColor(0.36, 0.35, 0.34, 1); love.graphics.circle("fill", ast.x - ast.r * 0.18, ast.y - ast.r * 0.18, ast.r * 0.65)
        love.graphics.setColor(0.14, 0.14, 0.16, 1); love.graphics.circle("fill", ast.x + ast.r * 0.25, ast.y + ast.r * 0.18, ast.r * 0.24)
        love.graphics.setColor(PAL.void); love.graphics.circle("line", ast.x, ast.y, ast.r)
    end

    for _, tr in ipairs(SC.turrets or {}) do
        if tr.telegraph_t > 0 then
            love.graphics.setColor(PAL.warn[1], PAL.warn[2], PAL.warn[3], 0.45)
            love.graphics.line(tr.x, tr.y, tr.x + math.cos(tr.ang) * 260, tr.y + math.sin(tr.ang) * 260)
        end
        love.graphics.setColor(tr.hit_flash > 0 and PAL.amber or PAL.steel_hi)
        love.graphics.circle("fill", tr.x, tr.y, 13)
        love.graphics.setColor(PAL.warn); love.graphics.setLineWidth(3)
        love.graphics.line(tr.x, tr.y, tr.x + math.cos(tr.ang) * 18, tr.y + math.sin(tr.ang) * 18)
        love.graphics.setLineWidth(1)
    end

    love.graphics.setColor(PAL.amber[1], PAL.amber[2], PAL.amber[3], 0.80)
    love.graphics.setLineWidth(2)
    local pts = {}
    for i = 0, 10 do
        local a = (p.ang - 0.55) + 1.10 * (i / 10)
        table.insert(pts, p.x + math.cos(a) * 34); table.insert(pts, p.y + math.sin(a) * 34)
    end
    love.graphics.line(pts); love.graphics.setLineWidth(1)

    local pShip = Assets.ships.corvette
    if pShip then
        local pw, ph = pShip:getDimensions()
        if p.boost_t > 0 then love.graphics.setColor(0.55, 0.94, 1.0, 0.92)
        elseif p.hit_flash > 0 then love.graphics.setColor(PAL.warn)
        else love.graphics.setColor(1, 1, 1, 1) end
        love.graphics.draw(pShip, p.x, p.y, p.ang, 0.52, 0.52, pw * 0.5, ph * 0.5)
    end

    for _, en in ipairs(SC.enemies or {}) do
        if en.hull > 0 then
            local eShip = Assets.getEnemyShipSprite(en.name, en.isBoss, en.faction)
            if eShip then
                local ew, eh = eShip:getDimensions()
                local sc = en.primary and 0.62 or 0.45
                if en.emp_t > 0 then love.graphics.setColor(PAL.cyan)
                elseif en.hit_flash > 0 then love.graphics.setColor(PAL.amber)
                else love.graphics.setColor(1, 1, 1, 1) end
                love.graphics.draw(eShip, en.x, en.y, en.ang, sc, sc, ew * 0.5, eh * 0.5)
            end
            if not en.primary then
                love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", en.x - 18, en.y - 26, 36, 4)
                love.graphics.setColor(PAL.warn); love.graphics.rectangle("fill", en.x - 18, en.y - 26, 36 * (en.hull / math.max(1, en.max_hull)), 4)
            end
        end
    end

    if e and e.hull > 0 then
        love.graphics.setColor(PAL.amber)
        love.graphics.line(e.x - 28, e.y - 20, e.x - 28, e.y - 28, e.x - 20, e.y - 28)
        love.graphics.line(e.x + 28, e.y - 20, e.x + 28, e.y - 28, e.x + 20, e.y - 28)
        love.graphics.line(e.x - 28, e.y + 20, e.x - 28, e.y + 28, e.x - 20, e.y + 28)
        love.graphics.line(e.x + 28, e.y + 20, e.x + 28, e.y + 28, e.x + 20, e.y + 28)
    end

    for _, b in ipairs(SC.bullets) do
        love.graphics.setColor(b.friendly and PAL.cyan or PAL.warn); love.graphics.setLineWidth(3)
        love.graphics.line(b.x, b.y, b.x - b.vx * 0.035, b.y - b.vy * 0.035); love.graphics.setLineWidth(1)
        love.graphics.setColor(PAL.text); love.graphics.circle("fill", b.x, b.y, 2)
    end
    for _, tp in ipairs(SC.torps) do
        love.graphics.setColor(tp.friendly and PAL.amber or PAL.warn); love.graphics.circle("fill", tp.x, tp.y, 4.5)
        love.graphics.setColor(PAL.text); love.graphics.circle("fill", tp.x, tp.y, 2)
    end
    for _, sp in ipairs(SC.sparks) do
        love.graphics.setColor(sp.col); love.graphics.rectangle("fill", sp.x, sp.y, 3, 3)
    end
    love.graphics.pop()

    if e and e.hull > 0 then
        local sx, sy = e.x - camX, e.y - camY
        if sx < 20 or sx > VW - 20 or sy < 70 or sy > VH - 60 then
            local ix = S.clamp(sx, 24, VW - 24)
            local iy = S.clamp(sy, 76, VH - 66)
            love.graphics.setColor(PAL.warn); love.graphics.circle("fill", ix, iy, 6)
            love.graphics.setColor(PAL.amber); love.graphics.circle("line", ix, iy, 9)
        end
    end

    drawPanel(8, 6, 218, 64, PAL.brass, 0.94)
    Assets.drawPortrait(0, 13, 12, 0.8125)
    local maxH = S.getShipMaxHull()
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 70, 12, 148, 13)
    love.graphics.setColor(PAL.warn);    love.graphics.rectangle("fill", 70, 12, 148 * S.clamp(S.Game.ship.hull / maxH, 0, 1), 13)
    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 70, 29, 148, 10)
    love.graphics.setColor(PAL.cyan);    love.graphics.rectangle("fill", 70, 29, 148 * S.clamp(p.shield / math.max(1, p.max_shield), 0, 1), 10)
    setFont("xs"); love.graphics.setColor(PAL.text)
    love.graphics.printf(string.format("HULL %d/%d  SHD %d", math.ceil(S.Game.ship.hull), maxH, math.ceil(p.shield)), 70, 46, 148, "left")

    if e then
        drawPanel(236, 6, 276, 44, PAL.warn, 0.94)
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("%s (%s)", e.name, e.faction or "HOSTILE"), 244, 10, 260, "center")
        love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 248, 30, 252, 12)
        love.graphics.setColor(PAL.warn);    love.graphics.rectangle("fill", 248, 30, 252 * S.clamp(e.hull / math.max(1, e.max_hull), 0, 1), 12)
    end

    local rx, ry, rr = VW - 58, 56, 46
    love.graphics.setColor(0.04, 0.08, 0.09, 0.92); love.graphics.circle("fill", rx, ry, rr)
    love.graphics.setColor(PAL.brass); love.graphics.setLineWidth(2); love.graphics.circle("line", rx, ry, rr); love.graphics.setLineWidth(1)
    love.graphics.setColor(PAL.console[1], PAL.console[2], PAL.console[3], 0.35); love.graphics.circle("line", rx, ry, rr * 0.5)
    local swAng = (S.global_time * 2.2) % 6.28
    love.graphics.line(rx, ry, rx + math.cos(swAng) * rr, ry + math.sin(swAng) * rr)
    local function blip(wx, wy, col, sz)
        local bx = rx + ((wx / SC.aw) - 0.5) * (rr * 1.75)
        local by = ry + ((wy / SC.ah) - 0.5) * (rr * 1.75)
        love.graphics.setColor(col); love.graphics.circle("fill", bx, by, sz)
    end
    for _, ast in ipairs(SC.asteroids) do blip(ast.x, ast.y, PAL.muted, 1.5) end
    for _, tr in ipairs(SC.turrets or {}) do blip(tr.x, tr.y, PAL.amber, 2) end
    for _, en in ipairs(SC.enemies or {}) do if en.hull > 0 then blip(en.x, en.y, PAL.warn, en.primary and 3.5 or 2.5) end end
    blip(p.x, p.y, PAL.console, 3)

    local acts = {
        { key = S.keyName("roll"), lbl = "BOOST", rdy = (p.boost_cd <= 0), cd = p.boost_cd },
        { key = S.keyName("lock"), lbl = "LOCK",  rdy = true, cd = 0 },
        { key = S.keyName("abil"), lbl = "SALVO", rdy = (p.spec_cd <= 0),  cd = p.spec_cd }
    }
    for i, a in ipairs(acts) do
        local bx, by = VW - 224 + (i - 1) * 72, VH - 58
        drawPanel(bx, by, 66, 50, a.rdy and PAL.amber or PAL.bevel, 0.94)
        setFont("xs"); love.graphics.setColor(a.rdy and PAL.amber or PAL.muted)
        love.graphics.printf("[" .. a.key .. "]", bx, by + 6, 66, "center")
        setFont("sm"); love.graphics.setColor(a.rdy and PAL.text or PAL.muted)
        love.graphics.printf(a.rdy and a.lbl or string.format("%ds", math.ceil(a.cd)), bx, by + 24, 66, "center")
    end

    setFont("xs"); love.graphics.setColor(PAL.specular)
    love.graphics.printf(string.format("[%s] RAILGUN | FOV:%d%% | %s", S.keyName("a"), math.floor((1/fovZ)*100), SC.log or ""), 12, VH - 24, 395, "left")

    if SC.phase == "SURRENDER_HAIL" then
        love.graphics.setColor(0.03, 0.04, 0.05, 0.72); love.graphics.rectangle("fill", 0, 0, VW, VH)
        drawPanel(70, 120, 500, 224, PAL.amber, 0.98)
        setFont("lg"); love.graphics.setColor(PAL.amber)
        love.graphics.printf("INCOMING SURRENDER HAIL", 90, 134, 460, "center")
        setFont("sm"); love.graphics.setColor(PAL.text)
        love.graphics.printf(string.format("%s is venting atmosphere and broadcasting surrender on all channels. Hold fire and accept their cargo, or ignore the hail and destroy them?",
            (SC.enemies[1] and SC.enemies[1].name) or "Hostile vessel"), 90, 170, 460, "left")
        local opts = {
            "1. ACCEPT SURRENDER (Clean payout, preserve faction standing)",
            "2. IGNORE HAIL & DESTROY THEM (+35% salvage, -1 Faction Rep)"
        }
        for i, txt in ipairs(opts) do
            local oy = 236 + (i - 1) * 36
            local sel = (SC.hail_cursor == i)
            love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 90, oy, 460, 30)
            love.graphics.setColor(sel and PAL.amber or PAL.bevel); love.graphics.rectangle("line", 90, oy, 460, 30)
            love.graphics.setColor(sel and PAL.amber or PAL.text)
            love.graphics.printf((sel and "> " or "  ") .. txt, 98, oy + 7, 444, "left")
        end
        setFont("xs"); love.graphics.setColor(SC.hail_lock_t > 0 and PAL.warn or PAL.console)
        love.graphics.printf(SC.hail_lock_t > 0 and "WEAPONS LOCKOUT... STAND BY" or string.format("[%s]: Choose | [%s]: Confirm", S.keyName("move"), S.keyName("a")), 90, 318, 460, "center")
    elseif SC.phase == "VICTORY_ANIM" or SC.phase == "DEFEAT_ANIM" then
        local col = (SC.phase == "VICTORY_ANIM") and PAL.console or PAL.warn
        drawPanel(90, 165, 460, 136, col, 0.96)
        setFont("lg"); love.graphics.setColor(col)
        love.graphics.printf(SC.outcome_title or "ENGAGEMENT COMPLETE", 108, 182, 424, "center")
        setFont("sm"); love.graphics.setColor(PAL.text)
        love.graphics.printf(SC.outcome_sub or "", 108, 218, 424, "center")
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(SC.phase_t >= 0.8 and string.format("[%s] Continue", S.keyName("a")) or "...", 108, 268, 424, "center")
    end
    setFont("main")
end

function UI.drawPauseMenu()
    love.graphics.setColor(0.03, 0.04, 0.05, 0.88); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(20, 14, 600, 452, PAL.brass, 0.98)
    local sc = S.getShipClass()

    if S.PauseUI.tab == "ROSTER" then
        local nCab = S.getCabinCount()
        setFont("lg"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("%s CABINS (%d) ([%s] Back)", sc.name, nCab, S.keyName("b")), 36, 24, 568, "left")
        local rowH = (nCab >= 6) and 48 or 54
        for i = 1, nCab do
            local y = 58 + (i - 1) * (rowH + 4); local cab = S.Game.cabins and S.Game.cabins[i]
            love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 36, y, 568, rowH)
            love.graphics.setColor(PAL.bevel);   love.graphics.rectangle("line", 36, y, 568, rowH)
            if cab and cab.state == "OCCUPIED" and cab.crew and cab.crew.alive then
                local c = cab.crew; local rdef = Data.ROLE_DEFS[c.role_id]
                Assets.drawPortrait(c.portrait_idx or rdef.portrait_idx or 12, 42, y + 3, (rowH - 6) / 64)
                setFont("main"); love.graphics.setColor(c.injured and PAL.warn or PAL.text)
                love.graphics.printf(string.format("C%d [%s R%d]: %s | Sal:%d CR", i, c.role_name, c.rank or 1, c.short, c.salary), 96, y + 4, 498, "left")
                setFont("xs"); love.graphics.setColor(PAL.specular)
                love.graphics.printf(c.trait.name .. " -- " .. rdef.ship_perk .. " | " .. (c.injured and "INJURED" or (c.hp .. "HP")), 96, y + 26, 498, "left")
            elseif cab and cab.state == "KIA" then
                setFont("main"); love.graphics.setColor(PAL.warn)
                love.graphics.printf(string.format("C%d [IN MEMORIAM]: %s (%s) -- KIA", i, cab.fallen_name or "Fallen", cab.fallen_role or ""), 50, y + 14, 540, "left")
            else
                setFont("main"); love.graphics.setColor(PAL.muted)
                love.graphics.printf(string.format("C%d [EMPTY BERTH]: Hire at any Hub Cantina!", i), 50, y + 14, 540, "left")
            end
        end
        setFont("sm"); love.graphics.setColor(PAL.amber)
        love.graphics.printf(string.format("PAYROLL: %d CR/job | CREDITS: %d CR | FALLEN: %d KIA", S.getTotalCrewSalary(), S.Game.credits or 0, #S.Game.fallen), 36, 434, 568, "left")
        setFont("main"); return

    elseif S.PauseUI.tab == "FACTIONS" then
        setFont("lg"); love.graphics.setColor(PAL.cyan)
        love.graphics.printf(string.format("7-FACTION STANDING ([%s] Back)", S.keyName("b")), 36, 24, 568, "left")
        for i, fid in ipairs(Data.FACTION_ORDER) do
            local f, r = Data.FACTIONS[fid], S.getRep(fid); local y = 62 + (i - 1) * 54
            love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 36, y, 568, 48)
            love.graphics.setColor(f.col);       love.graphics.rectangle("line", 36, y, 568, 48)
            setFont("main"); love.graphics.setColor(f.col); love.graphics.printf(string.format("%s (%+d)", f.name, r), 48, y + 5, 240, "left")
            local status = (r >= 2 and "ALLY (-10%)") or (r == 1 and "FRIENDLY") or (r == 0 and "NEUTRAL") or (r == -1 and "WARY") or "HOSTILE!"
            love.graphics.setColor(r <= -2 and PAL.warn or (r >= 2 and PAL.console or PAL.text))
            love.graphics.printf(status, 310, y + 5, 282, "right")
            setFont("xs"); love.graphics.setColor(PAL.specular); love.graphics.printf(f.desc, 48, y + 27, 544, "left")
        end
        setFont("main"); return

    elseif S.PauseUI.tab == "RELICS" then
        setFont("lg"); love.graphics.setColor(PAL.cyan)
        love.graphics.printf(string.format("SHIP MODS & RELICS ([%s] Back)", S.keyName("b")), 36, 24, 568, "left")
        if #S.Game.relics == 0 then
            setFont("main"); love.graphics.setColor(PAL.muted); love.graphics.printf("No mods installed yet. Buy at Drydocks or loot Breaches!", 36, 92, 568, "left")
        else
            for i, r in ipairs(S.Game.relics) do
                if i <= 7 then
                    local y = 66 + (i - 1) * 52
                    love.graphics.setColor(PAL.bg_dark); love.graphics.rectangle("fill", 36, y, 568, 46)
                    love.graphics.setColor(PAL.brass);   love.graphics.rectangle("line", 36, y, 568, 46)
                    setFont("main"); love.graphics.setColor(PAL.amber); love.graphics.printf(r.name, 48, y + 5, 544, "left")
                    setFont("xs");   love.graphics.setColor(PAL.text);  love.graphics.printf(r.desc, 48, y + 26, 544, "left")
                end
            end
        end
        setFont("main"); return
    end

    setFont("lg"); love.graphics.setColor(PAL.amber)
    love.graphics.printf("PAUSED // " .. sc.name .. " (" .. sc.class_name .. ")", 36, 24, 486, "left")
    Assets.drawPortrait(0, 536, 22, 1.0)
    setFont("sm"); love.graphics.setColor(PAL.text)
    local debtStr = S.Game.loan_paid_off and "DEBT FREE" or (tostring(S.Game.loan_balance or 0) .. " CR")
    love.graphics.printf(string.format("LV.%d | CR:%d | JOBS:%d | PAY:%d/j | LOAN: %s",
        S.Game.level or 1, S.Game.credits or 0, S.Game.contracts_done, S.getTotalCrewSalary(), debtStr), 36, 52, 490, "left")
    love.graphics.setColor(PAL.cyan)
    love.graphics.printf("LOC: " .. Data.HUBS[S.Game.hub_idx].planet .. " // " .. World.getCurrentRoomName(), 36, 74, 490, "left")

    setFont("main")
    local pts = S.Game.stat_points or 0
    local opts = {
        "1. Resume Game",
        "2. Captain Level & RPG Stats" .. (pts > 0 and ("  [+" .. pts .. " PTS!]") or ""),
        "3. Ship Cabins (" .. S.getCabinCount() .. ") & Fallen Wall",
        "4. 7-Faction Political Standing",
        "5. Installed Ship Mods (" .. #S.Game.relics .. ")",
        "6. Controls & Button Schematic",
        "7. Procedural Audio SFX: " .. (SFX.enabled and "ON" or "MUTED"),
        "8. Reload Last Hub Checkpoint",
        "9. Save & Return to Main Menu"
    }
    for i, o in ipairs(opts) do
        local y = 102 + (i - 1) * 39; local sel = (S.PauseUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 36, y, 568, 34)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 36, y, 568, 34)
        love.graphics.setColor(sel and PAL.amber or ((i == 2 and pts > 0) and PAL.console or PAL.text))
        love.graphics.printf((sel and "> " or "  ") .. o, 48, y + 7, 544, "left")
    end
end

function UI.drawFailState()
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, VH)
    drawPanel(28, 38, 584, 404, PAL.warn, 0.98)
    setFont("lg"); love.graphics.setColor(PAL.warn); love.graphics.printf("RUN ENDED // " .. S.FailUI.title, 44, 56, 552, "left")
    local descH = wrapHeight("main", S.FailUI.desc, 552)
    setFont("main"); love.graphics.setColor(PAL.text); love.graphics.printf(S.FailUI.desc, 44, 100, 552, "left")
    love.graphics.setColor(PAL.amber)
    love.graphics.printf(string.format("HAUL: Lv.%d | %d Jobs | T%d | %d CR | %d KIA",
        S.Game.level or 1, S.Game.contracts_done, S.Game.threat_lvl, S.Game.total_credits_earned or 0, #S.Game.fallen), 44, math.max(180, 120 + descH), 552, "left")
    local opts = { "[" .. S.keyName("a") .. "] Reload Last Hub Checkpoint", "[" .. S.keyName("b") .. "] Return to Main Menu / New Run" }
    for i, o in ipairs(opts) do
        local y = 276 + (i - 1) * 64; local sel = (S.FailUI.cursor == i)
        love.graphics.setColor(sel and PAL.floor or PAL.bg_dark); love.graphics.rectangle("fill", 44, y, 552, 50)
        love.graphics.setColor(sel and PAL.amber or PAL.bevel);   love.graphics.rectangle("line", 44, y, 552, 50)
        love.graphics.setColor(sel and PAL.amber or PAL.text);    love.graphics.printf((sel and "> " or "  ") .. o, 58, y + 14, 524, "left")
    end
end

function UI.drawTransitionOverlay()
    local T = S.Transition
    if not T.active or T.fade <= 0.01 then return end
    local f = S.clamp(T.fade, 0, 1)
    local barH = math.floor((VH * 0.52) * f)
    love.graphics.setColor(PAL.void[1], PAL.void[2], PAL.void[3], math.min(1, f * 1.15)); love.graphics.rectangle("fill", 0, 0, VW, VH)
    love.graphics.setColor(PAL.void); love.graphics.rectangle("fill", 0, 0, VW, barH); love.graphics.rectangle("fill", 0, VH - barH, VW, barH)
    if f > 0.1 and f < 0.95 then
        love.graphics.setColor(PAL.brass); love.graphics.setLineWidth(2)
        love.graphics.line(0, barH, VW, barH); love.graphics.line(0, VH - barH, VW, VH - barH); love.graphics.setLineWidth(1)
    end
end

return UI
