class_name ArenaLayout
extends RefCounted

## 竞技场布局数据（data/ui/arena_layout.json）唯一读取点。
## 逻辑画布尺寸、舞台/紧凑舞台矩形、敌对/我方 10 个草墩站位（归一化中心与半轴）、
## 草墩绘制参数与配色、纯草地底图裁切带全部来自 JSON；换关卡只换 JSON，不在代码里写死。

const PATH := "res://data/ui/arena_layout.json"
const SIDES := ["enemy", "player"]
const HOT_PAD := 0.06
const DEFAULT_CANVAS := {"width": 720, "height": 1560}
const DEFAULT_STAGE := {"x": 9, "y": 351, "width": 702, "height": 806}
## 商店紧凑舞台：货架压到 504 高（上沿 1048）后，棋盘用满设计尺度 702×806 且与底图裁切带
## 同长宽比（0.871），不再拉伸；x=9、y=230 落位，底边 1036 距货架上沿 12px。
const DEFAULT_COMPACT := {"x": 9, "y": 230, "width": 702, "height": 806}
const DEFAULT_BAND := [0, 559, 1080, 1240]
const DEFAULT_IMAGE := [1080, 2340]
const DEFAULT_BG := "res://art/ui/arena_bg.png"
const DEFAULT_SKILL_BAND := [0.42, 0.58]
const DEFAULT_ANCHOR_RATIO := 0.55
const DEFAULT_PIECE_SCALE := 1.0
const DEFAULT_INFO_OFFSET_Y := 0.0
const DEFAULT_ROWS := {
	"enemy_back": {"center": [0.5, 0.19], "rx": 0.078, "ry": 0.055},
	"enemy_front": {"center": [0.5, 0.36], "rx": 0.078, "ry": 0.055},
	"player_front": {"center": [0.5, 0.64], "rx": 0.078, "ry": 0.055},
	"player_back": {"center": [0.5, 0.81], "rx": 0.078, "ry": 0.055},
}
const DEFAULT_LABELS := {
	"enemy": {"x": 250, "y": 177, "width": 220, "height": 31},
	"player": {"x": 250, "y": 1288, "width": 220, "height": 31},
}

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if not _cfg.is_empty():
		return _cfg
	var parsed: Variant = null
	if FileAccess.file_exists(PATH):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_cfg = parsed
	else:
		_cfg = {
			"canvas": DEFAULT_CANVAS.duplicate(true),
			"stage": DEFAULT_STAGE.duplicate(true),
			"stage_compact": DEFAULT_COMPACT.duplicate(true),
			"labels": DEFAULT_LABELS.duplicate(true),
			"background":
			{
				"texture": DEFAULT_BG,
				"image": DEFAULT_IMAGE.duplicate(),
				"band": DEFAULT_BAND.duplicate(),
			},
			"pads": {},
			"rows": DEFAULT_ROWS.duplicate(true),
			"pad_art": {},
		}
	return _cfg


static func reload() -> void:
	_cfg = {}


static func _rect_from(entry: Variant, fallback: Dictionary) -> Rect2:
	var d: Dictionary = entry as Dictionary if entry is Dictionary else fallback
	return Rect2(
		float(d.get("x", 0.0)),
		float(d.get("y", 0.0)),
		float(d.get("width", 0.0)),
		float(d.get("height", 0.0))
	)


static func canvas_size() -> Vector2:
	var c: Dictionary = config().get("canvas", DEFAULT_CANVAS)
	return Vector2(float(c.get("width", 720.0)), float(c.get("height", 1560.0)))


static func stage_rect(compact := false) -> Rect2:
	if compact:
		return _rect_from(config().get("stage_compact", DEFAULT_COMPACT), DEFAULT_COMPACT)
	return _rect_from(config().get("stage", DEFAULT_STAGE), DEFAULT_STAGE)


static func label_rect(side: String) -> Rect2:
	var labels: Dictionary = config().get("labels", DEFAULT_LABELS)
	var fallback: Dictionary = DEFAULT_LABELS.get(side, DEFAULT_LABELS["player"])
	return _rect_from(labels.get(side, fallback), fallback)


static func background() -> Dictionary:
	var bg: Dictionary = config().get("background", {})
	if bg.is_empty():
		return {"texture": DEFAULT_BG, "image": DEFAULT_IMAGE, "band": DEFAULT_BAND}
	return bg


static func background_texture_path() -> String:
	return str(background().get("texture", DEFAULT_BG))


static func image_size() -> Array:
	return background().get("image", DEFAULT_IMAGE) as Array


static func band_rect() -> Rect2i:
	var b: Array = background().get("band", DEFAULT_BAND) as Array
	return Rect2i(int(b[0]), int(b[1]), int(b[2]), int(b[3]))


static func skill_band() -> Array:
	return config().get("skill_band", DEFAULT_SKILL_BAND) as Array


static func pad_entry(side: String, slot: int) -> Dictionary:
	var pads: Dictionary = config().get("pads", {})
	var side_pads: Dictionary = pads.get(side, {})
	var entry: Variant = side_pads.get(str(slot), {})
	return entry as Dictionary if entry is Dictionary else {}


