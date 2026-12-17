#!/usr/bin/env python3
"""24 只技能元素特效抽帧拼图：grid_24_peak / grid_24_two_frames / family_* / preview gif。

用法：python3 scripts/skill_vfx_grid_sheet.py [--dir=/Users/work/loaf-line-artifacts/skill-vfx-elements]
输入：capture_skill_vfx_grid.gd 生成的 manifest.json + frames/*.png
输出：同目录 grid_24_peak.png、grid_24_two_frames.png、family_<family>.png、skill_vfx_preview.gif
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONT_PATH = ROOT / "fonts" / "NotoSansSC-Regular.otf"
DEFAULT_DIR = Path("/Users/work/loaf-line-artifacts/skill-vfx-elements")

BG = (246, 238, 220)
PANEL = (234, 223, 200)
INK = (59, 42, 40)
SUB = (122, 90, 74)
BORDER = (208, 193, 166)
ACCENT = (232, 138, 60)

FAMILY_COLOR = {
    "water": (60, 140, 190),
    "fire": (214, 96, 44),
    "ice": (70, 178, 206),
    "smoke": (126, 114, 104),
    "mist": (110, 170, 168),
    "poison": (128, 160, 36),
    "stun": (206, 154, 36),
    "mixed": (176, 112, 140),
}
FAMILY_ORDER = ["water", "fire", "ice", "smoke", "mist", "poison", "stun", "mixed"]


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size)


def load_rgb(path: Path) -> Image.Image:
    return Image.open(path).convert("RGB")


def framed(cell: Image.Image, size: int) -> Image.Image:
    out = cell.resize((size, size), Image.LANCZOS) if cell.size != (size, size) else cell
    canvas = Image.new("RGB", (size + 2, size + 2), BORDER)
    canvas.paste(out, (1, 1))
    return canvas


def clip(text: str, fnt: ImageFont.FreeTypeFont, max_w: int) -> str:
    if fnt.getlength(text) <= max_w:
        return text
    out = text
    while out and fnt.getlength(out + "…") > max_w:
        out = out[:-1]
    return out + "…"


def build_peak_grid(manifest: dict, out_dir: Path, frames: dict) -> Path:
    skills = manifest["skills"]
    cols, rows = 6, 4
    cell, gap, margin = 232, 10, 22
    label_h = 46
    head_h = 66
    width = margin * 2 + cols * cell + (cols - 1) * gap
    height = margin + head_h + rows * (cell + label_h + gap) - gap + margin
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    d.text((margin, margin), "24 只技能 · 元素特效峰值帧（180ms · 2★ · 104px 棋子 1:1）", font=font(26), fill=INK)
    d.text(
        (margin, margin + 36),
        "每格：自己的棋子 + 自己的家族配色 + 至少 2 种形态叠层；顺序按 家族分组",
        font=font(14),
        fill=SUB,
    )
    y0 = margin + head_h
    for idx, skill in enumerate(skills):
        r, c = divmod(idx, cols)
        x = margin + c * (cell + gap)
        y = y0 + r * (cell + label_h + gap)
        frame = frames[f"{skill['skill_id']}:180"]
        sheet.paste(framed(frame, cell), (x, y))
        fam = str(skill.get("family", "mixed"))
        d.rectangle([x, y, x + 6, y + cell], fill=FAMILY_COLOR.get(fam, ACCENT))
        title = f"{skill['unit_name']} · {skill['skill_name']}"
        d.text((x + 8, y + cell + 4), clip(title, font(15), cell - 10), font=font(15), fill=INK)
        kinds = "/".join(str(k) for k in skill.get("kinds", []))
        d.text(
            (x + 8, y + cell + 25),
            clip(f"{skill['family_label']} · {kinds}", font(11), cell - 10),
            font=font(11),
            fill=FAMILY_COLOR.get(fam, SUB),
        )
    path = out_dir / "grid_24_peak.png"
    sheet.save(path)
    return path


def build_two_frame_grid(manifest: dict, out_dir: Path, frames: dict) -> Path:
    skills = manifest["skills"]
    cell, gap, margin = 196, 8, 20
    pair_head = 30
    head_h = 68
    cols, rows = 4, 6  # 每行 4 只技能 × 2 帧
    pair_w = 2 * cell + 6
    width = margin * 2 + cols * pair_w + (cols - 1) * (gap * 3)
    row_h = pair_head + cell + 14
    height = margin + head_h + rows * row_h + margin
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    d.text(
        (margin, margin),
        "24 只技能 · 关键两帧（左 180ms 峰值 / 右 450ms 余韵 · 104px 棋子 1:1）",
        font=font(24),
        fill=INK,
    )
    d.text(
        (margin, margin + 34),
        "同一只的「峰值 → 余韵」看形态是否连贯；不同只之间看家族与次形态是否分得开",
        font=font(13),
        fill=SUB,
    )
    y0 = margin + head_h
    for idx, skill in enumerate(skills):
        r, c = divmod(idx, cols)
        x = margin + c * (pair_w + gap * 3)
        y = y0 + r * row_h
        fam = str(skill.get("family", "mixed"))
        d.rectangle([x, y + 4, x + 6, y + pair_head - 4], fill=FAMILY_COLOR.get(fam, ACCENT))
        title = f"{skill['unit_name']} · {skill['skill_name']}"
        d.text((x + 10, y + 2), clip(title, font(15), pair_w - 10), font=font(15), fill=INK)
        tag = f"{skill['family_label']} · {skill['total_ms']}ms"
        d.text((x + pair_w, y + 7), tag, font=font(10), fill=FAMILY_COLOR.get(fam, SUB), anchor="ra")
        for j, t_ms in enumerate((180, 450)):
            frame = frames[f"{skill['skill_id']}:{t_ms}"]
            fx = x + j * (cell + 6)
            sheet.paste(framed(frame, cell), (fx, y + pair_head))
            d.rectangle([fx, y + pair_head, fx + 38, y + pair_head + 16], fill=(40, 32, 28))
            d.text((fx + 19, y + pair_head + 8), f"{t_ms}", font=font(10), fill=(255, 245, 230), anchor="mm")
    path = out_dir / "grid_24_two_frames.png"
    sheet.save(path)
    return path


def build_family_strips(manifest: dict, out_dir: Path, frames: dict, thumb: int = 236) -> list[Path]:
    out_paths: list[Path] = []
    for fam in FAMILY_ORDER:
        skills = [s for s in manifest["skills"] if str(s.get("family", "")) == fam]
        if not skills:
            continue
        label_w, gap, margin, head_h, row_h = 196, 10, 20, 66, 30 + thumb + 10
        width = margin * 2 + label_w + 2 * (thumb + gap) + gap
        height = margin + head_h + len(skills) * row_h + margin
        sheet = Image.new("RGB", (width, height), BG)
        d = ImageDraw.Draw(sheet)
        color = FAMILY_COLOR.get(fam, ACCENT)
        label = skills[0]["family_label"]
        d.rectangle([margin, margin + 6, margin + 8, margin + 44], fill=color)
        d.text((margin + 18, margin), f"{label} · {len(skills)} 只", font=font(24), fill=INK)
        d.text(
            (margin + 18, margin + 34),
            f"左 = 180ms 峰值 · 右 = 450ms 余韵（同家族靠 次形态 + 配色 + 锚点 区分）",
            font=font(12),
            fill=SUB,
        )
        y0 = margin + head_h
        for i, skill in enumerate(skills):
            y = y0 + i * row_h
            d.text((margin, y + 2), skill["unit_name"], font=font(17), fill=INK)
            d.text((margin, y + 24), skill["skill_name"], font=font(14), fill=SUB)
            kinds = "/".join(str(k) for k in skill.get("kinds", []))
            d.text((margin, y + 44), clip(kinds, font(10), label_w - 8), font=font(10), fill=color)
            for j, t_ms in enumerate((180, 450)):
                frame = frames[f"{skill['skill_id']}:{t_ms}"]
                fx = margin + label_w + j * (thumb + gap)
                sheet.paste(framed(frame, thumb), (fx, y + 22))
                d.rectangle([fx, y + 22, fx + 38, y + 38], fill=(40, 32, 28))
                d.text((fx + 19, y + 30), f"{t_ms}", font=font(10), fill=(255, 245, 230), anchor="mm")
        path = out_dir / f"family_{fam}.png"
        sheet.save(path)
        out_paths.append(path)
    return out_paths


def build_preview_gif(manifest: dict, out_dir: Path, frames: dict, size: int = 240) -> Path | None:
    imgs: list[Image.Image] = []
    for skill in manifest["skills"]:
        for t_ms in (180, 450):
            im = frames[f"{skill['skill_id']}:{t_ms}"].resize((size, size), Image.LANCZOS)
            canvas = Image.new("RGB", (size, size + 26), BG)
            canvas.paste(im, (0, 0))
            d = ImageDraw.Draw(canvas)
            d.text(
                (6, size + 4),
                f"{skill['unit_name']} · {skill['skill_name']}  {t_ms}ms",
                font=font(13),
                fill=INK,
            )
            imgs.append(canvas)
    if not imgs:
        return None
    path = out_dir / "skill_vfx_preview.gif"
    imgs[0].save(
        path,
        save_all=True,
        append_images=imgs[1:],
        duration=420,
        loop=0,
        optimize=True,
    )
    return path


def build_metrics(manifest: dict, out_dir: Path, frames: dict) -> dict:
    """每格 180/450ms 相对基线帧的改动像素 / 改动面积 / 过曝白占比（客观量，配 vision 复核）。"""
    out = {"note": "changed_px 相对同格基线；white_frac = 改动像素里近白低饱和的占比", "skills": {}}
    for skill in manifest["skills"]:
        sid = skill["skill_id"]
        base = np.asarray(frames[f"{sid}:base"], dtype=np.int16)
        entry = {"family": skill["family"], "frames": {}}
        for t_ms in (180, 450):
            cur = np.asarray(frames[f"{sid}:{t_ms}"], dtype=np.int16)
            diff = np.abs(cur - base).max(axis=2)
            mask = diff > 6
            changed = int(mask.sum())
            if changed > 0:
                rgb = cur[mask]
                lum = rgb.mean(axis=1)
                sat = (rgb.max(axis=1) - rgb.min(axis=1)) / np.maximum(rgb.max(axis=1), 1)
                white = int(((lum > 235) & (sat < 0.12)).sum())
                mean_rgb = [round(float(v), 1) for v in rgb.mean(axis=0)]
            else:
                white = 0
                mean_rgb = [0.0, 0.0, 0.0]
            ys, xs = np.where(mask)
            box = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())] if changed else [0, 0, 0, 0]
            entry["frames"][str(t_ms)] = {
                "changed_px": changed,
                "changed_pct": round(100.0 * changed / mask.size, 2),
                "white_frac": round(white / max(changed, 1), 3),
                "bbox": box,
                "mean_rgb": mean_rgb,
            }
        out["skills"][sid] = entry
    (out_dir / "metrics.json").write_text(json.dumps(out, ensure_ascii=False, indent=2), encoding="utf-8")
    return out


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dir", default=str(DEFAULT_DIR))
    args = parser.parse_args()
    out_dir = Path(args.dir)
    manifest = json.loads((out_dir / "manifest.json").read_text(encoding="utf-8"))
    frames: dict[str, Image.Image] = {}
    for skill in manifest["skills"]:
        base = skill.get("baseline")
        if base and (out_dir / base).exists():
            frames[f"{skill['skill_id']}:base"] = load_rgb(out_dir / base)
        for entry in skill["frames"]:
            frames[f"{skill['skill_id']}:{entry['t_ms']}"] = load_rgb(out_dir / entry["file"])
    paths = [build_peak_grid(manifest, out_dir, frames), build_two_frame_grid(manifest, out_dir, frames)]
    paths += build_family_strips(manifest, out_dir, frames)
    gif = build_preview_gif(manifest, out_dir, frames)
    if gif is not None:
        paths.append(gif)
    for p in paths:
        print("wrote", p)
    if all(f"{s['skill_id']}:base" in frames for s in manifest["skills"]):
        metrics = build_metrics(manifest, out_dir, frames)
        for sid, m in metrics["skills"].items():
            f180 = m["frames"]["180"]
            f450 = m["frames"]["450"]
            print(
                f"{sid:24s} {m['family']:6s} 180ms px={f180['changed_px']:5d} "
                f"white={f180['white_frac']:.2f} | 450ms px={f450['changed_px']:5d} "
                f"white={f450['white_frac']:.2f}"
            )


if __name__ == "__main__":
    main()
