#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
cd "$ROOT"
exec "$GODOT_BIN" --headless --path "$ROOT" -s addons/gut/gut_cmdln.gd -gexit "$@"
