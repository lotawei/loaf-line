#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
PY="${PYTHON_BIN:-python3}"
exec env -u PYTHONPATH "$PY" scripts/visual_check.py "$@"
