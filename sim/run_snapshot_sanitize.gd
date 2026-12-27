class_name RunSnapshotSanitize
extends RefCounted

## RunSnapshot 的快照清洗纯函数块（原样从 sim/run_snapshot.gd 迁出）：
## 棋子/场上/货架/相邻对/字符串数组/布尔数组/字典/布尔字典的规范化与 safe_bool/safe_int。
## 全是 static 纯函数，入参只有 Variant/字典/数组，不碰节点树、不反向引用 RunSnapshot。
## MAX_STAR 与 RunLoop.MAX_STAR 对齐（独立常量避免 class_name 循环引用）。

const MAX_STAR := 3


static func _sanitize_piece(p: Dictionary) -> Dictionary:
	return {
		"unit_id": str(p.get("unit_id", "")),
		"star": clampi(_safe_int(p.get("star", 1), 1), 1, MAX_STAR),
		"uid": _safe_int(p.get("uid", 0), 0),
		"item_id": str(p.get("item_id", "")),
		"bandage": _safe_bool(p.get("bandage", false)),
		"mood_fed": _safe_bool(p.get("mood_fed", false)),
		"mood_yawned": _safe_bool(p.get("mood_yawned", false)),
	}


static func _sanitize_pieces(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = entry
		var unit_id := str(p.get("unit_id", ""))
		var item_id := str(p.get("item_id", ""))
		if unit_id == "" and item_id == "":
			continue
		if unit_id == "":
			## 纯饰品（备战席散件）：占一格，不带星级/心情。
			(
				out
				. append(
					{
						"unit_id": "",
						"star": 0,
						"uid": _safe_int(p.get("uid", 0), 0),
						"item_id": item_id,
						"bandage": false,
						"mood_fed": false,
						"mood_yawned": false,
					}
				)
			)
			continue
		out.append(_sanitize_piece(p))
	return out


static func _sanitize_field(raw: Variant) -> Array:
	var out: Array = []
	for _i in Board.SLOT_COUNT:
		out.append(null)
	if typeof(raw) != TYPE_ARRAY:
		return out
	var src: Array = raw
	for i in mini(src.size(), Board.SLOT_COUNT):
		var entry: Variant = src[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = entry
		if str(p.get("unit_id", "")) == "":
			continue
		out[i] = _sanitize_piece(p)
	return out


static func _sanitize_offers(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		var unit_id := str(d.get("unit_id", ""))
		var item_id := str(d.get("item_id", ""))
		var star := clampi(_safe_int(d.get("star", 1), 1), 1, MAX_STAR)
		if unit_id == "":
			star = 0
		(
			out
			. append(
				{
					"unit_id": unit_id,
					"item_id": item_id,
					"name": str(d.get("name", "")),
					"star": star,
					"price": maxi(_safe_int(d.get("price", 1), 1), 1),
					"sold": _safe_bool(d.get("sold", false)) or (unit_id == "" and item_id == ""),
					"frozen": _safe_bool(d.get("frozen", false)),
				}
			)
		)
	return out


static func _sanitize_pairs(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry
		out.append({"a": _safe_int(d.get("a", 0), 0), "b": _safe_int(d.get("b", 0), 0)})
	return out


static func _sanitize_string_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		out.append(str(entry))
	return out


static func _sanitize_bool_array(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for entry in raw:
		out.append(_safe_bool(entry))
	return out


static func _sanitize_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	return (raw as Dictionary).duplicate(true)


static func _sanitize_bool_dict(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var src: Dictionary = raw
	for key in src.keys():
		out[str(key)] = _safe_bool(src[key])
	return out


static func _safe_bool(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return false


static func _safe_int(value: Variant, fallback: int) -> int:
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			var s := str(value)
			if s.is_valid_int():
				return int(s)
		_:
			pass
	return fallback
