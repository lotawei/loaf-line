#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
cd "$ROOT"

# Godot 默认把日志写到 user://logs/godot.log。所有 worktree、编辑器和测试进程
# 共用同一个 project name，因此共用同一个日志目录并互相轮转覆盖；若某个测试卡在
# 无限失败循环里（例如没设上限的 while 里 assert_true），日志会一路涨到 GB 级。
# 这里让每次测试把 Godot 日志写到独立的临时文件，不再碰共享的 user 日志目录。
GODOT_LOG="$(mktemp "${TMPDIR:-/tmp}/loaf-line-gut.XXXXXX")"
cleanup_log() { rm -f "$GODOT_LOG"; }
trap cleanup_log EXIT

# 只提示、不删除：发现旧日志过大时打印出来，留给用户处理。
BIG_LOG_BYTES=$((50 * 1024 * 1024))
case "$(uname -s)" in
  Darwin) USER_LOGDIR="$HOME/Library/Application Support/Godot/app_userdata/趴趴战线/logs" ;;
  Linux) USER_LOGDIR="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/趴趴战线/logs" ;;
  *) USER_LOGDIR="" ;;
esac
if [[ -n "$USER_LOGDIR" && -d "$USER_LOGDIR" ]]; then
  while IFS= read -r old_log; do
    old_size="$(stat -f '%z' "$old_log" 2>/dev/null || stat -c '%s' "$old_log" 2>/dev/null || echo 0)"
    if ((old_size > BIG_LOG_BYTES)); then
      echo "[run_tests] warning: large old Godot log, not deleted: $old_log ($((old_size / 1024 / 1024)) MB)" >&2
    fi
  done < <(find "$USER_LOGDIR" -maxdepth 1 -type f -name 'godot*.log')
fi

RC=0
"$GODOT_BIN" --headless --log-file "$GODOT_LOG" --path "$ROOT" -s addons/gut/gut_cmdln.gd -gexit "$@" || RC=$?
if ((RC != 0)); then
  echo "[run_tests] GUT exited with $RC; Godot log kept at $GODOT_LOG" >&2
  trap - EXIT
  exit "$RC"
fi
