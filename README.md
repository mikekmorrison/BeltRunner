# Belt Runner

Hard-sci-fi grounded tactical RPG for the **Anbernic RG35XX SP** (`640x480`, muOS / PortMaster, **LÖVE2D 11.5 / LuaJIT**), inspired by *The Expanse*.

- **Current Release:** `v5.91 HD` (**Mars District 1 — Olympus Military Dome** + static NPC interaction crash fix)
- **Docs & Rules:** [`BELT_RUNNER_WIKI_AND_RULEBOOK.md`](BELT_RUNNER_WIKI_AND_RULEBOOK.md) · [`CHANGELOG.md`](CHANGELOG.md) · [`AI_TEAM_PROTOCOL.md`](AI_TEAM_PROTOCOL.md)

![Olympus Military Dome 1:1 Engine Preview](docs/previews/preview_v59_engine_1to1.png)

## One-Tap OTA Updates (RG35XX SP / muOS)

1. Download [`scripts/Update_BeltRunner.sh`](scripts/Update_BeltRunner.sh) and copy it into your `ROMS/Ports/` folder right next to `BeltRunner.sh` (**one time only**).
2. On Wi-Fi, launch **Ports → Update_BeltRunner** on your RG35XX SP.
3. The script checks the latest GitHub Release tag, downloads that tag's archive to `/tmp`, verifies the zip with `unzip -tq` **before** touching your installed game, prints the version upgrade (`old -> new`), and swaps only `main.lua` / `src/` / `assets/` (leaving your LÖVE2D saves intact), and writes a log to `Update_BeltRunner_log.txt`.

## Manual Install

Download the latest source zip from [**Releases**](https://github.com/mikekmorrison/BeltRunner/releases/latest) (or `BeltRunner_v5.9_HD.zip` from Google Drive), unzip it, and copy `main.lua`, `src/`, and `assets/` into your `BeltRunner/` port folder.

*(macOS users: run `dot_clean -m /Volumes/YOUR_SD/ports/BeltRunner && sync` before ejecting.)*

## Rule 4 Static Audit

```sh
python3 tools/audit.py .
```

Runs automatically via GitHub Actions on every push and pull request.
