#!/usr/bin/env python3
"""生成竞技场底图（纯草地 + 圆头木栅栏，扁平矢量风，无像素硬边 / 无棋盘抖动；无草墩）。

草墩改由 view/arena_pads_draw.gd 按 data/ui/arena_layout.json 动态绘制，
底图只保留柔和草皮、圆头栅栏、圆头草叶 / 小花 / 稀疏亮点，尺寸与裁切带与 ArenaLayout.background 保持一致。
形状层用 2× 超采样 + LANCZOS 降采样得到平滑边缘；层次靠大块柔和明度变化 + 高斯柔影，不描边、不打点阵。
"""
from __future__ import annotations

import math
import random
from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 1080, 2340
BAND = (0, 559, 1080, 1240)  # x, y, w, h
OUT = "art/ui/arena_bg.png"

SS = 2  # 形状层超采样倍数

# 草绿 / 木色沿用 24 色暖色体系（与 view/ui_art.gd、ShopSheet 栅栏同色）
OUTER_TOP = (64, 98, 50)
OUTER_BOT = (52, 82, 42)
FIELD_TOP = (110, 158, 78)
FIELD_BOT = (92, 142, 66)
FIELD_LIGHT = (140, 190, 102)
FIELD_DARK = (82, 134, 60)
TUFT_DARK = (70, 116, 52)
TUFT_LIGHT = (150, 198, 112)
FLOWERS = [(247, 216, 112), (255, 246, 230), (244, 170, 180)]
SPARK = (255, 249, 224)
STONE = [(176, 158, 144), (146, 124, 110)]
WOOD = (181, 120, 78)
WOOD_LT = (232, 184, 137)
WOOD_DK = (140, 92, 60)
SHADOW = (36, 24, 17)

# 最终像素坐标（1080×1240 的 band 内）
FIELD = (68, 84, 1012, 1156)  # 亮草场矩形 x0, y0, x1, y1


def _s(v: float) -> int:
    return int(round(v * SS))


def _gradient(w: int, h: int, top: tuple[int, int, int], bot: tuple[int, int, int]) -> Image.Image:
    """垂直平滑渐变（逐行线性插值，无抖动）。"""
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        col = tuple(int(round(top[i] + (bot[i] - top[i]) * t)) for i in range(3))
        for x in range(w):
            px[x, y] = col
    return img


def _add_soft_blobs(
    base: Image.Image,
    rng: random.Random,
    color: tuple[int, int, int],
    count: int,
    radius: tuple[float, float],
    alpha: int,
    region: tuple[float, float, float, float],
) -> Image.Image:
    """大块柔和明度变化：椭圆蒙版 + 高斯模糊，叠成手绘感草皮（不是棋盘 / 点阵）。"""
    w, h = base.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x0, y0, x1, y1 = region
    for _ in range(count):
        cx = rng.uniform(x0, x1)
        cy = rng.uniform(y0, y1)
        rx = rng.uniform(radius[0], radius[1])
        ry = rx * rng.uniform(0.45, 0.8)
        d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(*color, alpha))
    layer = layer.filter(ImageFilter.GaussianBlur(26))
    out = base.convert("RGBA")
    out.alpha_composite(layer)
    return out.convert("RGB")


def _leaf(d: ImageDraw.ImageDraw, cx: float, cy: float, ang: float, length: float, width: float,
          color: tuple[int, int, int], alpha: int = 255) -> None:
    """圆头叶片（椭圆），朝向 ang；用于草叶 / 花瓣（坐标为最终像素，内部 ×SS）。"""
    pts = []
    for i in range(20):
        t = 2 * math.pi * i / 20
        u = math.cos(t) * length
        v = math.sin(t) * width
        pts.append((_s(cx + u * math.cos(ang) - v * math.sin(ang)),
                    _s(cy + u * math.sin(ang) + v * math.cos(ang))))
    d.polygon(pts, fill=(*color, alpha))


def _tuft(d: ImageDraw.ImageDraw, x: float, y: float, rng: random.Random) -> None:
    """一小丛草：2~3 片圆头叶，深浅两档。"""
    n = rng.choice([2, 3, 3])
    for i in range(n):
        ang = -math.pi / 2 + rng.uniform(-0.75, 0.75) + (i - n / 2) * 0.18
        length = rng.uniform(7.0, 12.5)
        width = rng.uniform(2.2, 3.2)
        col = TUFT_DARK if rng.random() < 0.6 else TUFT_LIGHT
        base_x = x + (i - n / 2) * 2.4
        _leaf(d, base_x + math.cos(ang) * length, y + math.sin(ang) * length, ang, length, width, col)


