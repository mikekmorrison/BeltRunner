-- ============================================================================
-- src/sfx.lua -- Procedural Zero-Dependency Audio Engine (SoundData)
-- ============================================================================

local SFX = {
    enabled = true,
    volume = 0.65,
    bank = {}
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function buildSound(dur, fn)
    local rate = 22050
    local count = math.max(64, math.floor(dur * rate))
    local sd = love.sound.newSoundData(count, rate, 16, 1)
    for i = 0, count - 1 do
        local t = i / rate
        local p = i / count
        local s = clamp(fn(t, p, i) or 0, -0.95, 0.95)
        sd:setSample(i, s)
    end
    return love.audio.newSource(sd)
end

function SFX.init()
    local ok = pcall(function()
        if not love.sound or not love.audio then SFX.enabled = false; return end
        local pi2 = math.pi * 2

        SFX.bank.ui_move = buildSound(0.030, function(t, p)
            return (math.sin(pi2 * 680 * t) > 0 and 1 or -1) * (1 - p) * 0.25
        end)
        SFX.bank.ui_ok = buildSound(0.085, function(t, p)
            local f = (p < 0.45) and 540 or 820
            return math.sin(pi2 * f * t) * (1 - p) * 0.34
        end)
        SFX.bank.ui_back = buildSound(0.075, function(t, p)
            local f = 460 - 200 * p
            return math.sin(pi2 * f * t) * (1 - p) * 0.28
        end)
        SFX.bank.dradis = buildSound(0.32, function(t, p)
            local env = math.exp(-p * 5.0) * 0.42
            return (math.sin(pi2 * 1180 * t) * 0.7 + math.sin(pi2 * 2360 * t) * 0.3) * env
        end)
        SFX.bank.door = buildSound(0.22, function(t, p)
            local env = math.sin(p * math.pi) * 0.45
            local hiss = (math.random() * 2 - 1) * 0.45
            local servo = math.sin(pi2 * (140 + 180 * p) * t) * 0.55
            return (hiss + servo) * env
        end)
        SFX.bank.ar_shot = buildSound(0.075, function(t, p)
            local env = (1 - p) ^ 2
            local n = (math.random() * 2 - 1) * 0.65
            local th = math.sin(pi2 * (190 - 110 * p) * t) * 0.45
            return (n + th) * env * 0.48
        end)
        SFX.bank.sg_shot = buildSound(0.18, function(t, p)
            local env = (1 - p) ^ 1.7
            local n = (math.random() * 2 - 1) * 0.85
            local boom = math.sin(pi2 * (110 - 75 * p) * t) * 0.75
            return (n + boom) * env * 0.65
        end)
        SFX.bank.smg_shot = buildSound(0.055, function(t, p)
            local env = (1 - p) ^ 2.2
            local n = (math.random() * 2 - 1) * 0.55
            local hi = math.sin(pi2 * (340 - 180 * p) * t) * 0.45
            return (n + hi) * env * 0.40
        end)
        SFX.bank.pulse_shot = buildSound(0.10, function(t, p)
            local env = (1 - p) ^ 1.5
            local f = 920 - 680 * p
            return (math.sin(pi2 * f * t) * 0.7 + (math.random() * 2 - 1) * 0.25) * env * 0.45
        end)
        SFX.bank.enemy_shot = buildSound(0.07, function(t, p)
            local env = (1 - p) ^ 2
            local f = 280 - 150 * p
            return ((math.sin(pi2 * f * t) > 0 and 0.5 or -0.5) + (math.random() * 2 - 1) * 0.3) * env * 0.32
        end)
        SFX.bank.hit = buildSound(0.06, function(t, p)
            return (math.random() * 2 - 1) * (1 - p) * 0.38
        end)
        SFX.bank.shield = buildSound(0.12, function(t, p)
            local f = 540 + 360 * p
            return math.sin(pi2 * f * t) * (1 - p) * 0.38
        end)
        SFX.bank.explosion = buildSound(0.38, function(t, p)
            local env = (1 - p) ^ 1.4
            local n = (math.random() * 2 - 1) * 0.85
            local low = math.sin(pi2 * (78 - 45 * p) * t) * 0.65
            return (n + low) * env * 0.72
        end)
        SFX.bank.hack = buildSound(0.24, function(t, p)
            local f = 320 + math.floor((p * 12) % 4) * 240
            return (math.sin(pi2 * f * t) > 0 and 1 or -1) * (1 - p) * 0.34
        end)
        SFX.bank.heal = buildSound(0.26, function(t, p)
            local f = (p < 0.33) and 440 or ((p < 0.66) and 554 or 659)
            return math.sin(pi2 * f * t) * (1 - p * 0.6) * 0.38
        end)
        SFX.bank.railgun = buildSound(0.28, function(t, p)
            local env = (1 - p) ^ 1.3
            local crack = math.sin(pi2 * (740 - 620 * p) * t) * 0.65
            local n = (math.random() * 2 - 1) * 0.60
            return (crack + n) * env * 0.68
        end)
        SFX.bank.pdc = buildSound(0.20, function(t, p)
            local burst = ((math.floor(p * 10) % 2) == 0) and 1 or 0.15
            return ((math.random() * 2 - 1) * 0.6 + math.sin(pi2 * 220 * t) * 0.4) * burst * (1 - p * 0.4) * 0.50
        end)
        SFX.bank.alarm = buildSound(0.34, function(t, p)
            local step = (math.floor(p * 4) % 2 == 0) and 740 or 520
            return (math.sin(pi2 * step * t) > 0 and 1 or -1) * 0.32
        end)
        SFX.bank.death = buildSound(0.45, function(t, p)
            local f = 260 - 180 * p
            return (math.sin(pi2 * f * t) * 0.6 + (math.random() * 2 - 1) * 0.3) * (1 - p) * 0.50
        end)
        SFX.bank.fanfare = buildSound(0.38, function(t, p)
            local f = (p < 0.25) and 392 or ((p < 0.50) and 494 or ((p < 0.75) and 587 or 784))
            return math.sin(pi2 * f * t) * (1 - p * 0.4) * 0.40
        end)
    end)
    if not ok then SFX.enabled = false end
end

function SFX.play(name, pitch_var)
    if not SFX.enabled then return end
    local src = SFX.bank[name]
    if not src then return end
    pcall(function()
        local s = src:clone()
        s:setVolume(SFX.volume)
        if pitch_var then
            s:setPitch(1 + (math.random() - 0.5) * pitch_var)
        end
        s:play()
    end)
end

return SFX
