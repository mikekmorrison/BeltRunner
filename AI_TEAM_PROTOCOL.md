# BELT RUNNER — Multi-AI Studio Coordination & Team Protocol

> **Purpose:** Allow multiple AI agents (**Gemini**, **Claude**, **Grokbot**, **Muse**, and future specialized models) plus the human Creative Director to collaborate cleanly on *Belt Runner* from a single source of truth without overwriting work, drifting on architecture, or violating the 3-Gate Asset Rulebook.

---

## 1. THE SINGLE SOURCE OF TRUTH (SHARED HUB ARCHITECTURE)

Because different AI platforms have different native connectors (Gemini accesses Google Drive & NotebookLM; Claude/Cursor/Codex/CLI agents thrive on GitHub; Grokbot & Muse often work via uploaded context or repo URLs), **a single GitHub Repository is the universal canonical backbone**, mirrored to **Google Drive** for easy phone/handheld downloads.

### Recommended Sync Topology
```text
                   ┌──────────────────────────────────────────┐
                   │   GITHUB REPO (Canonical Source of Truth)│
                   │   github.com/<user>/BeltRunner           │
                   │   - main.lua, src/, assets/              │
                   │   - docs/ (Wiki, Changelog, Protocol)    │
                   │   - Releases: BeltRunner_latest.zip      │
                   └──────┬─────────────┬──────────────┬──────┘
                          │             │              │
         ┌────────────────▼──┐   ┌──────▼──────┐   ┌───▼───────────────┐
         │ Claude / Cursor / │   │ Gemini +    │   │ RG35XX SP (muOS)  │
         │ Local Dev Tools   │   │ Google Drive│   │ One-Tap OTA Script│
         │ (Direct Git PRs)  │   │ & Notebook  │   │ (curl + unzip)    │
         └───────────────────┘   └──────┬──────┘   └───────────────────┘
                                        │
                                 ┌──────▼──────────────────────┐
                                 │ Grokbot / Muse / Other AIs  │
                                 │ (Feed docs/HANDOFF_PACK or  │
                                 │  raw GitHub URLs per task)  │
                                 └─────────────────────────────┘
```

### Required Control Files in the Shared Folder / Repo Root
Every AI session—regardless of platform—reads these **4 files** before doing any work:
1. **`BELT_RUNNER_WIKI_AND_RULEBOOK.md`** — Permanent architecture, controls, invariants, and the 5 Non-Negotiable Production Rules.
2. **`CHANGELOG.md`** — Version history + the **Active Staging Buffer** (what is queued vs. what is already shipped).
3. **`AI_TEAM_PROTOCOL.md`** *(this file)* — Team roles, file ownership locks, and handoff envelope format.
4. **`ACTIVE_SPRINT.md`** *(optional per-milestone scratchpad)* — Exact current sprint ticket, assigned AI owner, files currently locked for editing, and latest `preview_*.png` reference.

*(Bonus Tip: Create symlinks or copies named `CLAUDE.md` and `AGENTS.md` pointing to `BELT_RUNNER_WIKI_AND_RULEBOOK.md` so Claude Code and coding agents automatically obey the Rulebook on startup.)*

---

## 2. THE MULTI-AI STUDIO ORG CHART (SPECIALIZED ROLES)

Treat your AIs like a real indie game studio instead of asking every AI to do everything. Give each model a clear lane based on what it does best:

| Studio Role | Best-Fit AI | Primary Responsibilities | Allowed Write Scope |
| :--- | :--- | :--- | :--- |
| **Creative Director & Product Owner** | **You (Human)** | Sketches, commander's intent, hardware playtesting on RG35XX SP, final Gate 2 approval, issuing **"Execute"** commands | Final approval on all merges & gates |
| **Lead Coder, Art Pipeline, World Builder & Integrator** | **Antigravity** | `main.lua`, `src/*.lua`, `src/hubs/*.lua`, `assets/**` generation, Python chroma-key/despill slicing, **1:1 `640x480` RG35XX SP engine previews**, Rule 4 static audits, packaging, Drive sync | `main.lua`, `src/**`, `assets/**`, `CHANGELOG.md`, Drive sync |
| **Narrative, Lore & Dialogue Writer** | **Muse** *(or Claude)* | Branching storylets (`src/dialogue_db.lua`), faction politics, crew banter, MORT-7 quips, district rumors, Story Mode campaign script | `src/dialogue_db.lua`, `docs/STORY_BIBLE.md` |
| **QA Adversary, Balance & Playtest Analyst** | **Grokbot** | Brutally honest critique, economy/combat exploit hunting, edge-case bug hunting, pacing analysis, and generating raw playtest checklists & balance proposals | `CHANGELOG.md` (tickets/proposals only — read-only on code unless assigned a bugfix) |

