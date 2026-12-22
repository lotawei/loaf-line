class_name IdleCardPainter
extends RefCounted

## 商店 / 上阵待机卡绘制：从 run_demo 抽出以守住 max-file-lines。
## 还有一种「幽灵格」：本场阵亡后被创可贴规则送回备战席的格子（数据里是空的），
## 棋盘上仍要看得见是哪只 —— 见 paint_ghost。

## 幽灵格标签（lineup.ghost_pill）：必须写明棋子去哪儿了，不能只留一个空位让人以为丢了棋。
const GHOST_ALPHA := 0.45
const GHOST_META := "bench_return_ghost"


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
	var star_l: Label = panel.get_node_or_null("VBoxContainer/Star") as Label
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var decal: Control = panel.find_child("Decal", true, false)
	var bubble: Label = panel.find_child("Bubble", true, false)
	var flo: Label = panel.find_child("Float", true, false)
	var pedestal: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Pedestal")
	BattleFx.reset_sprite(sprite)
	HabitBadge.attach_to_sprite(sprite, unit_id, catalog, 15.0)
	## 战斗会把精灵压暗(self_modulate=0.55 倒地色)，回商店必须清干净，否则「看不到精灵」
	sprite.self_modulate = Color(1, 1, 1, 1)
	sprite.visible = true
	panel.set_meta(GHOST_META, false)
	## 该格现在是谁：立绘按这只的脚底枢轴（pivot_feet / bbox 底）落位
	panel.set_meta("arena_unit_id", unit_id)
	## 空位不能留落地投影：没有棋子时那团柔影会被读成「格子里的脏点」
	if pedestal != null:
		pedestal.visible = unit_id != ""
	if decal != null:
		BattleFx._apply_decal_node(decal, "")
	if unit_id == "":
		EmptySlotMark.paint_empty(panel)
		## 空格必须把光效收干净：换卡 / 卖棋后不许留下上一只的光
		StarAura.clear(panel)
		_sync_arena_anchor(panel)
		return
	EmptySlotMark.sync(panel, true, false)
	panel.modulate = Color(1, 1, 1, 1)
	sprite.texture = idle_textures.get(unit_id, null)
	## 扁平矢量合成图（≥128 宽）线性 mipmap 平滑缩放；像素兜底图仍是 NEAREST
	UnitArtFlat.sync_filter(sprite)
	## 星级光环挂在这条既有刷新路径上：升星 / 降星 / 换卡都只改参数，不重建卡片
	StarAura.sync(panel, star, unit_id)
	_write_label(panel, name_l, star_l, catalog, unit_id, star, 0.88)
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
	BattleFx.reset_hp_card(panel)
	_sync_arena_anchor(panel)


static func _sync_arena_anchor(panel: PanelContainer) -> void:
	## 换卡 / 升星后按新棋子重锚立绘（只有竞技场棋盘面板吃这套；商店/备战席卡片不参与）。
	if UnitCard.is_arena(panel):
		UnitCard.apply_arena_scale(panel)


static func paint_ghost(
	panel: PanelContainer,
	unit_id: String,
	star: int,
	catalog: UnitCatalog,
	idle_textures: Dictionary
) -> void:
	## 幽灵格：这格在数据里确实是空的（创可贴规则把阵亡棋子送回备战席），
	## 但棋盘上仍然要能看见「哪只从这里回了备战席」——淡立绘 + 回席标签，
	## 绝不画成普通空位（那会让玩家以为棋子丢了，只剩一键上阵能证明它还在）。
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var star_l: Label = panel.get_node_or_null("VBoxContainer/Star") as Label
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	BattleFx.reset_sprite(sprite)
	HabitBadge.attach_to_sprite(sprite, "", catalog, 15.0)
	sprite.visible = true
	sprite.texture = idle_textures.get(unit_id, null)
	UnitArtFlat.sync_filter(sprite)
	sprite.self_modulate = Color(1, 1, 1, GHOST_ALPHA)
	## 幽灵格也是这只的立绘：同样按它的脚底枢轴落位
	panel.set_meta("arena_unit_id", unit_id)
	_sync_arena_anchor(panel)
	## 幽灵格是淡影，不再叠星级光：否则「半透明 + 发光」会被读成正常棋子
	StarAura.clear(panel)
	panel.modulate = Color(1, 1, 1, 1)
	panel.set_meta(GHOST_META, true)
	var pedestal: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Pedestal")
	if pedestal != null:
		pedestal.visible = false
	var decal: Control = panel.find_child("Decal", true, false)
	if decal != null:
		BattleFx._apply_decal_node(decal, "")
	var mark := EmptySlotMark.of(panel)
	if mark != null:
		mark.visible = false
	_write_label(panel, name_l, star_l, catalog, unit_id, star, 0.55)
	hp_l.text = ""
	hp_l.visible = false
	bar.visible = false
	BattleFx.reset_hp_card(panel)
	st.text = I18n.t("lineup.ghost_pill")
	st.add_theme_color_override("font_color", Color(UiArt.COL_CARD, 0.95))
	st.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_ACCENT, 0.86)))
	st.visible = true
	for overlay in ["Bubble", "Float"]:
		var label: Label = panel.find_child(overlay, true, false)
		if label != null:
			label.text = ""
			label.visible = false
	## 垫子压到最淡：幽灵格比空位多一点东西，比真棋子少一点存在感。
	## 竞技场棋盘没有卡片壳（面板透明），不换底毡。
	if not UnitCard.is_arena(panel):
		panel.add_theme_stylebox_override("panel", UiArt.wood_pad_state_style("ghost"))


static func _write_label(
	panel: PanelContainer,
	name_l: Label,
	star_l: Label,
	catalog: UnitCatalog,
	unit_id: String,
	star: int,
	alpha: float
) -> void:
	## 棋盘不显示棋子名：Name 清空并隐藏，星级交给极小的 Star 标签（保留在棋盘上）。
	if UnitCard.is_arena(panel):
		name_l.text = ""
		name_l.visible = false
		if star_l != null:
			star_l.text = "★%d" % clampi(star, 1, 3)
			star_l.visible = true
			StarBadge.sync(star_l, star)
		return
	name_l.text = "%s★%d" % [RunNames.unit(catalog, unit_id), star]
	name_l.add_theme_color_override("font_color", UnitCard.name_color(panel, alpha))
	name_l.visible = true
	if star_l != null:
		star_l.text = ""
		star_l.visible = false
