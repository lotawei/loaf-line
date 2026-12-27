class_name UnitCardArenaLayout
extends RefCounted

## 竞技场棋盘卡缩放/几何块（从 view/unit_card_arena.gd 迁出，原样搬迁、行为逐字不变）：
## arena_scale / arena_foot_local / arena_sprite_rect / arena_star_rect / apply_arena_scale /
## _scale_arena_font_token / _scale_arena_font；全 static、入参只有 panel/Control 与 k/label，
## 不反向引用 UnitCardArena（避免 class_name 循环）。常量真值在本文件，UnitCardArena 留 const 别名。

const ARENA_META := "arena_piece"
const ARENA_SPRITE := 104.0
## 星级★ 标签尺寸（逻辑像素，随 k 缩放）与「贴立绘右上角」的内缩。
## ★ 与立绘同一坐标系：锚在 arena_sprite_rect 本体上（立绘框右上角内侧、与立绘叠住一点），
## 不再按「草格左上角外」的血条行偏移落位；草墩锚点 / 棋盘缩放 / 安全区整体平移时随立绘一起走。
const STAR_SIZE := Vector2(40.0, 21.0)
const STAR_INSET := Vector2(4.0, 10.0)


static func arena_scale(panel: Control) -> float:
	## 棋子视觉缩放 = 舞台等比缩放 × 该行 piece_scale。
	## 舞台尺寸来自 ArenaBoard.place_hotspot 写入的 stage_size meta（与草墩/热区同一份 rect），
	## 不再从面板尺寸反推（面板尺寸只因布局原因变过就会和草墩脱节），也不做 clamp。
	if panel.size.x <= 1.0:
		return 1.0
	var stage_size: Vector2 = panel.get_meta("stage_size", ArenaLayout.stage_rect(false).size)
	var stage_k := 1.0
	if stage_size.x > 1.0:
		stage_k = ArenaBoard.stage_scale(stage_size)
	return stage_k * float(panel.get_meta("piece_scale", 1.0))


static func arena_foot_local(panel: Control) -> Vector2:
	## 棋子脚底锚点（面板局部坐标）：由 ArenaBoard 从 ArenaLayout.pad_spec_for 的 anchor
	## （center.y + half.y*anchor_ratio）直接换算写入，与草墩同源，不在这里二次推导。
	var foot: Variant = panel.get_meta("foot_local") if panel.has_meta("foot_local") else null
	if foot is Vector2:
		return foot as Vector2
	return Vector2(panel.size.x * 0.5, panel.size.y * float(panel.get_meta("foot_ratio", 0.5)))


static func arena_sprite_rect(panel: Control, k: float) -> Rect2:
	## 立绘框（面板局部坐标）：方形 s×s（s = ARENA_SPRITE × k）。
	## 合成图脚底枢轴（parts.json pivot_feet）x 对草垫中轴；图内实际有像素的最低点（bbox 底）
	## 落在脚底锚点 y 上 —— 不同棋子的透明留白 / 躺姿 / 尾巴偏置不会再让它浮空或偏向一侧。
	var foot := arena_foot_local(panel)
	var s := ARENA_SPRITE * k
	var unit_id := str(panel.get_meta("arena_unit_id", ""))
	var pivot := UnitArtFlat.pivot_feet(unit_id)
	var ink_bottom := UnitArtFlat.ground_bottom(unit_id)
	var left := foot.x - s * pivot.x / UnitArtFlat.UNIT_SPACE
	var top := foot.y - s * ink_bottom / UnitArtFlat.UNIT_SPACE
	return Rect2(left, top, s, s)


static func arena_star_rect(panel: Control, k: float) -> Rect2:
	## 星级★ 的棋盘局部矩形（panel 局部坐标）：由立绘框 arena_sprite_rect 直接派生，
	## 因此与立绘永远同源：换行（piece_scale）/ 紧凑舞台（stage_k）/ 脚底枢轴变化都同步。
	var art := arena_sprite_rect(panel, k)
	var w := STAR_SIZE.x * k
	var h := STAR_SIZE.y * k
	return Rect2(art.end.x - STAR_INSET.x * k - w, art.position.y + STAR_INSET.y * k, w, h)


