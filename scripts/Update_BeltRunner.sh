#!/bin/sh
# ============================================================================
# Update_BeltRunner.sh -- One-Tap OTA Updater for Anbernic RG35XX SP (muOS)
# Place this file in the same Ports folder as BeltRunner.sh (one time only).
# Pulls the latest tagged GitHub Release archive, verifies integrity BEFORE
# touching your installed files, and leaves LÖVE2D saves untouched.
# ============================================================================

OWNER="mikekmorrison"
REPO="BeltRunner"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GAMEDIR="$SCRIPT_DIR/BeltRunner"
LOGFILE="$SCRIPT_DIR/Update_BeltRunner_log.txt"
TMP_ZIP="/tmp/beltrunner_update.zip"
TMP_STAGE="/tmp/beltrunner_stage"
API_URL="https://api.github.com/repos/$OWNER/$REPO/releases/latest"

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
    sleep 4; exit 1
fi
if ! command -v unzip >/dev/null 2>&1; then
    log_echo "ERROR: unzip not found on system."
    sleep 4; exit 1
fi

log_echo "Checking latest GitHub release..."
TAG="$(curl -fsSL --retry 2 --connect-timeout 15 "$API_URL" 2>>"$LOGFILE" | grep -oE '"tag_name"[[:space:]]*:[[:space:]]*"[^"]+"' | head -n 1 | sed -E 's/.*"([^"]+)"/\1/')"
if [ -z "$TAG" ]; then
    log_echo "ERROR: Could not fetch latest release tag (check Wi-Fi)."
    sleep 4; exit 1
fi
ZIP_URL="https://github.com/$OWNER/$REPO/archive/refs/tags/${TAG}.zip"
log_echo "Latest tag: $TAG"

rm -rf "$TMP_ZIP" "$TMP_STAGE"
log_echo "Downloading $TAG..."
if ! curl -fL --retry 2 --connect-timeout 15 "$ZIP_URL" -o "$TMP_ZIP" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Download failed. Existing game untouched."
    rm -f "$TMP_ZIP"
    sleep 4; exit 1
fi

log_echo "Verifying archive integrity..."
if ! unzip -tq "$TMP_ZIP" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Corrupt zip archive. Existing game untouched."
    rm -f "$TMP_ZIP"
    sleep 4; exit 1
fi

mkdir -p "$TMP_STAGE"
if ! unzip -oq "$TMP_ZIP" -d "$TMP_STAGE" >> "$LOGFILE" 2>&1; then
    log_echo "ERROR: Extract failed. Existing game untouched."
    rm -rf "$TMP_ZIP" "$TMP_STAGE"
    sleep 4; exit 1
fi

# GitHub tag archives unpack into BeltRunner-<tag>/
SRC_ROOT="$(find "$TMP_STAGE" -mindepth 1 -maxdepth 2 -name main.lua -exec dirname {} \; | head -n 1)"
if [ -z "$SRC_ROOT" ] || [ ! -d "$SRC_ROOT/src" ] || [ ! -d "$SRC_ROOT/assets" ]; then
    log_echo "ERROR: Invalid archive layout. Existing game untouched."
    rm -rf "$TMP_ZIP" "$TMP_STAGE"
    sleep 4; exit 1
fi

log_echo "Installing $TAG (saves are safe)..."
mkdir -p "$GAMEDIR"
rm -rf "$GAMEDIR/main.lua" "$GAMEDIR/src" "$GAMEDIR/assets"
cp "$SRC_ROOT/main.lua" "$GAMEDIR/main.lua"
cp -r "$SRC_ROOT/src" "$GAMEDIR/src"
cp -r "$SRC_ROOT/assets" "$GAMEDIR/assets"

rm -rf "$TMP_ZIP" "$TMP_STAGE"
sync
NEW_VER="$(read_ver "$GAMEDIR")"
log_echo "SUCCESS: $OLD_VER -> $NEW_VER ($TAG)"
log_echo "Launch Belt Runner from Ports!"
sleep 3
exit 0
