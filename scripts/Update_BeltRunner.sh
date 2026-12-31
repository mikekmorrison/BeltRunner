#!/bin/sh
# ============================================================================
# Update_BeltRunner.sh -- One-Tap OTA Updater for Anbernic RG35XX SP (muOS)
# Place this file in the same Ports folder as BeltRunner.sh (one time only).
# Downloads BeltRunner_latest.zip from GitHub Releases, verifies integrity
# BEFORE touching your installed files, and leaves LÖVE2D saves untouched.
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GAMEDIR="$SCRIPT_DIR/BeltRunner"
LOGFILE="$SCRIPT_DIR/Update_BeltRunner_log.txt"
URL="https://github.com/mikekmorrison/BeltRunner/releases/latest/download/BeltRunner_latest.zip"
TMP_ZIP="/tmp/beltrunner_update.zip"

# Fallback detection if Update_BeltRunner.sh sits apart from the BeltRunner dir
if [ ! -d "$GAMEDIR" ]; then
    for cand in "/mnt/mmc/ports/BeltRunner" "/mnt/sdcard/ports/BeltRunner" "/mnt/union/ports/BeltRunner" "/roms/ports/BeltRunner"; do
        if [ -d "$cand" ]; then
            GAMEDIR="$cand"
            break
        fi
    done
fi

read_ver() {
    if [ -f "$1/src/data.lua" ]; then
        grep -oE 'Data\.VERSION[[:space:]]*=[[:space:]]*"[^"]+"' "$1/src/data.lua" | head -n 1 | sed -E 's/.*"([^"]+)"/\1/'
    else
        echo "none"
    fi
}

log_echo() {
    echo "$1"
    echo "$1" >> "$LOGFILE"
}

echo "=== BELT RUNNER OTA UPDATE ===" > "$LOGFILE"
date >> "$LOGFILE"
OLD_VER="$(read_ver "$GAMEDIR")"
log_echo "Target dir: $GAMEDIR"
log_echo "Installed:  $OLD_VER"

if ! command -v curl >/dev/null 2>&1; then
    log_echo "ERROR: curl not found on system."
    sleep 4
    exit 1
fi

if ! command -v unzip >/dev/null 2>&1; then
    log_echo "ERROR: unzip not found on system."
    sleep 4
    exit 1
fi

mkdir -p "$GAMEDIR"
rm -f "$TMP_ZIP"

log_echo "Downloading BeltRunner_latest.zip..."
if ! curl -fL --retry 2 --connect-timeout 15 "$URL" -o "$TMP_ZIP" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Download failed (check Wi-Fi). Existing game untouched."
    rm -f "$TMP_ZIP"
    sleep 4
    exit 1
fi

log_echo "Verifying archive integrity..."
if ! unzip -tq "$TMP_ZIP" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Corrupt zip archive. Existing game untouched."
    rm -f "$TMP_ZIP"
    sleep 4
    exit 1
fi

if ! unzip -Z1 "$TMP_ZIP" | grep -q '^main\.lua$'; then
    log_echo "ERROR: Invalid layout (missing main.lua). Existing game untouched."
    rm -f "$TMP_ZIP"
    sleep 4
    exit 1
fi

log_echo "Installing update (saves are safe)..."
rm -rf "$GAMEDIR/main.lua" "$GAMEDIR/src" "$GAMEDIR/assets"
if ! unzip -oq "$TMP_ZIP" -d "$GAMEDIR" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Extract failed. Check disk space or SD card."
    rm -f "$TMP_ZIP"
    sleep 4
    exit 1
fi

rm -f "$TMP_ZIP"
sync
NEW_VER="$(read_ver "$GAMEDIR")"
log_echo "SUCCESS: $OLD_VER -> $NEW_VER"
log_echo "Launch Belt Runner from Ports!"
sleep 3
exit 0
