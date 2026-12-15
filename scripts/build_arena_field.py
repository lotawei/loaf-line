#!/usr/bin/env python3
"""生成竞技场纯草地 + 木栅栏底图（无草墩）。

草墩改由 view/arena_pads_draw.gd 按 data/ui/arena_layout.json 动态绘制，
底图只保留草地、栅栏、花草、碎石，尺寸/裁切带与 ArenaLayout.background 保持一致。
"""
from __future__ import annotations

import math
import random
from PIL import Image, ImageDraw

W, H = 1080, 2340
BAND = (0, 559, 1080, 1240)  # x, y, w, h
OUT = "art/ui/arena_bg.png"

# 24 色暖垫体系里的草绿/木色，像素硬边平涂 + 棋盘抖动
OUTER = [(59, 90, 46), (70, 106, 52), (82, 122, 60)]
FIELD = [(84, 130, 61), (98, 147, 68), (112, 163, 79)]
TUFT_DARK = (63, 106, 48)
TUFT_LIGHT = (132, 183, 94)
FLOWERS = [(245, 209, 90), (255, 243, 220), (242, 154, 168)]
STONE = [(154, 131, 120), (188, 168, 154), (88, 70, 60)]
WOOD_DK = (106, 67, 56)
WOOD = (181, 120, 78)
WOOD_LT = (232, 184, 137)
WOOD_HI = (247, 217, 176)
SHADOW = (36, 24, 17)
FLAG_RED = (200, 90, 106)
FLAG_BLUE = (58, 122, 140)


