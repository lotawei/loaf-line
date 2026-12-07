class_name BoardBuilder
extends RefCounted

## 棋盘块的唯一构造点（我方 / 敌方、可点 / 只读）。
## 从 run_demo 抽出来是为了把主 UI 脚本压在 gdlint 的 max-file-lines 之下。


static func shop_gap() -> Control:
	## 商店面板里的 8px 呼吸间隙
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gap.custom_minimum_size = Vector2(0, 8)
	return gap


static func block(
	parent: Control, is_player: bool, preview_only: bool, on_press: Callable
) -> Dictionary:
	## 返回 slot → PanelContainer 的字典，节点路径契约由 UnitCard 保证。
	## 外框不再自己铺色：底盘由 BoardFrame 统一给（一整块暖白磨砂面），
	## 这里只留结构，免得两层半透明白叠在一起把格子糊掉。
	var zone := PanelContainer.new()
	zone.name = "PlayerZone" if is_player else "EnemyZone"
	zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiArt.COL_CARD, 0.0)
	style.set_corner_radius_all(28)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	zone.add_theme_stylebox_override("panel", style)
	zone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(zone)
	var wrap := VBoxContainer.new()
	wrap.name = "Rows"
	wrap.add_theme_constant_override("separation", 6)
	zone.add_child(wrap)
	var rows: Array = (
		BoardViewLayout.player_row_order() if is_player else BoardViewLayout.enemy_row_order()
	)
	var fill := BoardFrame.slot_fill_alpha(is_player)
	var slots: Dictionary = {}
	for row_slots in rows:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 6)
		wrap.add_child(row)
		for slot in row_slots:
			slots[slot] = UnitCard.build(
				row, is_player and not preview_only, int(slot), on_press, fill
			)
	return slots
