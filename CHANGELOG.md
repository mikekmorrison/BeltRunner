# BELT RUNNER — Master Change Log & Staging Tracker

> **Current Canonical Build:** `BeltRunner_v6.0_HD.zip` (v6.0 HD — GitHub tag `v6.0`)  
> **Previous Build (Retained):** `BeltRunner_v5.91_HD.zip` (v5.91 HD — delete when next build ships; `v5.9` trashed)  
> **Retention Policy:** Always keep **current + previous** version in Drive; trash the older archive when a new build ships.  
> **Target Platform:** Anbernic RG35XX SP (`640x480`, muOS / PortMaster, LÖVE2D 11.5 / LuaJIT)  
> **Rulebook & Architecture Reference:** `BELT_RUNNER_WIKI_AND_RULEBOOK.md`  
> **Multi-AI Coordination Protocol:** `AI_TEAM_PROTOCOL.md`

---

## ACTIVE STAGING BUFFER (QUEUED / NOT YET BUILT)

*Rules: Do NOT build or export a new zip until the user explicitly commands **Execute** (or names a specific bucket). Any AI logging new feedback appends a ticket below with `[OPEN]` status.*

### Pending Hardware Playtest (Verify v6.0 HD on RG35XX SP)
- [ ] **TEST-01:** Take the **Mars Mag-Lev** from Olympus Dome to **Mariner Valley Foundry (`MARS_D2`)** — confirm 4 elevated landing pads, twin-track railgun test gantry spine, civilian terraforming atmospheric processor plaza, and zero pink seams.
- [ ] **TEST-02:** Walk all 3 new interiors — `INT_MARS_CANTEEN` (Red Dust Canteen), `INT_MARS_FRONTIER` (MCRN Frontier Office), and `INT_VALLIS_YARD` (Vallis Shipyard) — verify weathered rust-slate walls, Foundry floor tiles, NPC modals, and clean doormat exits.
- [ ] **TEST-03:** Breach **Smuggler Ore Shaft (`MARS_SHAFT`)** and **Abandoned Rail Bunker (`HUB_DUNGEON`)** — verify zero combat crash, destructible cover with bullets/grenades, dark outer void tiles, and vault extraction return.
- [ ] **TEST-04:** Verify static NPC chatter (`[A]`), walker patrols, and locked 60 FPS across the south worker dwelling village and east shipyard density.

### Queued Hub 2.0 Rollout Buckets (Strict 3-Gate Asset Pipeline Required)
- **[QUEUED] v6.1 — Earth District 2: Seawall Industrial Yards (`src/hubs/earth_d2.lua`)**
  - *Concept Approved:* American Kowloon Walled City — stacked welded shipping containers, crumbling seawall + foaming oil-slicked ocean, **The Rusted Anchor Pub**, back-alley chop shop, and 3 dungeons.
  - *Next Step:* **Gate 1** — Generate Seawall Industrial Yards sprite sheets on flat `#FF00FF` magenta.
- **[BACKLOG] Earth District 1 Redo (Optional):** Revisit Baltimore Under-Port with Mars-level infill density & signage once Seawall is done.
- **[BACKLOG] v6.2 — Luna District 1: Lovell City Terminal (`src/hubs/luna.lua`)**
- **[BACKLOG] v6.3 — Phobos, The Belt & Wild Space (`src/hubs/phobos.lua`, `ceres.lua`, `tycho.lua`, `wild.lua`)**
- **[BACKLOG] v6.4+ — Story Mode & Multi-Act Campaign Arc**

---

## RELEASE HISTORY