def _dither_color(pal, x, y, seed, scale=3.0):
    n = (
        math.sin((x + seed) * 0.31) * 0.34
        + math.sin((y - seed) * 0.27) * 0.28
        + math.sin((x * 0.71 - y * 0.53 + seed) * 0.19) * 0.26
        + math.sin((x * 0.23 + y * 0.41 - seed) * 0.11) * 0.22
    )
    n += (0.5 if (x // 2 + y // 2) % 2 == 0 else -0.5) * 0.16
    idx = int((n + 1.0) * 0.5 * len(pal) * 0.999)
    return pal[max(0, min(len(pal) - 1, idx))]


def _draw_tuft(d, x, y, rng):
    dark = TUFT_DARK if rng.random() < 0.55 else TUFT_LIGHT
    d.point((x, y), fill=dark)
    d.line((x, y, x - 2, y - 3), fill=dark)
    d.line((x, y, x + 2, y - 2), fill=dark)
    if rng.random() < 0.4:
        d.point((x + 1, y - 3), fill=TUFT_LIGHT)


def _draw_stone(d, x, y, rng):
    rx = rng.choice([3, 4, 5])
    ry = max(2, rx - 1)
    d.ellipse((x - rx + 2, y - ry + 2, x + rx + 2, y + ry + 2), fill=SHADOW)
    d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=STONE[2])
    d.ellipse((x - rx + 1, y - ry + 1, x + rx - 1, y + ry - 1), fill=STONE[0])
    d.rectangle((x - rx + 2, y - ry + 1, x - rx + 3, y - 1), fill=STONE[1])
    d.point((x + 1, y + 1), fill=STONE[1])


def _draw_flower(d, x, y, rng):
    col = rng.choice(FLOWERS)
    d.point((x, y), fill=col)
    d.point((x - 1, y), fill=col)
    d.point((x + 1, y), fill=col)
    d.point((x, y - 1), fill=col)
    d.point((x, y + 1), fill=col)
    d.point((x, y), fill=(255, 246, 230))
    d.point((x, y + 2), fill=TUFT_DARK)


def _post(d, x, y, w, h):
    d.rectangle((x + 2, y + 3, x + w + 2, y + h + 3), fill=SHADOW)
    d.rectangle((x, y, x + w, y + h), fill=WOOD)
    d.rectangle((x, y, x + w, y + 2), fill=WOOD_HI)
    d.rectangle((x, y, x + 2, y + h), fill=WOOD_LT)
    d.rectangle((x + w - 2, y, x + w, y + h), fill=WOOD_DK)
    d.rectangle((x, y + h - 2, x + w, y + h), fill=WOOD_DK)
    if h >= 12:
        d.rectangle((x + 3, y + 4, x + 4, y + 7), fill=WOOD_DK)


def _rail_h(d, x0, x1, y, thick=6):
    d.rectangle((x0, y + 2, x1, y + thick + 2), fill=SHADOW)
    d.rectangle((x0, y, x1, y + thick), fill=WOOD)
    d.rectangle((x0, y, x1, y + 2), fill=WOOD_LT)
    d.rectangle((x0, y + thick - 2, x1, y + thick), fill=WOOD_DK)


def _rail_v(d, x, y0, y1, thick=6):
    d.rectangle((x + 2, y0, x + thick + 2, y1), fill=SHADOW)
    d.rectangle((x, y0, x + thick, y1), fill=WOOD)
    d.rectangle((x, y0, x + 2, y1), fill=WOOD_LT)
    d.rectangle((x + thick - 2, y0, x + thick, y1), fill=WOOD_DK)


def build_band() -> Image.Image:
    """540×620 像素画，再 2x 最近邻放大到 1080×1240（硬像素）。"""
    w, h = 540, 620
    rng = random.Random(20261215)
    img = Image.new("RGB", (w, h))
    px = img.load()
    # 1) 草地底色：外圈深、场内亮，分块抖动像手绘像素草皮
    fx0, fy0, fx1, fy1 = 34, 42, 506, 578
    for y in range(h):
        for x in range(w):
            inside = fx0 <= x <= fx1 and fy0 <= y <= fy1
            pal = FIELD if inside else OUTER
            if inside and (x < fx0 + 4 or x > fx1 - 4 or y < fy0 + 4 or y > fy1 - 4):
                pal = [FIELD[1], FIELD[2], FIELD[0]]
            c = _dither_color(pal, x, y, 17 if inside else 71)
            px[x, y] = c
    # 场内边缘暗一档的像素过渡，让栅栏落影更清楚
    for x in range(fx0, fx1 + 1):
        px[x, fy0] = FIELD[0]
        px[x, fy1] = FIELD[0]
    for y in range(fy0, fy1 + 1):
        px[fx0, y] = FIELD[0]
        px[fx1, y] = FIELD[0]
    d = ImageDraw.Draw(img)
    # 2) 草丛 / 花 / 碎石（避开栅栏线）
    for _ in range(780):
        x = rng.randrange(4, w - 4)
        y = rng.randrange(4, h - 4)
        _draw_tuft(d, x, y, rng)
    for _ in range(46):
        x = rng.randrange(8, w - 8)
        y = rng.randrange(8, h - 8)
        _draw_flower(d, x, y, rng)
    for _ in range(26):
        x = rng.randrange(10, w - 10)
        y = rng.randrange(10, h - 10)
        if 26 <= x <= 514 and 36 <= y <= 584:
            continue
        _draw_stone(d, x, y, rng)
    # 3) 木栅栏：双横栏 + 立柱，围着亮草场
    lx0, rxp = 28, 512
    ty0, byp = 36, 584
    # 内侧细栏
    _rail_h(d, lx0 + 8, rxp - 8, ty0 + 12, 4)
    _rail_h(d, lx0 + 8, rxp - 8, byp - 16, 4)
    _rail_v(d, lx0 + 12, ty0 + 8, byp - 8, 4)
    _rail_v(d, rxp - 16, ty0 + 8, byp - 8, 4)
    # 主栏
    _rail_h(d, lx0, rxp, ty0, 6)
    _rail_h(d, lx0, rxp, byp, 6)
    _rail_v(d, lx0, ty0, byp + 6, 6)
    _rail_v(d, rxp - 6, ty0, byp + 6, 6)
    # 立柱：上/下等距，左/右等距，角柱略大 + 小旗
    step = 52
    x = lx0
    i = 0
    while x <= rxp - 8:
        top_off = 0 if i % 3 != 1 else 2
        _post(d, x, ty0 - 5 - top_off, 11, 18 + top_off)
        _post(d, x, byp - 11, 11, 18)
        x += step
        i += 1
    y = ty0 + 16
    while y <= byp - 20:
        _post(d, lx0 - 4, y, 11, 16)
        _post(d, rxp - 8, y, 11, 16)
        y += 56
    # 四角柱与小旗
    for cx, cy in [(lx0 - 6, ty0 - 8), (rxp - 8, ty0 - 8), (lx0 - 6, byp - 12), (rxp - 8, byp - 12)]:
        _post(d, cx, cy, 13, 22)
    d.rectangle((lx0 + 3, ty0 - 12, lx0 + 7, ty0 - 6), fill=FLAG_RED)
    d.rectangle((lx0 + 3, ty0 - 12, lx0 + 7, ty0 - 11), fill=(240, 150, 160))
    d.rectangle((rxp - 6, ty0 - 12, rxp - 2, ty0 - 6), fill=FLAG_BLUE)
    d.rectangle((rxp - 6, ty0 - 12, rxp - 2, ty0 - 11), fill=(126, 200, 196))
    # 栅栏内侧一圈像素硬投影，压出层次
    d.line((fx0 + 4, fy0 + 4, fx1 - 4, fy0 + 4), fill=(53, 84, 42))
    d.line((fx0 + 4, fy0 + 4, fx0 + 4, fy1 - 4), fill=(53, 84, 42))
    # 4) 最近邻放大 2 倍 → 1080×1240
    return img.resize((1080, 1240), Image.Resampling.NEAREST)


def main() -> None:
    band = build_band()
    # 全图用同色系草地垫底（band 外的区域只作为 Athena 裁切前备份，不参与显示）
    full = Image.new("RGB", (W, H), OUTER[0])
    half = Image.new("RGB", (540, H // 2), OUTER[0])
    px = half.load()
    for y in range(H // 2):
        for x in range(540):
            px[x, y] = _dither_color(OUTER, x, y, 5)
    full = half.resize((W, H), Image.Resampling.NEAREST)
    bx, by, bw, bh = BAND
    full.paste(band, (bx, by))
    full.save(OUT, optimize=True)
    print("wrote", OUT, full.size, "band", BAND)


if __name__ == "__main__":
    main()