static func pad_center_uv(side: String, slot: int) -> Vector2:
	var entry := pad_entry(side, slot)
	if entry.is_empty():
		return Vector2(0.5, 0.5)
	return Vector2(float(entry.get("u", 0.5)), float(entry.get("v", 0.5)))


static func pad_half_uv(side: String, slot: int) -> Vector2:
	var entry := pad_entry(side, slot)
	if entry.is_empty():
		return Vector2(0.1, 0.1)
	return Vector2(float(entry.get("hw", 0.1)), float(entry.get("hh", 0.1)))


static func _row_key(side: String, slot: int) -> String:
	## 前 2 后 3：slot 0/1 前排，2/3/4 后排（与 Board.slot 枚举一致）。
	return "%s_%s" % [side, "front" if slot <= 1 else "back"]


static func row_config(side: String, row: String) -> Dictionary:
	var rows: Dictionary = config().get("rows", DEFAULT_ROWS)
	var entry: Variant = rows.get("%s_%s" % [side, row], {})
	if entry is Dictionary and not (entry as Dictionary).is_empty():
		return entry as Dictionary
	var fallback: Dictionary = DEFAULT_ROWS.get("%s_%s" % [side, row], {})
	return fallback


static func row_config_for_slot(side: String, slot: int) -> Dictionary:
	return row_config(side, "front" if slot <= 1 else "back")


static func piece_scale_for(side: String, slot: int) -> float:
	return float(row_config_for_slot(side, slot).get("piece_scale", DEFAULT_PIECE_SCALE))


static func anchor_ratio_for(side: String, slot: int) -> float:
	return float(row_config_for_slot(side, slot).get("anchor_ratio", DEFAULT_ANCHOR_RATIO))


static func info_offset_y_for(side: String, slot: int) -> float:
	## 每行血条/HP/状态整体下移量（逻辑像素）：敌方后排贴栅栏时用它把信息压回草场可视区。
	return float(row_config_for_slot(side, slot).get("info_offset_y", DEFAULT_INFO_OFFSET_Y))


static func pad_anchor_uv(side: String, slot: int) -> Vector2:
	## 棋子脚底锚点（归一化）：草墩中心下方 anchor_ratio × 半高，约 center + ry*0.55。
	var c := pad_center_uv(side, slot)
	var half := pad_half_uv(side, slot)
	return Vector2(c.x, c.y + half.y * anchor_ratio_for(side, slot))


static func pad_slots(side: String) -> Array[int]:
	var pads: Dictionary = config().get("pads", {})
	var side_pads: Dictionary = pads.get(side, {})
	var slots: Array[int] = []
	for key in side_pads.keys():
		if int(str(key)) >= 0 and int(str(key)) < 5:
			slots.append(int(str(key)))
	slots.sort()
	return slots


static func pad_spec_for(side: String, slot: int, stage_size: Vector2) -> Dictionary:
	## 单个草墩的规格（逻辑像素）：center = 归一化中心 × 舞台尺寸，half = 归一化半轴 × 舞台尺寸。
	## 草墩绘制、热区落位、棋子脚底锚点/缩放全部从这里取，禁止调用方各自按 HOT_PAD 反推。
	if pad_entry(side, slot).is_empty():
		return {}
	var center := pad_center_uv(side, slot) * stage_size
	var half := pad_half_uv(side, slot) * stage_size
	var ratio := anchor_ratio_for(side, slot)
	var anchor := Vector2(center.x, center.y + half.y * ratio)
	return {
		"side": side,
		"slot": slot,
		"row": "front" if slot <= 1 else "back",
		"center": center,
		"half": half,
		"radius": half,
		"anchor": anchor,
		"anchor_y": anchor.y,
		"anchor_ratio": ratio,
		"piece_scale": piece_scale_for(side, slot),
	}


static func pad_specs(side: String, stage_size: Vector2) -> Array:
	## 指定 side 的草墩规格（逻辑像素）；逐槽位委托 pad_spec_for，保证单槽与批量同源。
	var out: Array = []
	for slot in pad_slots(side):
		var spec := pad_spec_for(side, slot, stage_size)
		if not spec.is_empty():
			out.append(spec)
	return out


static func pad_art() -> Dictionary:
	var art: Dictionary = config().get("pad_art", {})
	if art.is_empty():
		return {
			"seed": 20261215,
			"noise_samples": 44,
			"noise_amplitude": 0.14,
			"wall_px": 13,
			"rim_px": 3,
			"shadow_offset": [4, 7],
			"blade_px": 9,
			"blade_count": 14,
			"sides": {},
			"colors": {},
		}
	return art


static func pad_art_for(side: String) -> Dictionary:
	## 敌我共用同一套草墩生成器，只按 side 覆盖 JSON 里的绘制参数（土色更厚更疏草 / 草色更薄更茂）。
	var art: Dictionary = pad_art().duplicate(true)
	var sides: Variant = art.get("sides", {})
	if sides is Dictionary and (sides as Dictionary).get(side, null) is Dictionary:
		var override: Dictionary = (sides as Dictionary)[side]
		for key in override.keys():
			if str(key) == "colors":
				continue
			art[str(key)] = override[key]
	return art