def _flower(d: ImageDraw.ImageDraw, x: float, y: float, rng: random.Random) -> None:
    """扁圆小花：四瓣椭圆 + 亮芯。"""
    col = rng.choice(FLOWERS)
    for ang in (0.0, math.pi / 2, math.pi, math.pi * 1.5):
        _leaf(d, x + math.cos(ang) * 4.2, y + math.sin(ang) * 4.2, ang, 4.2, 3.0, col, 235)
    d.ellipse((_s(x - 2.4), _s(y - 2.4), _s(x + 2.4), _s(y + 2.4)), fill=(255, 246, 230, 255))


def _spark(d: ImageDraw.ImageDraw, x: float, y: float, r: float) -> None:
    """四角柔和亮点（菱形叠圆芯），低对比不抢戏。"""
    d.polygon(
        [(_s(x), _s(y - r)), (_s(x + r * 0.32), _s(y)), (_s(x), _s(y + r)), (_s(x - r * 0.32), _s(y))],
        fill=(*SPARK, 150),
    )
    d.polygon(
        [(_s(x - r), _s(y)), (_s(x), _s(y - r * 0.32)), (_s(x + r), _s(y)), (_s(x), _s(y + r * 0.32))],
        fill=(*SPARK, 150),
    )
    d.ellipse((_s(x - r * 0.36), _s(y - r * 0.36), _s(x + r * 0.36), _s(y + r * 0.36)), fill=(*SPARK, 235))


def _stone(d: ImageDraw.ImageDraw, x: float, y: float, rng: random.Random) -> None:
    rx = rng.uniform(7.0, 12.0)
    ry = rx * rng.uniform(0.55, 0.75)
    d.ellipse((_s(x - rx + 2), _s(y - ry + 4), _s(x + rx + 2), _s(y + ry + 4)), fill=(*SHADOW, 46))
    d.ellipse((_s(x - rx), _s(y - ry), _s(x + rx), _s(y + ry)), fill=(*STONE[1], 255))
    d.ellipse(
        (_s(x - rx * 0.86), _s(y - ry * 0.92), _s(x + rx * 0.82), _s(y + ry * 0.55)),
        fill=(*STONE[0], 255),
    )


def _rounded(d: ImageDraw.ImageDraw, x0: float, y0: float, x1: float, y1: float, r: float,
             color: tuple[int, int, int], alpha: int = 255) -> None:
    d.rounded_rectangle(
        (_s(x0), _s(y0), _s(x1), _s(y1)), radius=_s(r), fill=(*color, alpha)
    )


