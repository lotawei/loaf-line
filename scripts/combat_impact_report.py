#!/usr/bin/env python3
"""战斗打击感 Phase 1.5 抽帧量化：改前 vs 改后逐帧像素差 / 糊白占比 / 冲刺位移。

用法：
    python3 scripts/combat_impact_report.py \
        --before /Users/work/loaf-line-artifacts/combat-impact/before \
        --after /Users/work/loaf-line-artifacts/combat-impact/after \
        --out /Users/work/loaf-line-artifacts/combat-impact/report.md

指标（全部基于 PIL 读图，不做任何主观判断）：
  * diff_vs_idle_px / ratio   —— 该帧裁切图与 idle 裁切图逐像素差（任一通道差 > 10 计 1 px）
  * diff_prev_px              —— 与上一帧（同相位、上一个时间点）的差
  * near_white_ratio          —— min(R,G,B) ≥ 240 的像素占比（「糊白一片」的量化；越高越白）
  * luma_mean                 —— 裁切图平均亮度 0~255
  * lunge_px / recoil_px      —— 抽帧脚本记录的 AttackLunge 实际最大位移（px）
"""

import argparse
import json
import os

from PIL import Image

try:
    import numpy as np
except ImportError:  # pragma: no cover - 环境没 numpy 时退回纯 PIL
    np = None

DIFF_THRESHOLD = 10
WHITE_LEVEL = 240


def _load(path):
    img = Image.open(path).convert("RGB")
    return img


def _diff_px(a: Image.Image, b: Image.Image):
    if a.size != b.size:
        return -1, -1.0
    if np is not None:
        arr_a = np.asarray(a, dtype=np.int16)
        arr_b = np.asarray(b, dtype=np.int16)
        mask = (np.abs(arr_a - arr_b) > DIFF_THRESHOLD).any(axis=2)
        n = int(mask.sum())
        return n, n / float(mask.size)
    pa = a.load()
    pb = b.load()
    w, h = a.size
    n = 0
    for y in range(h):
        for x in range(w):
            ra, ga, ba = pa[x, y]
            rb, gb, bb = pb[x, y]
            if (
                abs(ra - rb) > DIFF_THRESHOLD
                or abs(ga - gb) > DIFF_THRESHOLD
                or abs(ba - bb) > DIFF_THRESHOLD
            ):
                n += 1
    return n, n / float(w * h)


def _white_and_luma(img: Image.Image):
    if np is not None:
        arr = np.asarray(img, dtype=np.int16)
        white = int((arr.min(axis=2) >= WHITE_LEVEL).sum())
        luma = float(
            (0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]).mean()
        )
        return white / float(arr.shape[0] * arr.shape[1]), luma
    px = img.load()
    w, h = img.size
    white = 0
    luma = 0.0
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if min(r, g, b) >= WHITE_LEVEL:
                white += 1
            luma += 0.299 * r + 0.587 * g + 0.114 * b
    return white / float(w * h), luma / float(w * h)


def analyze_dir(path):
    man_path = os.path.join(path, "manifest.json")
    with open(man_path, "r", encoding="utf-8") as f:
        manifest = json.load(f)
    frames = manifest.get("frames", [])
    rows = []
    idle_crop = None
    idle_full = None
    prev = {}
    for fr in frames:
        name = fr["name"]
        crop_path = fr.get("crop")
        full_path = fr["file"]
        row = {
            "name": name,
            "phase": fr.get("phase", ""),
            "time_ms": fr.get("time_ms", 0.0),
            "crop": crop_path or "",
            "full": full_path,
        }
        if crop_path and os.path.exists(crop_path):
            img = _load(crop_path)
            row["crop_size"] = list(img.size)
            white, luma = _white_and_luma(img)
            row["near_white_ratio"] = round(white, 5)
            row["luma_mean"] = round(luma, 2)
            if fr.get("phase") == "idle":
                idle_crop = img
            elif idle_crop is not None and idle_crop.size == img.size and fr.get("phase") in ("attack", "skill"):
                px, ratio = _diff_px(img, idle_crop)
                row["diff_vs_idle_px"] = px
                row["diff_vs_idle_ratio"] = round(ratio, 5)
            key = fr.get("phase", "")
            if key == "attack" and key in prev and prev[key].size == img.size:
                px, ratio = _diff_px(img, prev[key])
                row["diff_prev_px"] = px
                row["diff_prev_ratio"] = round(ratio, 5)
            if key == "attack":
                prev[key] = img
        if full_path and os.path.exists(full_path):
            fimg = _load(full_path)
            white, luma = _white_and_luma(fimg)
            row["full_size"] = list(fimg.size)
            row["full_near_white_ratio"] = round(white, 5)
            row["full_luma_mean"] = round(luma, 2)
        rows.append(row)
    return manifest, rows


