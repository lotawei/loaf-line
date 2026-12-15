class_name ArenaBoard
extends RefCounted

## 竞技场战斗模块（自包含，与森林背景解耦；全部按 720×1560 逻辑画布的逻辑像素定位）。
##
## 底图 = art/ui/arena_bg.png 的纯草地 + 木栅栏裁切带（无草墩）；
## 草墩/土坑 = ArenaPadsDraw 按 data/ui/arena_layout.json 的站位/配色/seed 动态绘制；
## 棋子热区 = 从同一份 JSON 的归一化中心/半轴换算成逻辑像素矩形，因此草墩与棋子永远同源对齐。
##
## 舞台有且只有两个固定逻辑矩形：布阵/战斗/结算用 stage，商店紧凑态用 stage_compact；
## 不再由 VBox/Container/AspectRatioContainer 或内容高度反推棋盘尺寸。

const LAYOUT_PATH := "res://data/ui/arena_layout.json"
const BG_PATH := "res://art/ui/arena_bg.png"
const HOT_PAD := 0.06
const SIDES := ["enemy", "player"]
## 设计舞台尺寸（与 arena_layout.json stage 同步，保留旧常量给单测/棋子缩放参照）
const STAGE_W := 702
const STAGE_H := 806
const FEATHER_SHADER_PATH := "res://view/arena_feather.gdshader"
const FEATHER_X := 0.04
const FEATHER_Y := 0.035

static var _feather_mat: ShaderMaterial = null


static func config() -> Dictionary:
	return ArenaLayout.config()


static func band() -> Rect2i:
	return ArenaLayout.band_rect()


static func pad_entry(side: String, slot: int) -> Dictionary:
	return ArenaLayout.pad_entry(side, slot)


static func pad_center_uv(side: String, slot: int) -> Vector2:
	return ArenaLayout.pad_center_uv(side, slot)


static func pad_half_uv(side: String, slot: int) -> Vector2:
	return ArenaLayout.pad_half_uv(side, slot)


static func hot_rect_uv(side: String, slot: int) -> Rect2:
	## 点击热区：归一化矩形，围绕草墩中心、外扩 HOT_PAD。
	var c := pad_center_uv(side, slot)
	var half := pad_half_uv(side, slot) * (1.0 + HOT_PAD)
	return Rect2(c - half, half * 2.0)


static func hot_rect_px(side: String, slot: int, stage_size: Vector2) -> Rect2:
	## 点击热区（舞台逻辑像素）：归一化矩形 × 固定逻辑舞台尺寸。
	var r := hot_rect_uv(side, slot)
	return Rect2(r.position * stage_size, r.size * stage_size)


static func arena_texture() -> Texture2D:
	var path := ArenaLayout.background_texture_path()
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if ResourceLoader.exists(BG_PATH):
		return load(BG_PATH) as Texture2D
	return null


static func stage_rect(compact := false) -> Rect2:
	return ArenaLayout.stage_rect(compact)


static func stage_scale(stage_size: Vector2) -> float:
	## 舞台相对设计尺度的缩放（棋子部件按它等比缩放，与草墩永远同源）。
	return stage_size.x / float(STAGE_W)