### [v6.0 HD] — 2026-12-31 *(Current Canonical Build)*
**Owner:** Antigravity | **Verified By:** User (Gate 2) | **GitHub Tag:** `v6.0` | **Build Artifact:** `BeltRunner_v6.0_HD.zip`
- **Added (`src/hubs/mars_d2.lua`):** Full Hub 2.0 overhaul of **Mars District 2 — Mariner Valley Foundry (`112x84`)** contrasting Olympus Military Dome with gritty working-class red-dust yards: 4 elevated landing pads (reusing `mars_pad`), horizontal **Railgun Test Gantry** twin-track spine (hazard borders + tiled `rail_track_seg`), civilian **Terraforming Atmospheric Processor** plaza centerpiece, dense south worker dwelling village & east shipyard infill, 14 static NPCs/sentries, and 7 walkers.
- **Added (23 New Sliced PNGs in `assets/mars2/` + 19 Reused `Assets.mars` Sprites):** Zero strict / zero soft / zero purple-tint magenta across all 23 new PNGs (`ore_shaft.png`, `rail_bunker.png`, and `canyon_rock.png` rim-polished). Includes 4 ground tiles (`tile_canyon_dirt`, `tile_foundry_plate`, `tile_rail_gravel`, `tile_civ_concrete`), 5 hero buildings (`red_dust_canteen`, `frontier_office`, `vallis_shipyard`, `rail_bunker`, `ore_shaft`), landmark/props (`terraform_tower`, `railgun_gantry`, `ore_crawler`, `worker_shack_a/b`, `supply_shop`, `noodle_cart_mars`, `crane_yellow`, `fuel_tanks`, `rail_track_seg`, `canyon_rock`), and 3 NPCs (`npc_smelter_boss`, `npc_canyon_miner`, `npc_union_rep`).
- **Added (Walkable Interiors + Micro-Dungeon):** `INT_MARS_CANTEEN` (Red Dust Canteen), `INT_MARS_FRONTIER` (MCRN Frontier Office), `INT_VALLIS_YARD` (Vallis Shipyard) with foundry/concrete floor tiles and weathered rust-slate walls, plus 1-room **`MARS_SHAFT` ("Smuggler Ore Shaft")** breach wired with full `populateCombatRooms()`, `damageCoverAt`, `detonateBlast`, `isCombatMap`, and dark outer void parity.
- **Changed:** `src/assets.lua` loads `Assets.mars2` (23 new + 19 aliases); `src/ui.lua` adds `mars2` namespace router, `MARS_D2` hazard markings + horizontal rail track tiling; `tools/audit.py` adds `("mars2Keys", "mars2")` parity verification. Bumped `Data.VERSION` to `"v6.0 HD"`. Trashed `v5.9` build & previews (`v5.91 HD` retained as previous).
- **Static Audit:** `python3 tools/audit.py .` PASS (0 errors, 15 Lua files) | `Assets.mars2`: 23/23 disk + 19/19 alias (42/42 used) | Magenta hits: `0` | `map_id` parity: PASS | Previews=`preview_v60_engine_1to1.png`, `preview_v60_fullmap.png`

### [v5.91 HD] — 2026-12-30 *(Previous Build — Retained)*
**Owner:** Antigravity | **GitHub Tag:** `v5.91` | **Build Artifact:** `BeltRunner_v5.91_HD.zip`
- **Fixed:** Critical crash `main.lua:702: attempt to compare number with nil` when approaching any static NPC/sentry in `HUB_TOWN` (both Mars Dome and Baltimore). Replaced undeclared `bestD`/`best` dead code with `local nearStatic, bestSD = nil, 54`, properly wired `E.interact_target`, and enabled `[A]` chatter dialogs for every static guard/civilian.
- **Changed:** Bumped `Data.VERSION` to `"v5.91 HD"`. Verified no other undeclared `bestD`/`best` references exist across all 14 Lua files.
- **Static Audit:** `python3 tools/audit.py .` PASS (0 errors).

