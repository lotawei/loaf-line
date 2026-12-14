#!/usr/bin/env python3
"""像素风 UI 9-slice 贴图生成器（可重跑）。

用法：
    python3 scripts/build_pixel_ui.py              # 输出到 art/ui/pixel/
    python3 scripts/build_pixel_ui.py --preview P  # 额外输出一张放大 4x 的总览图

设计语言（详见 designs/pixel-ui-spec.md）：
- 24 色暖垫色板（art/palette.json 的暖垫 16 + 暖纸/焦糖/深棕补色）；
- 无描边：不用闭合 outline/border 环，边界靠「色块明度差 + 硬投影 + 半闭合内高光」；
- 硬投影：右下沉 2~6px 的单色块，无模糊；
- 内高光：只画左上（受光侧）1~2px，不闭合；
- 阶梯圆角：2px 为一阶的切角，不用圆弧；
- 抖动：过渡/禁用用 2×2 棋盘格点阵，不用渐变；
- 所有像素 alpha 只有 0 或 255（硬边）。

生成物同时写出 manifest.json（每张贴图的 9-slice 切边 cap 与投影像素数），
view/ui_art.gd 运行时读 manifest 拼 StyleBoxTexture，两边不会脱节。
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "art" / "ui" / "pixel"

# —— 24 色主色板（与 view/ui_art.gd 的 const 一一对应，改色两边一起改）——
PALETTE = {
    "OUTLINE": "#3B2A28",
    "SHADOW": "#241811",
    "WOOD_DK": "#6A4338",
    "WOOD": "#B5784E",
    "WOOD_LT": "#E8B889",
    "KRAFT": "#C4A06A",
    "PAPER_HI": "#FFF6E6",
    "PAPER": "#F7E8CE",
    "PAPER_MID": "#EAD3AE",
    "PAPER_DEEP": "#D1B184",
    "PAPER_LINE": "#E0C79E",
    "BELLY": "#F6C7B0",
    "PINK_LT": "#F29AA8",
    "PINK": "#C85A6A",
    "ROSE_DK": "#9C3446",
    "YELLOW": "#F5D15A",
    "ACCENT": "#EE8640",
    "ACCENT_DK": "#B4561F",
    "ACCENT_LT": "#F7B065",
    "LEAF": "#7DAF5A",
    "LEAF_DK": "#3F6F3A",
    "TEAL_LT": "#7EC8C4",
    "TEAL_DK": "#3A7A8C",
    "GREY": "#9A8378",
}

STEPS = 2  # 阶梯圆角每阶 2px

MANIFEST: dict = {}


def rgb(name: str, alpha: int = 255):
    h = PALETTE[name].lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def mask(w: int, h: int, r: int):
    """阶梯切角遮罩：True=实体像素。r 为切角半径（偶数），每阶 STEPS px。"""
    m = [[True] * w for _ in range(h)]
    if r <= 0:
        return m
    steps = max(1, r // STEPS)
    cut = steps * STEPS
    for y in range(cut):
        for x in range(cut):
            if (x // STEPS) + (y // STEPS) < steps:
                m[y][x] = False
                m[h - 1 - y][x] = False
                m[y][w - 1 - x] = False
                m[h - 1 - y][w - 1 - x] = False
    return m


def face(w: int, h: int, r: int = 4):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return img, mask(w, h, r)


def raised(w, h, r, fill, hi=None, hi_w=2, edge=None, edge_w=2):
    """亮面块：填充 + 左上内高光（半闭合）+ 右下厚边（不闭合）。"""
    img, m = face(w, h, r)
    px = img.load()
    for y in range(h):
        for x in range(w):
            if not m[y][x]:
                continue
            c = rgb(fill)
            if hi and (x < hi_w or y < hi_w):
                c = rgb(hi)
            if edge and (x >= w - edge_w or y >= h - edge_w):
                c = rgb(edge)
            px[x, y] = c
    return img


def slab(w, h, r, fill, hi=None, hi_w=2, edge=None, edge_w=4, edge_outer=None):
    """亮面块（无描边）：填充 + 左上 1~2px 内高光（半闭合）+ 右下 3~5px 厚度边（不闭合）+ 最外 1px 压深。"""
    img, m = face(w, h, r)
    px = img.load()
    for y in range(h):
        for x in range(w):
            if not m[y][x]:
                continue
            c = rgb(fill)
            if hi and (x < hi_w or y < hi_w):
                c = rgb(hi)
            if edge and (x >= w - edge_w or y >= h - edge_w):
                c = rgb(edge)
                if edge_outer and (x >= w - 1 or y >= h - 1):
                    c = rgb(edge_outer)
            px[x, y] = c
    return img


def with_shadow(f: Image.Image, shadow: int, color="SHADOW", r: int = 4) -> Image.Image:
    """在右下硬投影：把轮廓右下沉 shadow px 填单色块（无模糊）。"""
    if shadow <= 0:
        return f
    w, h = f.size
    out = Image.new("RGBA", (w + shadow, h + shadow), (0, 0, 0, 0))
    m = mask(w, h, r)
    px = out.load()
    sc = rgb(color)
    for y in range(h):
        for x in range(w):
            if m[y][x]:
                px[x + shadow, y + shadow] = sc
    out.alpha_composite(f)
    return out


def boundary_and_interior(f: Image.Image):
    px = f.load()
    w, h = f.size

    def opaque(x, y):
        return 0 <= x < w and 0 <= y < h and px[x, y][3] > 0

    ring = set()
    inner = set()
    for y in range(h):
        for x in range(w):
            if not opaque(x, y):
                continue
            if any(not opaque(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                ring.add(px[x, y])
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            if opaque(x, y):
                inner.add(px[x, y])
    return ring, inner


def assert_no_closed_outline(name: str, f: Image.Image) -> None:
    """硬规则：禁止闭合单色描边环。边界环颜色只有一种且与内部填充不同 → 判为描边，报错。"""
    ring, inner = boundary_and_interior(f)
    assert ring, f"{name}: 空图"
    if len(ring) == 1:
        only = next(iter(ring))
        assert only in inner, (
            f"{name}: 边界是单色闭合环 {only[:3]} 且与内部填充不同 —— 违反「禁止描边」硬规则"
        )


def assert_hard_alpha(name: str, img: Image.Image) -> None:
    for alpha in img.getchannel("A").getdata():
        assert alpha in (0, 255), f"{name}: 出现半透明像素 {alpha}，违反像素硬边规则"


def save_lice(name: str, f: Image.Image, cap, shadow: int, r: int = 4) -> None:
    """写出一张贴图并登记 manifest（cap 为面板本体（不含投影）的 9-slice 切边）。"""
    assert_hard_alpha(name, f)
    assert_no_closed_outline(name, f)
    out = with_shadow(f, shadow, r=r) if shadow > 0 else f
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.png"
    out.save(path)
    MANIFEST[name] = {
        "w": out.size[0],
        "h": out.size[1],
        "cap": list(cap),
        "shadow": shadow,
    }


def save_sprite(name: str, img: Image.Image) -> None:
    assert_hard_alpha(name, img)
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / f"{name}.png")
    MANIFEST[name] = {"w": img.size[0], "h": img.size[1], "cap": [0, 0, 0, 0], "shadow": 0, "sprite": True}


# —— 各组件 ——


def build_panels() -> None:
    # 厚木面板（商店整屏 / 标题卡 / 带队人卡 / HUD 小牌）：
    # 纸面填充 + 左上 2px 亮高光 + 右下 5px 木板厚度（不闭合）+ 4px 硬投影
    f = slab(44, 44, 4, "PAPER", "PAPER_HI", 2, "WOOD", 5, "WOOD_DK")
    save_lice("panel_wood", f, (14, 14, 14, 14), 4)

    # 纸质浮层（提示条 / 技能说明 / 小弹层）：亮纸 + 左上半闭合高光 + 右下 3px 纸厚边
    f = slab(36, 36, 4, "PAPER", "PAPER_HI", 2, "PAPER_DEEP", 3, "KRAFT")
    save_lice("panel_paper", f, (10, 10, 10, 10), 4)

    # 模态大卡（结算 / 暂停 / 退出确认）：更亮更厚 + 6px 硬投影
    f = slab(44, 44, 4, "PAPER", "PAPER_HI", 3, "KRAFT", 4, "PAPER_DEEP")
    save_lice("panel_modal", f, (12, 12, 12, 12), 6)

    # 平底条（事件带 / 日志 / 侧标签 / 提示条）：低一档的纸面，无投影
    f = slab(16, 16, 2, "PAPER_MID", "PAPER", 1, "PAPER_DEEP", 2, "KRAFT")
    save_lice("panel_flat", f, (4, 4, 4, 4), 0, r=2)

    # 棋盘格（木垫感来自右下 3px 木色厚度 + 硬投影，不是描边框）：
    # 空槽（暗毡）/ 占用（亮毡）/ 选中（焦糖厚边 + 肚皮毡）/ 幽灵（牛皮边）/ 受击（粉）
    pad_cap = (12, 12, 12, 12)
    save_lice(
        "wood_pad_empty",
        slab(44, 44, 4, "PAPER_MID", "PAPER", 2, "WOOD", 3, "WOOD_DK"),
        pad_cap,
        3,
    )
    save_lice(
        "wood_pad_occupied",
        slab(44, 44, 4, "PAPER", "PAPER_HI", 2, "WOOD", 3, "WOOD_DK"),
        pad_cap,
        3,
    )
    save_lice(
        "wood_pad_selected",
        slab(44, 44, 4, "BELLY", "PAPER_HI", 2, "ACCENT", 3, "ACCENT_DK"),
        pad_cap,
        3,
    )
    save_lice(
        "wood_pad_ghost",
        slab(44, 44, 4, "PAPER_MID", "PAPER", 2, "KRAFT", 2, "WOOD_DK"),
        pad_cap,
        3,
    )
    save_lice(
        "wood_pad_hit",
        slab(44, 44, 4, "PINK_LT", "PAPER_HI", 2, "PINK", 3, "ROSE_DK"),
        pad_cap,
        3,
    )

    # 货架卡：正常（暖纸）/ 悬停（亮纸）/ 按下（暗纸，投影 1px）/ 已售（抖动纸）
    save_lice("card_shop_normal", raised(32, 32, 4, "PAPER", "PAPER_HI", 2, "PAPER_DEEP", 2), (8, 8, 8, 8), 4)
    save_lice("card_shop_hover", raised(32, 32, 4, "PAPER_HI", "PAPER_HI", 2, "KRAFT", 2), (8, 8, 8, 8), 4)
    save_lice("card_shop_pressed", raised(32, 32, 4, "PAPER_MID", None, 0, "PAPER_DEEP", 2), (8, 8, 8, 8), 1)
    save_lice(
        "card_shop_disabled",
        slab(32, 32, 4, "PAPER_MID", "PAPER", 1, "PAPER_DEEP", 2, "KRAFT"),
        (8, 8, 8, 8),
        2,
    )

    # 选中卡（带队人 / 备战席）：肚皮底 + 焦糖 3px 厚度边，无描边
    save_lice("card_selected", raised(32, 32, 4, "BELLY", "PAPER_HI", 2, "ACCENT", 3), (8, 8, 8, 8), 4)


def build_buttons() -> None:
    cap = (8, 8, 8, 8)
    # 主 CTA：焦糖橙实心 + 高光 + 深橙厚底 + 4px 硬投影
    save_lice("btn_primary_normal", raised(32, 32, 4, "ACCENT", "ACCENT_LT", 2, "ACCENT_DK", 3), cap, 4)
    save_lice("btn_primary_hover", raised(32, 32, 4, "ACCENT_LT", "PAPER_HI", 2, "ACCENT", 3), cap, 4)
    save_lice("btn_primary_pressed", raised(32, 32, 4, "ACCENT_DK", None, 0, "ACCENT", 2), cap, 1)
    save_lice(
        "btn_primary_disabled",
        slab(32, 32, 4, "PAPER_MID", "PAPER", 1, "PAPER_DEEP", 2, "KRAFT"),
        cap,
        2,
    )
    # 次按钮：纸面
    save_lice("btn_paper_normal", raised(32, 32, 4, "PAPER", "PAPER_HI", 2, "PAPER_DEEP", 2), cap, 4)
    save_lice("btn_paper_hover", raised(32, 32, 4, "PAPER_HI", "PAPER_HI", 2, "KRAFT", 2), cap, 4)
    save_lice("btn_paper_pressed", raised(32, 32, 4, "PAPER_MID", None, 0, "PAPER_DEEP", 2), cap, 1)
    save_lice(
        "btn_paper_disabled",
        slab(32, 32, 4, "PAPER_MID", "PAPER", 1, "PAPER_DEEP", 2, "KRAFT"),
        cap,
        2,
    )


def build_chips() -> None:
    cap = (4, 4, 4, 4)
    specs = {
        "cream": ("WOOD_LT", "PAPER_HI", "KRAFT"),
        "dark": ("WOOD_DK", "WOOD", "OUTLINE"),
        "accent": ("ACCENT", "ACCENT_LT", "ACCENT_DK"),
        "teal": ("TEAL_DK", "TEAL_LT", "SHADOW"),
        "pink": ("PINK", "PINK_LT", "ROSE_DK"),
        "leaf": ("LEAF", "PAPER_HI", "LEAF_DK"),
        "yellow": ("YELLOW", "PAPER_HI", "ACCENT"),
        "paper": ("PAPER_HI", "PAPER_HI", "PAPER_DEEP"),
        "muted": ("PAPER_MID", "PAPER", "PAPER_DEEP"),
    }
    for key, (fill, hi, edge) in specs.items():
        f = raised(16, 16, 2, fill, hi, 1, edge, 1)
        save_lice(f"chip_{key}", f, cap, 2, r=2)

    # 名牌：垫在棋子脚下的小纸牌
    f = raised(16, 16, 2, "PAPER_HI", "PAPER_HI", 1, "PAPER_DEEP", 1)
    save_lice("nameplate", f, cap, 1, r=2)

    # 血条：底 + 两色填充（上亮下暗的 3px 条）
    bg = Image.new("RGBA", (8, 8), rgb("WOOD_DK"))
    save_lice("bar_bg", bg, (2, 2, 2, 2), 0, r=0)
    f = raised(8, 8, 0, "LEAF", "YELLOW", 1, "LEAF_DK", 1)
    save_lice("bar_fill", f, (2, 2, 2, 2), 0, r=0)
    f = raised(8, 8, 0, "TEAL_LT", "PAPER_HI", 1, "TEAL_DK", 1)
    save_lice("bar_fill_heal", f, (2, 2, 2, 2), 0, r=0)


def build_sprites() -> None:
    # 棋子落地硬投影：2×2 棋盘抖动椭圆（不是柔影，不是描边）
    w, h = 48, 14
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    for y in range(h):
        for x in range(w):
            # 量化椭圆：按 2px 格判断，退化成一阶阶的像素椭圆
            cx, cy = (x + 0.5 - w / 2) / (w / 2 - 1), (y + 0.5 - h / 2) / (h / 2 - 1)
            if (cx * cx + cy * cy) <= 1.0 and ((x // 2 + y // 2) % 2 == 0):
                px[x, y] = rgb("SHADOW")
    save_sprite("pedestal", img)

    # 命中星花：24×24 像素四角星（硬像素，无抗锯齿）
    n = 24
    spark = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sp = spark.load()
    c = (n - 1) / 2.0
    for y in range(n):
        for x in range(n):
            dx, dy = abs(x - c), abs(y - c)
            manhattan = dx + dy
            chebyshev = max(dx, dy)
            if manhattan <= 3.5:
                sp[x, y] = rgb("PAPER_HI")
            elif (dx <= 1.0 and dy <= 10.0) or (dy <= 1.0 and dx <= 10.0):
                sp[x, y] = rgb("YELLOW") if chebyshev <= 6 else rgb("ACCENT")
            elif abs(dx - dy) <= 1.2 and chebyshev <= 5:
                sp[x, y] = rgb("ACCENT")
    save_sprite("hit_spark", spark)

    # 色卡（文档用）
    sw = Image.new("RGBA", (24 * 16, 16), rgb("SHADOW"))
    spx = sw.load()
    for i, hexv in enumerate(PALETTE.values()):
        h2 = hexv.lstrip("#")
        col = (int(h2[0:2], 16), int(h2[2:4], 16), int(h2[4:6], 16), 255)
        for yy in range(16):
            for xx in range(16):
                spx[i * 16 + xx, yy] = col
    sw.save(OUT / "palette_24.png")


def build_preview(path: Path) -> None:
    names = [n for n, m in MANIFEST.items() if not m.get("sprite")]
    cols = 4
    cell_w, cell_h = 240, 180
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), rgb("LEAF_DK"))
    for i, name in enumerate(names):
        im = Image.open(OUT / f"{name}.png").convert("RGBA")
        scale = min(3, max(1, (cell_w - 24) // im.size[0]), max(1, (cell_h - 24) // im.size[1]))
        big = im.resize((im.size[0] * scale, im.size[1] * scale), Image.NEAREST)
        # 9-slice 拉伸示意：直接放大一份原始尺寸，再画一份拉宽到 180 的效果
        gx, gy = (i % cols) * cell_w + 12, (i // cols) * cell_h + 12
        sheet.alpha_composite(big, (gx, gy))
    path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(path)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", default="")
    args = ap.parse_args()
    build_panels()
    build_buttons()
    build_chips()
    build_sprites()
    (OUT / "manifest.json").write_text(json.dumps(MANIFEST, indent=2, sort_keys=True) + "\n")
    print(f"wrote {len(MANIFEST)} textures to {OUT.relative_to(ROOT)}")
    print("outline check: OK (no closed monochrome ring on any 9-slice texture)")
    if args.preview:
        build_preview(Path(args.preview))
        print("preview:", args.preview)
    return 0


if __name__ == "__main__":
    sys.exit(main())
