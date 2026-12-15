#!/usr/bin/env bash
# Installs the toolchain this project needs on Linux x86_64. Idempotent: each
# step is skipped when already present.
#   Godot 4.8 stable editor  -> ~/.local/share/godot/bin, linked as `godot` on PATH
#   Export templates         -> ~/.local/share/godot/export_templates/4.8.stable
#   Android SDK (no NDK)     -> ~/.local/share/godot/android-sdk (Godot 4.8's default SDK path)
# Needs curl, unzip and a JDK 17+ (java, keytool). Skip Android with --no-android.
set -euo pipefail
GODOT_VERSION="4.8"
GODOT_TAG="${GODOT_VERSION}-stable"
DATA="${XDG_DATA_HOME:-$HOME/.local/share}/godot"
BIN_DIR="$DATA/bin"
GODOT_BIN="$BIN_DIR/Godot_v${GODOT_TAG}_linux.x86_64"
TEMPLATES="$DATA/export_templates/${GODOT_VERSION}.stable"
SDK="$DATA/android-sdk"
CMDLINE_TOOLS_ZIP="commandlinetools-linux-17093898_latest.zip"
SDK_PACKAGES=("platform-tools" "build-tools;36.1.0" "platforms;android-36")
RELEASES="https://github.com/godotengine/godot/releases/download/${GODOT_TAG}"
WITH_ANDROID=1
[ "${1:-}" = "--no-android" ] && WITH_ANDROID=0

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
step() { printf '\n== %s\n' "$*"; }

step "Godot ${GODOT_TAG} editor"
if [ -x "$GODOT_BIN" ]; then
  echo "present: $GODOT_BIN"
else
  mkdir -p "$BIN_DIR"
  curl -fsSL -o "$tmp/godot.zip" "$RELEASES/Godot_v${GODOT_TAG}_linux.x86_64.zip"
  unzip -q -o "$tmp/godot.zip" -d "$BIN_DIR"
  chmod +x "$GODOT_BIN"
fi
link_dir="/usr/local/bin"; [ -w "$link_dir" ] || { link_dir="$HOME/.local/bin"; mkdir -p "$link_dir"; }
ln -sf "$GODOT_BIN" "$link_dir/godot"
echo "godot -> $(godot --version 2>/dev/null || "$GODOT_BIN" --version)"

[ "$WITH_ANDROID" = 1 ] || { echo "Skipping Android (--no-android)."; exit 0; }

step "Export templates"
if [ -f "$TEMPLATES/android_debug.apk" ] && [ -f "$TEMPLATES/version.txt" ]; then
  echo "present: $TEMPLATES"
else
  curl -fsSL -o "$tmp/templates.tpz" "$RELEASES/Godot_v${GODOT_TAG}_export_templates.tpz"
  unzip -q -o "$tmp/templates.tpz" -d "$tmp/tpl"
  mkdir -p "$TEMPLATES"
  mv "$tmp"/tpl/templates/* "$TEMPLATES/"
  echo "installed: $TEMPLATES ($(cat "$TEMPLATES/version.txt"))"
fi

step "Java"
command -v java >/dev/null || { echo "MISSING: install a JDK 17+ (e.g. apt-get install openjdk-17-jdk)"; exit 1; }
java -version 2>&1 | grep -v "Picked up" | head -1

step "Android SDK"
SDKMANAGER="$SDK/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "$SDKMANAGER" ]; then
  mkdir -p "$SDK/cmdline-tools"
  curl -fsSL -o "$tmp/clt.zip" "https://dl.google.com/android/repository/$CMDLINE_TOOLS_ZIP"
  unzip -q -o "$tmp/clt.zip" -d "$tmp/clt"
  rm -rf "$SDK/cmdline-tools/latest"
  mv "$tmp/clt/cmdline-tools" "$SDK/cmdline-tools/latest"
fi
if [ -x "$SDK/platform-tools/adb" ] && [ -x "$SDK/build-tools/36.1.0/apksigner" ] && [ -d "$SDK/platforms/android-36" ]; then
  echo "present: $SDK"
else
  yes | "$SDKMANAGER" --sdk_root="$SDK" --licenses >/dev/null 2>&1 || true  # prints 'y' prompts; result checked below
  "$SDKMANAGER" --sdk_root="$SDK" "${SDK_PACKAGES[@]}" 2>&1 | grep -v "Picked up" | tail -3
  [ -x "$SDK/build-tools/36.1.0/apksigner" ] || { echo "Android SDK install failed"; exit 1; }
fi
echo
echo "Done. Godot's editor settings default to this SDK path and auto-create a debug keystore"
echo "on first editor launch (run: godot --headless --path . --import)."
