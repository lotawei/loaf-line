class_name SaveStore
extends RefCounted

## 本地存档：每槽一个 `user://saves/<slot>.json`，带 schema version，原子写（临时文件 + rename）。
## 缺失 / 损坏 / 版本不认识 / 字段缺省时 load 返回 {}（安全默认，不崩）。
## 平台路径与文件系统只在这里；sim/ 不碰文件，view/ 只经 GameSave / 本类接口读写。
## headless（单测）默认用 MemorySaveStore，避免测试污染真实存档目录；可用 set_shared 注入。

const SCHEMA_VERSION := 1
const DEFAULT_DIR := "user://saves"

static var _shared: SaveStore = null
var _dir_path: String = DEFAULT_DIR


func _init(base_dir: String = DEFAULT_DIR) -> void:
	_dir_path = base_dir if base_dir != "" else DEFAULT_DIR


static func shared() -> SaveStore:
	## 进程级默认存档：真渲染走真实 user:// 文件；headless（GUT / 无头脚本）默认内存实现。
	if _shared == null:
		if DisplayServer.get_name() == "headless":
			_shared = MemorySaveStore.new()
		else:
			_shared = SaveStore.new()
	return _shared


static func set_shared(store: SaveStore) -> void:
	_shared = store


static func reset_shared() -> void:
	_shared = null


static func is_valid_slot(slot: String) -> bool:
	## 槽名只允许标识符，挡住路径穿越与奇怪文件名。
	return slot.is_valid_identifier()


func path_for(slot: String) -> String:
	return _dir_path.path_join("%s.json" % slot)


func tmp_path_for(slot: String) -> String:
	return _dir_path.path_join("%s.json.tmp" % slot)


func save(slot: String, payload: Dictionary) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	if not _ensure_dir():
		return ERR_CANT_CREATE
	var envelope := {
		"version": SCHEMA_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"data": payload,
	}
	var text := JSON.stringify(envelope)
	var tmp_path := tmp_path_for(slot)
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	file.close()
	var final_path := path_for(slot)
	if FileAccess.file_exists(final_path):
		DirAccess.remove_absolute(final_path)
	var err := DirAccess.rename_absolute(tmp_path, final_path)
	if err != OK:
		DirAccess.remove_absolute(tmp_path)
	return err


func load(slot: String) -> Dictionary:
	var result: Dictionary = {}
	if not is_valid_slot(slot):
		return result
	var path := path_for(slot)
	if not FileAccess.file_exists(path):
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return result
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if text.strip_edges() != "" and json.parse(text) == OK:
		var parsed: Variant = json.data
		if typeof(parsed) == TYPE_DICTIONARY:
			var env: Dictionary = parsed
			var data: Variant = env.get("data", null)
			var version := int(env.get("version", 0))
			if typeof(data) == TYPE_DICTIONARY and version > 0 and version <= SCHEMA_VERSION:
				result = _migrate(data as Dictionary, version)
	return result


func clear(slot: String) -> Error:
	if not is_valid_slot(slot):
		return ERR_INVALID_PARAMETER
	var path := path_for(slot)
	if FileAccess.file_exists(path):
		var err := DirAccess.remove_absolute(path)
		if err != OK:
			return err
	var tmp_path := tmp_path_for(slot)
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)
	return OK


func has(slot: String) -> bool:
	if not is_valid_slot(slot):
		return false
	return FileAccess.file_exists(path_for(slot))


func _ensure_dir() -> bool:
	if DirAccess.dir_exists_absolute(_dir_path):
		return true
	return DirAccess.make_dir_recursive_absolute(_dir_path) == OK


func _migrate(data: Dictionary, _version: int) -> Dictionary:
	## 旧版本存档迁移入口：当前只有 v1，原样深拷贝返回。以后加字段/改结构在这里升级。
	return data.duplicate(true)
