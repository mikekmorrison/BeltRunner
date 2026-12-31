-- ============================================================================
-- src/combat.lua -- v5.3 HD Credits Economy, 3 Minigames, Shipyard & Star Chart
-- ============================================================================

local Data  = require("src.data")
local S     = require("src.state")
local SFX   = require("src.sfx")
local Save  = require("src.save")
local World = require("src.world")
local AI    = require("src.ai")

local Combat = {}

function Combat.spawnSpark(x, y, col, count)
    local E = S.Explore
    if not E or not E.sparks then return end
    for i = 1, (count or 5) do
        table.insert(E.sparks, {
            x = x, y = y,
            vx = (math.random() - 0.5) * 180,
            vy = (math.random() - 0.5) * 180,
            life = 0.24 + math.random() * 0.16,
            col = col
        })
    end
end

function Combat.spawnDust(x, y)
    local E = S.Explore
    if not E or not E.dust then return end
    table.insert(E.dust, {
        x = x + (math.random() - 0.5) * 8,
        y = y + 6,
        vx = (math.random() - 0.5) * 18,
        vy = -6 - math.random() * 12,
        life = 0.26,
        max_l = 0.26
    })
    if #E.dust > 36 then table.remove(E.dust, 1) end
end

function Combat.spawnCasing(x, y, dx, dy)
    local E = S.Explore
    if not E or not E.casings then return end
    local side = (math.random() < 0.5) and 1 or -1
    table.insert(E.casings, {
        x = x, y = y - 6,
        vx = -dy * side * (45 + math.random() * 35) + (math.random() - 0.5) * 20,
        vy = dx * side * (45 + math.random() * 35) - 25,
        life = 4.5, t = 0
    })
    if #E.casings > 42 then table.remove(E.casings, 1) end
end

function Combat.addFloatText(x, y, text, col)
    local E = S.Explore
    if not E or not E.float_txt then return end
    table.insert(E.float_txt, { x = x, y = y, text = text, col = col or Data.PAL.text, life = 0.95 })
end

local function awardEnemyKillXP(e, owner_crew)
    local xp = (e.etype == "BOSS") and 65 or ((e.etype == "GRUNT") and 18 or 26)
    S.grantXP(xp, true)
    if owner_crew and owner_crew.alive then
        owner_crew.kills = (owner_crew.kills or 0) + 1
        local newRank = 1 + math.floor(owner_crew.kills / 4)
        if newRank > (owner_crew.rank or 1) then
            owner_crew.rank = newRank
            owner_crew.max_hp = owner_crew.max_hp + 10
            owner_crew.hp = math.min(owner_crew.max_hp, owner_crew.hp + 10)
            Combat.addFloatText(e.x, e.y - 24, owner_crew.first .. " RANK " .. newRank .. "!", Data.PAL.console)
        end
    end
end

function Combat.useMedStim()
    local E = S.Explore
    local p = E and E.player
    if not p then return false end
    if (S.Game.med_stims or 0) <= 0 then
        SFX.play("ui_back")
        S.setStatusMsg("No Med-Stims left! Buy at Drydock or craft in Ship Medbay.", 2.6)
        return false
    end
    local needsHeal = (p.hp < p.max_hp)
    local nearDowned = nil
    for _, s in ipairs(E.squad) do
        if not s.dead_in_op and (s.bleedout > 0 or s.hp < s.max_hp * 0.85) then
            needsHeal = true
            if s.bleedout > 0 then nearDowned = s end
        end
    end
    if not needsHeal then
        SFX.play("ui_back")
        S.setStatusMsg("Vitals already at 100%! Save your Med-Stim.", 2.0)
        return false
    end

    S.Game.med_stims = S.Game.med_stims - 1
    p.hp = math.min(p.max_hp, p.hp + 55)
    S.Game.captain_hp = p.hp
    p.shield = math.min(p.max_shield, p.shield + 15)
    SFX.play("heal")
    Combat.spawnSpark(p.x, p.y, Data.PAL.console, 14)
    Combat.addFloatText(p.x, p.y - 18, "+55 MED-STIM!", Data.PAL.console)

    if nearDowned then
        nearDowned.bleedout = 0
        nearDowned.hp = math.floor(nearDowned.max_hp * 0.55)
        Combat.addFloatText(nearDowned.x, nearDowned.y - 18, "STIM REVIVE!", Data.PAL.console)
    end
    S.setStatusMsg(string.format("MED-STIM USED! +55 HP (%d Stims left)", S.Game.med_stims), 2.5)
    Save.writeDisk(true)
    return true
end

function Combat.useTraumaKit()
    local E = S.Explore
    local p = E and E.player
    if not p then return false end
    if (S.Game.trauma_kits or 0) <= 0 then
        SFX.play("ui_back"); S.setStatusMsg("No Trauma Kits in Field Kit!", 2.2); return false
    end
    S.Game.trauma_kits = S.Game.trauma_kits - 1
    p.hp = p.max_hp; S.Game.captain_hp = p.hp; p.shield = p.max_shield
    for _, s in ipairs(E.squad) do
        if not s.dead_in_op then
            s.bleedout = 0; s.hp = s.max_hp; s.ref.injured = false
            Combat.spawnSpark(s.x, s.y, Data.PAL.console, 12)
        end
    end
    SFX.play("fanfare")
    Combat.spawnSpark(p.x, p.y, Data.PAL.console, 20)
    Combat.addFloatText(p.x, p.y - 18, "FULL TRAUMA RECOVERY!", Data.PAL.console)
    S.setStatusMsg(string.format("TRAUMA KIT DEPLOYED! Full squad healed (%d Kits left)", S.Game.trauma_kits), 2.8)
    Save.writeDisk(true)
    return true
end

function Combat.startDodgeRoll(vx, vy)
    local E = S.Explore
    local p = E.player
    if p.roll_t > 0 or p.roll_cd > 0 then return false end
    local rdx, rdy = vx, vy
    if rdx == 0 and rdy == 0 then rdx, rdy = p.dx, p.dy end
    if rdx == 0 and rdy == 0 then rdy = 1 end
    local len = math.sqrt(rdx * rdx + rdy * rdy)
    p.roll_dx, p.roll_dy = rdx / len, rdy / len
    p.roll_t = 0.34
    p.roll_cd = math.max(0.10, 0.24 - S.getStat("REFLEX") * 0.02)
    SFX.play("ui_move", 0.3)
    for k = 1, 5 do Combat.spawnDust(p.x, p.y) end
    return true
end

local function damageCoverAt(px, py, dmg)
    local E = S.Explore
    if not E or not E.map then return end
    if S.Game.map_id ~= "HUB_DUNGEON" and S.Game.map_id ~= "BOARDING" and S.Game.map_id ~= "SLUM_HIDEOUT" and S.Game.map_id ~= "MARS_LOCKUP" and S.Game.map_id ~= "MARS_SHAFT" then return end
    local c = math.floor(px / Data.TILE_S) + 1
    local r = math.floor(py / Data.TILE_S) + 1
    if r >= 1 and r <= E.rows and c >= 1 and c <= E.cols and E.map[r][c] == 2 then
        local key = r .. "_" .. c
        local hp = (E.cover_hp[key] or 45) - dmg
        E.cover_hp[key] = hp
        if hp <= 0 then
            E.map[r][c] = 14; E.cover_hp[key] = nil
            SFX.play("hit", 0.25)
            Combat.spawnSpark((c - 0.5) * Data.TILE_S, (r - 0.5) * Data.TILE_S, Data.PAL.cover, 12)
        end
    end
end

function Combat.detonateBlast(gx, gy, radius, dmg)
    local E = S.Explore
    SFX.play("explosion", 0.15); S.addShake(5.5, 0.26); S.addFlash(Data.PAL.amber, 0.08); S.addHitstop(0.035)
    Combat.spawnSpark(gx, gy, Data.PAL.amber, 24); Combat.spawnSpark(gx, gy, Data.PAL.warn, 12)

    if S.Game.map_id == "HUB_DUNGEON" or S.Game.map_id == "BOARDING" or S.Game.map_id == "SLUM_HIDEOUT" or S.Game.map_id == "MARS_LOCKUP" or S.Game.map_id == "MARS_SHAFT" then
        local cr0 = math.floor((gy - radius) / Data.TILE_S) + 1
        local cr1 = math.floor((gy + radius) / Data.TILE_S) + 1
        local cc0 = math.floor((gx - radius) / Data.TILE_S) + 1
        local cc1 = math.floor((gx + radius) / Data.TILE_S) + 1
        for r = math.max(2, cr0), math.min(E.rows - 1, cr1) do
            for c = math.max(2, cc0), math.min(E.cols - 1, cc1) do
                if E.map[r][c] == 2 then
                    local tx, ty = (c - 0.5) * Data.TILE_S, (r - 0.5) * Data.TILE_S
                    if S.dist2d(tx, ty, gx, gy) <= radius * 0.85 then
                        E.map[r][c] = 14; Combat.spawnSpark(tx, ty, Data.PAL.cover, 8)
                    end
                end
            end
        end
    end

    for i = #E.enemies, 1, -1 do
        local e = E.enemies[i]
        if S.dist2d(e.x, e.y, gx, gy) <= radius then
            e.hp = e.hp - dmg; e.exposed_timer = 4.0; e.hit_flash = 0.14
            Combat.addFloatText(e.x, e.y - 16, "-" .. dmg, Data.PAL.amber)
            if e.hp <= 0 then
                awardEnemyKillXP(e, nil); table.remove(E.enemies, i)
                Combat.spawnSpark(e.x, e.y, Data.PAL.warn, 12)
            end
        end
    end

    for i = #E.barrels, 1, -1 do
        local br = E.barrels[i]
        if S.dist2d(br.x, br.y, gx, gy) <= radius then
            table.remove(E.barrels, i); Combat.detonateBlast(br.x, br.y, 116, 44); break
        end
    end
end

function Combat.triggerFailState(title, desc)
    S.clearComms(); SFX.play("death"); Save.updateHighScores()
    S.Game.scene = "FAIL_STATE"
    S.FailUI.title = title; S.FailUI.desc = desc; S.FailUI.cursor = 1; S.FailUI.lock_t = 0.65
end

function Combat.fireCaptainWeapon()
    local E = S.Explore
    local p = E.player
    if p.roll_t > 0 or p.overheated then return end
    local w = Data.WEAPONS[S.Game.weapon_idx]

    local h = Data.HERITAGES[S.Game.h_idx]
    local mkMult = 1 + (S.Game.weapon_mk[S.Game.weapon_idx] - 1) * 0.25
    local gunMult = 1.0 + S.getStat("GUNNERY") * 0.08
    local dmgMult = ((S.Game.c_idx == 2) and 1.15 or 1.0) * mkMult * gunMult
    local spreadMult = ((S.Game.c_idx == 2) and 0.70 or 1.0) * math.max(0.65, 1.0 - S.getStat("GUNNERY") * 0.04)
    local heatMult = h.heat_mul * (S.hasRelic("HEATSINK") and 0.70 or 1.0) * math.max(0.55, 1.0 - S.getStat("TECH") * 0.07)
    local critChance = S.getStat("REFLEX") * 0.05

    local smgMul = 1.0
    if w.id == "SMG" then
        p.smg_shots = math.min(18, (p.smg_shots or 0) + 1)
        -- Progressive ROF & damage falloff on sustained full-auto fire!
        local fatigue = (p.smg_shots - 1) / 17.0
        p.cd = w.cd * (1.0 + fatigue * 1.45)
        smgMul = 1.0 - fatigue * 0.45
    elseif w.id == "AR" then
        p.cd = (p.rampage_timer > 0) and 0.24 or w.cd
        if (p.burst_left or 0) <= 0 then p.burst_left = 2; p.burst_t = 0.068 end
    else
        p.cd = (p.rampage_timer > 0) and math.min(0.08, w.cd * 0.65) or w.cd
    end
    dmgMult = dmgMult * smgMul
    p.muzzle_t = 0.07
    p.recoil_t = 0.11 -- Visible gun kickback animation!
    Combat.spawnCasing(p.x, p.y, p.dx, p.dy)

    if w.heat > 0 and p.rampage_timer <= 0 then
        p.heat = p.heat + w.heat * heatMult
        if p.heat >= 100 then
            p.heat = 100; p.overheated = true; SFX.play("alarm")
            S.setStatusMsg("OVERHEAT! Release [" .. S.keyName("a") .. "] to vent rifle!", 2.0)
        end
    end

    if w.id == "AR" then SFX.play("ar_shot", 0.14)
    elseif w.id == "SG" then SFX.play("sg_shot", 0.10); S.addShake(3.2, 0.12)
    elseif w.id == "SMG" then SFX.play("smg_shot", 0.16)
    else SFX.play("pulse_shot", 0.10); S.addShake(2.2, 0.09) end

    local baseAng = math.atan2(p.dy, p.dx)
    for i = 1, w.pellets do
        local ang = baseAng + (math.random() - 0.5) * w.spread * spreadMult
        local isCrit = (math.random() < critChance)
        local finalDmg = math.ceil(w.dmg * dmgMult * (isCrit and 1.5 or 1.0))
        table.insert(E.bullets, {
            x = p.x + p.dx * 12, y = p.y + p.dy * 12,
            vx = math.cos(ang) * (w.pierce and 570 or 490),
            vy = math.sin(ang) * (w.pierce and 570 or 490),
            friendly = true, dmg = finalDmg, crit = isCrit,
            pierce = w.pierce, knock = w.knock, dist = 0
        })
    end
end