def _deco_layer(rng: random.Random) -> Image.Image:
    """草叶 / 小花 / 亮点 / 碎石层（2× 超采样后降采样，边缘平滑）。"""
    layer = Image.new("RGBA", (W * SS, BAND[3] * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(104):
        _tuft(d, rng.uniform(16, W - 16), rng.uniform(16, BAND[3] - 16), rng)
    for _ in range(18):
        _flower(d, rng.uniform(26, W - 26), rng.uniform(26, BAND[3] - 26), rng)
    for _ in range(9):
        _spark(d, rng.uniform(30, W - 30), rng.uniform(30, BAND[3] - 30), rng.uniform(7.0, 12.0))
    fx0, fy0, fx1, fy1 = FIELD
    for _ in range(9):
        x = rng.uniform(16, W - 16)
        y = rng.uniform(16, BAND[3] - 16)
        if fx0 - 10 <= x <= fx1 + 10 and fy0 - 10 <= y <= fy1 + 10:
            continue
        _stone(d, x, y, rng)
    return layer.resize((W, BAND[3]), Image.Resampling.LANCZOS)


def _fence_layer() -> Image.Image:
    """圆头木栅栏：主栏 + 立柱（圆角胶囊）+ 四角柱，纯平色块、无描边。"""
    layer = Image.new("RGBA", (W * SS, BAND[3] * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    fx0, fy0, fx1, fy1 = FIELD
    # 内侧细栏（浅木色）
    _rounded(d, fx0 + 18, fy0 + 20, fx1 - 18, fy0 + 30, 5, WOOD_LT)
    _rounded(d, fx0 + 18, fy1 - 30, fx1 - 18, fy1 - 20, 5, WOOD_LT)
    _rounded(d, fx0 + 20, fy0 + 18, fx0 + 30, fy1 - 18, 5, WOOD_LT)
    _rounded(d, fx1 - 30, fy0 + 18, fx1 - 20, fy1 - 18, 5, WOOD_LT)
    # 主栏（四边圆头长条）
    _rounded(d, fx0 - 2, fy0 - 4, fx1 + 2, fy0 + 10, 7, WOOD)
    _rounded(d, fx0 - 2, fy1 - 10, fx1 + 2, fy1 + 4, 7, WOOD)
    _rounded(d, fx0 - 4, fy0 - 2, fx0 + 10, fy1 + 2, 7, WOOD)
    _rounded(d, fx1 - 10, fy0 - 2, fx1 + 4, fy1 + 2, 7, WOOD)
    # 立柱：上 / 下等距，左 / 右等距（胶囊竖条，每三根错 3px 高）
    step = 104
    x = fx0 + 12
    i = 0
    while x <= fx1 - 20:
        top_off = 0 if i % 3 != 1 else 3
        _rounded(d, x, fy0 - 22 - top_off, x + 22, fy0 + 18, 11, WOOD)
        _rounded(d, x, fy1 - 18, x + 22, fy1 + 22, 11, WOOD)
        x += step
        i += 1
    y = fy0 + 42
    while y <= fy1 - 44:
        _rounded(d, fx0 - 18, y, fx0 + 18, y + 36, 12, WOOD)
        _rounded(d, fx1 - 18, y, fx1 + 18, y + 36, 12, WOOD)
        y += 112
    # 四角柱（略大圆角柱）
    for cx, cy in (
        (fx0 - 4, fy0 - 10),
        (fx1 - 22, fy0 - 10),
        (fx0 - 4, fy1 - 36),
        (fx1 - 22, fy1 - 36),
    ):
        _rounded(d, cx, cy, cx + 28, cy + 46, 12, WOOD_DK)
        _rounded(d, cx + 2, cy + 2, cx + 26, cy + 40, 10, WOOD)
    return layer.resize((W, BAND[3]), Image.Resampling.LANCZOS)


def _shadow_of(layer: Image.Image, offset: tuple[float, float], blur: float, alpha: float) -> Image.Image:
    """把 layer 的 alpha 剪影 → 高斯模糊 + 偏移 + 低透明度，作为柔和投影层。"""
    a = layer.split()[3]
    shadow = Image.new("RGBA", layer.size, (*SHADOW, 0))
    shadow.putalpha(a.point(lambda v: int(v * alpha)))
    pad = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    pad.paste(shadow, (int(round(offset[0])), int(round(offset[1]))), shadow)
    return pad.filter(ImageFilter.GaussianBlur(blur))


def build_band() -> Image.Image:
    """1080×1240 竞赛场带：平滑草皮 + 圆头栅栏；草场外透明，直接透出森林背景（不再压一圈深色矩形暗边）。"""
    rng = random.Random(20261215)
    fw, fh = W, BAND[3]
    fx0, fy0, fx1, fy1 = FIELD
    # 1) 场内亮草平滑纵向渐变 + 大块柔和明度变化（高斯模糊椭圆）
    field = _gradient(fw, fh, FIELD_TOP, FIELD_BOT)
    field = _add_soft_blobs(field, rng, FIELD_LIGHT, 20, (70, 170), 95, (fx0, fy0, fx1, fy1))
    field = _add_soft_blobs(field, rng, FIELD_DARK, 14, (60, 150), 80, (fx0, fy0, fx1, fy1))
    # 2) 圆角草场（大圆角、无描边）；草场以外不铺任何底色 → 透明，让森林底图透出来
    field_mask = Image.new("L", (fw, fh), 0)
    ImageDraw.Draw(field_mask).rounded_rectangle((fx0, fy0, fx1, fy1), radius=56, fill=255)
    field_rgba = field.convert("RGBA")
    field_rgba.putalpha(field_mask)
    band = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    band.alpha_composite(field_rgba)
    # 3) 栅栏内沿极淡的环境遮蔽：贴着草场四边压一圈很淡的暗带（高斯模糊，无硬边），保留一点纵深
    vignette = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    ImageDraw.Draw(vignette).rounded_rectangle(
        (fx0, fy0, fx1, fy1), radius=56, outline=(*SHADOW, 46), width=26
    )
    vignette = vignette.filter(ImageFilter.GaussianBlur(20))
    vmask = ImageChops.multiply(vignette.split()[3], field_mask)
    vignette.putalpha(vmask)
    band.alpha_composite(vignette)
    # 4) 草叶 / 小花 / 亮点 / 碎石（只留在草场里，不飘到透明区和森林上）
    deco = _deco_layer(rng)
    deco_mask = ImageChops.multiply(deco.split()[3], field_mask)
    deco.putalpha(deco_mask)
    band.alpha_composite(deco)
    # 5) 栅栏 + 很轻的贴地柔影（不是重矩形投影，只让栅栏离地一点点）
    fence = _fence_layer()
    band.alpha_composite(_shadow_of(fence, (0, 3), 4.0, 0.16))
    band.alpha_composite(fence)
    return band


def main() -> None:
    band = build_band()
    # band 外透明（只作为裁切前备份，不参与显示；裁切带内草场以外同样透明）
    full = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    bx, by, bw, bh = BAND
    full.alpha_composite(band, (bx, by))
    full.save(OUT, optimize=True)
    print("wrote", OUT, full.size, "band", BAND)


if __name__ == "__main__":
    main()