def build_table(before_rows, after_rows):
    lines = []
    lines.append("| 帧 | 相位 | t(ms) | 改前 white% | 改后 white% | 改前 luma | 改后 luma | 改前 差idle px | 改后 差idle px | 改前 差上帧 px | 改后 差上帧 px |")
    lines.append("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    bmap = {r["name"]: r for r in before_rows}
    amap = {r["name"]: r for r in after_rows}
    names = list(dict.fromkeys(list(bmap.keys()) + list(amap.keys())))
    for name in names:
        b = bmap.get(name, {})
        a = amap.get(name, {})
        lines.append(
            "| {} | {} | {} | {} | {} | {} | {} | {} | {} | {} | {} |".format(
                name,
                a.get("phase", b.get("phase", "")),
                a.get("time_ms", b.get("time_ms", "")),
                _fmt_pct(b.get("near_white_ratio", b.get("full_near_white_ratio"))),
                _fmt_pct(a.get("near_white_ratio", a.get("full_near_white_ratio"))),
                _fmt(b.get("luma_mean", b.get("full_luma_mean"))),
                _fmt(a.get("luma_mean", a.get("full_luma_mean"))),
                _fmt_int(b.get("diff_vs_idle_px")),
                _fmt_int(a.get("diff_vs_idle_px")),
                _fmt_int(b.get("diff_prev_px")),
                _fmt_int(a.get("diff_prev_px")),
            )
        )
    return lines


def _fmt(v):
    return "-" if v is None else "{:.1f}".format(v)


def _fmt_int(v):
    return "-" if v is None else str(v)


def _fmt_pct(v):
    return "-" if v is None else "{:.2f}%".format(v * 100.0)


def image_stats(path, region=None):
    img = _load(path)
    if region:
        img = img.crop(region)
    white, luma = _white_and_luma(img)
    return {"size": list(img.size), "near_white_ratio": round(white, 5), "luma_mean": round(luma, 2)}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--before", required=True)
    parser.add_argument("--after", required=True)
    parser.add_argument("--out", default="")
    args = parser.parse_args()
    out_lines = []
    results = {}
    for label, path in (("before", args.before), ("after", args.after)):
        manifest, rows = analyze_dir(path)
        results[label] = {"manifest": manifest, "rows": rows}
        out_lines.append("## {}".format(label))
        out_lines.append("")
        out_lines.append("- attacker: `{}` victim: `{}`".format(manifest.get("attacker"), manifest.get("victim")))
        out_lines.append("- lunge_px: `{}`".format(manifest.get("lunge_px")))
        out_lines.append("- beat_events: `{}`".format(manifest.get("beat_events")))
        out_lines.append("")
    out_lines.append("## 逐帧对比（裁切图：攻击者 + 受击者所在格）")
    out_lines.append("")
    out_lines.extend(build_table(results["before"]["rows"], results["after"]["rows"]))
    out_lines.append("")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            f.write("\n".join(out_lines) + "\n")
    print("\n".join(out_lines))


if __name__ == "__main__":
    main()
