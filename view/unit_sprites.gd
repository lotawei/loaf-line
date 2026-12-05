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


static func has_formal_sprite(unit_id: String) -> bool:
	return FileAccess.file_exists("%s/%s/idle/00.png" % [ROOT, unit_id])


static func idle_frame_path(unit_id: String) -> String:
	return "%s/%s/idle/00.png" % [ROOT, unit_id]


static func animation_path(unit_id: String) -> String:
	return "%s/%s/animation.json" % [ROOT, unit_id]


static func all_lean_formal() -> bool:
	for unit_id in LEAN_IDS:
		if not has_formal_sprite(unit_id):
			return false
		if not FileAccess.file_exists(animation_path(unit_id)):
			return false
	return true


static func load_idle_texture(unit_id: String) -> Texture2D:
	if not has_formal_sprite(unit_id):
		return null
	return load(idle_frame_path(unit_id)) as Texture2D