static func build(parent: Control, handlers: Dictionary) -> Dictionary:
	## 建整个自包含战斗模块（挂在固定逻辑画布上，不走容器反推尺寸）。
	## 返回 {root, stage, pads, skill_stage, enemy_wrap, player_wrap, enemy_slots, player_slots,
	## enemy_label, player_label}。
	var module := Control.new()
	module.name = "ArenaModule"
	module.mouse_filter = Control.MOUSE_FILTER_IGNORE
	module.clip_contents = false
	module.add_theme_constant_override("separation", UiThemeConfig.spacing("sm"))
	module.position = Vector2.ZERO
	module.size = ArenaLayout.canvas_size()
	parent.add_child(module)

	var enemy_label := _build_side_label(BoardViewLayout.enemy_side_label(), UiArt.COL_PINK)
	enemy_label.name = "EnemySideLabel"
	_place_label(enemy_label, "enemy")
	module.add_child(enemy_label)
	var player_label := _build_side_label(BoardViewLayout.player_side_label(), UiArt.COL_TEAL)
	player_label.name = "PlayerSideLabel"
	_place_label(player_label, "player")
	module.add_child(player_label)

	var stage := Control.new()
	stage.name = "ArenaStage"
	stage.clip_contents = false
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	module.add_child(stage)
	_add_background(stage)
	var pads := ArenaPadsDraw.new()
	pads.name = "ArenaPadsDraw"
	pads.stage_size = ArenaLayout.stage_rect(false).size
	stage.add_child(pads)

	var out := {
		"root": module,
		"stage": stage,
		"pads": pads,
		"skill_stage": null,
		"enemy_wrap": null,
		"player_wrap": null,
		"enemy_slots": {},
		"player_slots": {},
		"enemy_label": enemy_label,
		"player_label": player_label,
	}
	for side in SIDES:
		var wrap := _build_side(stage, str(side), handlers)
		out["%s_wrap" % side] = wrap
		out["%s_slots" % side] = wrap.get_meta("slots")
	out["skill_stage"] = _add_skill_stage(stage)
	present(module, false)
	return out


static func present(root: Control, compact: bool) -> void:
	## 相位表现：舞台只切换两个固定逻辑矩形（普通 stage / 商店紧凑 stage_compact），
	## 底座、草墩、热区、棋子、技能条同步按同一逻辑尺寸重排，永不由容器尺寸反推。
	if root == null:
		return
	var stage := root.get_node_or_null("ArenaStage") as Control
	if stage == null:
		return
	var rect := ArenaLayout.stage_rect(compact)
	## 幂等早退：同一个 compact 且舞台已落到同一逻辑矩形，重排结果完全一样，不再逐格重算。
	if (
		root.has_meta("compact")
		and bool(root.get_meta("compact")) == compact
		and stage.position == rect.position
		and stage.size == rect.size
	):
		return
	stage.position = rect.position
	stage.size = rect.size
	var bg := stage.get_node_or_null("ArenaBg") as Control
	if bg != null:
		bg.position = Vector2.ZERO
		bg.size = rect.size
	var pads := stage.get_node_or_null("ArenaPadsDraw") as ArenaPadsDraw
	if pads != null:
		pads.stage_size = rect.size
		pads.queue_redraw()
	for side in SIDES:
		var wrap_name := "EnemyPads" if side == "enemy" else "PlayerPads"
		var wrap := stage.get_node_or_null(wrap_name) as Control
		if wrap == null:
			continue
		wrap.position = Vector2.ZERO
		wrap.size = rect.size
		var slots: Dictionary = wrap.get_meta("slots", {})
		for slot in slots.keys():
			place_hotspot(slots[slot], str(side), int(slot), rect.size)
	var skill := stage.get_node_or_null("SkillStage") as Control
	if skill != null:
		var band := ArenaLayout.skill_band()
		skill.position = Vector2(0.0, rect.size.y * float(band[0]))
		skill.size = Vector2(rect.size.x, rect.size.y * (float(band[1]) - float(band[0])))
	root.set_meta("compact", compact)


static func _build_side_label(text: String, accent: Color) -> Label:
	## 敌我站位提示：深磨砂小胶囊 + 浅纸字，压在我方/敌方边缘上也能读清（不抢主次）。
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UiThemeConfig.font_size("caption"))
	label.add_theme_color_override("font_color", Color(UiArt.COL_PAPER_HI, 0.94).lerp(accent, 0.18))
	label.add_theme_stylebox_override("normal", UiArt.chip_style(Color(UiArt.COL_SHADOW, 0.74)))
	label.modulate = Color(1.0, 1.0, 1.0, 0.94)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _place_label(label: Control, side: String) -> void:
	var r := ArenaLayout.label_rect(side)
	label.position = r.position
	label.size = r.size


