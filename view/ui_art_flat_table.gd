class_name UiArtFlatTable
extends RefCounted

## 扁平矢量 UI 皮肤的数据表 + 纯解析（从 UiArt 原样迁出）：
## 只读常量表返回字典，不碰样式对象 / 节点 / 缓存 / 静态状态，不反向引用 UiArt。
## UiArt 保留五张表的同名 const 别名与 `_flat_spec` 薄委托。

## —— 扁平样式表：名称 → 底色 / 透明度 / 圆角 token / 投影档（card 主投影、chip 小投影、"" 无） ——
const FLAT_FILLS := {
	"panel_wood": Color("FFF6E6"),
	"panel_modal": Color("FFF6E6"),
	"panel_paper": Color("FFF6E6"),
	"panel_flat": Color("F7E8CE"),
	"panel_frost": Color("241811"),
	"card_shop_normal": Color("FFF6E6"),
	"card_shop_pressed": Color("F7E8CE"),
	"card_shop_disabled": Color("EAD3AE"),
	"card_shop_t2_normal": Color("F6C7B0"),
	"card_shop_t3_normal": Color("F5D15A"),
	"card_selected": Color("F6C7B0"),
	"wood_pad_empty": Color("EAD3AE"),
	"wood_pad_occupied": Color("FFF6E6"),
	"wood_pad_selected": Color("F6C7B0"),
	"wood_pad_ghost": Color("FFF6E6"),
	"wood_pad_hit": Color("F29AA8"),
	"nameplate": Color("FFF6E6"),
	"bar_bg": Color("6A4338"),
	"bar_fill": Color("7DAF5A"),
	"bar_fill_heal": Color("7EC8C4"),
	"chip_paper": Color("FFF6E6"),
	"chip_cream": Color("E8B889"),
	"chip_accent": Color("EE8640"),
	"chip_teal": Color("3A7A8C"),
	"chip_leaf": Color("7DAF5A"),
	"chip_pink": Color("C85A6A"),
	"chip_yellow": Color("F5D15A"),
	"chip_dark": Color("6A4338"),
	"chip_muted": Color("EAD3AE"),
	"btn_primary_normal": Color("EE8640"),
	"btn_primary_hover": Color("F7B065"),
	"btn_primary_pressed": Color("B4561F"),
	"btn_primary_disabled": Color("3B2A28"),
	"btn_paper_normal": Color("F7E8CE"),
	"btn_paper_hover": Color("FFF6E6"),
	"btn_paper_pressed": Color("EAD3AE"),
	"btn_paper_disabled": Color("EAD3AE"),
}
const FLAT_ALPHA := {
	"panel_wood": 0.97,
	"panel_paper": 0.97,
	"panel_flat": 0.88,
	"panel_frost": 0.92,
	"card_shop_disabled": 0.86,
	"wood_pad_empty": 0.62,
	"wood_pad_occupied": 0.92,
	"wood_pad_selected": 0.96,
	"wood_pad_ghost": 0.34,
	"wood_pad_hit": 0.96,
	"nameplate": 0.94,
	"bar_bg": 0.32,
	"chip_paper": 0.94,
	"btn_primary_disabled": 0.55,
	"btn_paper_disabled": 0.80,
}
const FLAT_RADIUS := {
	"panel_wood": "lg",
	"panel_modal": "xl",
	"panel_paper": "lg",
	"panel_flat": "md",
	"panel_frost": "xl",
	"card_shop_normal": "md",
	"card_shop_pressed": "md",
	"card_shop_disabled": "md",
	"card_shop_t2_normal": "md",
	"card_shop_t3_normal": "md",
	"card_selected": "md",
	"wood_pad_empty": "md",
	"wood_pad_occupied": "md",
	"wood_pad_selected": "md",
	"wood_pad_ghost": "md",
	"wood_pad_hit": "md",
	"nameplate": "sm",
	"bar_bg": "xs",
	"bar_fill": "xs",
	"bar_fill_heal": "xs",
	"chip_paper": "pill",
	"chip_cream": "pill",
	"chip_accent": "pill",
	"chip_teal": "pill",
	"chip_leaf": "pill",
	"chip_pink": "pill",
	"chip_yellow": "pill",
	"chip_dark": "pill",
	"chip_muted": "pill",
	"btn_primary_normal": "lg",
	"btn_primary_hover": "lg",
	"btn_primary_pressed": "lg",
	"btn_primary_disabled": "lg",
	"btn_paper_normal": "lg",
	"btn_paper_hover": "lg",
	"btn_paper_pressed": "lg",
	"btn_paper_disabled": "lg",
}
const FLAT_SHADOW := {
	"panel_flat": "chip",
	"btn_primary_disabled": "",
	"card_shop_disabled": "chip",
	"wood_pad_occupied": "chip",
	"wood_pad_selected": "chip",
	"wood_pad_hit": "chip",
	"nameplate": "chip",
	"chip_paper": "chip",
	"chip_cream": "chip",
	"chip_accent": "chip",
	"chip_teal": "chip",
	"chip_leaf": "chip",
	"chip_pink": "chip",
	"chip_yellow": "chip",
	"chip_dark": "chip",
	"chip_muted": "chip",
}
const FLAT_PADS := {
	"panel_wood": [16, 12, 16, 12],
	"panel_modal": [20, 18, 20, 18],
	"panel_paper": [14, 10, 14, 10],
	"panel_flat": [10, 6, 10, 6],
	"card_shop_normal": [6, 6, 6, 6],
	"card_selected": [6, 6, 6, 6],
	"wood_pad_empty": [4, 4, 4, 4],
	"nameplate": [4, 1, 4, 2],
	"chip_paper": [8, 2, 8, 3],
	"btn_primary_normal": [16, 8, 16, 10],
}


static func flat_spec(name: String) -> Dictionary:
	## 解析样式名：显式表项直接用；"*_hover" 自动提亮一档（卡面悬停）。
	var base := name
	var fill: Color
	if FLAT_FILLS.has(name):
		fill = FLAT_FILLS[name]
	else:
		var hover := name.ends_with("_hover")
		if hover:
			base = name.trim_suffix("_hover") + "_normal"
		if not FLAT_FILLS.has(base):
			push_warning("UiArt: 未知扁平样式 %s，回退 panel_paper" % name)
			base = "panel_paper"
			fill = FLAT_FILLS[base]
		else:
			fill = FLAT_FILLS[base]
			if hover:
				fill = fill.lightened(0.07)
	var alpha := float(FLAT_ALPHA.get(name, FLAT_ALPHA.get(base, 1.0)))
	return {
		"fill": Color(fill, alpha),
		"radius": str(FLAT_RADIUS.get(base, "md")),
		"shadow": str(FLAT_SHADOW.get(base, "card")),
		"pressed": name.ends_with("_pressed"),
	}
