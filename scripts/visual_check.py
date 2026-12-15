#!/usr/bin/env python3
"""截图对比回归（golden image）驱动。

用法：
  python3 scripts/visual_check.py --check              # 逐像素比对（默认）
  python3 scripts/visual_check.py --update             # 重拍并写入基准
  python3 scripts/visual_check.py --verify-determinism # 同代码连拍两次，必须 0 差异
  可选：--only=title,shop  --thresholds=PATH  --godot=BIN

流程：调 scripts/visual_capture.gd（真渲染 720×1560，SceneTree.paused 冻结动画）拍六屏 →
与 tests/visual/golden/<screen>.png 逐像素比对。超过阈值 exit 1，并把差异图写到
artifacts/visual/diff_<screen>.png。

基准过大（> max_repo_golden_bytes，默认 500KB，例如照片底图整屏）时不进仓库，
自动放到 ../loaf-line-artifacts/visual-check/golden/，比对时仓库与原目录两处都找。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GOLDEN_DIR = ROOT / "tests" / "visual" / "golden"
THRESHOLDS_PATH = ROOT / "tests" / "visual" / "thresholds.json"
ARTIFACTS = ROOT / "artifacts" / "visual"
CURRENT_DIR = ARTIFACTS / "current"
# 大基准（> max_repo_golden_bytes）放仓库旁的 artifacts 目录，不进 git。
_ARTIFACTS_ROOT = ROOT.parent / "loaf-line-artifacts"
if not _ARTIFACTS_ROOT.exists() and (ROOT.parent.parent / "loaf-line-artifacts").exists():
    _ARTIFACTS_ROOT = ROOT.parent.parent / "loaf-line-artifacts"
EXT_GOLDEN_DIR = _ARTIFACTS_ROOT / "visual-check" / "golden"
CAPTURE_SCRIPT = "scripts/visual_capture.gd"


def load_thresholds(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    data.setdefault("screens", ["title", "leader", "shop", "lineup", "battle", "settle"])
    data.setdefault("max_diff_ratio", 0.001)
    data.setdefault("max_channel_delta", 24)
    data.setdefault("max_repo_golden_bytes", 512000)
    data.setdefault("overrides", {})
    return data


def capture(out_dir: Path, screens: list[str], only: list[str], godot: str) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    cmd = [godot, "--path", str(ROOT), "-s", CAPTURE_SCRIPT, "--", f"--out={out_dir}"]
    if only:
        unknown = [s for s in only if s not in screens]
        if unknown:
            sys.exit(f"未知屏：{unknown}（可选：{screens}）")
        cmd.append("--only=" + ",".join(only))
    proc = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, timeout=300)
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.exit(f"截图失败：godot exit {proc.returncode}")
    target = only if only else screens
    missing = [s for s in target if not (out_dir / f"{s}.png").exists()]
    if missing:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.exit(f"截图缺文件：{missing}")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def golden_path(screen: str) -> Path | None:
    repo = GOLDEN_DIR / f"{screen}.png"
    if repo.exists():
        return repo
    ext = EXT_GOLDEN_DIR / f"{screen}.png"
    if ext.exists():
        return ext
    return None


def cmd_update(args, th: dict, screens: list[str]) -> int:
    capture(CURRENT_DIR, screens, args.only, args.godot)
    GOLDEN_DIR.mkdir(parents=True, exist_ok=True)
    limit = int(th["max_repo_golden_bytes"])
    target = args.only if args.only else screens
    print(f"写入基准（repo 阈值 {limit} 字节）：")
    for screen in target:
        src = CURRENT_DIR / f"{screen}.png"
        size = src.stat().st_size
        repo_dst = GOLDEN_DIR / f"{screen}.png"
        ext_dst = EXT_GOLDEN_DIR / f"{screen}.png"
        if size > limit:
            EXT_GOLDEN_DIR.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, ext_dst)
            if repo_dst.exists():
                repo_dst.unlink()
            print(f"  {screen:<7} {size:>8} B  超过 {limit} B → {ext_dst}")
        else:
            shutil.copyfile(src, repo_dst)
            if ext_dst.exists():
                ext_dst.unlink()
            print(f"  {screen:<7} {size:>8} B  → {repo_dst.relative_to(ROOT)}")
    print(f"当前截图在 {CURRENT_DIR.relative_to(ROOT)}/")
    return 0


def compare(screen: str, current: Path, golden: Path, th: dict) -> dict:
    ov = th.get("overrides", {}).get(screen, {})
    max_ratio = float(ov.get("max_diff_ratio", th["max_diff_ratio"]))
    max_delta = int(ov.get("max_channel_delta", th["max_channel_delta"]))
    cur = Image.open(current).convert("RGB")
    ref = Image.open(golden).convert("RGB")
    res = {
        "screen": screen,
        "golden": str(golden),
        "size_ok": cur.size == ref.size,
        "diff_px": None,
        "total": cur.size[0] * cur.size[1],
        "ratio": None,
        "bbox": None,
        "max_delta": None,
        "max_ratio": max_ratio,
        "max_channel_delta": max_delta,
        "pass": False,
    }
    if cur.size != ref.size:
        res["size_current"] = list(cur.size)
        res["size_golden"] = list(ref.size)
        return res
    import numpy as np

    a = np.asarray(cur, dtype=np.int16)
    b = np.asarray(ref, dtype=np.int16)
    delta = np.abs(a - b).max(axis=2)
    mask = delta > 0
    diff_px = int(mask.sum())
    res["diff_px"] = diff_px
    res["total"] = int(mask.size)
    res["ratio"] = diff_px / float(mask.size)
    res["max_delta"] = int(delta.max())
    if diff_px:
        ys, xs = np.nonzero(mask)
        res["bbox"] = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]
    res["pass"] = res["ratio"] <= max_ratio and res["max_delta"] <= max_delta
    return res


def write_diff_image(screen: str, current: Path, golden: Path, out: Path) -> None:
    """当前图压暗作底，差异像素涂洋红；肉眼一眼看到改在哪。"""
    import numpy as np

    cur = np.asarray(Image.open(current).convert("RGB"), dtype=np.float32)
    ref = np.asarray(Image.open(golden).convert("RGB"), dtype=np.float32)
    if cur.shape != ref.shape:
        Image.open(current).save(out)
        return
    mask = np.abs(cur - ref).max(axis=2) > 0
    dark = cur * 0.35
    dark[mask] = [255, 0, 180]
    Image.fromarray(dark.astype("uint8")).save(out)


def cmd_check(args, th: dict, screens: list[str]) -> int:
    capture(CURRENT_DIR, screens, args.only, args.godot)
    target = args.only if args.only else screens
    ARTIFACTS.mkdir(parents=True, exist_ok=True)
    failed = 0
    report = []
    for screen in target:
        cur = CURRENT_DIR / f"{screen}.png"
        gold = golden_path(screen)
        if gold is None:
            print(f"{screen:<7} MISSING golden — 先跑 --update")
            failed += 1
            continue
        res = compare(screen, cur, gold, th)
        report.append(res)
        if not res["size_ok"]:
            print(f"{screen:<7} FAIL 尺寸不一致 current={res['size_current']} golden={res['size_golden']}")
            failed += 1
            continue
        ratio_pct = res["ratio"] * 100.0
        bbox = res["bbox"] if res["bbox"] else "-"
        verdict = "PASS" if res["pass"] else "FAIL"
        print(
            f"{screen:<7} {verdict}  diff_px={res['diff_px']}/{res['total']} "
            f"({ratio_pct:.4f}% ≤ {res['max_ratio'] * 100:.3f}%)  "
            f"bbox={bbox}  max_delta={res['max_delta']} (≤ {res['max_channel_delta']})"
        )
        if not res["pass"]:
            failed += 1
            out = ARTIFACTS / f"diff_{screen}.png"
            write_diff_image(screen, cur, gold, out)
            print(f"        差异图：{out.relative_to(ROOT)}")
    (ARTIFACTS / "report.json").write_text(
        json.dumps({"thresholds": th, "results": report}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    if failed:
        print(f"视觉回归失败：{failed}/{len(target)} 屏超阈值")
        return 1
    print(f"视觉回归通过：{len(target)} 屏全部在阈值内")
    return 0


def cmd_determinism(args, th: dict, screens: list[str]) -> int:
    """同一份代码连拍两次：必须逐字节一致（0 像素差），否则回归测的是动画相位。"""
    target = args.only if args.only else screens
    dir_a = ARTIFACTS / "determinism_a"
    dir_b = ARTIFACTS / "determinism_b"
    for d in (dir_a, dir_b):
        shutil.rmtree(d, ignore_errors=True)
    capture(dir_a, screens, args.only, args.godot)
    capture(dir_b, screens, args.only, args.godot)
    bad = 0
    for screen in target:
        pa, pb = dir_a / f"{screen}.png", dir_b / f"{screen}.png"
        ha, hb = sha256(pa), sha256(pb)
        if ha == hb:
            print(f"{screen:<7} 0 diff (sha256 {ha[:16]}…) 字节一致")
            continue
        import numpy as np

        a = np.asarray(Image.open(pa).convert("RGB"), dtype=np.int16)
        b = np.asarray(Image.open(pb).convert("RGB"), dtype=np.int16)
        if a.shape != b.shape:
            print(f"{screen:<7} FAIL 尺寸不同")
            bad += 1
            continue
        d = np.abs(a - b).max(axis=2)
        n = int((d > 0).sum())
        ys, xs = np.nonzero(d > 0)
        bbox = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())] if n else None
        print(f"{screen:<7} FAIL diff_px={n} bbox={bbox} max_delta={int(d.max())}")
        bad += 1
    shutil.rmtree(dir_a, ignore_errors=True)
    shutil.rmtree(dir_b, ignore_errors=True)
    if bad:
        print(f"确定性失败：{bad}/{len(target)} 屏两次拍摄不一致")
        return 1
    print(f"确定性通过：{len(target)} 屏 × 2 次独立进程，全部 0 像素差")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="截图对比回归 harness")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="逐像素比对（默认）")
    mode.add_argument("--update", action="store_true", help="重拍并写入基准")
    mode.add_argument("--verify-determinism", action="store_true", help="同代码连拍两次必须 0 差异")
    parser.add_argument("--only", default="", help="只处理这些屏，逗号分隔")
    parser.add_argument("--thresholds", default=str(THRESHOLDS_PATH))
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    args = parser.parse_args()
    args.only = [s.strip() for s in args.only.split(",") if s.strip()]
    th = load_thresholds(Path(args.thresholds))
    screens = list(th["screens"])
    if args.update:
        return cmd_update(args, th, screens)
    if args.verify_determinism:
        return cmd_determinism(args, th, screens)
    return cmd_check(args, th, screens)


if __name__ == "__main__":
    sys.exit(main())
