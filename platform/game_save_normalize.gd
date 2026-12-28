class_name GameSaveNormalize
extends RefCounted

## 存档字段规范化纯函数：原样从 platform/game_save.gd 迁出（行为零变化）。
## 全 static、入参只有 Variant，不碰存档槽、不碰节点树、不反向引用 GameSave。
## 宿主 GameSave 保留 5 个同名 `_as_*` static 薄委托与既有断言兼容。


static func as_id_list(value: Variant) -> Array:
	## 解锁列表归一化（关卡 / 局外内容通用）：只留非空字符串、去重、保持顺序；缺字段/垃圾值 → []。
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for entry in value as Array:
		var stage_id := str(entry).strip_edges()
		if stage_id != "" and not out.has(stage_id):
			out.append(stage_id)
	return out


static func as_sorted_id_list(value: Variant) -> Array:
	## 已遇见棋子等集合型 id 列表：只留非空字符串、去重、字典序排序（缺字段/垃圾值 → []）。
	var out := as_id_list(value)
	out.sort()
	return out


static func as_bool(value: Variant, fallback: bool) -> bool:
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback


static func as_locale(value: Variant, fallback: String) -> String:
	## 语言偏好只做形状归一化（非空字符串、去首尾空白）；是否有表由 LocalePrefs 判定。
	if typeof(value) != TYPE_STRING:
		return fallback
	var locale_id := str(value).strip_edges()
	return locale_id if locale_id != "" else fallback


static func as_volume(value: Variant, fallback: int) -> int:
	## 音量百分比统一夹到 0~100；缺失/垃圾值回落到 fallback。
	return clampi(as_int(value, fallback), 0, 100)


static func as_int(value: Variant, fallback: int) -> int:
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