### [v5.9 HD] — 2026-12-30 *(Superseded — Trashed from Drive)*
**Owner:** Antigravity | **Verified By:** User (Gate 2) | **Build Artifact:** `BeltRunner_v5.9_HD.zip`
- **Added (`src/hubs/mars.lua`):** Full Hub 2.0 overhaul of **Mars District 1 — Olympus Military Dome (`112x84`)** with 4 symmetrical elevated landing pads (`Pads I–IV`, Pad III boarding ramp, Pad IV ambient courier shuttle), Security Checkpoint archway, unified **Holographic Mars Obelisk Plaza**, crimson Parade Spine decals, 5 distinct ground zones (`tile_parade`, `tile_command`, `tile_tarmac`, `tile_service`, `tile_regolith`), 14 static Martian NPCs/sentries, and 7 patrolling walkers.
- **Added (41 Sliced PNGs in `assets/mars/`):** Zero strict / zero soft / zero purple-tint magenta across all 41 assets (12px interior inset on ground tiles; hologram/strobe bleed cleaned). Includes **14 non-interactive urban infill buildings/props** (dwellings, corner coffee cafe, neon ramen shop, med-clinic, civic office, enlisted barracks, officer tower, fusion power substation + cafe tables, vending kiosks, holographic wayfinding pylon, hydro-planters, benches, news terminals) placed with solid collision for dense *Expanse* visual storytelling.
- **Added (Walkable Interiors + Surprise Micro-Dungeon):** `INT_MCRN_CMD`, `INT_WAR_MESS`, `INT_MCRN_DEPOT` (custom Mars floor tiles + crimson-slate walls), and 1-room **`MARS_LOCKUP` ("OPA Capacitor Lockup")** breach tying into the existing railgun-capacitor smuggling rumor — wired with full `SLUM_HIDEOUT` parity (`populateCombatRooms()`, `damageCoverAt`, `detonateBlast`, `isCombatMap`, dark outer void).
- **Changed:** `src/assets.lua` loads `Assets.mars`; `src/ui.lua` adds `getHubAssets(E)` namespace router, painted `MARS_D1` ground markings, and taller `280px` prop culling margin. Bumped `Data.VERSION` to `"v5.9 HD"`. Trashed `BeltRunner_v5.81_HD.zip` & `preview_v581_engine_1to1.png` per retention policy (`v5.82 HD` retained as previous).
- **Static Audit:** LF=OK | ASCII=OK | Blocks=OK | Requires=45/45 OK | Earth=30/30 OK | Mars=41/41 OK | TopLoc<=35 | ZIP `testzip()`=OK (`125` files, `3.34 MB`) | Previews=`preview_v59_engine_1to1.png`, `preview_v59_fullmap.png`

### [v5.82 HD] — 2026-12-30 *(Previous Build — Retained)*
**Owner:** Antigravity | **Verified By:** User (Gate 2) | **Build Artifact:** `BeltRunner_v5.82_HD.zip`
- **Fixed (`FIX-01`):** Added `"SLUM_HIDEOUT"` to destructible cover checks in `src/combat.lua` (`damageCoverAt` L159, `detonateBlast` L179) so bullets and grenades break cover inside the 1-room gang hideout.
- **Fixed (`FIX-01`):** Added `"SLUM_HIDEOUT"` to dark interior void tile check in `src/ui.lua` (L840) so perimeter void tiles no longer render outdoor Baltimore ground tiles.
- **Fixed (`ART-01`):** Ran vector magenta despill across 6 `assets/earth/*.png` buildings/pads (`construction`, `maglev`, `landing_pad`, `chop_shop`, `slum_tenement`, `camp`), clearing **12,705** magenta/purple bleed pixels — including translucent teal glass bleed on `maglev.png`'s upper canopy and railings on `landing_pad.png` — to **0 strict / 0 soft / 0 purple tint**.
- **Changed:** Bumped `Data.VERSION` to `"v5.82 HD"` in `src/data.lua` and adopted **keep current + previous** Drive retention policy.
- **Verified:** Generated `preview_v582_engine_1to1.png` (`640x480 @ 1.35x` 2x2 engine-accurate contact sheet) directly from cleaned PNGs.
- **Static Audit:** LF=OK | ASCII=OK | Blocks=OK | Requires=42/42 OK | Assets=30/30 OK | TopLoc<=35 | ZIP `testzip()`=OK | 1:1 Preview=`preview_v582_engine_1to1.png`