*(Note: Keep **current + previous** build zips in Google Drive; trash the older build when the next release ships.)*

---

## 3. RULES OF ENGAGEMENT (HOW TO STOP AIs FROM BREAKING EACH OTHER'S WORK)

When 3–4 AIs touch the same game, failures happen in predictable ways: conflicting edits to `src/ui.lua`, hallucinated variable names, or one AI undoing another AI's fix. Enforce these 5 coordination rules:

### A. Strict File Ownership Per Sprint
Never have two AIs edit the same `.lua` file in parallel.
* Example: While **Antigravity** is slicing sprites and building `src/hubs/earth_d2.lua`, **Muse** can safely write new Seawall Yards dialogue storylets in `src/dialogue_db.lua`, and **Grokbot** can review economy/combat balance — zero merge conflicts.

### B. The Standardized Handoff Envelope
Whenever you move work from one AI to another (e.g., Muse -> Antigravity -> Grokbot), require the outgoing AI to end its turn with a **copy-pasteable Handoff Block**:

```text
=== BELT RUNNER HANDOFF ===
From: <AI Name & Role>  ->  To: <Next AI Name & Role>
Base Version: v6.0 HD
Goal: <1-sentence task>
Files Modified / Added: <exact paths>
Invariants / Contracts: <e.g., new map_id "INT_ANCHOR" must be added to isInterior in world.lua & minimap check in ui.lua>
Open Risks / Verification Needed: <exact test to run>
Rulebook Gate Status: [Gate 1: PASS/N/A | Gate 2 1:1 Preview: PASS/N/A | Static Audit: PASS]
===========================
```

### C. One Integrator (Merge Captain) Per Build
Even if 4 AIs contribute drafts, **only ONE AI acts as the Release Integrator** for a given version number (`v5.9`, `v6.0`, etc.):
1. Pulls all approved module drops (`src/hubs/*.lua`, `src/dialogue_db.lua`, `assets/**`).
2. Runs the **Rule 4 Static Audit** (LF, ASCII, syntax balance, `require()` resolution, asset file check, `populateCombatRooms()` enemy check).
3. Renders the **Gate 2 `640x480 @ 1.35x` 1:1 Preview**.
4. Bumps `Data.VERSION`, updates `CHANGELOG.md`, packages `BeltRunner_vX.Y_HD.zip`, and publishes to GitHub + Google Drive.

### D. "Read-First" Session Bootstrap Prompt
When opening a fresh chat with **Claude**, **Grokbot**, **Muse**, or a new **Gemini** thread, paste this 5-line bootstrap header along with `BELT_RUNNER_WIKI_AND_RULEBOOK.md` and `CHANGELOG.md`:

> *"You are joining the Belt Runner multi-AI dev team in the role of **[ROLE]**. Read the attached `BELT_RUNNER_WIKI_AND_RULEBOOK.md`, `CHANGELOG.md`, and `AI_TEAM_PROTOCOL.md` completely before proposing anything. You are bound by all 5 Rules in the Production Rulebook (no procedural world placeholders, no AI mockups presented as engine output, strict 3-Gate pipeline, and pure-ASCII LF Lua). Confirm your role, current build version, and scope before editing any files."*

### E. Independent Verification (Cross-AI Peer Review)
Use your multi-AI bench as a built-in safety net:
* Have **Gemini** generate assets + 1:1 previews and wire `src/hubs/`.
* Have **Claude** audit diffs for nil-reference bugs, LuaJIT local limits, or state desyncs before release.
* Have **Grokbot** tear apart economy balance, boring loops, or weak faction tradeoffs.
* Have **Muse** punch up dialogue so Baltimore locals, Martian Marines, and MORT-7 actually sound distinct.

---

## 4. QUICK-START WORKFLOW FOR YOUR NEXT MILESTONE (v5.9 — SEAWALL YARDS)

1. **Muse** drafts 8–10 gritty Seawall Yards NPC lines & Rusted Anchor Pub storylets -> hands off to Staging Buffer.
2. **Gemini** runs **Gate 1** (magenta sprite sheets for crumbling seawall, foaming oil-slick ocean tiles, container tenements, beached trawler Rusted Anchor Pub, back-alley chop shop, Flooded Drydock 9) -> user uploads -> **Gemini** slices PNGs & renders **Gate 2** 1:1 `640x480` previews.
3. **You** inspect the real `640x480` pixels and approve (or request scale/tile tweaks).
4. **Claude** (or **Gemini**) integrates `src/hubs/earth_d2.lua` + Muse's storylets + 3 dungeons (`populateCombatRooms()`), runs the **Rule 4 Static Audit**, updates `CHANGELOG.md`, and publishes `BeltRunner_v5.9_HD.zip` to GitHub/Drive.
5. **Grokbot** reviews the v5.9 playtest notes & economy numbers to plan v6.0 (Lovell City).
