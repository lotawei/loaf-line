#!/usr/bin/env python3
"""元素系粒子特效抽帧拼图：strip / contact_sheet / sheet_small / GIF + 像素差 metrics。

用法：python3 scripts/vfx_elements_sheet.py [--dir=/Users/work/loaf-line-artifacts/vfx-elements]
输入：capture_vfx_elements.gd 生成的 manifest.json + frames/*.png + baseline.png
输出：同目录 strip_<elem>.png、contact_sheet.png、sheet_small.png、elements_preview.gif、metrics.json
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONT_PATH = ROOT / "fonts" / "NotoSansSC-Regular.otf"
DEFAULT_DIR = Path("/Users/work/loaf-line-artifacts/vfx-elements")

BG = (246, 238, 220)
PANEL = (234, 223, 200)
INK = (59, 42, 40)
SUB = (122, 90, 74)
BORDER = (208, 193, 166)
ACCENT = (232, 138, 60)
CONTACT_COLS = [80, 180, 320, 500, 750]


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size)


def load_rgb(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB")


def paste_framed(canvas: Image.Image, frame: Image.Image, xy: tuple[int, int]) -> None:
    x, y = xy
    canvas.paste(frame, (x, y))
    d = ImageDraw.Draw(canvas)
    d.rectangle([x, y, x + frame.width - 1, y + frame.height - 1], outline=BORDER, width=1)


def wrap_text(draw: ImageDraw.ImageDraw, text: str, fnt, max_width: int) -> list[str]:
    lines: list[str] = []
    cur = ""
    for ch in text:
        if ch == "\n":
            lines.append(cur)
            cur = ""
            continue
        trial = cur + ch
        if draw.textlength(trial, font=fnt) > max_width and cur:
            lines.append(cur)
            cur = ch
        else:
            cur = trial
    if cur:
        lines.append(cur)
    return lines


def build_strip(elem: dict, out_dir: Path, frame_cache: dict[str, Image.Image]) -> Path:
    frames = elem["key_frames"]
    cell = 280
    gap = 8
    margin = 18
    head_h = 52
    foot_h = 28
    width = margin * 2 + len(frames) * cell + (len(frames) - 1) * gap
    height = margin * 2 + head_h + cell + foot_h
    strip = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(strip)
    title = f"{elem['label']} · {elem['total_ms']}ms"
    d.text((margin, margin + 4), title, font=font(24), fill=INK)
    subtitle = elem["focus"]
    d.text((margin, margin + 32), subtitle, font=font(13), fill=SUB)
    y = margin + head_h
    for i, entry in enumerate(frames):
        x = margin + i * (cell + gap)
        img = frame_cache[f"{elem['id']}:{entry['t_ms']}"]
        paste_framed(strip, img, (x, y))
        label = f"{entry['t_ms']} ms"
        d.text((x + cell // 2, y + cell + foot_h // 2 - 2), label, font=font(14), fill=SUB, anchor="mm")
    path = out_dir / f"strip_{elem['id']}.png"
    strip.save(path)
    return path


def build_contact(manifest: dict, out_dir: Path, frame_cache: dict, cell: int) -> Image.Image:
    elems = manifest["elements"]
    cols = CONTACT_COLS
    gap = 8 if cell >= 200 else 4
    margin = 18 if cell >= 200 else 10
    head_h = 64 if cell >= 200 else 38
    col_head_h = 32 if cell >= 200 else 20
    label_w = 136 if cell >= 200 else 76
    foot_h = 28 if cell >= 200 else 0
    rows = len(elems)
    x0 = margin + label_w + gap
    width = x0 + len(cols) * cell + (len(cols) - 1) * gap + margin
    row_h = cell + gap
    height = margin + head_h + col_head_h + rows * row_h - gap + margin + foot_h - 8
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    title_size = 30 if cell >= 200 else 18
    sub_size = 15 if cell >= 200 else 11
    d.text((margin, margin + 2), "元素系粒子特效 · VFX Elements（2★，104px 棋子 1:1 尺度）",
           font=font(title_size), fill=INK)
    d.text((margin, margin + 42 if cell >= 200 else margin + 24),
           "火 / 冰 / 水 / 烟 / 雾 / 毒 / 眩晕 —— 全部程序化扁平色块，无贴图、无描边；列 = 冻结时间",
           font=font(sub_size), fill=SUB)
    y_col = margin + head_h
    for i, t_ms in enumerate(cols):
        cx = x0 + i * (cell + gap) + cell // 2
        d.text((cx, y_col + col_head_h // 2), f"{t_ms} ms",
               font=font(16 if cell >= 200 else 11), fill=INK, anchor="mm")
    y_row = y_col + col_head_h
    for r, elem in enumerate(elems):
        y = y_row + r * row_h
        d.rounded_rectangle([margin, y, margin + label_w, y + cell], radius=10, fill=PANEL)
        if cell >= 200:
            label = elem["label"]
            d.text((margin + label_w // 2, y + 26), label, font=font(22), fill=INK, anchor="mm")
            d.text((margin + label_w // 2, y + 54), f"{elem['total_ms']} ms",
                   font=font(14), fill=SUB, anchor="mm")
            f_focus = font(12)
            lines = wrap_text(d, elem["focus"], f_focus, label_w - 16)
            ly = y + 84
            for line in lines[:8]:
                d.text((margin + label_w // 2, ly), line, font=f_focus, fill=SUB, anchor="ma")
                ly += 17
        else:
            label = elem["label"].replace(" ", "\n")
            d.multiline_text((margin + label_w // 2, y + cell // 2), label,
                             font=font(11), fill=INK, anchor="mm", align="center", spacing=1)
        for c, t_ms in enumerate(cols):
            key = f"{elem['id']}:{t_ms}"
            if key not in frame_cache:
                continue
            img = frame_cache[key]
            if img.width != cell or img.height != cell:
                img = img.resize((cell, cell), Image.LANCZOS)
            x = x0 + c * (cell + gap)
            paste_framed(sheet, img, (x, y))
    if cell >= 200:
        note = "抽帧：scripts/capture_vfx_elements.gd（Godot 真渲染 720×1560 逻辑画布中心裁 280×280）"
        d.text((margin, height - margin + 4), note, font=font(12), fill=SUB)
    return sheet


def build_gif(manifest: dict, out_dir: Path, frame_cache: dict) -> Path | None:
    gif_frames: list[Image.Image] = []
    step = int(manifest.get("gif_step_ms", 125))
    for elem in manifest["elements"]:
        for entry in elem["anim_frames"]:
            img = frame_cache[f"{elem['id']}:anim:{entry['t_ms']}"]
            canvas = Image.new("RGB", (280, 312), BG)
            d = ImageDraw.Draw(canvas)
            d.rectangle([0, 0, 279, 31], fill=PANEL)
            d.text((8, 16), elem["label"], font=font(15), fill=INK, anchor="lm")
            d.text((272, 16), f"{entry['t_ms']} ms", font=font(13), fill=SUB, anchor="rm")
            canvas.paste(img, (0, 32))
            gif_frames.append(canvas.convert("P", palette=Image.ADAPTIVE, colors=128))
    if not gif_frames:
        return None
    path = out_dir / "elements_preview.gif"
    gif_frames[0].save(
        path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=step,
        loop=0,
        optimize=True,
    )
    return path


def compute_metrics(manifest: dict, out_dir: Path, frame_cache: dict) -> dict:
    base = np.asarray(load_rgb(out_dir / "baseline.png"), dtype=np.int16)
    out = {"stage": manifest.get("stage", 280), "elements": {}}
    for elem in manifest["elements"]:
        frames = []
        for entry in elem["key_frames"]:
            img = np.asarray(frame_cache[f"{elem['id']}:{entry['t_ms']}"], dtype=np.int16)
            delta = np.abs(img - base).sum(axis=2)
            mask = delta > 24
            px = int(mask.sum())
            rec: dict = {"t_ms": int(entry["t_ms"]), "changed_px": px}
            if px > 0:
                ys, xs = np.where(mask)
                x0, x1 = int(xs.min()), int(xs.max())
                y0, y1 = int(ys.min()), int(ys.max())
                rec["bbox"] = [x0, y0, x1 - x0 + 1, y1 - y0 + 1]
                rec["centroid"] = [round(float(xs.mean()), 1), round(float(ys.mean()), 1)]
                rec["touch_border"] = bool(
                    x0 <= 1 or y0 <= 1 or x1 >= img.shape[1] - 2 or y1 >= img.shape[0] - 2
                )
                rec["mean_rgb"] = [round(float(img[mask][:, c].mean()), 1) for c in range(3)]
            frames.append(rec)
        peak = max(frames, key=lambda f: f["changed_px"])
        clipped = any(f.get("touch_border", False) for f in frames)
        out["elements"][elem["id"]] = {
            "total_ms": elem["total_ms"],
            "peak_frame": peak,
            "clipped_any_frame": clipped,
            "frames": frames,
        }
    return out


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", default=str(DEFAULT_DIR))
    args = ap.parse_args()
    out_dir = Path(args.dir)
    manifest = json.loads((out_dir / "manifest.json").read_text(encoding="utf-8"))
    frame_cache: dict[str, Image.Image] = {}
    for elem in manifest["elements"]:
        for entry in elem["key_frames"]:
            frame_cache[f"{elem['id']}:{entry['t_ms']}"] = load_rgb(out_dir / entry["file"])
        for entry in elem["anim_frames"]:
            frame_cache[f"{elem['id']}:anim:{entry['t_ms']}"] = load_rgb(out_dir / entry["file"])

    strips = [build_strip(elem, out_dir, frame_cache) for elem in manifest["elements"]]
    contact = build_contact(manifest, out_dir, frame_cache, 280)
    contact_path = out_dir / "contact_sheet.png"
    contact.save(contact_path)
    small = build_contact(manifest, out_dir, frame_cache, 104)
    small_path = out_dir / "sheet_small.png"
    small.save(small_path)
    gif_path = build_gif(manifest, out_dir, frame_cache)
    assert gif_path is not None
    metrics: dict = compute_metrics(manifest, out_dir, frame_cache)
    (out_dir / "metrics.json").write_text(json.dumps(metrics, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"strips: {len(strips)} -> {out_dir}/strip_<elem>.png")
    print(f"contact: {contact_path} size={contact.size}")
    print(f"small:   {small_path} size={small.size}")
    if gif_path:
        print(f"gif:     {gif_path} size={gif_path.stat().st_size // 1024} KB")
    print("\n像素差核查（vs baseline，阈值 24）：")
    print(f"{'element':<14}{'peak_ms':>8}{'changed%':>10}{'bbox':>22}{'aspect':>8}{'clip':>6}")
    for elem_id, rec in metrics["elements"].items():
        peak = rec["peak_frame"]
        total_px = int(manifest.get("stage", 280)) ** 2
        bbox = peak.get("bbox", [0, 0, 0, 0])
        aspect = (bbox[2] / bbox[3]) if bbox[3] else 0.0
        print(
            f"{elem_id:<14}{peak['t_ms']:>8}{100.0 * peak['changed_px'] / total_px:>9.2f}%"
            f"{str(bbox):>22}{aspect:>8.2f}{str(rec['clipped_any_frame']):>6}"
        )


if __name__ == "__main__":
    main()
