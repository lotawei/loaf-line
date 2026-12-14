class_name ArenaBoard
extends RefCounted

## 俯视草地竞技场棋盘：底图 = art/ui/arena_bg.png（Blender 渲染的 1080×2340 场地），
## 棋盘只用中间方形裁切带 band；10 个站位做成草垫/土台，坐标来自 data/ui/arena_pads.json
## （渲染脚本按相机投射写入的归一化椭圆中心与半宽/半高），Godot 的热区直接用同一份表定位，
## 因此底图与热区永远同源对齐。
##
## 棋子不再套矩形卡片壳：面板透明、无描边、无「前/后」标签；只保留立绘 + 脚下椭圆投影 +
## 头顶血条（见 UnitCard.build_arena）。节点路径契约不变（VBoxContainer/Sprite|Name|Hp|Bar|Status）。

const BG_PATH := "res://art/ui/arena_bg.png"
const PADS_PATH := "res://data/ui/arena_pads.json"
## 热区相对草垫椭圆的外扩比例（手指容错；中心始终 = 草垫中心）
const HOT_PAD := 0.06
const DEFAULT_BAND := [0, 630, 1080, 1080]
const SIDES := ["enemy", "player"]

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if not _cfg.is_empty():
		return _cfg
	var parsed: Variant = null
	if FileAccess.file_exists(PADS_PATH):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(PADS_PATH))
	if parsed is Dictionary and (parsed as Dictionary).has("pads"):
		_cfg = parsed
	else:
		_cfg = {"image": [1080, 2340], "band": DEFAULT_BAND, "pads": {}}
	return _cfg


static func band() -> Rect2i:
	## 底图里棋盘用的方形裁切带（像素坐标，左上原点）。
	var b: Array = config().get("band", DEFAULT_BAND)
	return Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3]))


static func pad_entry(side: String, slot: int) -> Dictionary:
	var pads: Dictionary = config().get("pads", {})
	var side_pads: Dictionary = pads.get(side, {})
	var entry: Variant = side_pads.get(str(slot), {})
	return entry as Dictionary if entry is Dictionary else {}


static func pad_center_uv(side: String, slot: int) -> Vector2:
	## 草垫中心：归一化（0..1，相对裁切带）
	var entry := pad_entry(side, slot)
	if entry.is_empty():
		return Vector2(0.5, 0.5)
	return Vector2(float(entry.get("u", 0.5)), float(entry.get("v", 0.5)))


static func pad_half_uv(side: String, slot: int) -> Vector2:
	var entry := pad_entry(side, slot)
	if entry.is_empty():
		return Vector2(0.1, 0.1)
	return Vector2(float(entry.get("hw", 0.1)), float(entry.get("hh", 0.1)))


static func hot_rect_uv(side: String, slot: int) -> Rect2:
	## 点击热区：归一化矩形，围绕草垫中心、外扩 HOT_PAD。
	var c := pad_center_uv(side, slot)
	var half := pad_half_uv(side, slot) * (1.0 + HOT_PAD)
	return Rect2(c - half, half * 2.0)


static func arena_texture() -> Texture2D:
	if ResourceLoader.exists(BG_PATH):
		return load(BG_PATH) as Texture2D
	return null


static func build(parent: Control, handlers: Dictionary) -> Dictionary:
	## 建整个竞技场棋盘并挂到 parent（调用方负责把 root 放进自己的排版）。
	## 返回 {root, stage, skill_stage, enemy_wrap, player_wrap, enemy_slots, player_slots}。
	## enemy_wrap 收拢敌方 5 个热区（商店阶段整块收起用）。
	var band_rect := band()
	var aspect := float(band_rect.size.x) / float(maxi(band_rect.size.y, 1))
	var host := AspectRatioContainer.new()
	host.name = "ArenaRatio"
	host.ratio = aspect
	host.stretch_mode = AspectRatioContainer.STRETCH_FIT
	host.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	host.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(host)

	var stage := Control.new()
	stage.name = "ArenaStage"
	stage.clip_contents = false
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(stage)
	_add_background(stage, band_rect)

	var out := {
		"root": host,
		"stage": stage,
		"skill_stage": null,
		"enemy_wrap": null,
		"player_wrap": null,
		"enemy_slots": {},
		"player_slots": {},
	}
	for side in SIDES:
		var wrap := _build_side(stage, str(side), handlers)
		out["%s_wrap" % side] = wrap
		out["%s_slots" % side] = wrap.get_meta("slots")
	out["skill_stage"] = _add_skill_stage(stage)
	return out


static func _add_background(stage: Control, band_rect: Rect2i) -> void:
	var tex := arena_texture()
	if tex != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(band_rect)
		var bg := TextureRect.new()
		bg.name = "ArenaBg"
		bg.texture = atlas
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_SCALE
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(bg)
		return
	## 底图缺失（未导入资源）时的兜底：一块草色渐变，至少不露白底
	var fallback := ColorRect.new()
	fallback.name = "ArenaBgFallback"
	fallback.color = Color("3F5E2E")
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(fallback)


static func _build_side(stage: Control, side: String, handlers: Dictionary) -> Control:
	var wrap := Control.new()
	wrap.name = "EnemyPads" if side == "enemy" else "PlayerPads"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.clip_contents = false
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(wrap)
	var is_player := side == "player"
	var on_press: Callable = handlers.get(
		"player_press" if is_player else "enemy_press", Callable()
	)
	var on_long: Callable = handlers.get(
		"player_long_press" if is_player else "enemy_long_press", Callable()
	)
	var slots: Dictionary = {}
	for slot in Board.SLOT_COUNT:
		var panel := UnitCard.build_arena(wrap, is_player, int(slot), on_press, on_long)
		place_hotspot(panel, side, int(slot))
		slots[int(slot)] = panel
	wrap.set_meta("slots", slots)
	return wrap


static func place_hotspot(panel: Control, side: String, slot: int) -> void:
	## 热区用归一化锚点摆在草垫上：父级（EnemyPads/PlayerPads）铺满舞台，锚点即裁切带内的比例坐标。
	var r := hot_rect_uv(side, slot)
	panel.anchor_left = r.position.x
	panel.anchor_top = r.position.y
	panel.anchor_right = r.end.x
	panel.anchor_bottom = r.end.y
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0


static func _add_skill_stage(stage: Control) -> CenterContainer:
	## 中缝技能/VS 条：压在我方前排与敌方前排之间，不参与热区点击。
	var skill := CenterContainer.new()
	skill.name = "SkillStage"
	skill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill.anchor_left = 0.0
	skill.anchor_right = 1.0
	skill.anchor_top = 0.42
	skill.anchor_bottom = 0.58
	skill.offset_left = 0.0
	skill.offset_right = 0.0
	skill.offset_top = 0.0
	skill.offset_bottom = 0.0
	stage.add_child(skill)
	return skill