function Combat.triggerCaptainAbility()
    local E = S.Explore
    local p = E.player
    local ab = Data.ABILITIES[S.Game.ability_idx]
    local cdMult = math.max(0.55, 1.0 - S.getStat("TECH") * 0.07)

    if p.free_grenade and ab.id == "GRENADE" then p.free_grenade = false; p.ability_cd = 0
    elseif p.ability_cd > 0 then
        SFX.play("ui_back"); S.setStatusMsg(string.format("%s cooling (%ds)!", ab.name, math.ceil(p.ability_cd)), 1.6); return
    else p.ability_cd = ab.cd * cdMult end

    if ab.id == "GRENADE" then
        local gx, gy = p.x + p.dx * 144, p.y + p.dy * 144
        Combat.detonateBlast(gx, gy, 124, 48 + S.Game.threat_lvl * 5 + S.getStat("GUNNERY") * 5)
        S.setStatusMsg("FRAG OUT! Cover shattered & hostiles blasted!", 2.0)
    elseif ab.id == "HACK" then
        local dur = ((S.Game.c_idx == 4) and 5.0 or 4.0) + S.getStat("TECH") * 0.4
        SFX.play("hack"); S.addFlash(Data.PAL.cyan, 0.10)
        for i = #E.enemies, 1, -1 do
            local e = E.enemies[i]
            if S.dist2d(e.x, e.y, p.x, p.y) < 520 then
                e.stun_timer = dur; Combat.spawnSpark(e.x, e.y, Data.PAL.cyan, 10)
                if e.etype == "DRONE" then
                    e.hp = e.hp - (38 + S.getStat("TECH") * 6)
                    Combat.addFloatText(e.x, e.y - 16, "SHORTED!", Data.PAL.cyan)
                    if e.hp <= 0 then awardEnemyKillXP(e, nil); table.remove(E.enemies, i) end
                end
            end
        end
        S.setStatusMsg(string.format("MASS HACK! Hostiles stunned %.1fs!", dur), 2.2)
    elseif ab.id == "MEDIC" then
        SFX.play("heal")
        local healAmt = 45 + S.getStat("TECH") * 6
        p.hp = S.clamp(p.hp + healAmt, 0, p.max_hp); p.shield = p.max_shield
        for _, s in ipairs(E.squad) do
            if not s.dead_in_op then
                if s.bleedout > 0 then
                    s.bleedout = 0; s.hp = math.floor(s.max_hp * 0.55); s.ref.injured = true
                    Combat.addFloatText(s.x, s.y - 16, "REVIVED!", Data.PAL.console)
                else s.hp = math.min(s.max_hp, s.hp + healAmt) end
                Combat.spawnSpark(s.x, s.y, Data.PAL.console, 10)
            end
        end
        S.setStatusMsg("TEAM MEDIC STIM! Captain & Squad patched up!", 2.2)
    elseif ab.id == "RAMPAGE" then
        SFX.play("fanfare"); S.addFlash(Data.PAL.amber, 0.12)
        p.hp = p.max_hp; p.shield = p.max_shield * 2; p.heat = 0; p.overheated = false
        p.rampage_timer = 5.0 + S.getStat("GRIT") * 0.35
        Combat.spawnSpark(p.x, p.y, Data.PAL.amber, 18)
        S.setStatusMsg("RAMPAGE! 2x Shield, Full HP & Zero-Heat Full-Auto!", 2.4)
    end
end

function Combat.updateBulletsAndFX(dt)
    local E = S.Explore
    local p = E.player
    local PAL = Data.PAL

    for i = #E.bullets, 1, -1 do
        local b = E.bullets[i]
        b.x = b.x + b.vx * dt; b.y = b.y + b.vy * dt
        b.dist = b.dist + math.sqrt((b.vx * dt)^2 + (b.vy * dt)^2)
        local t = World.getTile(b.x, b.y)

        local removeBullet = false
        if t == 1 or t == 16 or t == 29 or ((t == 2 or t == 17) and not b.pierce and b.dist > 56) or b.dist > 620 then
            if t == 2 then damageCoverAt(b.x, b.y, b.knock and 22 or b.dmg) end
            if b.explosive then Combat.detonateBlast(b.x, b.y, 72, 18) end
            Combat.spawnSpark(b.x, b.y, (t == 2) and PAL.cover or PAL.bevel, 4)
            removeBullet = true
        end

        if not removeBullet then
            for bi = #E.barrels, 1, -1 do
                local br = E.barrels[bi]
                if math.abs(b.x - br.x) < 16 and math.abs(b.y - br.y) < 16 then
                    br.hp = br.hp - b.dmg; Combat.spawnSpark(br.x, br.y, PAL.amber, 6); removeBullet = true
                    if br.hp <= 0 then
                        table.remove(E.barrels, bi); Combat.detonateBlast(br.x, br.y, 124, 48 + S.Game.threat_lvl * 5)
                    end
                    break
                end
            end
        end

        if not removeBullet and b.friendly then
            for j = #E.enemies, 1, -1 do
                local e = E.enemies[j]
                if math.abs(b.x - e.x) < 16 and math.abs(b.y - e.y) < 16 then
                    local sheltered = (not b.pierce and not b.explosive and e.exposed_timer <= 0 and e.stun_timer <= 0
                                      and World.isInCover(e.x, e.y, b.x - b.vx * 0.1, b.y - b.vy * 0.1))
                    if sheltered and math.random() < 0.42 then
                        Combat.spawnSpark(e.x, e.y, PAL.cover, 4)
                    else
                        local rankMul = (b.owner_crew and (1.0 + ((b.owner_crew.rank or 1) - 1) * 0.15)) or 1.0
                        local hitDmg = math.ceil(b.dmg * rankMul)
                        e.hp = e.hp - hitDmg; e.hit_flash = 0.11
                        if b.crit then Combat.addFloatText(e.x, e.y - 16, "CRIT -" .. hitDmg, PAL.amber) end
                        if b.knock then e.exposed_timer = 2.5 end
                        if b.emp then e.stun_timer = math.max(e.stun_timer, (e.etype == "DRONE") and 2.4 or 1.1) end
                        if b.explosive then Combat.detonateBlast(e.x, e.y, 72, 16) end
                        SFX.play("hit", 0.2); Combat.spawnSpark(b.x, b.y, PAL.warn, 6)
                        if e.hp <= 0 then
                            awardEnemyKillXP(e, b.owner_crew); S.addHitstop(0.03)
                            Combat.spawnSpark(e.x, e.y, PAL.amber, 12)
                            if e.etype == "BOSS" then S.addShake(4.2, 0.22); Combat.addFloatText(e.x, e.y - 16, "TARGET DOWN!", PAL.amber) end
                            table.remove(E.enemies, j)
                        end
                    end
                    if not b.pierce then removeBullet = true; break end
                end
            end
        elseif not removeBullet and not b.friendly then
            local hitSquad = false
            for _, s in ipairs(E.squad) do
                if not s.dead_in_op and s.bleedout == 0 and math.abs(b.x - s.x) < 14 and math.abs(b.y - s.y) < 14 then
                    local sheltered = (s.pop_timer <= 0 and World.isInCover(s.x, s.y, b.x - b.vx * 0.1, b.y - b.vy * 0.1))
                    if sheltered then Combat.spawnSpark(s.x, s.y, PAL.cover, 4)
                    else
                        local dr = (s.role_id == "MARINE") and 0.72 or 1.0
                        s.hp = math.max(0, s.hp - math.ceil(b.dmg * dr))
                        Combat.spawnSpark(s.x, s.y, PAL.warn, 6)
                        if s.hp <= 0 then
                            s.bleedout = (S.hasRelic("MEDGEL") or S.getCrewByRole("CORPSMAN")) and 24.0 or 12.0
                            SFX.play("alarm"); Combat.addFloatText(s.x, s.y - 16, "BLEEDING OUT!", PAL.warn)
                            S.setStatusMsg(string.upper(s.name) .. " DOWN! Walk over them or pop a Med-Stim!", 3.0)
                        end
                    end
                    removeBullet = true; hitSquad = true; break
                end
            end
            if not hitSquad and p.roll_t <= 0 and math.abs(b.x - p.x) < 14 and math.abs(b.y - p.y) < 14 then
                if World.isInCover(p.x, p.y, b.x - b.vx * 0.1, b.y - b.vy * 0.1) then
                    Combat.spawnSpark(p.x, p.y, PAL.cover, 4)
                else
                    p.shield_delay = S.hasRelic("TRAUMA") and 1.8 or 3.0
                    p.hit_flash = 0.12; S.addShake(2.8, 0.12)
                    if p.shield > 0 then
                        local rem = math.max(0, b.dmg - p.shield)
                        p.shield = math.max(0, p.shield - b.dmg); p.hp = p.hp - rem
                        SFX.play("shield"); Combat.spawnSpark(p.x, p.y, PAL.cyan, 8)
                    else
                        p.hp = p.hp - b.dmg; SFX.play("hit"); Combat.spawnSpark(p.x, p.y, PAL.warn, 8)
                    end
                    if p.hp <= 0 then
                        Combat.triggerFailState("KIA // CAPTAIN FALLEN",
                            "Your away team was overrun in combat. Reload your last hub checkpoint or start a new Endless Run?")
                        return
                    end
                end
                removeBullet = true
            end
        end

        if removeBullet then table.remove(E.bullets, i) end
    end

    for i = #E.casings, 1, -1 do
        local cs = E.casings[i]; cs.t = cs.t + dt
        if cs.t < 0.28 then cs.x = cs.x + cs.vx * dt; cs.y = cs.y + cs.vy * dt; cs.vy = cs.vy + 140 * dt end
        cs.life = cs.life - dt
        if cs.life <= 0 then table.remove(E.casings, i) end
    end
    for i = #E.sparks, 1, -1 do
        local sp = E.sparks[i]; sp.x = sp.x + sp.vx * dt; sp.y = sp.y + sp.vy * dt; sp.life = sp.life - dt
        if sp.life <= 0 then table.remove(E.sparks, i) end
    end
    for i = #E.dust, 1, -1 do
        local d = E.dust[i]; d.x = d.x + d.vx * dt; d.y = d.y + d.vy * dt; d.life = d.life - dt
        if d.life <= 0 then table.remove(E.dust, i) end
    end
    for i = #E.float_txt, 1, -1 do
        local ft = E.float_txt[i]; ft.y = ft.y - 34 * dt; ft.life = ft.life - dt
        if ft.life <= 0 then table.remove(E.float_txt, i) end
    end
end

