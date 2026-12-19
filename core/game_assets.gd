class_name GameAssets
extends RefCounted

## 统一资源读取 / 缓存层（core 层，不依赖 sim / view）。
## JSON 走 FileAccess（data/*.json 通过 include_filter 进包，headless 与导出包一致）；
## 贴图 / 场景 / 音频走 ResourceLoader（导出包只剩 .ctex / 打包资源，FileAccess 会误判）。
## 路径允许相对仓库根（data/foo.json）或 res:// 绝对形式，内部统一归一化后再缓存。
## 所有资源按归一化路径缓存；json() 每次返回深拷贝，调用方随便改不会污染缓存。
## 缺失 / 坏 JSON 返回 {} 并只 push_error 一次（按路径去重，不刷屏）；clear_cache() 会重置报错去重。

const SCHEME_RES := "res://"
const SCHEME_USER := "user://"
const EXT_JSON := ["json"]
const EXT_TEXTURE := ["png", "webp", "jpg", "jpeg", "svg"]
const EXT_SCENE := ["tscn", "scn"]
const EXT_AUDIO := ["ogg", "wav", "mp3"]

static var _json_cache: Dictionary = {}
static var _json_reported: Dictionary = {}
static var _texture_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _audio_cache: Dictionary = {}
static var _resource_cache: Dictionary = {}


## 归一化路径：空串保持空串；res:// / user:// / 绝对路径原样；其余按仓库根相对路径补 res://。
static func normalize_path(path: String) -> String:
	var trimmed := path.strip_edges()
	if trimmed == "":
		return ""
	if (
		trimmed.begins_with(SCHEME_RES)
		or trimmed.begins_with(SCHEME_USER)
		or trimmed.begins_with("/")
	):
		return trimmed
	return SCHEME_RES + trimmed


## 资源是否存在：ResourceLoader 优先（导出包安全），再退回 FileAccess（未导入的原始文件）。
static func exists(path: String) -> bool:
	var norm := normalize_path(path)
	if norm == "":
		return false
	return ResourceLoader.exists(norm) or FileAccess.file_exists(norm)


## 读 JSON 字典：缓存解析结果，返回 duplicate(true) 副本；缺失 / 坏 JSON / 根非字典 → {}。
## 同一路径的错误只报一次（直到 clear_cache()），避免循环里刷屏。
static func json(path: String) -> Dictionary:
	var norm := normalize_path(path)
	if norm == "":
		return {}
	if _json_cache.has(norm):
		var cached: Variant = _json_cache[norm]
		if typeof(cached) == TYPE_DICTIONARY:
			return (cached as Dictionary).duplicate(true)
		return {}
	var parsed := _read_json_file(norm)
	_json_cache[norm] = parsed
	return parsed.duplicate(true)


## 贴图：按归一化路径缓存；缺失返回 null。
static func texture(path: String) -> Texture2D:
	var norm := normalize_path(path)
	if norm == "":
		return null
	if _texture_cache.has(norm):
		return _texture_cache[norm] as Texture2D
	if not exists(norm):
		return null
	var tex := load(norm) as Texture2D
	if tex != null:
		_texture_cache[norm] = tex
	return tex


## 场景：返回 PackedScene；缺失或类型不对返回 null。
static func scene(path: String) -> PackedScene:
	var norm := normalize_path(path)
	if norm == "":
		return null
	if _scene_cache.has(norm):
		return _scene_cache[norm] as PackedScene
	if not exists(norm):
		return null
	var packed := load(norm) as PackedScene
	if packed == null:
		push_error("GameAssets: %s 不是 PackedScene" % norm)
		return null
	_scene_cache[norm] = packed
	return packed


## 音频：返回 AudioStream；缺失返回 null。
static func audio(path: String) -> AudioStream:
	var norm := normalize_path(path)
	if norm == "":
		return null
	if _audio_cache.has(norm):
		return _audio_cache[norm] as AudioStream
	if not exists(norm):
		return null
	var stream := load(norm) as AudioStream
	if stream != null:
		_audio_cache[norm] = stream
	return stream


## 批量预热：按后缀分派到 json / texture / scene / audio / 通用 load。
## 返回 {归一化路径: 资源}；缺失项值为 null（不中断其他项）。
## on_progress 可选，签名 (done: int, total: int)，每处理完一项调用一次（含最后一项）。
static func preload_manifest(paths: Array, on_progress: Callable = Callable()) -> Dictionary:
	var out: Dictionary = {}
	var total := paths.size()
	var done := 0
	for raw in paths:
		var norm := normalize_path(str(raw))
		if norm != "":
			out[norm] = _load_by_ext(norm)
		done += 1
		if on_progress.is_valid():
			on_progress.call(done, total)
	return out


## 清空全部缓存（含错误去重记录）。改盘后的测试与热重载用。
static func clear_cache() -> void:
	_json_cache.clear()
	_json_reported.clear()
	_texture_cache.clear()
	_scene_cache.clear()
	_audio_cache.clear()
	_resource_cache.clear()


static func _load_by_ext(norm: String) -> Variant:
	var ext := norm.get_extension().to_lower()
	if EXT_JSON.has(ext):
		return json(norm)
	if EXT_TEXTURE.has(ext):
		return texture(norm)
	if EXT_SCENE.has(ext):
		return scene(norm)
	if EXT_AUDIO.has(ext):
		return audio(norm)
	if _resource_cache.has(norm):
		return _resource_cache[norm]
	if not exists(norm):
		return null
	var res := load(norm)
	if res != null:
		_resource_cache[norm] = res
	return res


static func _read_json_file(norm: String) -> Dictionary:
	var file := FileAccess.open(norm, FileAccess.READ)
	if file == null:
		_report_json_error(norm, "读不到文件")
		return {}
	var text := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(text) != OK:
		_report_json_error(norm, "JSON 语法错误：%s" % parser.get_error_message())
		return {}
	var data: Variant = parser.data
	if typeof(data) != TYPE_DICTIONARY:
		_report_json_error(norm, "根节点不是字典")
		return {}
	return data as Dictionary


static func _report_json_error(norm: String, reason: String) -> void:
	if _json_reported.has(norm):
		return
	_json_reported[norm] = true
	push_error("GameAssets: %s（%s），返回空字典" % [norm, reason])
