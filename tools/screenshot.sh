#!/usr/bin/env bash
# Windowed render + PNG capture, for visual checks without a monitor.
# Uses Xvfb and, if available, the lavapipe software Vulkan driver so the
# Mobile renderer runs its real Vulkan path.
#   tools/screenshot.sh <out.png> [scene=res://...] [WxH=1600x720] [frames=90] [extra args]
# Extra args go to the capture scene, e.g. --pose=ads --weapon=2 --yaw=10 (see
# tools/screenshot/pose_driver.gd).
# Runs at a fixed 60 fps of game time (--fixed-fps), so each frame is one physics
# tick however slowly the software renderer draws: captures are repeatable.
# RENDERER=mobile (default) | gl_compatibility | forward_plus
# Note: under lavapipe the Mobile renderer draws shadowed directional lights far
# too dark (see docs/PROGRESS.md); judge lighting with RENDERER=gl_compatibility
# until this is checked on a real phone.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(realpath -m "${1:?output png path}")"
SCENE="${2:-res://src/levels/render_check/render_check.tscn}"
RES="${3:-1600x720}"
FRAMES="${4:-90}"
EXTRA=("${@:5}")
GODOT="${GODOT:-godot}"
if [ -f /opt/lavapipe/lvp_icd.json ] && [ -z "${VK_ICD_FILENAMES:-}" ]; then
  export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
fi
W="${RES%x*}"; H="${RES#*x}"
xvfb-run -a -s "-screen 0 $((W + 64))x$((H + 64))x24" \
  "$GODOT" --path . --audio-driver Dummy --rendering-method "${RENDERER:-mobile}" \
  --resolution "$RES" --position 0,0 --fixed-fps 60 \
  res://tools/screenshot/screenshot.tscn -- --scene="$SCENE" --out="$OUT" --frames="$FRAMES" "${EXTRA[@]}"