### [v5.81 HD] — 2026-12-29 *(Previous Build — Retained)*
**Owner:** Gemini | **Type:** Asset Hygiene & Documentation Drop
- **Fixed:** Re-sliced all 5 Earth `32x32` ground tiles (`tile_asphalt`, `tile_cobble`, `tile_embassy`, `tile_dock`, `tile_slum`) with a strict 10px interior inset inside non-magenta bounds, reducing pink tile grid seams to **0 residual magenta pixels**.
- **Fixed:** Re-keyed `assets/earth/fountain.png` with tighter interior magenta removal and bronze edge despill to clear hollow cutouts inside the Solomon Epstein statue's armillary sphere.
- **Verified:** Generated `preview_v581_engine_1to1.png` (`640x480 @ 1.35x` 2x2 engine-accurate contact sheet) directly from sliced PNGs.
- **Docs:** Published `BELT_RUNNER_WIKI_AND_RULEBOOK.md` to Google Drive and Belt Runner Notebook.

### [v5.8 HD] — 2026-12-29
**Owner:** Gemini | **Type:** Hub 2.0 Asset Pipeline Overhaul (Earth District 1)
- **Added:** 30 real sliced transparent PNG assets in `assets/earth/` loaded via `src/assets.lua` (7 buildings/pads, 12 urban props/landmarks, 5 ground tiles, 6 guards/seated NPCs) — replacing procedural rectangle/circle placeholders in Baltimore Under-Port.
- **Added:** 5 solid elevated starship landing pads (`Pads I–V`, `10x6` tiles each) in `src/hubs/earth.lua` with perimeter collision, full-scale docked ships (`1.25x`–`1.40x`), walkable Pad III south boarding airlock ramp (`target = "SHIP"`), and smooth quadratic vertical Pad V takeoff/landing cycle.
- **Added:** Walkable interior maps `INT_EMBASSY` (Martian Embassy lobby: Consul Kovar, Attache Lind, Sentry) and `INT_SLUM_SHOP` (Highrise Slums contraband backroom: Fence 'Slick' Marlow, Fixer 'Viper') replacing street menu pop-ups.
- **Added:** Interactive Y-sorted stationary NPCs (`E.static_npcs`) — crimson MCRN Goliath power-armor guards outside Embassy, UN security at Dockyard gates, seated market vendors, homeless drifters, and off-shift dockworkers.
- **Added:** Viewport culling on decals, buildings, elevated pads, props, and static NPCs for locked 60 FPS on RG35XX SP.
- **Fixed:** `SLUM_HIDEOUT` crash (`src/ui.lua:1122: attempt to compare number with nil`) by routing the 1-room gang hideout through `populateCombatRooms()` and enabling armed Captain sprite rendering in `SLUM_HIDEOUT`.

### [v5.71 HD] — 2026-12-29
**Owner:** Gemini | **Type:** Hotfix
- **Fixed:** Critical crash `src/world.lua:1103: attempt to index global 'EarthHub' (a nil value)` by adding `local EarthHub = require("src.hubs.earth")` at top of `src/world.lua`.

### [v5.7 HD] — 2026-12-29
**Owner:** Gemini | **Type:** Combat Balance, Space Sensors & Modular Hub Scaffold
- **Changed (Bucket A — Ground Weapons):**
  - **Tac-SMG:** Added progressive sustained-fire falloff (ROF slows `0.058s -> 0.145s`, per-shot damage drops to `55%` on continuous hold; resets rapidly on `[A]` release to reward burst fire).
  - **Assault Rifle:** Reworked into a 3-round tactical burst (`0.42s` cadence) with zero heat/overheat cooldown.
- **Changed (Bucket B — Space Sensors & Accuracy):**
  - **Sensor-Scaled Space FOV:** Added `S.getSpaceFOVZoom()` scaling space camera zoom (`100%` -> `147%` FOV) from `TECH` stat, `COMMS`/`MECHANIC` crew, and Ordnance retrofits; live `FOV:%` readout on space HUD.
  - **Off-Screen Lock-On Falloff:** Added angular spread (`+/- 0.26 rad`) when firing railgun at targets locked outside the visible viewport.
