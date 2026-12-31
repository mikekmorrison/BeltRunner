-- ============================================================================
-- src/ai.lua -- Directional Rubber-Band, 8-Role Away AI & Gungeon Bullet Patterns
-- ============================================================================

local Data  = require("src.data")
local S     = require("src.state")
local SFX   = require("src.sfx")
local World = require("src.world")
local FOW   = require("src.fow")

local AI = {}

local MAX_BREADCRUMBS = 10
local BREADCRUMB_DIST = 48
local RUBBERBAND_DIST = 420

local function angleDiff(a, b)
    local d = (a - b + math.pi) % (math.pi * 2) - math.pi
    return math.abs(d)
end

function AI.recordBreadcrumb()
    local E = S.Explore
    local p = E.player
    if not p or World.isSolidForWalk(p.x, p.y) then return end

    local crumbs = E.breadcrumbs
    if #crumbs == 0 then
        table.insert(crumbs, { x = p.x, y = p.y })
        return
    end
    local last = crumbs[#crumbs]
    if S.dist2d(p.x, p.y, last.x, last.y) >= BREADCRUMB_DIST then
        table.insert(crumbs, { x = p.x, y = p.y })
        if #crumbs > MAX_BREADCRUMBS then
            table.remove(crumbs, 1)
        end
    end
end

function AI.killCrewPermanently(crew_ref, cause)
    if not crew_ref or not crew_ref.alive then return end
    crew_ref.alive = false
    crew_ref.hp = 0

    -- Mark their Dawntreader IV Cabin as KIA Memorial!
    if S.Game.cabins then
        for i = 1, 6 do
            local cab = S.Game.cabins[i]
            if cab and cab.crew == crew_ref then
                cab.state = "KIA"
                cab.fallen_name = crew_ref.name
                cab.fallen_role = crew_ref.role_name
                break
            end
        end
    end

    table.insert(S.Game.fallen, {
        first = crew_ref.first,
        name = crew_ref.name,
        station = crew_ref.role_name or crew_ref.station,
        trait = crew_ref.trait.name,
        cause = cause or "KIA in the Belt",
        threat = S.Game.threat_lvl
    })
    S.Records.total_crew_lost = S.Records.total_crew_lost + 1
    if S.Hooks.saveHighScores then S.Hooks.saveHighScores() end
    S.Game.morale = math.max(1, S.Game.morale - 1)
    SFX.play("death")
    S.addShake(5, 0.3)
    S.setStatusMsg("KIA: " .. crew_ref.short .. " LOST PERMANENTLY! (-1 Morale)", 4.0)
end

local function isWalkableBox(x, y)
    return not World.isSolidForWalk(x - 8, y - 8)
       and not World.isSolidForWalk(x + 8, y - 8)
       and not World.isSolidForWalk(x - 8, y + 8)
       and not World.isSolidForWalk(x + 8, y + 8)
end

local function moveWithWhiskers(ent, dirx, diry, step)
    local nx = ent.x + dirx * step
    local ny = ent.y + diry * step

    if isWalkableBox(nx, ny) then
        ent.x, ent.y = nx, ny
        return true
    end

    local moved = false
    if math.abs(dirx) > 0.05 and isWalkableBox(nx, ent.y) then
        ent.x = nx; moved = true
    end
    if math.abs(diry) > 0.05 and isWalkableBox(ent.x, ny) then
        ent.y = ny; moved = true
    end
    if moved then return true end

    local baseAng = math.atan2(diry, dirx)
    local probeDist = math.max(20, step + 16)
    local offsets = { 0.7854, -0.7854, 1.309, -1.309, 1.5708, -1.5708 }
    for _, off in ipairs(offsets) do
        local a = baseAng + off
        local wx, wy = math.cos(a), math.sin(a)
        if isWalkableBox(ent.x + wx * probeDist, ent.y + wy * probeDist)
           and isWalkableBox(ent.x + wx * step, ent.y + wy * step) then
            ent.x = ent.x + wx * step
            ent.y = ent.y + wy * step
            return true
        end
    end
    return false
end

-- DIRECTIONAL Off-Screen Rubber-Band Teleport (FIXED per user feedback!):
-- Always places lagging crew on the exact viewport edge facing WHERE THEY GOT STUCK,
-- never from a random direction!
local function tryRubberBandTeleport(s, inCombat)
    local E = S.Explore
    local p = E.player
    local distP = S.dist2d(s.x, s.y, p.x, p.y)

    local cam = E.cam
    local offScreen = (s.x < cam.x - 20) or (s.x > cam.x + Data.VW + 20)
                   or (s.y < cam.y - 20) or (s.y > cam.y + Data.VH + 20)

    local needsTeleport = (distP > RUBBERBAND_DIST)
                       or (offScreen and not inCombat and distP > 270)
                       or (s.stuck_t > 2.2 and distP > 260)

    if not needsTeleport then return false end

    -- Compute exact direction from Captain toward where the crewmate got stuck!
    local stuckAng = math.atan2(s.y - p.y, s.x - p.x)
    local bestX, bestY = nil, nil
    local bestScore = 99999

    -- 1. First prefer a Captain breadcrumb that lies just outside the viewport on the crewmate's side!
    for i = #E.breadcrumbs, 1, -1 do
        local bc = E.breadcrumbs[i]
        local outsideCam = (bc.x < cam.x + 8) or (bc.x > cam.x + Data.VW - 8)
                        or (bc.y < cam.y + 8) or (bc.y > cam.y + Data.VH - 8)
        local dToP = S.dist2d(bc.x, bc.y, p.x, p.y)
        if outsideCam and isWalkableBox(bc.x, bc.y) and dToP <= 390 then
            local bcAng = math.atan2(bc.y - p.y, bc.x - p.x)
            local diff = angleDiff(bcAng, stuckAng)
            if diff <= 1.05 then -- Within ~60 deg of stuck direction
                local score = diff * 100 + S.dist2d(bc.x, bc.y, s.x, s.y) * 0.2
                if score < bestScore then
                    bestScore = score
                    bestX, bestY = bc.x, bc.y
                end
            end
        end
    end

    -- 2. Otherwise probe a tight directional arc (+/- 45 deg) centered strictly on `stuckAng`
    if not bestX then
        local arcOffsets = { 0, 0.22, -0.22, 0.44, -0.44, 0.68, -0.68, 0.85, -0.85 }
        for _, off in ipairs(arcOffsets) do
            local ang = stuckAng + off
            for rad = 250, 350, 25 do
                local cx = S.clamp(p.x + math.cos(ang) * rad, 48, E.map_w - 48)
                local cy = S.clamp(p.y + math.sin(ang) * rad, 48, E.map_h - 48)
                local outsideCam = (cx < cam.x - 4) or (cx > cam.x + Data.VW + 4)
                                or (cy < cam.y - 4) or (cy > cam.y + Data.VH + 4)
                if outsideCam and isWalkableBox(cx, cy) then
                    bestX, bestY = cx, cy
                    break
                end
            end
            if bestX then break end
        end
    end

    -- 3. Final fallback: the breadcrumb physically closest to the stuck crewmate
    if not bestX and #E.breadcrumbs > 0 then
        local closestD = 99999
        for _, bc in ipairs(E.breadcrumbs) do
            local d = S.dist2d(bc.x, bc.y, s.x, s.y)
            if d < closestD and isWalkableBox(bc.x, bc.y) then
                closestD = d; bestX, bestY = bc.x, bc.y
            end
        end
    end

    if bestX and bestY then
        s.x, s.y = bestX, bestY
        s.tx, s.ty = p.x, p.y
        s.stuck_t = 0
        return true
    end
    return false
end

local function evaluateSquadCoverTarget(s, idx)
    local E = S.Explore
    local p = E.player
    local isBreacher = (s.role == "BREACHER")
    local wingOffset = (idx == 1) and -60 or 60
    local bestX = p.x + p.dx * (isBreacher and 84 or -36) - p.dy * wingOffset
    local bestY = p.y + p.dy * (isBreacher and 84 or -36) + p.dx * wingOffset
    local bestScore = 9999
    local pr = math.floor(p.y / Data.TILE_S) + 1
    local pc = math.floor(p.x / Data.TILE_S) + 1

    for r = math.max(2, pr - 7), math.min(E.rows - 2, pr + 7) do
        for c = math.max(2, pc - 7), math.min(E.cols - 2, pc + 7) do
            if E.map[r][c] == 2 then
                local cx, cy = (c - 0.5) * Data.TILE_S, (r + 0.6) * Data.TILE_S
                if isWalkableBox(cx, cy) then
                    local forwardDot = (cx - p.x) * p.dx + (cy - p.y) * p.dy
                    local validRow = isBreacher and (forwardDot >= 16 and forwardDot <= 170)
                                  or (forwardDot >= -90 and forwardDot <= 32)
                    if validRow then
                        local d = S.dist2d(cx, cy, bestX, bestY)
                        if d < bestScore then
                            bestScore = d
                            bestX, bestY = cx, cy
                        end
                    end
                end
            end
        end
    end

    if isWalkableBox(bestX, bestY) then
        s.tx, s.ty = bestX, bestY
    else
        s.tx, s.ty = p.x - p.dx * 40, p.y - p.dy * 40
    end
end

function AI.updateSquadMember(s, idx, dt, player_spd, inCombat)
    local E_as = S.Explore
    if E_as and E_as.player and not s.dead_in_op and (s.bleedout or 0) <= 0 then
        local visW, visH = Data.VW / Data.WORLD_ZOOM, Data.VH / Data.WORLD_ZOOM
        local off = (s.x < E_as.cam.x - 16 or s.x > E_as.cam.x + visW + 16 or s.y < E_as.cam.y - 16 or s.y > E_as.cam.y + visH + 16)
        if off then
            s.offscreen_t = (s.offscreen_t or 0) + dt
            if s.offscreen_t >= 2.5 then
                s.offscreen_t = 0
                local bc = E_as.breadcrumbs
                local target = (bc and #bc >= 2) and bc[math.max(1, #bc - 2)] or { x = E_as.player.x - (E_as.player.dx or 0) * 28, y = E_as.player.y - (E_as.player.dy or 1) * 28 }
                if not World.isSolidForWalk(target.x, target.y) then
                    s.x, s.y = target.x, target.y
                else
                    s.x, s.y = E_as.player.x, E_as.player.y
                end
            end
        else
            s.offscreen_t = 0
        end
    end
    if s.dead_in_op then return end
    local E = S.Explore
    local p = E.player

    -- Bleedout countdown
    if s.bleedout > 0 then
        s.bleedout = s.bleedout - dt
        if S.dist2d(s.x, s.y, p.x, p.y) < 34 then
            s.bleedout = 0
            s.hp = math.floor(s.max_hp * 0.40)
            s.ref.injured = true
            SFX.play("heal")
            if S.Hooks.addFloatText then S.Hooks.addFloatText(s.x, s.y - 16, "STABILIZED!", Data.PAL.console) end
            S.setStatusMsg("Stabilized " .. s.name .. "! Visit Dawntreader Medbay to cure injury.", 3.0)
        elseif s.bleedout <= 0 then
            s.dead_in_op = true
            AI.killCrewPermanently(s.ref, "Bled out during away operation")
            if S.Hooks.addFloatText then S.Hooks.addFloatText(s.x, s.y - 16, "KIA!", Data.PAL.warn) end
        end
        return
    end

    if tryRubberBandTeleport(s, inCombat) then return end

    local traitSpd = (s.ref.trait.id == "BELTER_BORN") and 1.15 or 1.0
    if s.role_id == "PILOT" then traitSpd = traitSpd * 1.12 end
    s.linger = math.max(0, s.linger - dt)

    local hasDirectLOS = FOW.hasLineOfSight(s.x, s.y, p.x, p.y)
    local targetX, targetY = s.tx, s.ty

    if not hasDirectLOS and #E.breadcrumbs > 0 then
        local chosen = E.breadcrumbs[1]
        for i = #E.breadcrumbs, 1, -1 do
            local bc = E.breadcrumbs[i]
            if FOW.hasLineOfSight(s.x, s.y, bc.x, bc.y) then
                chosen = bc; break
            end
        end
        targetX, targetY = chosen.x, chosen.y
    else
        if not inCombat then
            local side = (idx == 1) and -44 or 44
            s.tx = p.x - p.dx * 44 - p.dy * side
            s.ty = p.y - p.dy * 44 + p.dx * side
        elseif s.linger <= 0 then
            evaluateSquadCoverTarget(s, idx)
            s.linger = 1.6 + math.random() * 1.4
        end
        targetX, targetY = s.tx, s.ty
    end

    local dx, dy = targetX - s.x, targetY - s.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > 5.0 then
        local step = math.min(dist, player_spd * traitSpd * dt)
        local ndx, ndy = dx / dist, dy / dist
        s.dx, s.dy = ndx, ndy
        local moved = moveWithWhiskers(s, ndx, ndy, step)
        s.moving = moved
        if moved then s.stuck_t = math.max(0, (s.stuck_t or 0) - dt * 2)
        else s.stuck_t = (s.stuck_t or 0) + dt end
    else
        s.moving = false
        s.stuck_t = 0
    end

    -- Role-Specific Active Away Utility (Corpsman Field Heals / Mechanic Shield Boosts!)
    if inCombat then
        s.util_cd = (s.util_cd or 3.0) - dt
        if s.role_id == "CORPSMAN" and s.util_cd <= 0 then
            -- Revive downed teammate or heal wounded Captain!
            local didHeal = false
            for _, ally in ipairs(E.squad) do
                if ally ~= s and not ally.dead_in_op and ally.bleedout > 0 then
                    ally.bleedout = 0
                    ally.hp = math.floor(ally.max_hp * 0.50)
                    SFX.play("heal")
                    if S.Hooks.addFloatText then S.Hooks.addFloatText(ally.x, ally.y - 16, "CORPSMAN REVIVE!", Data.PAL.console) end
                    didHeal = true; break
                end
            end
            if not didHeal and p.hp < p.max_hp * 0.85 then
                p.hp = math.min(p.max_hp, p.hp + 20)
                SFX.play("heal")
                if S.Hooks.addFloatText then S.Hooks.addFloatText(p.x, p.y - 16, "+20 MED-PULSE", Data.PAL.console) end
                didHeal = true
            end
            s.util_cd = didHeal and 6.5 or 2.0
        elseif s.role_id == "MECHANIC" and s.util_cd <= 0 then
            if p.shield < p.max_shield then
                p.shield = math.min(p.max_shield, p.shield + 14)
                if S.Hooks.addFloatText then S.Hooks.addFloatText(p.x, p.y - 16, "+14 SHD BOOST", Data.PAL.cyan) end
                s.util_cd = 6.0
            else
                s.util_cd = 2.0
            end
        end

        -- Squad Firing
        s.cd = s.cd - dt
        s.pop_timer = math.max(0, s.pop_timer - dt)
        if s.cd <= 0 then
            local bestE, bestD = nil, 440
            for _, e in ipairs(E.enemies) do
                local d = S.dist2d(e.x, e.y, s.x, s.y)
                if d < bestD and FOW.hasLineOfSight(s.x, s.y, e.x, e.y) then
                    bestD = d; bestE = e
                end
            end
            if bestE then
                local isHeavy = (s.role_id == "MARINE" or s.role_id == "WEAPONS" or s.role_id == "ORDNANCE")
                local baseCd = (s.role_id == "ORDNANCE") and 2.1 or (isHeavy and 1.05 or 1.45)
                if s.ref.trait.id == "TRIGGER_HAPPY" then baseCd = baseCd * 0.75 end
                s.cd = baseCd
                s.pop_timer = 0.35
                local spread = (s.ref.trait.id == "TRIGGER_HAPPY") and 0.22 or 0.12
                local ang = math.atan2(bestE.y - s.y, bestE.x - s.x) + (math.random() - 0.5) * spread
                local dmg = (s.role_id == "MARINE") and 11 or ((s.role_id == "ORDNANCE") and 14 or (isHeavy and 8 or 5))
                if s.ref.trait.id == "EX_MCRN" then dmg = math.ceil(dmg * 1.25) end
                if s.ref.trait.id == "COLD_BLOODED" and (s.hp / s.max_hp) < 0.45 then dmg = math.ceil(dmg * 1.35) end
                local shots = (s.role_id == "MARINE") and 2 or 1
                for k = 1, shots do
                    local off = (shots == 2) and ((k == 1) and -0.08 or 0.08) or 0
                    table.insert(E.bullets, {
                        x = s.x, y = s.y - 8,
                        vx = math.cos(ang + off) * 410, vy = math.sin(ang + off) * 410,
                        friendly = true, dmg = dmg, dist = 0, owner_crew = s.ref,
                        explosive = (s.role_id == "ORDNANCE"),
                        emp = (s.role_id == "COMMS")
                    })
                end
            end
        end
    end
end

-- ============================================================================
-- ENTER THE GUNGEON-INSPIRED PATTERNED ENEMY AI
-- ============================================================================
function AI.updateEnemies(dt)
    local E = S.Explore
    local p = E.player
    for _, e in ipairs(E.enemies) do
        e.exposed_timer = math.max(0, e.exposed_timer - dt)
        e.hit_flash = math.max(0, e.hit_flash - dt)
        if e.stun_timer > 0 then
            e.stun_timer = e.stun_timer - dt
            e.telegraph = 0
        else
            local distP = S.dist2d(e.x, e.y, p.x, p.y)
            local canSee = (distP < 500) and FOW.hasLineOfSight(e.x, e.y, p.x, p.y)
            if canSee then
                if e.etype == "BRUISER" and distP > 115 then
                    local ang = math.atan2(p.y - e.y, p.x - e.x)
                    e.dx, e.dy = math.cos(ang), math.sin(ang)
                    moveWithWhiskers(e, e.dx, e.dy, 48 * dt)
                else
                    e.dx, e.dy = e.vx, (e.vy ~= 0 and e.vy or 0.25)
                    local enx = e.x + e.vx * dt
                    if World.isSolidForWalk(enx - 12, e.y) or World.isSolidForWalk(enx + 12, e.y) or math.random() < 0.015 then
                        e.vx = -e.vx
                    else e.x = enx end
                    if e.vy ~= 0 then
                        local eny = e.y + e.vy * dt
                        if World.isSolidForWalk(e.x, eny - 12) or World.isSolidForWalk(e.x, eny + 12) or math.random() < 0.02 then
                            e.vy = -e.vy
                        else e.y = eny end
                    end
                end

                e.cd = e.cd - dt
                if e.etype == "SNIPER" and e.cd <= 0.70 and e.cd > 0 then
                    e.telegraph = 0.70
                    e.aim_ang = math.atan2(p.y - e.y, p.x - e.x)
                end

                if e.cd <= 0 then
                    e.cd = e.base_cd + math.random() * 0.45
                    e.telegraph = 0
                    e.pattern_flip = 1 - (e.pattern_flip or 0)

                    -- Marines draw aggro preferentially!
                    local target = p
                    for _, s in ipairs(E.squad) do
                        local pull = (s.role_id == "MARINE") and 0.65 or 0.40
                        if not s.dead_in_op and s.bleedout == 0
                           and S.dist2d(e.x, e.y, s.x, s.y) < distP + 60
                           and FOW.hasLineOfSight(e.x, e.y, s.x, s.y)
                           and math.random() < pull then
                            target = s; break
                        end
                    end
                    local ang = (e.etype == "SNIPER") and e.aim_ang
                                or math.atan2(target.y - e.y, target.x - e.x)
                    SFX.play("enemy_shot", 0.2)

                    -- Readable Gungeon-style projectile patterns (clear gaps to dodge roll through!)
                    if e.etype == "BOSS" then
                        if e.pattern_flip == 0 then
                            -- 5-way crimson orb fan!
                            for k = -2, 2 do
                                local a = ang + k * 0.24
                                table.insert(E.bullets, {
                                    x = e.x, y = e.y, vx = math.cos(a) * 265, vy = math.sin(a) * 265,
                                    friendly = false, dmg = e.dmg, dist = 0, orb = true
                                })
                            end
                        else
                            -- Focused 3-bolt staggered burst
                            for k = -1, 1 do
                                local a = ang + k * 0.14
                                table.insert(E.bullets, {
                                    x = e.x, y = e.y, vx = math.cos(a) * 320, vy = math.sin(a) * 320,
                                    friendly = false, dmg = e.dmg, dist = 0, orb = true
                                })
                            end
                        end
                    elseif e.etype == "BRUISER" then
                        -- 3-way wide spread fan
                        for k = -1, 1 do
                            local a = ang + k * 0.26
                            table.insert(E.bullets, {
                                x = e.x, y = e.y, vx = math.cos(a) * 250, vy = math.sin(a) * 250,
                                friendly = false, dmg = e.dmg, dist = 0, orb = true
                            })
                        end
                    elseif e.etype == "SNIPER" then
                        table.insert(E.bullets, {
                            x = e.x, y = e.y, vx = math.cos(ang) * 470, vy = math.sin(ang) * 470,
                            friendly = false, dmg = e.dmg, dist = 0, orb = false
                        })
                    elseif e.etype == "DRONE" then
                        for k = -1, 1, 2 do
                            local a = ang + k * 0.10
                            table.insert(E.bullets, {
                                x = e.x, y = e.y, vx = math.cos(a) * 290, vy = math.sin(a) * 290,
                                friendly = false, dmg = e.dmg, dist = 0, orb = true
                            })
                        end
                    else
                        -- Grunt: crisp 2-shot aimed pair
                        for k = 0, 1 do
                            local a = ang + (k - 0.5) * 0.12
                            table.insert(E.bullets, {
                                x = e.x, y = e.y, vx = math.cos(a) * 275, vy = math.sin(a) * 275,
                                friendly = false, dmg = e.dmg, dist = 0, orb = true
                            })
                        end
                    end
                end
            else
                e.telegraph = 0
            end
        end
    end
end

return AI
