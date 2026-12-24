#!/usr/bin/env bash
# 自主循环「开轮体检」：在动手写任何代码前确认 main 处于健康状态。
# 只读检查（不改仓库）；失败时 exit 1，cron 代理应放弃本轮并报告。
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
issues=0
fail() { echo "[health] FAIL: $*"; issues=1; }
note() { echo "[health] note: $*"; }

if [ -f .git/MERGE_HEAD ]; then
  fail "merge in progress (.git/MERGE_HEAD exists)"
fi
unmerged="$(git diff --name-only --diff-filter=U 2>/dev/null || true)"
if [ -n "$unmerged" ]; then
  fail "unmerged conflict files: $unmerged"
fi

# 允许 Cursor 遗留会话反复改这三个 JSON 的空白/Tab（不属于本循环的改动）。
noise='^(data/balance/(economy|tuning)\.json|data/combos/box_squeeze\.json)$'
bad_modified="$(
  { git diff --name-only; git diff --cached --name-only; } 2>/dev/null \
    | sort -u | grep -vE "$noise" || true
)"
if [ -n "$bad_modified" ]; then
  fail "unexpected tracked modifications on main: $(echo "$bad_modified" | tr '\n' ' ')"
fi

if ! python3 scripts/loop_state.py validate >/dev/null 2>&1; then
  fail "docs/design/autonomous-loop.state.json invalid (run scripts/loop_state.py validate)"
fi

ahead="$(git rev-list --count origin/main..HEAD 2>/dev/null || echo 0)"
behind="$(git rev-list --count HEAD..origin/main 2>/dev/null || echo 0)"
if [ "${ahead:-0}" -gt 0 ]; then
  note "local main is ahead of origin/main by ${ahead} commit(s) — push or rebase before starting a new slice"
fi
if [ "${behind:-0}" -gt 0 ]; then
  fail "local main is behind origin/main by ${behind} commit(s) — pull/rebase first"
fi

if [ ! -x "$GODOT_BIN" ] && ! command -v godot >/dev/null 2>&1; then
  fail "Godot binary not found (set GODOT_BIN)"
else
  if ! "$GODOT_BIN" --headless --path . -s scripts/validate_stage_data.gd > /tmp/loaf-loop-health-validate.log 2>&1 \
      || ! grep -q '\[stage_schema\] ok' /tmp/loaf-loop-health-validate.log; then
    fail "validate_stage_data.gd failed (see /tmp/loaf-loop-health-validate.log)"
  fi
  if ! ./scripts/run_tests.sh -gselect=test_core_foundations.gd > /tmp/loaf-loop-health-gut.log 2>&1; then
    fail "quick GUT smoke failed (see /tmp/loaf-loop-health-gut.log)"
  elif grep -qE 'Failed to load script|Ignoring script' /tmp/loaf-loop-health-gut.log; then
    fail "quick GUT smoke had failed-to-load scripts"
  elif ! grep -qE 'Passing Tests +[1-9]' /tmp/loaf-loop-health-gut.log; then
    fail "quick GUT smoke ran zero passing tests"
  fi
  if ! python3 -m unittest discover -s tests/tools > /tmp/loaf-loop-health-py.log 2>&1; then
    fail "python tests/tools failed (see /tmp/loaf-loop-health-py.log)"
  fi
fi

doc_file="docs/design/autonomous-loop.md"
if [ -f "$doc_file" ]; then
  doc_lines="$(wc -l < "$doc_file" | tr -d ' ')"
  doc_bytes="$(wc -c < "$doc_file" | tr -d ' ')"
  if [ "$doc_lines" -gt 220 ] || [ "$doc_bytes" -gt 20000 ]; then
    fail "autonomous-loop.md 膨胀（${doc_lines} 行 / ${doc_bytes} 字节 > 220 行 / 20000 字节）：把旧行归档到 loop-log-YYYY-MM.md / loop-queue-archive.md，§3 只留未完成项，§5 只留最近 2 行"
  fi
fi

if [ "$issues" -eq 0 ]; then
  echo "[health] OK (state/validate/smoke tests clean; ahead=${ahead:-0} behind=${behind:-0})"
fi
exit "$issues"
