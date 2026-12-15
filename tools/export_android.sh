#!/usr/bin/env bash
# Builds an Android APK from the "Android" preset in export_presets.cfg.
#   tools/export_android.sh            -> build/android/zero-bravo-blackout-debug.apk (debug-signed)
#   tools/export_android.sh --release  -> build/android/zero-bravo-blackout-release.apk
# Release signing reads GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD.
# Checks every prerequisite first and prints the exact missing setup step.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/godot"
MODE="debug"; [ "${1:-}" = "--release" ] && MODE="release"
missing=0
need() { echo "MISSING: $1"; echo "   fix: $2"; missing=1; }

command -v "$GODOT" >/dev/null || need "godot on PATH" "tools/bootstrap.sh"
if command -v "$GODOT" >/dev/null; then
  ver="$("$GODOT" --version | cut -d. -f1-3)"   # e.g. 4.8.stable
  tpl="$DATA/export_templates/$ver"
  [ -f "$tpl/android_$MODE.apk" ] || need "Android export templates for $ver ($tpl/android_$MODE.apk)" \
    "tools/bootstrap.sh, or Editor > Manage Export Templates > Download"
fi
command -v java >/dev/null || need "JDK 17+" "install OpenJDK 17 and set Editor Settings > Export > Android > Java SDK Path"
sdk="$(grep -oP '^export/android/android_sdk_path = "\K[^"]+' "$HOME/.config/godot/editor_settings-4."*.tres 2>/dev/null | head -1 || true)"
sdk="${sdk:-$DATA/android-sdk}"
[ -x "$sdk/build-tools/36.1.0/apksigner" ] || need "Android SDK build-tools 36.1.0 in $sdk" "tools/bootstrap.sh (or set Editor Settings > Export > Android > Android SDK Path)"
[ -x "$sdk/platform-tools/adb" ] || need "Android SDK platform-tools in $sdk" "tools/bootstrap.sh"
if [ "$MODE" = release ]; then
  for v in GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
    [ -n "${!v:-}" ] || need "$v" "create a release keystore with keytool and export the three GODOT_ANDROID_KEYSTORE_RELEASE_* variables"
  done
fi
[ "$missing" = 0 ] || exit 1

# A fresh clone has no import cache or debug keystore yet; the editor creates both.
[ -d .godot/imported ] || "$GODOT" --headless --path . --import >/dev/null 2>&1
out="build/android/zero-bravo-blackout-$MODE.apk"
mkdir -p build/android
rm -f "$out"
log="build/android/export-$MODE.log"
status=0
"$GODOT" --headless --path . "--export-$MODE" "Android" "$out" >"$log" 2>&1 || status=$?
grep -E "ERROR|WARNING|^Signed" "$log" | grep -v "tcp:5037" || true   # surface problems; full log in $log
if [ "$status" != 0 ] || [ ! -f "$out" ]; then
  echo "Export failed (exit $status). Full log: $log"
  exit 1
fi
echo "APK: $out ($(du -h "$out" | cut -f1))"
