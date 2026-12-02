#!/usr/bin/env bash
# Fixed-step keyboard rehearsal for the single root Godot project.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path . --editor --import --quit
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script qa/capture_route.gd
