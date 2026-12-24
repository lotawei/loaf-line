#!/usr/bin/env python3
"""独立只读复核脚本（供「loaf-line 循环复核」cron 使用）。

做两件事：
1. 静态审计最近时间窗内的提交：禁提交文件、分层越界、硬编码 unit_id、绕过 core 的 IO/计时等。
2. 在只读前提下重跑全部门槛（全量 GUT / lint / golden / validate），给出独立于生成者的证据。

输出 Markdown 报告到 stdout；不修改仓库。`OVERALL: PASS|FAIL`。
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FORBIDDEN_SUFFIXES = (".import", ".uid", ".translation")


def run(cmd: list[str], timeout: int = 600, cwd: Path = ROOT) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            cmd, cwd=str(cwd), capture_output=True, text=True, timeout=timeout
        )
        return proc.returncode, (proc.stdout or "") + (proc.stderr or "")
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, f"command failed: {exc}"


def git(args: list[str], timeout: int = 60) -> tuple[int, str]:
    return run(["git", *args], timeout=timeout)


def collect_commits(since: str) -> list[tuple[str, str, str, str]]:
    code, out = git(
        ["log", f"--since={since}", "--no-merges", "--format=%H%x1f%h%x1f%ad%x1f%s", "--date=short"]
    )
    commits: list[tuple[str, str, str, str]] = []
    if code != 0:
        return commits
    for line in out.splitlines():
        parts = line.split("\x1f")
        if len(parts) == 4:
            commits.append((parts[0], parts[1], parts[2], parts[3]))
    if not commits:
        code, out = git(["log", "-4", "--no-merges", "--format=%H%x1f%h%x1f%ad%x1f%s", "--date=short"])
        for line in out.splitlines():
            parts = line.split("\x1f")
            if len(parts) == 4:
                commits.append((parts[0], parts[1], parts[2], parts[3]))
    return commits


def changed_files_for(commit: str) -> list[str]:
    code, out = git(["show", "--pretty=format:", "--name-only", commit])
    if code != 0:
        return []
    return [line.strip() for line in out.splitlines() if line.strip()]


def added_lines_for(commit: str) -> list[tuple[str, str]]:
    """返回 (file, added_line) 列表；用 git show 的 unified=0 diff 解析。"""
    code, out = git(["show", "--pretty=format:", "--unified=0", commit])
    if code != 0:
        return []
    result: list[tuple[str, str]] = []
    current = "?"
    for line in out.splitlines():
        if line.startswith("+++ b/"):
            current = line[6:]
        elif line.startswith("+") and not line.startswith("+++"):
            result.append((current, line[1:]))
    return result


def audit(commits: list[tuple[str, str, str, str]]) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    seen_files: set[str] = set()
    for commit, short, _date, _subj in commits:
        for path in changed_files_for(commit):
            seen_files.add(path)
            if path.endswith(FORBIDDEN_SUFFIXES) or path.startswith("addons/godotsteam/"):
                errors.append(f"[{short}] forbidden file committed: {path}")
            if path.endswith("autonomous-loop.state.json"):
                continue
        for path, line in added_lines_for(commit):
            stripped = line.strip()
            if not stripped or path.startswith("tests/") or path.startswith("scripts/"):
                continue
            if path.startswith("core/") and re.search(r'res://(view|sim)/', stripped):
                errors.append(f"[{short}] core layering violation in {path}: {stripped[:120]}")
            if path.startswith("sim/") and re.search(r'res://view/', stripped):
                errors.append(f"[{short}] sim->view layering violation in {path}: {stripped[:120]}")
            if path.startswith(("sim/", "view/")) and re.search(r'\bif\s+.*unit_id\s*==', stripped):
                warnings.append(f"[{short}] hardcoded unit_id branch in {path}: {stripped[:120]}")
            if not path.startswith("core/") and "FileAccess.open(" in stripped:
                warnings.append(f"[{short}] direct FileAccess in {path} (prefer GameAssets): {stripped[:120]}")
            if path.startswith("view/") and "create_timer(" in stripped:
                warnings.append(f"[{short}] create_timer in {path} (consider GameScheduler): {stripped[:120]}")
    doc = ROOT / "docs" / "design" / "autonomous-loop.md"
    if doc.is_file():
        raw = doc.read_bytes()
        if len(raw) > 20000 or raw.count(b"\n") > 220:
            errors.append(
                f"autonomous-loop.md bloated: {len(raw)} bytes / {raw.count(chr(10).encode())} lines (> 20000 / 220)"
            )
    if not seen_files:
        warnings.append("no changed files found in review window")
    return errors, warnings


def gate_tests() -> tuple[bool, str]:
    code, out = run(["./scripts/run_tests.sh"], timeout=900)
    tests = re.search(r"^Tests\s+(\d+)", out, re.M)
    passing = re.search(r"^Passing Tests\s+(\d+)", out, re.M)
    failing = re.search(r"^Failing Tests\s+(\d+)", out, re.M)
    bad_load = re.search(r"Failed to load script|Ignoring script", out)
    ok = (
        code == 0
        and tests is not None
        and passing is not None
        and tests.group(1) == passing.group(1)
        and (failing is None or int(failing.group(1)) == 0)
        and bad_load is None
    )
    detail = f"Tests={tests.group(1) if tests else '?'} Passing={passing.group(1) if passing else '?'}"
    if bad_load:
        detail += " | Failed-to-load script detected"
    if code != 0:
        detail += f" | exit={code}"
    return ok, detail


def gate_lint() -> tuple[bool, str]:
    code, out = run(["./scripts/lint.sh"], timeout=300)
    return code == 0, "ok" if code == 0 else out.strip()[-200:]


def gate_golden() -> tuple[bool, str]:
    code, out = run(["./scripts/visual_check.sh", "--check"], timeout=300)
    tail = [ln for ln in out.splitlines() if ln.strip()]
    return code == 0 and "视觉回归通过" in out, tail[-1] if tail else "no output"


def gate_python() -> tuple[bool, str]:
    code, out = run(["python3", "-m", "unittest", "discover", "-s", "tests/tools"], timeout=180)
    tail = out.strip().splitlines()
    detail = tail[-1] if tail else "no output"
    return code == 0 and "FAILED" not in out, detail


def gate_validate() -> tuple[bool, str]:
    code, out = run(
        ["/Applications/Godot.app/Contents/MacOS/Godot", "--headless", "--path", ".", "-s", "scripts/validate_stage_data.gd"],
        timeout=120,
    )
    return code == 0 and "[stage_schema] ok" in out, "[stage_schema] ok" if "[stage_schema] ok" in out else out.strip()[-200:]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--since", default="16 hours ago")
    parser.add_argument("--skip-gates", action="store_true", help="只做静态审计（调试用）")
    args = parser.parse_args()

    commits = collect_commits(args.since)
    print(f"# 独立复核报告（只读）\n\n- 时间窗：`{args.since}`\n- 提交数：{len(commits)}")
    for _commit, short, date, subj in commits:
        print(f"  - `{short}` {date} {subj}")

    errors, warnings = audit(commits)
    print("\n## 静态审计")
    if errors:
        for e in errors:
            print(f"- ERROR {e}")
    else:
        print("- 无 ERROR")
    for w in warnings:
        print(f"- WARN {w}")

    overall_ok = not errors
    if not args.skip_gates:
        print("\n## 独立重跑门槛")
        for name, fn in (("tests", gate_tests), ("python_tests", gate_python), ("lint", gate_lint), ("golden", gate_golden), ("stage_data", gate_validate)):
            ok, detail = fn()
            overall_ok = overall_ok and ok
            print(f"- {name}: {'PASS' if ok else 'FAIL'} — {detail}")

    print(f"\nOVERALL: {'PASS' if overall_ok else 'FAIL'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
