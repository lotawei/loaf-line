class_name IdleCardPainter
extends RefCounted

## 商店 / 上阵待机卡绘制：从 run_demo 抽出以守住 max-file-lines。


static func paint(
	panel: PanelContainer,
	unit_id: String,
	hp: int,
	max_hp: int,
	star: int,
	catalog: UnitCatalog,
	idle_textures: Dictionary
) -> void:
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var decal: Control = panel.find_child("Decal", true, false)
	var bubble: Label = panel.find_child("Bubble", true, false)
	var flo: Label = panel.find_child("Float", true, false)
	var pedestal: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Pedestal")
	BattleFx.reset_sprite(sprite)
	## 战斗会把精灵压暗(self_modulate=0.55 倒地色)，回商店必须清干净，否则「看不到精灵」
	sprite.self_modulate = Color(1, 1, 1, 1)
	sprite.visible = true
	## 空位不能留落地投影：没有棋子时那团柔影会被读成「格子里的脏点」
	if pedestal != null:
		pedestal.visible = unit_id != ""
	if decal != null:
		BattleFx._apply_decal_node(decal, "")
	if unit_id == "":
		EmptySlotMark.paint_empty(panel)
		return
	EmptySlotMark.sync(panel, true, false)
	panel.modulate = Color(1, 1, 1, 1)
	sprite.texture = idle_textures.get(unit_id, null)
	name_l.text = "%s★%d" % [RunNames.unit(catalog, unit_id), star]
	name_l.add_theme_color_override("font_color", Color(UiArt.COL_INK, 0.88))
	name_l.visible = true
	## 未受伤的待机卡不摆血条：只留精灵和暗名字，战斗里再由 BattleFx 打开
	hp_l.text = ""
	hp_l.visible = false
	bar.max_value = maxi(max_hp, 1)
	bar.value = hp
	bar.visible = false
	st.text = ""
	st.visible = false
	bubble.text = ""
	bubble.visible = false
	flo.text = ""
	flo.visible = false