function Combat.openPartySelect(title, onConfirm)
    S.clearComms()
    local live = S.getLiveCrewList()
    if #live == 0 then S.Game.away_cabins = {}; onConfirm(); return end
    local PS = S.PartySelect
    PS.active = true; PS.title = title or "SELECT AWAY TEAM (MAX 2)"; PS.cursor = 1; PS.on_confirm = onConfirm; PS.selected = {}
    local maxCab = S.getCabinCount()
    for _, cabIdx in ipairs(S.Game.away_cabins or {}) do
        if cabIdx <= maxCab then
            local cab = S.Game.cabins[cabIdx]
            if cab and cab.state == "OCCUPIED" and cab.crew and cab.crew.alive then PS.selected[cabIdx] = true end
        end
    end
    local cnt = 0; for _ in pairs(PS.selected) do cnt = cnt + 1 end
    if cnt == 0 then
        for i = 1, math.min(2, #live) do PS.selected[live[i].cabin_idx] = true end
    end
    SFX.play("ui_ok")
end

-- ============================================================================
-- 3 RANDOMIZED SHIP UPKEEP / ENGINEERING MINIGAMES (CALIBRATE, BREAKERS, PRESSURE)
-- ============================================================================
function Combat.startMinigame(locks, promptText, onPass, kind)
    S.clearComms()
    S.Game.scene = "MINIGAME"
    local kinds = {"CALIBRATE", "BREAKERS", "PRESSURE"}
    local mgKind = kind or kinds[math.random(#kinds)]
    local techPad = S.getStat("TECH") * 0.025
    local winStart = math.max(0.18, ((S.Game.c_idx == 3) and 0.28 or 0.36) - techPad)
    local winEnd   = math.min(0.84, ((S.Game.c_idx == 3) and 0.74 or 0.64) + techPad)

    local dirs = {"up", "down", "left", "right"}
    local seq = {}
    local seqLen = math.max(4, (locks or 2) + 2)
    for i = 1, seqLen do table.insert(seq, dirs[math.random(4)]) end

    S.Minigame = {
        kind = mgKind,
        locks = locks or 2,
        prompt = promptText,
        needle = 0,
        strikes = 0,
        winStart = winStart,
        winEnd = winEnd,
        seq = seq,
        seq_idx = 1,
        seq_time = 6.5 + S.getStat("TECH") * 0.4,
        pressure = 0.48,
        press_prog = 0,
        press_need = 2.3,
        press_time = 8.0,
        onPass = function()
            S.grantXP(30, false)
            onPass()
        end
    }
end

function Combat.checkSystemicFuelFails(successMsg)
    if S.Game.fuel <= 0 then
        if Data.HUBS[S.Game.hub_idx].wild then
            Combat.triggerFailState("DRIFT // STRANDED IN WILD SPACE",
                "Reaction mass exhausted in Wild Space. Life support scrubbers failed.")
            return
        elseif (S.Game.credits or 0) <= 0 then
            Combat.triggerFailState("REPO // CREDITOR IMPOUNDMENT",
                "Empty fuel tank with zero Credits led to " .. S.getShipName() .. " seizure at port.")
            return
        end
    end
    World.loadMap("SHIP", successMsg)
end

function Combat.completeContractRun(msg)
    local relicMsg = ""
    local settleLines = {}

    if S.Game.active_contract then
        local c = S.Game.active_contract
        local cmdMul = (1.0 + S.getStat("CHARISMA") * 0.06) * (1.0 + (S.getShipClass().cred_bonus or 0))
        local gross = math.floor(c.reward * (S.getCrewByRole("BROKER") and 1.18 or 1.0) * cmdMul)
        S.Game.credits = S.Game.credits + gross
        S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + gross
        table.insert(settleLines, string.format("Gross Pay: +%d CR", gross))

        local xpGain = c.xp or (95 + (c.risk or 1) * 35)
        S.grantXP(xpGain, false)
        table.insert(settleLines, string.format("XP: +%d (Lv.%d)", xpGain, S.Game.level or 1))

        if c.rep_delta then S.applyRepDelta(c.rep_delta); table.insert(settleLines, "Factions: " .. (c.rep_str or "Updated")) end
        local destIdx = c.dest_hub_idx
        if not destIdx and (string.find(string.upper(c.name or ""), "ESCORT") or string.find(string.upper(c.name or ""), "DELIVERY") or string.find(string.upper(c.name or ""), "SMUGGL")) then
            local cand = {}
            for hi, hb in ipairs(Data.HUBS) do
                if hi ~= S.Game.hub_idx and (not hb.grav_well or S.Game.inner_permit) then table.insert(cand, hi) end
            end
            if #cand > 0 then destIdx = cand[math.random(#cand)] end
        end
        if destIdx and Data.HUBS[destIdx] and destIdx ~= S.Game.hub_idx then
            S.Game.hub_idx = destIdx
            S.Game.district_idx = 1
            S.HubMemory.hub_idx = nil
            S.refreshHubStock()
            table.insert(settleLines, "Arrived at Destination: " .. Data.HUBS[destIdx].name .. " (" .. Data.HUBS[destIdx].planet .. ")")
        end
        if c.relic_drop then relicMsg = " " .. S.grantRandomRelic() end

        local payroll = S.getTotalCrewSalary()
        if payroll > 0 then
            if S.Game.credits >= payroll then
                S.Game.credits = S.Game.credits - payroll
                table.insert(settleLines, string.format("Payroll: -%d CR", payroll))
            else
                S.Game.credits = 0; S.Game.morale = math.max(1, S.Game.morale - 1)
                table.insert(settleLines, "Payroll SHORT (-1 Morale!)")
            end
        end

        if not S.Game.loan_paid_off and (S.Game.loan_balance or 0) > 0 then
            local interest = math.ceil(S.Game.loan_balance * Data.LOAN_INTEREST_RATE)
            local minDue = math.min(S.Game.loan_balance + interest, Data.LOAN_MIN_PAYMENT + interest)
            if S.Game.credits >= minDue then
                S.Game.credits = S.Game.credits - minDue
                S.Game.loan_balance = math.max(0, S.Game.loan_balance + interest - minDue)
                S.Game.loan_missed = 0
                if S.Game.loan_balance <= 0 then
                    S.Game.loan_paid_off = true
                    table.insert(settleLines, "LOAN PAID OFF! " .. S.getShipName() .. " IS YOURS!")
                else
                    table.insert(settleLines, string.format("Loan Pmt: -%d CR (Bal: %d CR)", minDue, S.Game.loan_balance))
                end
            else
                S.Game.loan_balance = S.Game.loan_balance + interest + 30
                S.Game.loan_missed = (S.Game.loan_missed or 0) + 1
                table.insert(settleLines, string.format("LOAN MISSED (%d/3)!", S.Game.loan_missed))
                if S.Game.loan_missed >= 3 then
                    S.Game.active_contract = nil; S.Game.sector_graph = nil; S.Game.in_mission_transit = false
                    Combat.triggerFailState("REPO // " .. S.getShipName() .. " SEIZED",
                        "Three missed payments to Aegis-Sol Financing! PMC repo teams clamped your vessel in drydock.")
                    return
                end
            end
        end

        S.Game.active_contract = nil; S.Game.sector_graph = nil; S.Game.in_mission_transit = false
    end

    S.Game.contracts_done = (S.Game.contracts_done or 0) + 1
    S.Game.threat_lvl = 1 + math.floor(S.Game.contracts_done / 2)
    S.Game.ship_tuned = false
    S.Game.conflict_active = (math.random() < 0.55)
    S.maybeSpawnShipFault(0.60) -- Real wear & tear after a contract run!
    S.refreshHubStock(); Save.updateHighScores(); Save.saveCheckpoint(); SFX.play("fanfare")

    local summary = msg .. relicMsg .. "\n" .. table.concat(settleLines, "  |  ")
    World.loadMap("SHIP", "")
    S.openDialog(Data.AI_NAME, "CONTRACT SETTLEMENT & LEDGER",
        summary .. "\n\n" .. (S.Game.loan_paid_off and S.pickQuip("loan_paid") or (S.Game.loan_missed > 0 and S.pickQuip("loan_nag") or S.pickQuip("greet"))), 8)
end

function Combat.openCommsHail(cfg)
    S.clearComms(); SFX.play("dradis"); S.Game.scene = "COMMS_HAIL"
    S.HailUI = {
        cfg = cfg, cursor = 1,
        msg = cfg.wild and ("WILD SPACE: " .. cfg.name .. " locks weapons!") or (cfg.name .. " hails on DRADIS channel.")
    }
end

local function pickTier2Event(r, wild, pick_idx)
    local bal = S.Game.credits or 0
    local pool = {
        {
            name = "Distress Transponder", code = "[!]", type = "EVENT",
            desc = "A Belter ice-tug is venting atmosphere on open channel. Survivors... or a Syndicate lure.",
            choices = {
                { text = "1. Dock & assist survivors (Credits, Recruit or Ambush)", fn = function()
                    local paranoid = S.hasCrewTrait("PARANOID")
                    local ambushChance = wild and 0.55 or 0.28
                    if paranoid then ambushChance = ambushChance * 0.5 end
                    if math.random() < ambushChance then
                        Combat.openCommsHail({ name = "TRAP CORVETTE", hull = 78 + r * 14 + (S.Game.threat_lvl - 1) * 16, wild = wild, boardable = true })
                    elseif math.random() < 0.35 and S.getFirstOpenCabin() then
                        local openCab = S.getFirstOpenCabin()
                        local uf, uc = S.getUsedWithRecruits()
                        local role_id = Data.ROLE_ORDER[math.random(#Data.ROLE_ORDER)]
                        local newbie = Data.generateCrewMember(role_id, S.Game.threat_lvl, uf, uc)
                        S.Game.cabins[openCab] = { state = "OCCUPIED", crew = newbie }
                        S.grantXP(40, false); SFX.play("fanfare"); Save.writeDisk(true)
                        World.loadMap("SHIP", "RESCUED " .. newbie.short .. " (" .. newbie.role_name .. ") -> Cabin " .. openCab .. "!")
                    else
                        S.Game.credits = S.Game.credits + 30
                        S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + 30
                        S.applyRepDelta({ BELTER = 1, OPA = 1 }); S.grantXP(35, false); SFX.play("ui_ok")
                        World.loadMap("SHIP", "Survivors saved! +30 CR, +35 XP, +1 Belter/OPA.")
                    end
                end },
                { text = "2. Ignore SOS & hold vector (-1 Crew Morale)", fn = function()
                    S.Game.morale = S.Game.morale - 1
                    if S.Game.morale <= 0 then Combat.triggerFailState("MUTINY ON THE BRIDGE!", "Crew morale collapsed.")
                    else World.loadMap("SHIP", "Ignored SOS. Crew morale dropped (" .. S.Game.morale .. "/3).") end
                end }
            }
        },
        {
            name = "Black-Market Skiff", code = "[$]", type = "SURPRISE",
            desc = "An unmarked cutter pings you on encrypted tightbeam: 'Sealed military crate. 30 Credits. No questions.'",
            choices = {
                { text = "1. Buy Sealed Prototype Crate (-30 CR, Mystery!)", fn = function()
                    if (S.Game.credits or 0) < 30 then
                        SFX.play("ui_back"); World.loadMap("SHIP", "Not enough Credits (need 30 CR). Skiff went dark."); return
                    end
                    S.Game.credits = S.Game.credits - 30; S.grantXP(30, false)
                    local roll = math.random()
                    if roll < 0.30 and not S.Game.pulse_unlocked then
                        S.Game.pulse_unlocked = true; SFX.play("fanfare"); Save.writeDisk(true)
                        World.loadMap("SHIP", "JACKPOT! Prototype Pulse Carbine unlocked in Armory!")
                    elseif roll < 0.78 then
                        local m = S.grantRandomRelic(); SFX.play("fanfare"); Save.writeDisk(true)
                        World.loadMap("SHIP", "JACKPOT! " .. m)
                    else
                        S.applyRepDelta({ UN = -1, SYNDICATE = 1 })
                        S.Game.credits = S.Game.credits + 65
                        S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + 65
                        SFX.play("alarm")
                        World.loadMap("SHIP", "Crate held UN contraband! Fenced for +65 CR (+SYND / -UN).")
                    end
                end },
                { text = "2. Decline & log transponder (+15 CR, +1 Med-Stim)", fn = function()
                    S.Game.credits = S.Game.credits + 15
                    S.Game.med_stims = (S.Game.med_stims or 0) + 1
                    S.grantXP(20, false); SFX.play("ui_ok")
                    World.loadMap("SHIP", "Logged drive signature (+15 CR) & salvaged +1 Med-Stim.")
                end }
            }
        },
        {
            name = "DRADIS Ghost Anomaly", code = "[@]", type = "MYSTERY",
            desc = "Sensors detect a pre-drive probe broadcasting distorted radio beside a magnetic shear.",
            choices = {
                { text = "1. Match orbit & harvest core (Upkeep Check -> Mod)", fn = function()
                    Combat.startMinigame(2, "ANOMALY LOCK: Stabilize containment field!", function()
                        local m = S.grantRandomRelic(); SFX.play("fanfare"); Save.writeDisk(true)
                        World.loadMap("SHIP", "ANOMALY HARVESTED! " .. m)
                    end)
                end },
                { text = "2. Record telemetry safely (+22 CR & +1 Fuel)", fn = function()
                    S.Game.credits = S.Game.credits + 22
                    S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + 22
                    S.Game.fuel = S.Game.fuel + 1; S.grantXP(25, false); SFX.play("ui_ok")
                    World.loadMap("SHIP", "Harvested telemetry (+22 CR, +25 XP) & +1 Fuel.")
                end }
            }
        }
    }
    local ev = pool[((pick_idx or 1) - 1) % #pool + 1]
    local ghost = S.hasCrewTrait("GHOST_COMMS") or S.getCrewByRole("COMMS")
    if ghost then
        table.insert(ev.choices, {
            text = "3. [" .. ghost.short .. " / Comms] Siphon Tightbeam (+38 CR, +30 XP)",
            fn = function()
                S.Game.credits = S.Game.credits + 38
                S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + 38
                S.grantXP(30, false); SFX.play("hack")
                World.loadMap("SHIP", ghost.short .. " cracked the tightbeam! +38 CR & +30 XP!")
            end
        })
    end
    return ev
end

function Combat.buildRunGraph(contract, seed, visited_map)
    local hub = Data.HUBS[S.Game.hub_idx]
    local wild = hub.wild
    local r = contract.risk
    local th = S.Game.threat_lvl or 1
    local pickIdx = ((seed or math.random(1, 999)) % 3) + 1
    local ev1 = pickTier2Event(r, wild, pickIdx)

    local t3Hull = 74 + r * 14 + (th - 1) * 18
    local bossHull = 96 + r * 20 + (th - 1) * 22

    local repoHunt = ((S.Game.loan_missed or 0) >= 2 and not S.Game.loan_paid_off)
    local hunted = (S.getRep("UN") <= -2 or S.getRep("MCRN") <= -2 or S.getRep("PMC") <= -2)
    local t3_name = repoHunt and "AEGIS-SOL REPO HUNTER!"
        or (hunted and "FACTION HIT-SQUAD!" or (wild and "Freebooter Wolfpack" or "Sector Patrol Blockade"))
    local t3_enemy = repoHunt and "PMC REPO FRIGATE"
        or (hunted and "BOUNTY HUNTER" or (wild and "WILD RAIDER" or "NAVAL CORVETTE"))

    local graph = {
        { { id = "T1", x = 76, y = 240, code = "[H]", name = hub.name, type = "START", visited = true, next = {1, 2} } },
        {
            { id = "T2_1", x = 220, y = 148, code = ev1.code, name = ev1.name, type = ev1.type, visited = false, next = {1, 2},
              desc = ev1.desc, choices = ev1.choices
            },
            { id = "T2_2", x = 220, y = 332, code = "[~]", name = "Micro-Debris Shoal", type = "HAZARD", visited = false, next = {1, 2},
              desc = "Shattered orbital slag blocks the burn lane. Threading it saves Fuel if Engineering holds.",
              choices = {
                  { text = "1. Fly the Debris Gauntlet (Vertical Dodge & Blast -> Salvage/Fuel!)", fn = function() Combat.startHazardGauntlet("DEBRIS SHOAL GAUNTLET", 16.0) end },
                  { text = "2. Burn wide around shoal (-1 Fuel, Safe)", fn = function()
                      S.Game.fuel = math.max(0, S.Game.fuel - 1)
                      Combat.checkSystemicFuelFails("Burned wide around the debris cloud.")
                  end }
              }
            }
        },
        {
            { id = "T3_1", x = 390, y = 148, code = "[X]", name = t3_name, type = "COMBAT", visited = false, next = {1},
              desc = repoHunt and "Aegis-Sol Financing dispatched an armed PMC repo frigate over your delinquent loan!"
                     or (hunted and "Hostile faction standing drew an armed bounty frigate onto your vector!"
                     or (wild and "Unmarked Wild Space wolfpack locks targeting lasers on " .. S.getShipName() .. "!"
                     or "Armed sector patrol intercepts your vector on open DRADIS.")),
              choices = {
                  { text = "1. Open Comms Hail (Attack / Surrender / Bribe / Flee)", fn = function()
                      Combat.openCommsHail({ name = t3_enemy, hull = t3Hull, wild = (wild or hunted or repoHunt), boardable = true })
                  end },
                  { text = "2. Cold-Drift Stealth Burn (-1 Fuel, +Evasion)", fn = function()
                      S.Game.fuel = math.max(0, S.Game.fuel - 1)
                      Combat.openCommsHail({ name = "INTERCEPTOR", hull = math.max(68, t3Hull - 14), wild = wild, boardable = false, stealth = true })
                  end }
              }
            },
            { id = "T3_2", x = 390, y = 332, code = "[?]", name = "Derelict Science Hull", type = "BOARDING", visited = false, next = {1},
              desc = "A darkened research vessel drifting cold. High-grade Credits, XP, Med-Stims & Mods inside.",
              choices = {
                  { text = "1. Breach with Away Team (Select 2 Crew -> Dungeon)", fn = function()
                      Combat.openPartySelect("BREACH TEAM (SELECT UP TO 2 CREW)", function()
                          S.Game.board_ship_class = "FRIGATE"
                          World.loadMap("BOARDING", "")
                      end)
                  end },
                  { text = "2. Strip outer armor plates (+25 CR, Safe)", fn = function()
                      S.Game.credits = S.Game.credits + 25
                      S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + 25
                      S.grantXP(20, false)
                      World.loadMap("SHIP", "Stripped outer hull plating (+25 CR, +20 XP).")
                  end }
              }
            }
        },
        {
            { id = "T4_1", x = 556, y = 240, code = "[O]", name = string.sub(contract.name, 1, 22), type = "CLIMAX", visited = false, next = {},
              desc = "CONTRACT OBJECTIVE: " .. contract.name .. " (" .. (contract.risk_lbl or "MOD") .. " | " .. (contract.rep_str or "") .. ").",
              choices = {
                  { text = (contract.risk == 1) and "1. Complete Delivery & Settle Payroll/Loan" or "1. Engage Objective Target (Boss Climax)", fn = function()
                      if contract.risk == 1 then Combat.completeContractRun("DELIVERY COMPLETE!")
                      else
                          Combat.openCommsHail({
                              name = (contract.risk == 3) and ("DREADNOUGHT T" .. th) or ("BLOCKADE FRIGATE T" .. th),
                              hull = bossHull, wild = wild, boardable = true, isBoss = true
                          })
                      end
                  end },
                  { text = "2. Spoof beacons & slip in covertly (Upkeep Check)", fn = function()
                      Combat.startMinigame(3, "COVERT INSERTION: Match sensor frequency!", function()
                          if contract.risk == 1 then Combat.completeContractRun("GHOST DELIVERY COMPLETE!")
                          else
                              Combat.openCommsHail({
                                  name = "SURPRISED TARGET T" .. th,
                                  hull = math.max(72, bossHull - 26),
                                  wild = wild, boardable = true, stealth = true, isBoss = true
                              })
                          end
                      end)
                  end }
              }
            }
        }
    }

    if visited_map then
        for _, tier in ipairs(graph) do
            for _, node in ipairs(tier) do
                if visited_map[node.id] then node.visited = true end
            end
        end
    end
    return graph
end

function Combat.acceptSectorContract(c)
    S.Game.active_contract = c
    S.Game.contract_seed = math.random(1, 9999)
    S.Game.tier = 1; S.Game.node_idx = 1; S.Game.in_mission_transit = false
    S.Game.sector_graph = Combat.buildRunGraph(c, S.Game.contract_seed)
    Save.saveCheckpoint(); S.HubModal.active = false; SFX.play("dradis")
    World.loadMap("SHIP", "CONTRACT LOCKED: " .. c.name .. "! Use CIC Helm to launch!")
end

-- ============================================================================
-- INTERACTIVE MODALS (ALL SHOW CREDITS BALANCE + CLEAR COMMS ON OPEN!)
-- ============================================================================
function Combat.openBuildingModal(kind)
    S.clearComms() -- Instant clear so MORT-7 pings NEVER linger over ship/shop consoles!
    local hub = Data.HUBS[S.Game.hub_idx]
    local dist = Data.getDistrict(S.Game.hub_idx, S.Game.district_idx)
    local disc = S.getPriceMult()
    local th = S.Game.threat_lvl
    local M = S.HubModal
    M.active = true
    M.cursor = 1
    M.show_credits = true -- Always show Credits balance on interactive modals!
    SFX.play("ui_ok")

    -- ------------------------------------------------------------------------
    -- CIC HELM: CONTRACT SECTOR MAP + INTERPLANETARY STAR CHART (SHIP TRAVEL!)
    -- ------------------------------------------------------------------------
    if kind == "SHIP_HELM" then
        M.portrait_idx = 8
        M.title = S.getShipName() .. " // CIC NAVIGATION HELM"
        M.desc = string.format("Docked: %s (%s) | Fuel: %d | Faults: %d",
            dist.name, hub.planet, S.Game.fuel, S.getActiveFaultCount())
        M.items = {}
        if S.Game.active_contract then
            table.insert(M.items, {
                name = "1. Launch Active Contract: " .. S.Game.active_contract.name .. " (Sector Map)",
                fn = function()
                    M.active = false; SFX.play("dradis"); S.Game.scene = "SECTOR_MAP"
                    S.MapUI = { options = S.Game.sector_graph[S.Game.tier][S.Game.node_idx].next, sel = 1 }
                end
            })
            table.insert(M.items, {
                name = "Abandon Active Contract (" .. (S.Game.active_contract.name or "Job") .. " | -1 Local Rep)",
                fn = function()
                    local hub = Data.HUBS[S.Game.hub_idx or 1]
                    if hub and hub.primary_faction then S.applyRepDelta({ [hub.primary_faction] = -1 }) end
                    S.Game.active_contract = nil
                    S.Game.sector_graph = nil
                    S.Game.in_mission_transit = false
                    S.Game.tier = 1; S.Game.node_idx = 1
                    S.HubModal.active = false
                    SFX.play("alarm"); Save.saveCheckpoint()
                    S.setStatusMsg("CONTRACT ABANDONED. (-1 Local Faction Rep)", 3.0)
                end
            })
        else
            table.insert(M.items, {
                name = "1. Active Contract: NONE (Visit Cantina or Dispatch Office)",
                fn = function() SFX.play("ui_back"); S.setStatusMsg("Accept a contract at Cantina or Dispatch first!", 2.5); M.active = false end
            })
        end
        table.insert(M.items, {
            name = "2. Sol System Star Chart (Fly " .. S.getShipName() .. " to Another Planet/Station)",
            fn = function()
                M.active = false
                SFX.play("dradis")
                S.StarChartUI.cursor = S.Game.hub_idx or 1
                S.Game.scene = "STAR_CHART"
            end
        })

    elseif kind == "SHIP_STARCHART" then
        M.portrait_idx = 8
        M.title = "INTERPLANETARY STAR CHART (1 FUEL PER JUMP)"
        M.desc = string.format("Fuel: %d | Travel between planets & stations aboard %s.", S.Game.fuel, S.getShipName())
        M.items = {}
        for idx, dest in ipairs(Data.HUBS) do
            local isHere = (idx == S.Game.hub_idx)
            local fShort = Data.FACTIONS[dest.primary_faction].short
            table.insert(M.items, {
                name = isHere
                    and string.format("%s [%s] -- CURRENT ORBIT", dest.name, dest.planet)
                    or string.format("%s [%s | %s] (-1 Fuel)", dest.name, dest.planet, fShort),
                fn = function()
                    if isHere then SFX.play("ui_back"); return end
                    if dest.grav_well and not S.Game.inner_permit then
                        SFX.play("alarm"); S.setStatusMsg("LOCKED: Buy Earth/Luna Permit at Customs Desk!", 3.2); M.active = false; return
                    end
                    if (S.Game.fuel or 0) <= 0 then
                        SFX.play("alarm"); S.setStatusMsg("No Fuel! Bunker fuel at a local Drydock first.", 2.8); M.active = false; return
                    end
                    local saveChance = (S.getShipClass().fuel_save or 0) + (S.hasRelic("COILS") and 0.25 or 0)
                    local savedFuel = (math.random() < saveChance)
                    if not savedFuel then S.Game.fuel = math.max(0, S.Game.fuel - 1) end
                    S.Game.hub_idx = idx
                    S.Game.district_idx = 1
                    S.HubMemory.hub_idx = nil
                    S.maybeSpawnShipFault(0.28)
                    S.refreshHubStock(); Save.saveCheckpoint(); SFX.play("dradis")
                    M.active = false
                    World.loadMap("SHIP", string.format("ORBIT ACHIEVED: %s (%s)%s", dest.name, dest.planet, savedFuel and " [FUEL SAVED!]" or ""))
                end
            })
        end

    -- ------------------------------------------------------------------------
    -- SHIPYARD / HULL BROKER (UPGRADE DAWNTREADER IV -> V -> VI -> VII!)
    -- ------------------------------------------------------------------------
    elseif kind == "DEPOT_SHIPYARD" then
        M.portrait_idx = 4
        M.title = "ORBITAL DRYDOCK // DAWNTREADER IV RETROFITS"
        M.desc = string.format("Mastiff-Class Strike Corvette | Max Hull: %d | Max Shield: %d | Cabins: %d",
            S.getShipMaxHull(), S.getShipMaxShield(), S.getCabinCount())
        M.items = {}
        for _, rf in ipairs(Data.RETROFITS) do
            local curLvl = S.getRetrofit(rf.id)
            local isMax = (curLvl >= rf.max_lvl)
            local cost = math.floor((rf.base_cost + (curLvl - 1) * rf.step_cost) * disc)
            local nextPerk = isMax and rf.perks[rf.max_lvl] or rf.perks[curLvl + 1]
            local lbl = isMax
                and string.format("[MAX Mk.%d] %s -- %s", curLvl, rf.name, nextPerk)
                or string.format("%s (Mk.%d -> Mk.%d | -%d CR) -- %s", rf.name, curLvl, curLvl + 1, cost, nextPerk)
            table.insert(M.items, {
                name = lbl,
                fn = function()
                    if isMax then SFX.play("ui_back"); return end
                    if (S.Game.credits or 0) >= cost then
                        S.Game.credits = S.Game.credits - cost
                        S.Game.retrofits = S.Game.retrofits or { hull=1, drives=1, weapons=1, ordnance=1 }
                        S.Game.retrofits[rf.id] = curLvl + 1
                        S.Game.ship.max_hull = S.getShipMaxHull()
                        if rf.id == "hull" then S.Game.ship.hull = math.min(S.Game.ship.max_hull, S.Game.ship.hull + 25) end
                        SFX.play("fanfare"); Save.saveCheckpoint()
                        S.setStatusMsg(string.format("RETROFIT INSTALLED: %s Mk.%d!", rf.name, curLvl + 1), 3.2)
                        Combat.openBuildingModal("DEPOT_SHIPYARD")
                    else
                        SFX.play("ui_back")
                        S.setStatusMsg(string.format("Need %d CR (you have %d CR)!", cost, S.Game.credits or 0), 2.4)
                    end
                end
            })
        end

    elseif kind == "SLUM_SHOP" then
        M.portrait_idx = 3
        M.title = "HIGHRISE SLUMS // CONTRABAND & MUSCLE"
        M.desc = "Unregistered Earther thugs & black-market street gear. No UN paperwork."
        M.items = {
            {
                name = "Hire Earther Breacher Thug (-45 CR | High CQB Damage)",
                fn = function()
                    if (S.Game.credits or 0) >= 45 and S.getOpenCabinIndex() then
                        S.Game.credits = S.Game.credits - 45
                        local rec = Data.generateCrewMember("MARINE", 0, {}, {})
                        S.Game.cabins[S.getOpenCabinIndex()] = { state = "OCCUPIED", crew = rec }
                        SFX.play("fanfare"); Save.saveCheckpoint()
                        S.setStatusMsg("HIRED SLUM MUSCLE: " .. rec.short .. "!", 3.0)
                        M.active = false
                    else SFX.play("ui_back"); S.setStatusMsg("Need 45 CR & an open cabin!", 2.2) end
                end
            },
            {
                name = "Buy Hot Street Med-Stims (-14 CR -> +2 Med-Stims)",
                fn = function()
                    if (S.Game.credits or 0) >= 14 then
                        S.Game.credits = S.Game.credits - 14; S.Game.med_stims = (S.Game.med_stims or 0) + 2
                        SFX.play("ui_ok"); Save.writeDisk(true)
                        S.setStatusMsg("Bought 2 contraband Med-Stims!", 2.2)
                    else SFX.play("ui_back") end
                end
            }
        }
    elseif kind == "MARTIAN_EMBASSY" then
        M.portrait_idx = 6
        M.title = "MARTIAN EMBASSY // MCRN DIPLOMATIC ENCLAVE"
        M.desc = "Guarded crimson enclave. Scrub your transponder record or recruit disciplined Martians."
        M.items = {
            {
                name = "Scrub MCRN & UN Transponder Record (-55 CR -> +2 MCRN Rep, +1 UN Rep)",
                fn = function()
                    if (S.Game.credits or 0) >= 55 then
                        S.Game.credits = S.Game.credits - 55
                        S.applyRepDelta({ MCRN = 2, UN = 1 })
                        SFX.play("fanfare"); Save.saveCheckpoint()
                        S.setStatusMsg("RECORD SCRUBBED! MCRN +2, UN +1!", 3.0)
                        M.active = false
                    else SFX.play("ui_back"); S.setStatusMsg("Need 55 CR for diplomatic clearance!", 2.2) end
                end
            },
            {
                name = "Recruit Ex-MCRN Weapons Officer (-60 CR | Railgun & Rifle Specialist)",
                fn = function()
                    if (S.Game.credits or 0) >= 60 and S.getOpenCabinIndex() then
                        S.Game.credits = S.Game.credits - 60
                        local rec = Data.generateCrewMember("WEAPONS", 0, {}, {})
                        S.Game.cabins[S.getOpenCabinIndex()] = { state = "OCCUPIED", crew = rec }
                        SFX.play("fanfare"); Save.saveCheckpoint()
                        S.setStatusMsg("RECRUITED MARTIAN OFFICER: " .. rec.short .. "!", 3.0)
                        M.active = false
                    else SFX.play("ui_back"); S.setStatusMsg("Need 60 CR & an open cabin!", 2.2) end
                end
            }
        }
    elseif kind == "SHIP_MEDBAY" then
        local hasDoc = (S.getCrewByRole("CORPSMAN") ~= nil)
        local healCost = hasDoc and 0 or 10
        local cureCost = hasDoc and 0 or 18
        local stimCost = hasDoc and 8 or 12
        local kitCost  = hasDoc and 22 or 30
        M.portrait_idx = hasDoc and 14 or 8
        M.title = "SHIP MEDBAY // AUTO-DOC"
        M.desc = hasDoc
            and "Corpsman on duty! Auto-Doc healing & surgery are FREE, and field Med-Stims are discounted."
            or "Automated bio-gel clinic. Hire a Corpsman at any Cantina for free shipboard healing."
        M.items = {
            { name = (healCost == 0) and "Auto-Doc Full HP Patch [FREE - CORPSMAN]" or string.format("Auto-Doc Full HP Patch (-%d CR)", healCost),
              fn = function()
                if S.Game.credits >= healCost then
                    S.Game.credits = S.Game.credits - healCost
                    S.Explore.player.hp = S.Explore.player.max_hp; S.Game.captain_hp = S.Explore.player.max_hp
                    for _, entry in ipairs(S.getLiveCrewList()) do entry.crew.hp = entry.crew.max_hp end
                    SFX.play("heal"); Save.writeDisk(true)
                    S.setStatusMsg("MEDBAY: Captain & all crew vitals restored to 100%!", 3.0); M.active = false
                else SFX.play("ui_back"); S.setStatusMsg("Need " .. healCost .. " CR!", 2.2) end
            end },
            { name = (cureCost == 0) and "Trauma Surgery: Cure Injuries [FREE]" or string.format("Trauma Surgery: Cure Injuries (-%d CR)", cureCost),
              fn = function()
                if S.Game.credits >= cureCost then
                    S.Game.credits = S.Game.credits - cureCost
                    for _, entry in ipairs(S.getLiveCrewList()) do entry.crew.injured = false; entry.crew.hp = entry.crew.max_hp end
                    SFX.play("fanfare"); Save.writeDisk(true)
                    S.setStatusMsg("MEDBAY: All crew combat injuries cleared!", 3.0); M.active = false
                else SFX.play("ui_back"); S.setStatusMsg("Need " .. cureCost .. " CR!", 2.2) end
            end },
            { name = string.format("Fabricate +1 Med-Stim (-%d CR) [Owned: %d]", stimCost, S.Game.med_stims or 0),
              fn = function()
                if S.Game.credits >= stimCost then
                    S.Game.credits = S.Game.credits - stimCost; S.Game.med_stims = (S.Game.med_stims or 0) + 1
                    SFX.play("ui_ok"); Save.writeDisk(true); Combat.openBuildingModal("SHIP_MEDBAY")
                else SFX.play("ui_back") end
            end },
            { name = string.format("Fabricate +1 Trauma Kit (-%d CR) [Owned: %d]", kitCost, S.Game.trauma_kits or 0),
              fn = function()
                if S.Game.credits >= kitCost then
                    S.Game.credits = S.Game.credits - kitCost; S.Game.trauma_kits = (S.Game.trauma_kits or 0) + 1
                    SFX.play("ui_ok"); Save.writeDisk(true); Combat.openBuildingModal("SHIP_MEDBAY")
                else SFX.play("ui_back") end
            end }
        }

    elseif kind == "SHIP_AI" then
        M.portrait_idx = 8
        M.title = "MORT-7 // SHIP GUIDE & AI CORE"
        M.desc = S.pickQuip("greet")
        M.items = {
            { name = "1. Systems Diagnostic & Fault Report", fn = function()
                local sc = S.getShipClass()
                local diag = string.format(
                    "%s (%s): Hull %d/%d, Fuel %d, %d/%d cabins, %d Stims, %d Active Faults, Captain Lv.%d (%d Stat Pts). %s",
                    sc.name, sc.class_name, S.Game.ship.hull, sc.max_hull, S.Game.fuel,
                    #S.getLiveCrewList(), sc.cabins, S.Game.med_stims or 0, S.getActiveFaultCount(),
                    S.Game.level or 1, S.Game.stat_points or 0,
                    S.getCrewByRole("ORDNANCE") and "Forward Missile Bay armed by your Ordnance Tech."
                    or "Hire an Ordnance Tech to unlock Missile Salvos.")
                S.openDialog(Data.AI_NAME, "SYSTEM DIAGNOSTIC", diag, 8)
            end },
            { name = "2. Ship Travel, Local Mag-Lev & Shipyard Guide", fn = function()
                S.openDialog(Data.AI_NAME, "NAVIGATION BRIEFING",
                    "Use CIC Helm to fly " .. S.getShipName() .. " between planets (Earth, Luna, Mars, Phobos, Ceres, Tycho, Wild Space). Station Mag-Lev trains only shuttle between districts on the SAME planet -- visit both districts for fresh dungeons and Shipyard upgrades!", 8)
            end },
            { name = "3. RPG Stats & Crew Roster Advice", fn = function()
                S.openDialog(Data.AI_NAME, "TACTICAL PROGRESSION",
                    "Earn XP from kills, breaches, upkeep checks & contracts. Spend Stat Points in Pause/Kit on GRIT, GUNNERY, TECH, REFLEX & COMMAND. Equip Goliath Plate or new weapons in the Armory -- you'll see your gear change live.", 8)
            end },
            { name = "4. Debt Math & 7-Faction Survival Tips", fn = function()
                local txt = S.Game.loan_paid_off
                    and ("Title clear! You paid off Aegis-Sol Financing. Now spend those Credits on upgraded Dawntreader hulls at any Drydock Shipyard.")
                    or string.format("You owe %d CR to Aegis-Sol PMC, plus %d CR/job in crew payroll. Safe jobs barely break even -- run Moderate or Dangerous contracts and pay principal at the Galley Ledger.",
                        S.Game.loan_balance or 0, S.getTotalCrewSalary())
                S.openDialog(Data.AI_NAME, "LEDGER & POLITICS", txt, 8)
            end },
            { name = "5. Critique My Current Crew", fn = function()
                local live = S.getLiveCrewList()
                if #live == 0 then
                    S.openDialog(Data.AI_NAME, "PERSONNEL EVALUATION", "Zero crew hired. Quietest flight deck in the Belt, though our firefight survival odds are grim.", 8)
                else
                    local entry = live[math.random(#live)]; local pick = entry.crew
                    S.openDialog(Data.AI_NAME, "PERSONNEL EVALUATION",
                        string.format("File on %s (%s, R%d, %d CR/job): '%s'. Marginally less reckless than the last PMC crew. Keep them alive.",
                            pick.short, pick.role_name, pick.rank or 1, pick.salary, pick.trait.name), 8)
                end
            end }
        }

    elseif kind == "SHIP_LOAN" then
        M.portrait_idx = 8
        local bal = S.Game.loan_balance or 0
        local payroll = S.getTotalCrewSalary()
        M.title = "LOAN LEDGER & 7 FACTIONS"
        M.desc = S.Game.loan_paid_off
            and string.format("OWNED FREE & CLEAR! Crew Payroll: %d CR/job.", payroll)
            or string.format("Loan Balance: %d CR (Missed %d/3) | Min: %d+int | Payroll: %d CR/job",
                bal, S.Game.loan_missed or 0, Data.LOAN_MIN_PAYMENT, payroll)
        M.items = {}
        if not S.Game.loan_paid_off and bal > 0 then
            local function makePayOpt(amt, lbl)
                table.insert(M.items, {
                    name = lbl,
                    fn = function()
                        local pay = math.min(amt, S.Game.loan_balance)
                        if (S.Game.credits or 0) >= pay and pay > 0 then
                            S.Game.credits = S.Game.credits - pay
                            S.Game.loan_balance = math.max(0, S.Game.loan_balance - pay)
                            S.Game.loan_missed = 0
                            if S.Game.loan_balance <= 0 then
                                S.Game.loan_paid_off = true; SFX.play("fanfare"); Save.saveCheckpoint()
                                S.openDialog(Data.AI_NAME, S.getShipName() .. " OWNED FREE & CLEAR!", S.pickQuip("loan_paid"), 8)
                            else SFX.play("ui_ok"); Save.writeDisk(true); Combat.openBuildingModal("SHIP_LOAN") end
                        else SFX.play("ui_back"); S.setStatusMsg("Not enough Credits!", 2.0) end
                    end
                })
            end
            makePayOpt(50,  "Pay 50 CR Toward Principal")
            makePayOpt(150, "Pay 150 CR Toward Principal")
            makePayOpt(bal, string.format("PAY OFF REMAINING LOAN (%d CR)", bal))
        end
        table.insert(M.items, {
            name = "Inspect All 7 Faction Standings",
            fn = function()
                local lines = {}
                for _, fid in ipairs(Data.FACTION_ORDER) do
                    local f = Data.FACTIONS[fid]; local r = S.getRep(fid)
                    local tag = (r >= 2 and "ALLY") or (r == 1 and "FRIEND") or (r == 0 and "NEUTRAL") or (r == -1 and "WARY") or "HOSTILE"
                    table.insert(lines, string.format("%s (%+d %s)", f.short, r, tag))
                end
                S.openDialog("TRANSPONDER NETWORK", "7-FACTION STANDING", table.concat(lines, "  |  "), 4)
            end
        })

    elseif kind == "CANTINA_BAR" then
        M.portrait_idx = 1
        M.title = hub.bartender .. " // " .. dist.cantina
        M.desc = "Grab a round for your crew or ask around for Belt rumors."
        local roundCost = math.floor(15 * disc)
        M.items = {
            { name = string.format("Buy Crew Round (+1 Morale, -%d CR)", roundCost), fn = function()
                if S.Game.credits >= roundCost then
                    S.Game.credits = S.Game.credits - roundCost; S.Game.morale = math.min(3, S.Game.morale + 1)
                    SFX.play("heal"); Save.writeDisk(true)
                    S.setStatusMsg("Crew morale restored (" .. S.Game.morale .. "/3)!", 3.0); M.active = false
                else SFX.play("ui_back"); S.setStatusMsg("Need " .. roundCost .. " CR!", 2.2) end
            end },
            { name = "Ask for Sector Rumors (Free)", fn = function()
                SFX.play("ui_ok"); S.openDialog(hub.bartender, dist.cantina .. " // RUMOR", "\"" .. hub.rumor .. "\"", 1)
            end }
        }

    elseif kind == "CANTINA_JOBS" then
        M.portrait_idx = 2
        M.title = hub.fixer .. " // SHADY CONTRACTS"
        M.desc = "Safe breaks even. Moderate profits. Dangerous pays huge + Mod."
        M.items = {}
        for _, c in ipairs(Data.generateContractsForVenue(hub, "CANTINA_JOBS", th)) do
            table.insert(M.items, {
                name = string.format("[%s] %s (+%d CR%s) [%s]", c.risk_lbl, c.name, c.reward, c.relic_drop and "+MOD" or "", c.rep_str),
                fn = function() Combat.acceptSectorContract(c) end
            })
        end

    elseif kind == "CANTINA_HIRE" then
        M.portrait_idx = 3
        local liveCnt, maxCab = #S.getLiveCrewList(), S.getCabinCount()
        M.title = string.format("CREW BROKER (%d/%d CABINS)", liveCnt, maxCab)
        M.desc = "8 min-maxable roles competing for your cabins & 2 away slots."
        M.items = {}
        for idx, rec in ipairs(S.Game.hub_recruits or {}) do
            local cost = math.floor(rec.hire_cost * disc)
            local rdef = Data.ROLE_DEFS[rec.role_id]
            table.insert(M.items, {
                name = string.format("[%s] %s (-%d CR, Sal:%d) | %s", rdef.name, rec.short, cost, rec.salary, rdef.ship_perk),
                fn = function()
                    local openCab = S.getFirstOpenCabin()
                    if not openCab then
                        SFX.play("ui_back"); S.setStatusMsg("All " .. maxCab .. " cabins are full!", 2.8); M.active = false; return
                    end
                    if S.Game.credits >= cost then
                        S.Game.credits = S.Game.credits - cost
                        S.Game.cabins[openCab] = { state = "OCCUPIED", crew = S.deepcopy(rec) }
                        table.remove(S.Game.hub_recruits, idx)
                        SFX.play("fanfare"); Save.saveCheckpoint()
                        S.setStatusMsg(string.format("HIRED %s (%s) -> Cabin %d!", rec.short, rdef.name, openCab), 3.4)
                        M.active = false
                    else SFX.play("ui_back"); S.setStatusMsg("Need " .. cost .. " CR!", 2.2) end
                end
            })
        end
        if #M.items == 0 then
            table.insert(M.items, { name = "No freelancers available. Fly to another planet or finish a job.", fn = function() M.active = false end })
        end

    elseif kind == "OFFICE_JOBS" then
        M.portrait_idx = 4
        M.title = hub.officer .. " // " .. dist.office
        M.desc = "Each patron builds standing with allies and angers rivals."
        M.items = {}
        for _, c in ipairs(Data.generateContractsForVenue(hub, "OFFICE_JOBS", th)) do
            table.insert(M.items, {
                name = string.format("[%s] %s (+%d CR%s) [%s]", c.risk_lbl, c.name, c.reward, c.relic_drop and "+MOD" or "", c.rep_str),
                fn = function() Combat.acceptSectorContract(c) end
            })
        end

    elseif kind == "OFFICE_PERMITS" then
        M.portrait_idx = 4
        M.title = "FINANCE & CUSTOMS DESK"
        M.desc = string.format("Loan Balance: %d CR | Scrub negative rep or pay down your ship.", S.Game.loan_balance or 0)
        local scrubCost = math.floor(24 * disc)
        local permitCost = math.floor(32 * disc)
        M.items = {
            { name = string.format("Scrub Transponder (+1 UN/MCRN/CORP, -%d CR)", scrubCost), fn = function()
                if S.Game.credits >= scrubCost then
                    S.Game.credits = S.Game.credits - scrubCost
                    S.applyRepDelta({ UN = 1, MCRN = 1, CORPO = 1 }); SFX.play("ui_ok"); Save.writeDisk(true)
                    S.setStatusMsg("Transponder scrubbed! Inner heat reduced.", 3.0); M.active = false
                else SFX.play("ui_back") end
            end },
            { name = S.Game.inner_permit and "Earth/Luna Gravity Permit [OWNED]" or string.format("Buy Earth/Luna Gravity Permit (-%d CR)", permitCost), fn = function()
                if S.Game.inner_permit then S.setStatusMsg("You already hold Earth/Luna clearance!", 2.2); M.active = false
                elseif S.Game.credits >= permitCost then
                    S.Game.credits = S.Game.credits - permitCost; S.Game.inner_permit = true
                    Save.saveCheckpoint(); SFX.play("fanfare")
                    S.setStatusMsg("CLEARANCE GRANTED! Earth & Luna unlocked on Star Chart!", 3.2); M.active = false
                else SFX.play("ui_back") end
            end },
            { name = "Open " .. S.getShipName() .. " Loan & 7-Faction Ledger", fn = function() Combat.openBuildingModal("SHIP_LOAN") end }
        }

    elseif kind == "DEPOT_SERVICE" then
        M.portrait_idx = 5
        M.title = hub.mechanic .. " // " .. dist.depot
        M.desc = "Weld hull plating, patch faults, bunker fuel, or stock Med-Stims."
        local repCost  = math.floor(24 * disc)
        local fuelCost = math.floor(12 * disc)
        local stimCost = math.floor(14 * disc)
        local kitCost  = math.floor(32 * disc)
        M.items = {
            { name = string.format("Full Hull Weld, Clear Faults & Cure Crew (-%d CR)", repCost), fn = function()
                if S.Game.credits >= repCost then
                    S.Game.credits = S.Game.credits - repCost
                    S.Game.ship.hull = S.getShipClass().max_hull
                    S.Game.ship_faults = {}
                    S.Game.captain_hp = S.Explore.player.max_hp; S.Explore.player.hp = S.Explore.player.max_hp
                    for _, entry in ipairs(S.getLiveCrewList()) do entry.crew.hp = entry.crew.max_hp; entry.crew.injured = false end
                    Save.saveCheckpoint(); SFX.play("heal")
                    S.setStatusMsg("Hull 100%, all ship faults cleared & crew healed!", 3.0); M.active = false
                else SFX.play("ui_back") end
            end },
            { name = string.format("Bunker +4 Reaction Mass Fuel (-%d CR)", fuelCost), fn = function()
                if S.Game.credits >= fuelCost then
                    S.Game.credits = S.Game.credits - fuelCost; S.Game.fuel = S.Game.fuel + 4
                    Save.saveCheckpoint(); SFX.play("ui_ok"); S.setStatusMsg("Reaction tanks topped off (+4 Fuel)!", 2.8); M.active = false
                else SFX.play("ui_back") end
            end },
            { name = string.format("Buy +1 Field Med-Stim (-%d CR) [Owned: %d]", stimCost, S.Game.med_stims or 0), fn = function()
                if S.Game.credits >= stimCost then
                    S.Game.credits = S.Game.credits - stimCost; S.Game.med_stims = (S.Game.med_stims or 0) + 1
                    Save.writeDisk(true); SFX.play("ui_ok"); Combat.openBuildingModal("DEPOT_SERVICE")
                else SFX.play("ui_back") end
            end },
            { name = string.format("Buy +1 Squad Trauma Kit (-%d CR) [Owned: %d]", kitCost, S.Game.trauma_kits or 0), fn = function()
                if S.Game.credits >= kitCost then
                    S.Game.credits = S.Game.credits - kitCost; S.Game.trauma_kits = (S.Game.trauma_kits or 0) + 1
                    Save.writeDisk(true); SFX.play("ui_ok"); Combat.openBuildingModal("DEPOT_SERVICE")
                else SFX.play("ui_back") end
            end },
            { name = ">> Visit Orbital Shipyard (Upgrade Dawntreader Hull) <<", fn = function()
                Combat.openBuildingModal("DEPOT_SHIPYARD")
            end }
        }

    elseif kind == "DEPOT_MODS" then
        M.portrait_idx = 5
        M.title = "QUARTERMASTER // UPGRADES & MODS"
        M.desc = "Upgrade active firearm or install stackable ship & combat mods."
        local curW = Data.WEAPONS[S.Game.weapon_idx]
        local curMk = S.Game.weapon_mk[S.Game.weapon_idx]
        local upgCost = math.floor((38 + curMk * 28) * disc)
        M.items = {
            { name = (curMk < 3)
                and string.format("Upgrade %s -> Mk.%d (+25%% Dmg, -%d CR)", curW.name, curMk + 1, upgCost)
                or (curW.name .. " is MAXED (Mk.3)"),
              fn = function()
                if curMk < 3 and S.Game.credits >= upgCost then
                    S.Game.credits = S.Game.credits - upgCost
                    S.Game.weapon_mk[S.Game.weapon_idx] = curMk + 1
                    Save.saveCheckpoint(); SFX.play("fanfare")
                    S.setStatusMsg(curW.name .. " upgraded to Mk." .. (curMk + 1) .. "!", 3.0); M.active = false
                else SFX.play("ui_back") end
            end }
        }
        for idx, rel in ipairs(S.Game.hub_relics or {}) do
            local rcost = math.floor(rel.cost * disc)
            table.insert(M.items, {
                name = string.format("MOD: %s (-%d CR) -- %s", rel.name, rcost, rel.desc),
                fn = function()
                    if S.Game.credits >= rcost then
                        S.Game.credits = S.Game.credits - rcost
                        local m = S.grantRelic(rel); table.remove(S.Game.hub_relics, idx)
                        Save.saveCheckpoint(); SFX.play("fanfare"); S.setStatusMsg(m, 3.2); M.active = false
                    else SFX.play("ui_back") end
                end
            })
        end

    -- ------------------------------------------------------------------------
    -- LOCAL PLANETARY MAG-LEV (STRICTLY SAME-PLANET DISTRICTS ONLY!)
    -- ------------------------------------------------------------------------
    elseif kind == "TRANSIT" then
        M.portrait_idx = 3
        M.title = hub.planet .. " LOCAL MAG-LEV TRANSIT"
        M.desc = "Mag-Lev links local districts on " .. hub.planet .. " only. Fly to other planets via CIC Helm aboard " .. S.getShipName() .. "!"
        M.items = {}
        for dIdx, d in ipairs(hub.districts) do
            local isHere = (dIdx == (S.Game.district_idx or 1))
            table.insert(M.items, {
                name = isHere
                    and string.format("%s (%s) -- CURRENT DISTRICT", d.name, d.sub)
                    or string.format("Board Mag-Lev -> %s (%s) [FREE | Dungeon: %s]", d.name, d.sub, d.dungeon),
                fn = function()
                    if isHere then SFX.play("ui_back"); return end
                    S.Game.district_idx = dIdx
                    S.HubMemory.return_x = nil; S.HubMemory.return_y = nil
                    Save.saveCheckpoint(); SFX.play("dradis"); M.active = false
                    World.loadMap("HUB_TOWN", "ARRIVED VIA MAG-LEV: " .. string.upper(d.name))
                end
            })
        end
    end
end

function Combat.openCrewConflictDialog()
    S.clearComms()
    local live = S.getLiveCrewList()
    local n1 = live[1] and live[1].crew.short or "Helm Officer"
    local n2 = live[2] and live[2].crew.short or "MORT-7"

    S.Game.scene = "EVENT_DECISION"
    S.EventUI = {
        node = {
            name = S.getShipName() .. " GALLEY: MESS DISPUTE",
            desc = n1 .. " and " .. n2 .. " are arguing loudly over ration shares, faction loyalties, and the ship's debt.",
            choices = {
                { text = "1. Mediate & crack open reserve coffee (+1 Morale, +25 XP)", fn = function()
                    S.Game.morale = math.min(3, S.Game.morale + 1); S.Game.conflict_active = false
                    S.grantXP(25, false); SFX.play("heal")
                    World.loadMap("SHIP", "Dispute settled! Morale (" .. S.Game.morale .. "/3) & +25 XP.")
                end },
                { text = "2. Pull rank & order double shifts (+20 CR, -1 Morale)", fn = function()
                    S.Game.morale = S.Game.morale - 1; S.Game.conflict_active = false
                    if S.Game.morale <= 0 then Combat.triggerFailState("MUTINY ON THE BRIDGE!", "Crew locked you out of CIC.")
                    else S.Game.credits = S.Game.credits + 20; SFX.play("ui_ok"); World.loadMap("SHIP", "Double shifts squeezed +20 CR (-1 Morale).") end
                end }
            }
        },
        choice = 1
    }
end

-- ============================================================================
-- 4-STATION ATB SPACE COMBAT (WIRED WITH DAWNTREADER HULL BONUSES & CREDITS!)
-- ============================================================================
-- ============================================================================
-- 2D TOP-DOWN SPACE DOGFIGHT (OPTION 3 -- ASTEROID COVER + DRADIS + UNIFIED CONTROLS!)
-- Controls: D-Pad=Thrust/Drift, A=Railgun+PDC, L=Boost Dodge, R(Hold)=Target Lock, B=Salvo/Special
-- ============================================================================
-- ============================================================================
-- VERTICAL SPACE HAZARD GAUNTLET MINIGAME (PLAYABLE LEFT/RIGHT DODGE & BLAST!)
-- ============================================================================
function Combat.startHazardGauntlet(title, duration)
    S.clearComms()
    S.Game.scene = "HAZARD_GAUNTLET"
    S.HazardGauntlet = {
        title = title or "ORBITAL DEBRIS GAUNTLET",
        time_left = duration or 16.0,
        px = Data.VW * 0.5, py = Data.VH - 82,
        vx = 0, fire_cd = 0, dodge_t = 0, dodge_cd = 0, hit_flash = 0,
        shield = S.getShipMaxShield(), max_shield = S.getShipMaxShield(),
        spawn_t = 0.4,
        hazards = {}, bullets = {}, pickups = {}, sparks = {},
        cr_gained = 0, fuel_gained = 0, hull_gained = 0, destroyed = 0
    }
end

function Combat.updateHazardGauntlet(dt, Input)
    local HG = S.HazardGauntlet
    if not HG then return end
    local drvLvl = S.getRetrofit("drives")
    local wepLvl = S.getRetrofit("weapons")
    local spd = (240 + (drvLvl - 1) * 45) * (S.getCrewByRole("PILOT") and 1.15 or 1.0)

    HG.time_left = HG.time_left - dt
    HG.fire_cd = math.max(0, HG.fire_cd - dt)
    HG.dodge_t = math.max(0, HG.dodge_t - dt)
    HG.dodge_cd = math.max(0, HG.dodge_cd - dt)
    HG.hit_flash = math.max(0, HG.hit_flash - dt)

    local ix, iy = 0, 0
    if Input.isDown("left")  then ix = -1 end
    if Input.isDown("right") then ix = 1 end
    if Input.isDown("up")    then iy = -0.55 end
    if Input.isDown("down")  then iy = 0.55 end

    if Input.pressed["roll"] and HG.dodge_cd <= 0 then
        HG.dodge_t = 0.30
        HG.dodge_cd = math.max(0.75, 1.5 - (drvLvl - 1) * 0.25)
        HG.vx = (ix ~= 0 and ix or 1) * spd * 1.9
        SFX.play("ui_move", 0.25)
    end

    if HG.dodge_t > 0 then
        HG.px = S.clamp(HG.px + HG.vx * dt, 34, Data.VW - 34)
    else
        HG.px = S.clamp(HG.px + ix * spd * dt, 34, Data.VW - 34)
        HG.py = S.clamp(HG.py + iy * spd * 0.7 * dt, Data.VH * 0.55, Data.VH - 48)
    end

    if Input.isDown("a") and HG.fire_cd <= 0 then
        HG.fire_cd = math.max(0.14, 0.24 - (wepLvl - 1) * 0.03)
        SFX.play("railgun", 0.16)
        table.insert(HG.bullets, { x = HG.px, y = HG.py - 24, vy = -540, dmg = 16 + wepLvl * 6 })
    end

    HG.spawn_t = HG.spawn_t - dt
    if HG.spawn_t <= 0 then
        HG.spawn_t = math.max(0.26, 0.52 - (S.Game.threat_lvl - 1) * 0.04)
        local r = math.random()
        local kind = (r < 0.58) and "ROCK" or ((r < 0.82) and "MINE" or "POD")
        local hp = (kind == "ROCK") and 32 or ((kind == "MINE") and 18 or 16)
        table.insert(HG.hazards, {
            kind = kind, x = math.random(36, Data.VW - 36), y = -28,
            vy = (kind == "MINE" and 185 or 145) + math.random(0, 65),
            vx = (math.random() - 0.5) * 45,
            r = (kind == "ROCK") and math.random(16, 26) or 14, hp = hp, max_hp = hp
        })
    end

    for i = #HG.bullets, 1, -1 do
        local b = HG.bullets[i]
        b.y = b.y + b.vy * dt
        local dead = (b.y < -12)
        if not dead then
            for hi = #HG.hazards, 1, -1 do
                local hz = HG.hazards[hi]
                if S.dist2d(b.x, b.y, hz.x, hz.y) < hz.r + 6 then
                    hz.hp = hz.hp - b.dmg; dead = true
                    if hz.hp <= 0 then
                        HG.destroyed = HG.destroyed + 1; SFX.play("explosion", 0.16)
                        if hz.kind == "POD" or math.random() < 0.28 then
                            local pk = (math.random() < 0.55) and "CR" or ((math.random() < 0.55) and "FUEL" or "HULL")
                            table.insert(HG.pickups, { x = hz.x, y = hz.y, vy = 95, kind = pk })
                        end
                        table.remove(HG.hazards, hi)
                    else SFX.play("hit", 0.14) end
                    break
                end
            end
        end
        if dead then table.remove(HG.bullets, i) end
    end

    for i = #HG.hazards, 1, -1 do
        local hz = HG.hazards[i]
        hz.x = hz.x + hz.vx * dt; hz.y = hz.y + hz.vy * dt
        if hz.y > Data.VH + 34 then table.remove(HG.hazards, i)
        elseif HG.dodge_t <= 0 and S.dist2d(HG.px, HG.py, hz.x, hz.y) < hz.r + 16 then
            local dmg = (hz.kind == "MINE") and 28 or 18
            HG.hit_flash = 0.18; S.addShake(3.5, 0.16); SFX.play("explosion", 0.22)
            local rem = math.max(0, dmg - HG.shield)
            HG.shield = math.max(0, HG.shield - dmg)
            S.Game.ship.hull = math.max(10, S.Game.ship.hull - rem)
            if rem > 0 then S.maybeSpawnShipFault(0.25) end
            table.remove(HG.hazards, i)
        end
    end

    for i = #HG.pickups, 1, -1 do
        local pk = HG.pickups[i]
        pk.y = pk.y + pk.vy * dt
        if pk.y > Data.VH + 20 then table.remove(HG.pickups, i)
        elseif S.dist2d(HG.px, HG.py, pk.x, pk.y) < 28 then
            SFX.play("fanfare", 0.22)
            if pk.kind == "CR" then S.Game.credits = S.Game.credits + 18; HG.cr_gained = HG.cr_gained + 18
            elseif pk.kind == "FUEL" then S.Game.fuel = S.Game.fuel + 1; HG.fuel_gained = HG.fuel_gained + 1
            else S.Game.ship.hull = math.min(S.getShipMaxHull(), S.Game.ship.hull + 18); HG.hull_gained = HG.hull_gained + 18 end
            table.remove(HG.pickups, i)
        end
    end

    if HG.time_left <= 0 then
        S.grantXP(40, false); SFX.play("fanfare"); Save.writeDisk(true)
        World.loadMap("SHIP", string.format("GAUNTLET CLEARED! +%d CR, +%d Fuel, +%d Hull & +40 XP!",
            HG.cr_gained, HG.fuel_gained, HG.hull_gained))
    end
end

-- ============================================================================
-- 2D TOP-DOWN SPACE DOGFIGHT (v5.6: 3x ARENA 2400x1800, 2.2x HP, MULTI-SHIP,
-- ASTEROID TURRETS, ANTI-MASH SURRENDER HAIL & VICTORY/DEFEAT ANIMATIONS!)
-- ============================================================================
function Combat.startSpaceCombat(cfg)
    S.clearComms()
    S.Game.scene = "SPACE_COMBAT"
    local th = S.Game.threat_lvl or 1
    local maxHull = S.getShipMaxHull()
    local maxShld = S.getShipMaxShield()
    S.Game.ship.max_hull = maxHull
    S.Game.ship.hull = S.clamp(S.Game.ship.hull or maxHull, 30, maxHull)

    local eName = cfg.name or "SYNDICATE RAIDER"
    local eFaction = cfg.faction or ""
    if eFaction == "" then
        local nm = string.upper(eName)
        if string.find(nm, "PMC") or string.find(nm, "REPO") then eFaction = "PMC"
        elseif string.find(nm, "MCRN") then eFaction = "MCRN"
        elseif string.find(nm, "OPA") then eFaction = "OPA"
        elseif string.find(nm, "CORPO") then eFaction = "CORPO"
        elseif string.find(nm, "NAVAL") or string.find(nm, "PATROL") or string.find(nm, "UN ") then eFaction = "UN"
        else eFaction = "SYNDICATE" end
    end
    S.recordFact("last_enemy_name", eName)
    S.recordFact("last_enemy_faction", eFaction)

    local aw, ah = 2400, 1800
    local asteroids = {}
    for i = 1, 24 do
        local ax = 220 + ((i * 397) % (aw - 440)) + math.random(-60, 60)
        local ay = 180 + ((i * 271) % (ah - 360)) + math.random(-50, 50)
        if S.dist2d(ax, ay, 480, 900) > 180 and S.dist2d(ax, ay, 1820, 900) > 200 then
            table.insert(asteroids, { x = ax, y = ay, r = math.random(28, 52), rot = math.random() * 6.28 })
        end
    end

    local baseHull = math.floor((cfg.hull or (85 + th * 18)) * 2.25)
    local enemies = {
        {
            id = 1, primary = true, name = eName, faction = eFaction,
            x = 1780, y = 900, vx = 0, vy = 0, ang = math.pi,
            hull = baseHull, max_hull = baseHull,
            fire_cd = 1.0, torp_cd = 3.2, emp_t = 0, hit_flash = 0,
            orbit_dir = (math.random() < 0.5) and 1 or -1,
            wild = cfg.wild, boardable = cfg.boardable, isBoss = cfg.isBoss
        }
    }
    local escortCnt = (cfg.isBoss or th >= 2) and 2 or ((math.random() < 0.55) and 1 or 0)
    for ei = 1, escortCnt do
        local escHull = math.floor(baseHull * 0.42)
        table.insert(enemies, {
            id = ei + 1, primary = false, name = eFaction .. " INTERCEPTOR", faction = eFaction,
            x = 1660 + math.random(-90, 90), y = 900 + ((ei == 1) and -190 or 190),
            vx = 0, vy = 0, ang = math.pi,
            hull = escHull, max_hull = escHull,
            fire_cd = 0.8 + ei * 0.3, torp_cd = 99, emp_t = 0, hit_flash = 0,
            orbit_dir = (ei == 1) and 1 or -1, wild = true, boardable = false, isBoss = false
        })
    end

    local turrets = {}
    local turretCnt = (cfg.isBoss or th >= 2) and 3 or 2
    for ti = 1, math.min(turretCnt, #asteroids) do
        local ast = asteroids[ti * 3] or asteroids[ti]
        if ast then
            table.insert(turrets, {
                x = ast.x, y = ast.y, r = 16,
                hp = 75 + th * 18, max_hp = 75 + th * 18,
                fire_cd = 1.6 + ti * 0.4, telegraph_t = 0, ang = math.pi, hit_flash = 0
            })
        end
    end

    S.SpaceCombat = {
        aw = aw, ah = ah,
        cam = { x = 480 - Data.VW * 0.5, y = 900 - Data.VH * 0.5 },
        phase = "FIGHT", phase_t = 0, hail_lock_t = 0, hail_cursor = 1, hail_ignored = false,
        outcome_title = "", outcome_sub = "", outcome_action = nil,
        asteroids = asteroids, turrets = turrets,
        bullets = {}, torps = {}, sparks = {},
        p = {
            x = 480, y = 900, vx = 0, vy = 0, ang = 0,
            shield = maxShld, max_shield = maxShld, sh_delay = 0,
            fire_cd = 0, pdc_cd = 0, boost_t = 0, boost_cd = 0,
            spec_cd = 0, hit_flash = 0
        },
        enemies = enemies, enemy = enemies[1],
        log = S.pickQuip("combat_start")
    }
end

local function spawnSpaceSpark(SC, x, y, col, cnt)
    for i = 1, (cnt or 6) do
        table.insert(SC.sparks, {
            x = x, y = y, vx = (math.random() - 0.5) * 210, vy = (math.random() - 0.5) * 210,
            life = 0.25 + math.random() * 0.35, col = col
        })
    end
end

local function finishSpaceVictory(SC, surrendered)
    local e = SC.enemies[1] or SC.enemy
    if S.hasCrewTrait("JURY_RIGGER") then S.Game.ship.hull = math.min(S.getShipMaxHull(), S.Game.ship.hull + 12) end
    local xpWin = e.isBoss and 115 or 65
    S.grantXP(xpWin, false)
    if surrendered then
        local rew = math.floor((42 + S.Game.threat_lvl * 12) * S.getSalvageMult())
        S.Game.credits = S.Game.credits + rew; S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + rew
        if e.isBoss then Combat.completeContractRun("SURRENDER ACCEPTED! +" .. rew .. " CR!")
        else World.loadMap("SHIP", e.name .. " surrendered! +" .. rew .. " CR & +" .. xpWin .. " XP.") end
    elseif e.boardable then
        local nm = string.upper(e.name or "")
        local bcls = "FRIGATE"
        if e.isBoss or string.find(nm, "DREADNOUGHT") or string.find(nm, "CRUISER") or string.find(nm, "WARDEN") then bcls = "DREADNOUGHT"
        elseif string.find(nm, "RAIDER") or string.find(nm, "TRAP") or string.find(nm, "SKIFF") or string.find(nm, "INTERCEPTOR") then bcls = "RAIDER" end
        Combat.openPartySelect("BOARDING PARTY (PICK UP TO 2 CREW)", function()
            S.Game.board_ship_class = bcls; World.loadMap("BOARDING", "")
        end)
    else
        local bonus = SC.hail_ignored and 1.35 or 1.0
        local rew = math.floor((38 + S.Game.threat_lvl * 12) * S.getSalvageMult() * bonus)
        S.Game.credits = S.Game.credits + rew; S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + rew
        if SC.hail_ignored and e.faction and e.faction ~= "SYNDICATE" then S.applyRepDelta({ [e.faction] = -1 }) end
        if e.isBoss then Combat.completeContractRun("TARGET DESTROYED! Contract Complete!")
        else World.loadMap("SHIP", "TARGET DESTROYED! +" .. rew .. " CR & +" .. xpWin .. " XP.") end
    end
end

function Combat.updateSpaceCombat(dt, Input)
    local SC = S.SpaceCombat
    if not SC or not SC.p then return end
    local p = SC.p
    local PAL = Data.PAL

    for i = #SC.sparks, 1, -1 do
        local sp = SC.sparks[i]; sp.x = sp.x + sp.vx * dt; sp.y = sp.y + sp.vy * dt; sp.life = sp.life - dt
        if sp.life <= 0 then table.remove(SC.sparks, i) end
    end

    if SC.phase == "SURRENDER_HAIL" then
        SC.hail_lock_t = math.max(0, SC.hail_lock_t - dt)
        if SC.hail_lock_t <= 0 then
            if Input.pressed["up"] or Input.pressed["down"] then
                SC.hail_cursor = (SC.hail_cursor == 1) and 2 or 1; SFX.play("ui_move")
            elseif Input.pressed["a"] then
                SFX.play("ui_ok")
                if SC.hail_cursor == 1 then
                    SC.phase = "VICTORY_ANIM"; SC.phase_t = 0
                    SC.outcome_title = "SURRENDER ACCEPTED"
                    SC.outcome_sub = (SC.enemy.name or "Enemy") .. " powered down weapons and transferred cargo."
                    SC.outcome_action = function() finishSpaceVictory(SC, true) end
                    SFX.play("fanfare")
                else
                    SC.hail_ignored = true; SC.phase = "FIGHT"
                    SC.log = "HAIL IGNORED! Weapons free -- finish the crippled hull!"
                end
            end
        end
        return
    end

    if SC.phase == "VICTORY_ANIM" or SC.phase == "DEFEAT_ANIM" then
        SC.phase_t = SC.phase_t + dt
        if SC.phase_t < 2.2 and math.random() < 0.25 then
            local tx = (SC.phase == "VICTORY_ANIM" and SC.enemy) and SC.enemy.x or p.x
            local ty = (SC.phase == "VICTORY_ANIM" and SC.enemy) and SC.enemy.y or p.y
            spawnSpaceSpark(SC, tx + math.random(-28, 28), ty + math.random(-28, 28), (math.random() < 0.5) and PAL.amber or PAL.warn, 8)
            if math.random() < 0.35 then SFX.play("explosion", 0.16); S.addShake(2.2, 0.10) end
        end
        if SC.phase_t >= 0.8 and (Input.pressed["a"] or Input.pressed["start"]) then
            if SC.outcome_action then SC.outcome_action() end
        end
        return
    end

    local liveCount, nearestE, bestD = 0, nil, 999999
    for _, en in ipairs(SC.enemies) do
        if en.hull > 0 then
            liveCount = liveCount + 1
            local d = S.dist2d(p.x, p.y, en.x, en.y)
            if d < bestD then bestD = d; nearestE = en end
        end
    end
    local primary = SC.enemies[1]
    SC.enemy = nearestE or primary

    if primary and not primary.wild and not SC.hail_ignored and primary.hull > 0 and primary.hull <= math.floor(primary.max_hull * 0.22) then
        SC.phase = "SURRENDER_HAIL"; SC.hail_lock_t = 0.75; SC.hail_cursor = 1
        SFX.play("dradis"); return
    end

    if liveCount == 0 then
        SC.phase = "VICTORY_ANIM"; SC.phase_t = 0
        SC.outcome_title = "TARGET DESTROYED"
        SC.outcome_sub = "All hostile contacts eliminated. Salvage vectors locked."
        SC.outcome_action = function() finishSpaceVictory(SC, false) end
        SFX.play("fanfare"); S.addShake(4.5, 0.25)
        return
    end

    local drvLvl = S.getRetrofit("drives")
    local wepLvl = S.getRetrofit("weapons")
    local ordLvl = S.getRetrofit("ordnance")
    local pilotBonus = (S.getCrewByRole("PILOT") and 1.15 or 1.0) * (S.Game.ship_tuned and 1.15 or 1.0)
    local accel = (280 + (drvLvl - 1) * 55 + S.getStat("REFLEX") * 12) * pilotBonus
    local maxSpd = (210 + (drvLvl - 1) * 38 + S.getStat("REFLEX") * 8) * pilotBonus

    p.fire_cd  = math.max(0, p.fire_cd - dt)
    p.pdc_cd   = math.max(0, p.pdc_cd - dt)
    p.boost_t  = math.max(0, p.boost_t - dt)
    p.boost_cd = math.max(0, p.boost_cd - dt)
    p.spec_cd  = math.max(0, p.spec_cd - dt)
    p.hit_flash= math.max(0, p.hit_flash - dt)
    p.sh_delay = math.max(0, p.sh_delay - dt)

    local shRegen = (S.getCrewByRole("MECHANIC") and 14 or 9) + S.getStat("TECH") * 1.5
    if p.sh_delay <= 0 and p.shield < p.max_shield then
        p.shield = math.min(p.max_shield, p.shield + shRegen * dt)
    end

    local ix, iy = 0, 0
    if Input.isDown("left")  then ix = -1 end
    if Input.isDown("right") then ix = 1 end
    if Input.isDown("up")    then iy = -1 end
    if Input.isDown("down")  then iy = 1 end
    if ix ~= 0 and iy ~= 0 then ix = ix * 0.7071; iy = iy * 0.7071 end

    if Input.pressed["roll"] and p.boost_cd <= 0 then
        local bdx, bdy = ix, iy
        if bdx == 0 and bdy == 0 then bdx, bdy = math.cos(p.ang), math.sin(p.ang) end
        p.vx = bdx * (maxSpd * 1.9); p.vy = bdy * (maxSpd * 1.9)
        p.boost_t = 0.36
        p.boost_cd = math.max(0.8, 1.8 - (drvLvl - 1) * 0.35 - S.getStat("REFLEX") * 0.06)
        SFX.play("ui_move", 0.25); spawnSpaceSpark(SC, p.x, p.y, PAL.cyan, 10)
    end

    if p.boost_t <= 0 then
        p.vx = p.vx + ix * accel * dt; p.vy = p.vy + iy * accel * dt
        local drag = math.exp(-1.9 * dt)
        p.vx = p.vx * drag; p.vy = p.vy * drag
        local spd = math.sqrt(p.vx * p.vx + p.vy * p.vy)
        if spd > maxSpd then p.vx = p.vx * (maxSpd / spd); p.vy = p.vy * (maxSpd / spd) end
    end

    if Input.isDown("lock") and nearestE then
        p.ang = math.atan2(nearestE.y - p.y, nearestE.x - p.x)
    elseif ix ~= 0 or iy ~= 0 then
        p.ang = math.atan2(iy, ix)
    end

    p.x = S.clamp(p.x + p.vx * dt, 44, SC.aw - 44)
    p.y = S.clamp(p.y + p.vy * dt, 44, SC.ah - 44)

    for _, ast in ipairs(SC.asteroids) do
        local dP = S.dist2d(p.x, p.y, ast.x, ast.y)
        if dP < ast.r + 20 and dP > 0.1 then
            local nx, ny = (p.x - ast.x) / dP, (p.y - ast.y) / dP
            p.x = ast.x + nx * (ast.r + 20); p.y = ast.y + ny * (ast.r + 20)
            p.vx = nx * 65; p.vy = ny * 65
        end
    end

    if Input.isDown("a") and p.fire_cd <= 0 then
        local wepMul = (1.0 + (wepLvl - 1) * 0.25) * (S.getCrewByRole("WEAPONS") and 1.15 or 1.0)
        local rDmg = math.floor((14 + S.getStat("GUNNERY") * 2 + (S.hasRelic("SABOTS") and 6 or 0)) * wepMul)
        p.fire_cd = math.max(0.18, 0.34 - (wepLvl - 1) * 0.04)
        local fireAng = p.ang
        -- Off-screen lock-on accuracy falloff!
        if Input.isDown("lock") and nearestE then
            local fovZ = S.getSpaceFOVZoom()
            local vwZ, vhZ = Data.VW / fovZ, Data.VH / fovZ
            local offScr = (nearestE.x < SC.cam.x or nearestE.x > SC.cam.x + vwZ or nearestE.y < SC.cam.y or nearestE.y > SC.cam.y + vhZ)
            if offScr then fireAng = fireAng + (math.random() - 0.5) * 0.52 end
        end
        SFX.play("railgun", 0.22)
        table.insert(SC.bullets, {
            x = p.x + math.cos(fireAng) * 26, y = p.y + math.sin(fireAng) * 26,
            vx = math.cos(fireAng) * 620, vy = math.sin(fireAng) * 620,
            friendly = true, dmg = rDmg, pierce = (wepLvl >= 3), life = 1.8
        })
    end

    if p.pdc_cd <= 0 then
        for ti = #SC.torps, 1, -1 do
            local tp = SC.torps[ti]
            if not tp.friendly and S.dist2d(p.x, p.y, tp.x, tp.y) < (115 + wepLvl * 20) then
                p.pdc_cd = math.max(0.28, 0.60 - wepLvl * 0.10)
                SFX.play("pdc", 0.25); spawnSpaceSpark(SC, tp.x, tp.y, PAL.amber, 10)
                table.remove(SC.torps, ti); SC.log = "PDC GRID: Intercepted incoming torpedo!"; break
            end
        end
    end

    if Input.pressed["abil"] and p.spec_cd <= 0 then
        p.spec_cd = math.max(3.8, 6.2 - S.getStat("TECH") * 0.25)
        local missiles = (S.getCrewByRole("ORDNANCE") and 3 or 2) + (ordLvl - 1)
        SFX.play("explosion", 0.18); S.addShake(3.0, 0.18)
        for m = 1, missiles do
            local a = p.ang + (m - (missiles + 1) * 0.5) * 0.30
            table.insert(SC.torps, {
                x = p.x + math.cos(a) * 20, y = p.y + math.sin(a) * 20,
                vx = math.cos(a) * 260, vy = math.sin(a) * 260,
                friendly = true, dmg = 20 + S.getStat("GUNNERY") * 2, life = 4.2
            })
        end
        if S.getCrewByRole("COMMS") or ordLvl >= 3 then
            for _, en in ipairs(SC.enemies) do en.emp_t = 2.4 end
        end
        if S.getCrewByRole("MECHANIC") then S.Game.ship.hull = math.min(S.getShipMaxHull(), S.Game.ship.hull + 18) end
        SC.log = string.format("SALVO AWAY! Launched %d homing warheads!", missiles)
    end

    for _, en in ipairs(SC.enemies) do
        if en.hull > 0 then
            en.emp_t = math.max(0, en.emp_t - dt); en.hit_flash = math.max(0, en.hit_flash - dt)
            local distPE = S.dist2d(p.x, p.y, en.x, en.y)
            local angToP = math.atan2(p.y - en.y, p.x - en.x)
            en.ang = angToP
            if en.emp_t <= 0 then
                local eSpd = en.primary and (en.isBoss and 82 or 105) or 148
                local desired = (distPE > 320) and angToP or (angToP + en.orbit_dir * 1.25)
                en.vx = en.vx + (math.cos(desired) * eSpd - en.vx) * 2.5 * dt
                en.vy = en.vy + (math.sin(desired) * eSpd - en.vy) * 2.5 * dt
                en.x = S.clamp(en.x + en.vx * dt, 64, SC.aw - 64)
                en.y = S.clamp(en.y + en.vy * dt, 64, SC.ah - 64)

                if distPE < 680 then
                    en.fire_cd = en.fire_cd - dt
                    if en.fire_cd <= 0 then
                        en.fire_cd = math.max(0.75, (en.primary and 1.35 or 1.65) - (S.Game.threat_lvl - 1) * 0.08)
                        SFX.play("ar_shot", 0.20)
                        table.insert(SC.bullets, {
                            x = en.x + math.cos(angToP) * 26, y = en.y + math.sin(angToP) * 26,
                            vx = math.cos(angToP) * 380, vy = math.sin(angToP) * 380,
                            friendly = false, dmg = (en.primary and 10 or 7) + S.Game.threat_lvl * 2, life = 2.4
                        })
                    end
                    if en.primary then
                        en.torp_cd = en.torp_cd - dt
                        if en.torp_cd <= 0 then
                            en.torp_cd = math.max(2.8, 4.4 - (S.Game.threat_lvl - 1) * 0.2)
                            SFX.play("alarm", 0.22)
                            table.insert(SC.torps, {
                                x = en.x + math.cos(angToP) * 24, y = en.y + math.sin(angToP) * 24,
                                vx = math.cos(angToP) * 155, vy = math.sin(angToP) * 155,
                                friendly = false, dmg = 20 + S.Game.threat_lvl * 3, life = 4.8
                            })
                        end
                    end
                end
            end
        end
    end

    for ti = #SC.turrets, 1, -1 do
        local tr = SC.turrets[ti]
        tr.hit_flash = math.max(0, tr.hit_flash - dt)
        local dTP = S.dist2d(p.x, p.y, tr.x, tr.y)
        if dTP < 540 then
            tr.ang = math.atan2(p.y - tr.y, p.x - tr.x)
            tr.fire_cd = tr.fire_cd - dt
            if tr.fire_cd <= 0.45 and tr.fire_cd > 0 then tr.telegraph_t = 0.45 end
            if tr.fire_cd <= 0 then
                tr.fire_cd = 2.2; tr.telegraph_t = 0
                SFX.play("ar_shot", 0.18)
                for s = -1, 1, 2 do
                    local a = tr.ang + s * 0.08
                    table.insert(SC.bullets, {
                        x = tr.x + math.cos(a) * 18, y = tr.y + math.sin(a) * 18,
                        vx = math.cos(a) * 340, vy = math.sin(a) * 340,
                        friendly = false, dmg = 9 + S.Game.threat_lvl, life = 2.0
                    })
                end
            end
        end
    end

    for i = #SC.bullets, 1, -1 do
        local b = SC.bullets[i]
        b.x = b.x + b.vx * dt; b.y = b.y + b.vy * dt; b.life = b.life - dt
        local dead = (b.life <= 0 or b.x < 0 or b.x > SC.aw or b.y < 0 or b.y > SC.ah)
        if not dead and b.friendly then
            for ti = #SC.turrets, 1, -1 do
                local tr = SC.turrets[ti]
                if S.dist2d(b.x, b.y, tr.x, tr.y) < 22 then
                    tr.hp = tr.hp - b.dmg; tr.hit_flash = 0.12; dead = true
                    spawnSpaceSpark(SC, b.x, b.y, PAL.amber, 7)
                    if tr.hp <= 0 then SFX.play("explosion", 0.18); table.remove(SC.turrets, ti) end
                    break
                end
            end
        end
        if not dead then
            for _, ast in ipairs(SC.asteroids) do
                if S.dist2d(b.x, b.y, ast.x, ast.y) < ast.r then
                    spawnSpaceSpark(SC, b.x, b.y, PAL.bevel, 4); dead = true; break
                end
            end
        end
        if not dead and b.friendly then
            for _, en in ipairs(SC.enemies) do
                if en.hull > 0 and S.dist2d(b.x, b.y, en.x, en.y) < (en.primary and 32 or 22) then
                    en.hull = math.max(0, en.hull - b.dmg); en.hit_flash = 0.12
                    SFX.play("hit", 0.2); spawnSpaceSpark(SC, b.x, b.y, PAL.cyan, 8)
                    if en.hull <= 0 then SFX.play("explosion", 0.22); spawnSpaceSpark(SC, en.x, en.y, PAL.amber, 18) end
                    dead = true; break
                end
            end
        elseif not dead and not b.friendly and p.boost_t <= 0 and S.dist2d(b.x, b.y, p.x, p.y) < 22 then
            p.sh_delay = 2.8; p.hit_flash = 0.14; S.addShake(2.5, 0.12)
            local rem = math.max(0, b.dmg - p.shield)
            p.shield = math.max(0, p.shield - b.dmg); S.Game.ship.hull = math.max(0, S.Game.ship.hull - rem)
            SFX.play(rem > 0 and "hit" or "shield"); spawnSpaceSpark(SC, b.x, b.y, PAL.warn, 8); dead = true
        end
        if dead then table.remove(SC.bullets, i) end
    end

    for i = #SC.torps, 1, -1 do
        local tp = SC.torps[i]
        tp.life = tp.life - dt
        local tgt = tp.friendly and nearestE or p
        if tgt then
            local a = math.atan2(tgt.y - tp.y, tgt.x - tp.x)
            local tSpd = tp.friendly and 270 or (S.getCrewByRole("COMMS") and 130 or 165)
            tp.vx = tp.vx + (math.cos(a) * tSpd - tp.vx) * 2.8 * dt
            tp.vy = tp.vy + (math.sin(a) * tSpd - tp.vy) * 2.8 * dt
        end
        tp.x = tp.x + tp.vx * dt; tp.y = tp.y + tp.vy * dt
        local dead = (tp.life <= 0)
        if not dead then
            for _, ast in ipairs(SC.asteroids) do
                if S.dist2d(tp.x, tp.y, ast.x, ast.y) < ast.r then
                    spawnSpaceSpark(SC, tp.x, tp.y, PAL.amber, 10); dead = true; break
                end
            end
        end
        if not dead and tp.friendly and nearestE and S.dist2d(tp.x, tp.y, nearestE.x, nearestE.y) < 32 then
            nearestE.hull = math.max(0, nearestE.hull - tp.dmg); nearestE.hit_flash = 0.16
            SFX.play("explosion", 0.2); S.addShake(3.2, 0.16); spawnSpaceSpark(SC, tp.x, tp.y, PAL.amber, 14); dead = true
        elseif not dead and not tp.friendly and p.boost_t <= 0 and S.dist2d(tp.x, tp.y, p.x, p.y) < 22 then
            p.sh_delay = 3.2; p.hit_flash = 0.22; S.addShake(4.8, 0.22)
            local rem = math.max(0, tp.dmg - p.shield)
            p.shield = math.max(0, p.shield - tp.dmg); S.Game.ship.hull = math.max(0, S.Game.ship.hull - rem)
            S.maybeSpawnShipFault(0.30); SFX.play("explosion"); spawnSpaceSpark(SC, tp.x, tp.y, PAL.warn, 16); dead = true
        end
        if dead then table.remove(SC.torps, i) end
    end

    if S.Game.ship.hull <= 0 then
        SC.phase = "DEFEAT_ANIM"; SC.phase_t = 0
        SC.outcome_title = "HULL BREACH // DAWNTREADER IV LOST"
        SC.outcome_sub = "Reactor containment failed under heavy fire."
        SC.outcome_action = function()
            Combat.triggerFailState("HULL BREACH // DAWNTREADER IV LOST",
                "Reactor containment failed under heavy fire. MORT-7 ejected into cold storage.")
        end
        SFX.play("explosion"); S.addShake(6.0, 0.35)
        return
    end

    local fovZ = S.getSpaceFOVZoom()
    local vwZ, vhZ = Data.VW / fovZ, Data.VH / fovZ
    SC.cam.x = S.clamp(SC.cam.x + (p.x - vwZ * 0.5 - SC.cam.x) * 6 * dt, 0, math.max(0, SC.aw - vwZ))
    SC.cam.y = S.clamp(SC.cam.y + (p.y - vhZ * 0.5 - SC.cam.y) * 6 * dt, 0, math.max(0, SC.ah - vhZ))
end

function Combat.updateCommsHail(Input)
    local H = S.HailUI
    if Input.pressed["up"] then H.cursor = (H.cursor - 2) % 4 + 1; SFX.play("ui_move") end
    if Input.pressed["down"] then H.cursor = (H.cursor % 4) + 1; SFX.play("ui_move") end
    if Input.pressed["a"] then
        local c = H.cfg
        if H.cursor == 1 then SFX.play("alarm"); Combat.startSpaceCombat(c)
        elseif H.cursor == 2 then
            if not c.wild and (S.getRep("UN") <= -3 or S.getRep("MCRN") <= -3) then
                Combat.triggerFailState("COURT-MARTIAL // IMPRISONMENT", "Surrendering at -3 Inner Rep resulted in life imprisonment!"); return
            end
            local baseChance = (c.wild and 0.15 or 0.50) + S.getStat("CHARISMA") * 0.05
            if S.Game.a_idx == 2 then baseChance = baseChance + 0.30 end
            if S.hasRelic("SPOOFER") then baseChance = baseChance + 0.20 end
            if math.random() < baseChance then
                local rew = 28 + S.Game.threat_lvl * 8
                S.Game.credits = S.Game.credits + rew; S.Game.total_credits_earned = (S.Game.total_credits_earned or 0) + rew
                S.grantXP(45, false); SFX.play("fanfare")
                if c.isBoss then Combat.completeContractRun("TARGET SURRENDERED! +" .. rew .. " CR!")
                else World.loadMap("SHIP", c.name .. " stood down! +" .. rew .. " CR & +45 XP.") end
            else S.applyRepDelta({ UN = -1 }); SFX.play("alarm"); Combat.startSpaceCombat(c) end
        elseif H.cursor == 3 then
            local bribe = math.floor((15 + S.Game.threat_lvl * 5) * S.getPriceMult())
            if not c.wild and (S.Game.credits or 0) >= bribe then
                S.Game.credits = S.Game.credits - bribe; SFX.play("ui_ok")
                if c.isBoss then Combat.completeContractRun("NEGOTIATED SETTLEMENT!")
                else World.loadMap("SHIP", "Paid " .. bribe .. " CR tariff. Vector cleared.") end
            else SFX.play("alarm"); Combat.startSpaceCombat(c) end
        elseif H.cursor == 4 then
            if S.Game.a_idx == 1 and not c.isBoss then
                SFX.play("ui_ok"); World.loadMap("SHIP", "MAVERICK BURN! Escaped with 0 Fuel & 0 Hull damage!")
            elseif S.Game.fuel > 0 and not c.isBoss then
                S.Game.fuel = S.Game.fuel - 1; S.Game.ship.hull = math.max(15, S.Game.ship.hull - 10)
                SFX.play("explosion"); World.loadMap("SHIP", "Emergency burn! Escaped taking -10 hull graze.")
            else SFX.play("alarm"); Combat.startSpaceCombat(c) end
        end
    end
end

return Combat
