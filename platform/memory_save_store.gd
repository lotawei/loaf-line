class_name MemorySaveStore
extends SaveStore

## 内存存档：headless 单测与截图脚本注入用，永不触碰磁盘 / 真实 user://。
## 与 SaveStore 同语义（槽名校验、payload 深拷贝隔离、版本信封）。

var _slots: Dictionary = {}


func _init() -> void:
	super("memory://saves")


func save(slot: String, payload: Dictionary) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	_slots[slot] = {
		"version": SCHEMA_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"data": payload.duplicate(true),
	}
	return OK


func load(slot: String) -> Dictionary:
	if not is_valid_slot(slot) or not _slots.has(slot):
		return {}
	var env: Variant = _slots[slot]
	if typeof(env) != TYPE_DICTIONARY:
		return {}
	var data: Variant = (env as Dictionary).get("data", null)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	return (data as Dictionary).duplicate(true)


func clear(slot: String) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	_slots.erase(slot)
	return OK


func has(slot: String) -> bool:
	if not is_valid_slot(slot):
		return false
	return _slots.has(slot)
