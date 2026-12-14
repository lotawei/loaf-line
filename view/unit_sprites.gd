class_name UnitSprites
extends RefCounted

## 正式 64×64 战斗精灵挂载。读 art/units/<id>/，不把概念渲染稿当精灵。

const ROOT := "res://art/units"
const FRAME := 64
const LEAN_IDS := [
	"snore_cotton",
	"possum_flop",
	"hamster_cheek",
	"corgi_wiggle",
	"otter_towel",
	"sparrow_chorus",
]
const LEAN_NAMES := {
	"snore_cotton": "呼噜棉棉",
	"possum_flop": "负鼠翻车",
	"hamster_cheek": "仓鼠腮帮",
	"corgi_wiggle": "柯基摇摇",
	"otter_towel": "水獭毛巾",
	"sparrow_chorus": "麻雀合唱",
}
const STATE_FILES := ["idle", "attack", "skill", "hit", "faint"]


static func has_formal_sprite(unit_id: String) -> bool:
	## 纹理在导出包里只剩 .ctex（源 .png 不作为文件存在），必须问 ResourceLoader；
	## 用 FileAccess.file_exists 查 .png 只在编辑器里成立，导出后立绘会全灭。
	return ResourceLoader.exists(idle_frame_path(unit_id))


static func idle_frame_path(unit_id: String) -> String:
	return "%s/%s/idle/00.png" % [ROOT, unit_id]


static func animation_path(unit_id: String) -> String:
	return "%s/%s/animation.json" % [ROOT, unit_id]


static func sheet_path(unit_id: String, state: String) -> String:
	return "%s/%s/%s.png" % [ROOT, unit_id, state]


static func all_lean_formal() -> bool:
	for unit_id in LEAN_IDS:
		if not has_formal_sprite(unit_id):
			return false
		if not FileAccess.file_exists(animation_path(unit_id)):
			return false
		for st in STATE_FILES:
			if not ResourceLoader.exists(sheet_path(unit_id, st)):
				return false
	return true


static func load_idle_texture(unit_id: String) -> Texture2D:
	if not has_formal_sprite(unit_id):
		return null
	return load(idle_frame_path(unit_id)) as Texture2D


static func load_animation_meta(unit_id: String) -> Dictionary:
	var path := animation_path(unit_id)
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


static func load_state_frames(unit_id: String, state: String) -> Array:
	## 返回 AtlasTexture 数组；缺表或 meta 时为空。
	var meta := load_animation_meta(unit_id)
	if meta.is_empty():
		return []
	var states: Dictionary = meta.get("states", {})
	if not states.has(state):
		return []
	var def: Dictionary = states[state]
	var file_name := str(def.get("file", "%s.png" % state))
	var sheet := load("%s/%s/%s" % [ROOT, unit_id, file_name]) as Texture2D
	if sheet == null:
		return []
	var fw := int(def.get("frame_w", FRAME))
	var fh := int(def.get("frame_h", FRAME))
	var count := int(def.get("frame_count", 0))
	if count <= 0:
		count = int(sheet.get_width() / maxi(fw, 1))
	var frames: Array = []
	for i in range(count):
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * fw, 0, fw, fh)
		frames.append(atlas)
	return frames
