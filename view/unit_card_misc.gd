class_name UnitCardMisc
extends RefCounted

## 棋子卡杂项（从 view/unit_card.gd 迁出，原样搬迁）：棋盘 rig 绑定 / 名字色 / 小节标题。
## 全 static、不反向引用 UnitCard；前向依赖 UnitCardArena / UiArt / UiThemeConfig / UnitRig / UnitMotion。


static func bind_rig(sprite: TextureRect, unit_id: String) -> UnitRig:
	## 给棋盘立绘挂分件签名动作 rig；有 rig 时挂起旧 UnitMotion（同一属性只有一个写入者）。
	if sprite == null or not is_instance_valid(sprite):
		return null
	var rig := UnitRig.attach(sprite, unit_id)
	var motion := UnitMotion.of(sprite)
	if motion != null:
		motion.set_suspended(rig != null)
	return rig


static func name_color(panel: Control, alpha := 0.88) -> Color:
	## 名单卡（备战席/商店）用墨色；竞技场棋盘上压在草地上，用描边亮纸色。
	return (
		Color(UiArt.COL_PAPER_HI, alpha)
		if UnitCardArena.is_arena(panel)
		else Color(UiArt.COL_INK, alpha)
	)


static func section_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.86))
	return label
