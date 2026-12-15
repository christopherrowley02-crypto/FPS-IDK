#!/usr/bin/env bash
# Prints the time-to-kill table for every weapon, range bracket, build and hit zone.
# Run after every balance change (SPEC §4). tests/sim/test_weapon_ttk.gd checks the
# simulation reaches these numbers.
set -euo pipefail
cd "$(dirname "$0")/.."
godot --headless --path . -s res://tools/ttk_table.gd 2>&1 | grep -v '^Godot Engine'
