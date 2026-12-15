#!/usr/bin/env python3
"""战斗回放录屏（Godot Movie Maker）＋抽帧拼图。

用法：
  python3 scripts/visual_movie.py [--out=DIR] [--seed=7] [--keep-work]

产物（默认 /Users/work/loaf-line-artifacts/visual-check/）：
  run.mp4            720×1560 @ 60fps，一整场战斗（固定 seed，自动进战斗按拍跑完）
  contact_sheet.png  普攻那一拍的 12 帧关键帧拼图（起手→冲刺→命中白闪→屏震/顿帧→数字）
  markers.json       每拍起始帧与事件清单（时序对照用，不是逐帧手标）

为什么要临时工程：project.godot 的 window_width_override=360 会让 Movie Maker
按 360×780 写帧（--resolution 也盖不过）。脚本在 TMPDIR 里搭一个符号链接工程副本，
只把 project.godot 里的两条 override 删掉，录制尺寸才是 720×1560 —— 仓库文件不动。
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT.parent / "loaf-line-artifacts" / "visual-check"
if not (ROOT.parent / "loaf-line-artifacts").exists() and (ROOT.parent.parent / "loaf-line-artifacts").exists():
    DEFAULT_OUT = ROOT.parent.parent / "loaf-line-artifacts" / "visual-check"
MOVIE_SCRIPT = "scripts/visual_battle_movie.gd"
FPS = 60
# 抽帧：相对「basic_attack 那一拍」的帧偏移（60fps）。实测 60fps 下：
# -2 待机 / 0 拍点起手 / +2 冲刺最远 / +4 命中星花 / +6 白闪 / +8,+10 屏震(顿帧)
# / +12 伤害数字冒出 / +16,+20,+24 数字上浮与回弹 / +28 收势。
KEY_OFFSETS = [
    (-2, "待机"),
    (0, "起手（拍点）"),
    (2, "冲刺前倾"),
    (4, "命中·星花"),
    (6, "白闪"),
    (8, "屏震·顿帧"),
    (10, "屏震"),
    (12, "伤害数字冒出"),
    (16, "数字上浮"),
    (20, "数字上浮"),
    (24, "数字上浮·回弹"),
    (28, "数字渐隐·收势"),
]
# 拼图用的裁切区（720×1560 原图坐标）：棋盘双方卡片 + 回合条，去掉上下无关 UI。
CROP = (0, 520, 720, 1140)


def build_symlink_project(work: Path) -> Path:
    proj = work / "proj"
    proj.mkdir(parents=True, exist_ok=True)
    skip = {"project.godot", ".git", "artifacts"}
    for entry in ROOT.iterdir():
        if entry.name in skip:
            continue
        dst = proj / entry.name
        if not dst.exists():
            dst.symlink_to(entry)
    src = (ROOT / "project.godot").read_text(encoding="utf-8")
    stripped = "\n".join(
        line for line in src.splitlines() if "window_width_override" not in line and "window_height_override" not in line
    )
    (proj / "project.godot").write_text(stripped + "\n", encoding="utf-8")
    return proj


def run_movie(proj: Path, work: Path, seed: int, godot: str) -> dict:
    frames_dir = work / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)
    markers = work / "markers.json"
    cmd = [
        godot,
        "--path",
        str(proj),
        "--write-movie",
        str(frames_dir / "frame.png"),
        "-s",
        MOVIE_SCRIPT,
        "--",
        f"--seed={seed}",
        f"--markers={markers}",
    ]
    proc = subprocess.run(cmd, cwd=proj, capture_output=True, text=True, timeout=900)
    out = proc.stdout + proc.stderr
    if proc.returncode != 0:
        sys.stderr.write(out)
        sys.exit(f"录屏失败：godot exit {proc.returncode}")
    m = re.search(r"movie_script_done frames=(\d+)", out)
    if not m:
        sys.stderr.write(out)
        sys.exit("录屏失败：没看到 movie_script_done（脚本未跑完？）")
    pngs = sorted(frames_dir.glob("frame*.png"))
    if not pngs:
        sys.stderr.write(out)
        sys.exit("录屏失败：没有产出 png 帧")
    data = json.loads(markers.read_text(encoding="utf-8"))
    # 录制起点比脚本 _run 早 1 帧（启动帧），用 png 总数 - 脚本帧数 校准偏移。
    offset = len(pngs) - int(data["total_frames"])
    data["frame_offset"] = offset
    data["png_count"] = len(pngs)
    data["frames_dir"] = str(frames_dir)
    size = Image.open(pngs[0]).size
    print(f"录制完成：{len(pngs)} 帧 {size[0]}×{size[1]} @ {FPS}fps，偏移 {offset}")
    return data


def encode_mp4(frames_dir: Path, out_mp4: Path) -> None:
    wav = frames_dir / "frame.wav"
    cmd = [
        "ffmpeg",
        "-y",
        "-loglevel",
        "error",
        "-framerate",
        str(FPS),
        "-i",
        str(frames_dir / "frame%08d.png"),
    ]
    if wav.exists() and wav.stat().st_size > 1024:
        cmd += ["-i", str(wav), "-c:a", "aac", "-b:a", "128k", "-shortest"]
    cmd += ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "medium", "-movflags", "+faststart"]
    cmd.append(str(out_mp4))
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=600)
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout + proc.stderr)
        sys.exit(f"ffmpeg 失败：exit {proc.returncode}")
    print(f"mp4：{out_mp4}（{out_mp4.stat().st_size / 1024:.0f} KB）")


def pick_action_beat(data: dict) -> dict:
    for beat in data["beats"]:
        types = [str(ev.get("type", "")) for ev in beat.get("events", [])]
        if "basic_attack" in types and "hit" in types:
            return beat
    sys.exit("markers 里找不到 basic_attack + hit 的拍")


def build_contact_sheet(data: dict, out_png: Path) -> list[dict]:
    beat = pick_action_beat(data)
    base = int(beat["frame"])
    frames_dir = Path(data["frames_dir"])
    offset = int(data["frame_offset"])
    count = int(data["png_count"])
    cols = 4
    rows = (len(KEY_OFFSETS) + cols - 1) // cols
    cw, ch = 460, 396
    cap = 24
    header = 46
    pad = 8
    sheet = Image.new("RGB", (cols * cw, header + rows * (ch + cap + pad)), (18, 18, 18))
    dr = ImageDraw.Draw(sheet)
    font_path = ROOT / "fonts" / "NotoSansSC-Regular.otf"
    font_title = ImageFont.truetype(str(font_path), 20) if font_path.exists() else ImageFont.load_default()
    font_cap = ImageFont.truetype(str(font_path), 16) if font_path.exists() else ImageFont.load_default()
    types = [str(ev.get("type", "")) for ev in beat.get("events", [])]
    dr.text(
        (10, 4),
        f"Loaf Line 战斗录屏 · seed {data['seed']} · {FPS} fps · 拍点 f{base + offset}: {', '.join(types)}",
        fill=(255, 255, 255),
        font=font_title,
    )
    dr.text(
        (10, 27),
        "冲刺 → 命中/星花 → 白闪 → 屏震(顿帧) → 伤害数字 → 回弹收势",
        fill=(185, 185, 185),
        font=font_cap,
    )
    info = []
    for i, (off, tag) in enumerate(KEY_OFFSETS):
        script_frame = base + off
        png_idx = max(0, min(count - 1, script_frame + offset))
        im = Image.open(frames_dir / f"frame{png_idx:08d}.png").convert("RGB")
        crop = im.crop(CROP).resize((cw, ch))
        x = (i % cols) * cw
        y = header + (i // cols) * (ch + cap + pad)
        sheet.paste(crop, (x, y + cap))
        dr.rectangle([x, y, x + cw, y + cap], fill=(40, 40, 40))
        label = f"f{png_idx}  t={png_idx / FPS:.2f}s  {tag}"
        dr.text((x + 6, y + 3), label, fill=(255, 220, 80), font=font_cap)
        info.append({"png_index": png_idx, "time_sec": round(png_idx / FPS, 3), "offset": off, "tag": tag})
    sheet.save(out_png)
    print(f"contact sheet：{out_png}（{out_png.stat().st_size / 1024:.0f} KB，{len(KEY_OFFSETS)} 帧）")
    return info


def main() -> int:
    parser = argparse.ArgumentParser(description="战斗回放录屏 + 抽帧拼图")
    parser.add_argument("--out", default=str(DEFAULT_OUT))
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--keep-work", action="store_true", help="保留临时帧序列供排查")
    args = parser.parse_args()
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="loaf-movie-", dir=os.environ.get("TMPDIR") or "/tmp"))
    try:
        proj = build_symlink_project(work)
        data = run_movie(proj, work, args.seed, args.godot)
        encode_mp4(Path(data["frames_dir"]), out_dir / "run.mp4")
        info = build_contact_sheet(data, out_dir / "contact_sheet.png")
        (out_dir / "markers.json").write_text(
            json.dumps({"movie": data, "contact_sheet": info}, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        print(f"markers：{out_dir / 'markers.json'}")
    finally:
        if args.keep_work:
            print(f"保留临时目录：{work}")
        else:
            shutil.rmtree(work, ignore_errors=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