static func _add_background(stage: Control) -> void:
	var tex := arena_texture()
	if tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(band())
		var bg := TextureRect.new()
		bg.name = "ArenaBg"
		bg.texture = atlas
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.material = feather_material()
		stage.add_child(bg)
		return
	## 底图缺失（未导入资源）时的兜底：一块草色平涂，至少不露白底
	var fallback := ColorRect.new()
	fallback.name = "ArenaBgFallback"
	fallback.color = Color("5E8A42")
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(fallback)


static func feather_material() -> ShaderMaterial:
	## 四侧羽化材质：让草地底图矩形四边渐隐进森林背景，不出现硬切边。
	if _feather_mat != null:
		return _feather_mat
	var shader := load(FEATHER_SHADER_PATH) as Shader
	if shader == null:
		return null
	_feather_mat = ShaderMaterial.new()
	_feather_mat.shader = shader
	_feather_mat.set_shader_parameter("feather", FEATHER_X)
	_feather_mat.set_shader_parameter("feather_y", FEATHER_Y)
	_feather_mat.set_shader_parameter("band_uv", band_uv())
	return _feather_mat


static func band_uv() -> Vector4:
	## 裁切带在整张底图里的归一化区域：AtlasTexture 的 UV 是整图坐标，着色器按它换算回 0..1。
	var img: Array = ArenaLayout.image_size()
	var w := maxf(float(img[0]), 1.0)
	var h := maxf(float(img[1]), 1.0)
	var b := band()
	return Vector4(
		float(b.position.x) / w, float(b.position.y) / h, float(b.size.x) / w, float(b.size.y) / h
	)


static func _build_side(stage: Control, side: String, handlers: Dictionary) -> Control:
	var wrap := Control.new()
	wrap.name = "EnemyPads" if side == "enemy" else "PlayerPads"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.clip_contents = false
	stage.add_child(wrap)
	var is_player := side == "player"
	var on_press: Callable = handlers.get(
		"player_press" if is_player else "enemy_press", Callable()
	)
	var on_long: Callable = handlers.get(
		"player_long_press" if is_player else "enemy_long_press", Callable()
	)
	var base_size := ArenaLayout.stage_rect(false).size
	var slots: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		var panel := UnitCard.build_arena(wrap, is_player, int(slot), on_press, on_long)
		place_hotspot(panel, side, int(slot), base_size)
		slots[int(slot)] = panel
	wrap.set_meta("slots", slots)
	return wrap


static func place_hotspot(
	panel: Control, side: String, slot: int, stage_size: Vector2 = Vector2(STAGE_W, STAGE_H)
) -> void:
	## 热区按固定逻辑舞台尺寸算出逻辑像素矩形，直接落位（不走 anchors/容器比例）。
	## 舞台尺寸、草墩中心/半轴、脚底锚点（center.y + half.y*anchor_ratio）、行 piece_scale
	## 全部写进 panel meta，棋子缩放与落位只读这一份（与草墩/热区同一个 stage_size 源）。
	var rect := hot_rect_px(side, slot, stage_size)
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	panel.position = rect.position
	panel.size = rect.size
	if UnitCard.is_arena(panel):
		var spec := ArenaLayout.pad_spec_for(side, slot, stage_size)
		## 行参数：立绘/血条/选中圈按 piece_scale 缩放，脚底锚在该行草墩下沿（center.y+ry*0.55）
		var anchor: Vector2 = spec.get(
			"anchor", rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.5)
		)
		var foot_local := anchor - rect.position
		panel.set_meta("stage_size", stage_size)
		panel.set_meta("pad_anchor", anchor)
		panel.set_meta("piece_scale", float(spec.get("piece_scale", 1.0)))
		panel.set_meta(
			"anchor_ratio", float(spec.get("anchor_ratio", ArenaLayout.DEFAULT_ANCHOR_RATIO))
		)
		panel.set_meta("foot_local", foot_local)
		panel.set_meta("foot_ratio", foot_local.y / maxf(rect.size.y, 0.001))
		UnitCard.apply_arena_scale(panel)


static func _add_skill_stage(stage: Control) -> CenterContainer:
	## 中缝技能/VS 条：压在我方前排与敌方前排之间，不参与热区点击。
	var skill := CenterContainer.new()
	skill.name = "SkillStage"
	skill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(skill)
	return skill