- **Added (Hub 2.0 Scaffold):** Created modular `src/hubs/earth.lua` (`112x84` layout) and `SLUM_HIDEOUT` map mode.

### [v5.6 HD] — 2026-12-28
**Owner:** Gemini | **Type:** Space Combat Overhaul, Fuel/Mission Fixes & UX Polish
- **Overhauled:** Expanded Space Combat arena 3x (`2400x1800`) with 24 asteroids, scaled DRADIS scope, off-screen target edge arrows, 2.2x Ship Hull/Shield durability, multi-ship interceptor escorts, stationary asteroid defense turrets with firing telegraphs, anti-mash Surrender Hail modal (`0.75s` input lockout), and victory/defeat chain-explosion animations.
- **Added:** Playable 16s Vertical **Space Hazard Gauntlet** minigame (`HAZARD_GAUNTLET`) replacing passive Debris Shoal checks.
- **Added:** `INSUFFICIENT FUEL` Sector Map pop-up with quick Emergency Refuel (`-20 CR -> +2 Fuel`) fixing silent 0-fuel warp loop.
- **Added:** **Abandon Active Contract** option inside CIC Navigation Helm (`-1 Local Rep`).
- **Added:** Destination-based post-run arrival docking at target hubs after escort/delivery/smuggling contracts.
- **Changed:** Control swap parity (`B` = Dodge Roll / Space Boost / Back; `L` = Tactical Ability / Space Salvo; `R` Hold = Aim / Target Lock).
- **Fixed:** Scrollable `setScissor` Crew Draft viewport (zero overlapping text), post-minigame Captain ship position restore (`S.ShipReturn`), bright pulsing Engineering Fault visuals (`! FAULT !` + steam + arcs), 2.5s off-screen squad anti-stuck warp, Mag-Lev doorway soft-lock, hub walker building bounds, and role-specific dialogue fallbacks (hub locals no longer say "Nothing new to report, Captain").

### [v5.0 – v5.5 HD] — 2026-12 (Modular HD Foundation)
- Refactored monolithic `main.lua` into 12 modular files (`src/data.lua`, `state.lua`, `world.lua`, `combat.lua`, `ai.lua`, `ui.lua`, `assets.lua`, `dialogue_db.lua`, `save.lua`, `sfx.lua`, `fow.lua`).
- Built 16-col 4-way Stardew walk cycles, weapon-holding Captain sprite sheet, 17 gruff portraits, 26 faction ship sprites, 4 walkable Dawntreader deckplans, 7-faction web, 8 crew roles, World Memory Blackboard & branching storylets, 7 unique hubs (2 Mag-Lev districts each), and 2D top-down space combat.

### [v4.0 – v4.1] — Early Handheld Field Tests
- Added launch screen text wrapping, first-launch RG35XX SP control tutorial, `love.filesystem` persistent saves, and corner-sliding / off-screen rubber-band crew pathfinding.

### [v0.3 – v3.0] — Core Prototype & First RG35XX SP Port
- Established core loop: 3-pillar Character Creation, non-lethal fail states, mission auto-checkpoints, pause menu, Pokémon-style walkable town hubs (Baltimore & Lovell City), ground tactics, sector graphs, and Linux framebuffer bypass for muOS.

---

## ENTRY TEMPLATE (FOR ALL AI CONTRIBUTORS)

```markdown
### [vX.Y] — YYYY-MM-DD
**Owner:** <AI Name / Role> | **Verified By:** <Reviewer AI or Human> | **Build Artifact:** `BeltRunner_vX.Y_HD.zip`
- **Added:** ...
- **Changed:** ...
- **Fixed:** ...
- **Assets Touched:** ...
- **Static Audit:** LF=OK | ASCII=OK | Blocks=OK | Requires=OK | Assets=OK | 1:1 Preview=`preview_vXY.png`
```