static func apply_arena_scale(panel: PanelContainer) -> void:
	## 棋盘棋子全部件按「行 piece_scale × 舞台缩放」等比定位：
	## 脚底锚点 = 该行草墩下沿（center.y + ry*0.55）；立绘 / 椭圆圈 / 脚下投影 / 血条 / 星级 /
	## 状态 / 跳字全按同一个 k 缩放，锚点以下的脚底不浮空，缩放后也不压到相邻草墩。
	if panel == null or not bool(panel.get_meta(ARENA_META, false)):
		return
	var k := arena_scale(panel)
	var box := panel.get_node_or_null("VBoxContainer") as Control
	if box == null:
		return
	var foot := arena_foot_local(panel)
	var ax := foot.x
	var ay := foot.y
	var side := str(panel.get_meta("arena_side", "player"))
	var slot := int(panel.get_meta("board_slot", 0))
	## 行信息带下移量：敌方后排贴围栏，整组血条/HP/状态按 JSON 行参数内移，避免压在栅栏上看不清。
	var info_dy := ArenaLayout.info_offset_y_for(side, slot) * k
	var ring := box.get_node_or_null("Ring") as Control
	if ring != null:
		_anchor_rect(
			ring, 0.0, 0.0, 0.0, 0.0, ax - 56.0 * k, ay - 18.0 * k, ax + 56.0 * k, ay + 18.0 * k
		)
	var sprite := box.get_node_or_null("Sprite") as Control
	if sprite != null:
		## 立绘框 = 方形 s×s，按「合成图脚底枢轴（parts.json pivot_feet）」落位：
		## 枢轴 x 对草垫中轴、枢轴 y 对脚底锚点 ay；再按该只图里真正有像素的最低点（bbox 底）
		## 把基线补齐 —— 不同棋子留白/躺姿/尾巴偏置不同，这样每只画出来的脚都踩在同一条锚点上。
		var art := arena_sprite_rect(panel, k)
		_anchor_rect(
			sprite, 0.0, 0.0, 0.0, 0.0, art.position.x, art.position.y, art.end.x, art.end.y
		)
		var pedestal := sprite.get_node_or_null("Pedestal") as Control
		if pedestal != null:
			_anchor_rect(pedestal, 0.0, 1.0, 1.0, 1.0, 8.0 * k, -19.0 * k, -8.0 * k, -1.0 * k)
		var spark := sprite.get_node_or_null("Spark") as Control
		if spark != null:
			_anchor_rect(spark, 0.0, 0.0, 1.0, 1.0, -14.0 * k, -14.0 * k, 14.0 * k, 14.0 * k)
		var bubble := sprite.get_node_or_null("Bubble") as Control
		if bubble != null:
			_anchor_rect(bubble, 0.0, 0.0, 1.0, 0.0, 0.0, -8.0 * k, 0.0, 12.0 * k)
		var decal := sprite.get_node_or_null("Decal") as Control
		if decal != null:
			decal.custom_minimum_size = Vector2(28.0, 28.0) * k
			_anchor_rect(decal, 0.0, 1.0, 1.0, 1.0, 0.0, -28.0 * k, 0.0, 0.0)
		var flo := sprite.get_node_or_null("Float") as Label
		if flo != null:
			_scale_arena_font(flo, int(flo.get_meta("base_font_size", 24)), k)
	var bar := box.get_node_or_null("Bar") as Control
	if bar != null:
		_anchor_rect(
			bar,
			0.0,
			0.0,
			0.0,
			0.0,
			ax - 36.0 * k,
			ay - 117.0 * k + info_dy,
			ax + 36.0 * k,
			ay - 112.0 * k + info_dy
		)
		var bar_fx := box.get_node_or_null(HpBarFx.NODE_NAME) as Control
		if bar_fx != null:
			_anchor_rect(
				bar_fx,
				0.0,
				0.0,
				0.0,
				0.0,
				ax - 36.0 * k,
				ay - 117.0 * k + info_dy,
				ax + 36.0 * k,
				ay - 112.0 * k + info_dy
			)
	var hp_l := box.get_node_or_null("Hp") as Label
	if hp_l != null:
		_anchor_rect(
			hp_l,
			0.0,
			0.0,
			0.0,
			0.0,
			ax - 44.0 * k,
			ay - 138.0 * k + info_dy,
			ax + 44.0 * k,
			ay - 118.0 * k + info_dy
		)
		_scale_arena_font_token(hp_l, "caption", k)
	var name_l := box.get_node_or_null("Name") as Label
	if name_l != null:
		_anchor_rect(
			name_l, 0.0, 0.0, 0.0, 0.0, ax - 60.0 * k, ay + 4.0 * k, ax + 60.0 * k, ay + 25.0 * k
		)
		_scale_arena_font_token(name_l, "small", k)
	var star_l := box.get_node_or_null("Star") as Label
	if star_l != null:
		## 与立绘同一坐标系：锚在立绘框右上角（见 arena_star_rect），不再用血条行的外扩偏移。
		var star_r := arena_star_rect(panel, k)
		_anchor_rect(
			star_l,
			0.0,
			0.0,
			0.0,
			0.0,
			star_r.position.x,
			star_r.position.y,
			star_r.end.x,
			star_r.end.y
		)
		_scale_arena_font_token(star_l, "small", k)
	var pill := box.get_node_or_null("Status") as Label
	if pill != null:
		_anchor_rect(
			pill,
			0.0,
			0.0,
			0.0,
			0.0,
			ax - 66.0 * k,
			ay - 162.0 * k + info_dy,
			ax + 66.0 * k,
			ay - 142.0 * k + info_dy
		)
		_scale_arena_font_token(pill, "caption", k)


static func _scale_arena_font_token(label: Label, token: String, k: float) -> void:
	_scale_arena_font(label, UiThemeConfig.font_size(token), k)


static func _scale_arena_font(label: Label, base_px: int, k: float) -> void:
	## 字号随舞台等比缩小，但不低于 9px（再小就糊成一团）；设计尺度下保持原字号。
	var scaled := int(round(float(base_px) * minf(k, 1.0)))
	label.add_theme_font_size_override("font_size", maxi(scaled, 9))


static func _anchor_rect(
	c: Control,
	al: float,
	at: float,
	ar: float,
	ab: float,
	ol: float,
	ot: float,
	orr: float,
	ob: float
) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob
