class_name TitleScreenParts
extends RefCounted

## 首页块构建与静态样式薄委托（实现已按 顶栏/主体块 二分迁出）：
## 顶栏 / 木牌 / 老板娘 / 气泡 + 静态样式 → view/title_screen_bar.gd；
## 主 CTA / 次按钮行 / 三格数据条 → view/title_screen_main.gd（单向复用 bar）。
## 常量真值在 bar 脚本，本文件保留 const 别名（TitleScreenParts.DESIGN_SIZE/CTA_POS/CTA_SIZE 可读）。

const BAR := preload("res://view/title_screen_bar.gd")
const MAIN := preload("res://view/title_screen_main.gd")

const DESIGN_SIZE := BAR.DESIGN_SIZE
const CTA_POS := BAR.CTA_POS
const CTA_SIZE := BAR.CTA_SIZE


static func flat(
	fill: Color,
	radius: int,
	shadow_color: Color = Color(0, 0, 0, 0),
	shadow_size: int = 0,
	shadow_offset: Vector2 = Vector2.ZERO
) -> StyleBoxFlat:
	return BAR.flat(fill, radius, shadow_color, shadow_size, shadow_offset)


static func transparent_button_style(radius: int) -> StyleBoxFlat:
	return BAR.transparent_button_style(radius)


static func place(parent: Control, node: Control, pos: Vector2, node_size: Vector2) -> void:
	BAR.place(parent, node, pos, node_size)


static func build_top_bar(host, content: Control) -> void:
	BAR.build_top_bar(host, content)


static func fit_settings_row(bar: Control, coin_pill: Control, settings: Control) -> void:
	BAR.fit_settings_row(bar, coin_pill, settings)


static func build_title_plaque(content: Control) -> void:
	BAR.build_title_plaque(content)


static func build_boss(host, content: Control) -> void:
	BAR.build_boss(host, content)


static func build_bubble(host, content: Control) -> void:
	BAR.build_bubble(host, content)


static func build_cta(host, content: Control) -> void:
	MAIN.build_cta(host, content)


static func secondary_visual(
	btn: Button, icon_name: String, icon_color: Color, label_text: String
) -> void:
	MAIN.secondary_visual(btn, icon_name, icon_color, label_text)


static func build_secondary(host, content: Control) -> void:
	MAIN.build_secondary(host, content)


static func build_stats(host, content: Control) -> void:
	MAIN.build_stats(host, content)
