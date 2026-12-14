class_name BoardBuilder
extends RefCounted

## 棋盘块的唯一构造点（我方 / 敌方、可点 / 只读）。
## 从 run_demo 抽出来是为了把主 UI 脚本压在 gdlint 的 max-file-lines 之下。

## 两区共用的几何常量：宽度 = 3 格 + 2 缝 + 两侧内衬，格子尺寸、行距、留白全部同源，
## 敌我两区因此永远同宽同高、同一水平轴（改一处两边一起动，不会再出现「上下错位」）。
const SLOT_WIDTH := 152.0
const ROW_HEIGHT := 152.0
const COLUMNS := 3
const ROW_SEPARATION := 6
const ZONE_PAD := 4
const ZONE_WIDTH := SLOT_WIDTH * COLUMNS + ROW_SEPARATION * (COLUMNS - 1) + ZONE_PAD * 2


static func shop_gap() -> Control:
	## 商店面板里的 8px 呼吸间隙
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gap.custom_minimum_size = Vector2(0, 8)
	return gap


static func block(
	parent: Control,
	is_player: bool,
	preview_only: bool,
	on_press: Callable,
	on_long_press: Callable = Callable()
) -> Dictionary:
	## 返回 slot → PanelContainer 的字典，节点路径契约由 UnitCard 保证。
	## 底盘由 BoardFrame 统一给（一整块暖白磨砂面）；这里锁死两区同宽同轴的几何，
	## 区框只用更淡一层暖白示意范围，不加任何描边。
	var zone := PanelContainer.new()
	zone.name = "PlayerZone" if is_player else "EnemyZone"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_theme_stylebox_override("panel", _zone_style())
	zone.custom_minimum_size = Vector2(ZONE_WIDTH, 0)
	zone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(zone)
	var wrap := VBoxContainer.new()
	wrap.name = "Rows"
	wrap.add_theme_constant_override("separation", ROW_SEPARATION)
	zone.add_child(wrap)
	var rows: Array = (
		BoardViewLayout.player_row_order() if is_player else BoardViewLayout.enemy_row_order()
	)
	var fill := BoardFrame.slot_fill_alpha(is_player)
	var slots: Dictionary = {}
	var row_width := ZONE_WIDTH - ZONE_PAD * 2
	for row_slots in rows:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", ROW_SEPARATION)
		## 2 格行与 3 格行都撑满同一条宽度，牌在行内居中：两区外缘因此严格对齐
		row.custom_minimum_size = Vector2(row_width, ROW_HEIGHT)
		wrap.add_child(row)
		for slot in row_slots:
			## 敌我都可点：短按走回调（我方布阵 / 敌方与战斗无操作）；长按开只读说明。
			slots[slot] = UnitCard.build(
				row, not preview_only, int(slot), on_press, fill, on_long_press
			)
	return slots


static func _zone_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiArt.COL_CARD, 0.10)
	style.set_corner_radius_all(10)
	style.content_margin_left = ZONE_PAD
	style.content_margin_right = ZONE_PAD
	style.content_margin_top = ZONE_PAD
	style.content_margin_bottom = ZONE_PAD
	return style
