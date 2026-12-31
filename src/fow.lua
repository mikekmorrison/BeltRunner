-- ============================================================================
-- src/fow.lua -- Full-Screen Visibility (FOW Disabled) + Pure AI Wall Raycast
-- ============================================================================

local Data = require("src.data")
local S = require("src.state")

local FOW = {}

-- Fog of War & visual LOS shrouds are permanently disabled per v5.1 clarity spec!
function FOW.isEnabled() return false end
function FOW.init() end
function FOW.update() end
function FOW.cloneExploredGrid() return nil end
function FOW.getTileVis() return 2 end
function FOW.isPointVisible() return true end
function FOW.isPointExplored() return true end

function FOW.blocksSightTile(t)
    return t == 1 or t == 16 or t == 29
end

-- Pure geometric wall-blocking raycast used ONLY for enemy/squad shooting & breadcrumb checks
function FOW.hasLineOfSight(x1, y1, x2, y2)
    local map = S.Explore and S.Explore.map
    if not map then return true end
    local rows = S.Explore.rows or Data.MAP_ROWS
    local cols = S.Explore.cols or Data.MAP_COLS
    local ts = Data.TILE_S

    local dx = x2 - x1
    local dy = y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 8 then return true end

    local steps = math.max(1, math.floor(dist / 12))
    local sx = dx / steps
    local sy = dy / steps
    local tc_end = math.floor(x2 / ts) + 1
    local tr_end = math.floor(y2 / ts) + 1

    for i = 1, steps - 1 do
        local px = x1 + sx * i
        local py = y1 + sy * i
        local c = math.floor(px / ts) + 1
        local r = math.floor(py / ts) + 1
        if r >= 1 and r <= rows and c >= 1 and c <= cols then
            if not (r == tr_end and c == tc_end) then
                if FOW.blocksSightTile(map[r][c]) then
                    return false
                end
            end
        end
    end
    return true
end

return FOW
