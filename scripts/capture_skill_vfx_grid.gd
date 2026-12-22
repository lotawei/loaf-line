extends SceneTree

## 24 只池内技能的元素特效实机抽帧（真渲染，不能 --headless）：
## 每份 data/vfx/skill_<skill_id>.json 在「圆形草地 + 该只 104px 棋子」背景上播，
## 在峰值 180ms 与余韵 450ms 各冻结拍一张（+ 可选起始帧），产出 manifest.json 给
## scripts/skill_vfx_grid_sheet.py 拼 grid_24_peak / grid_24_two_frames / family_*。
## 用法：godot --path . -s scripts/capture_skill_vfx_grid.gd -- --out=DIR
## 默认输出 /Users/work/loaf-line-artifacts/skill-vfx-elements/。
## 定向技能（湿毛巾/哈欠/合唱）出手点放在棋子左侧 96px（真实战场是「出手者→敌前」）；
## 自身技能起终点都在棋子中心。冻结方式与真实播放同一路径：关 _process，写 _age 后 _tick_recipe(0)。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/skill-vfx-elements"
const TOKEN_DIR := "res://art/units_flat/units"
const CANVAS := Vector2(720, 900)
const CANVAS_CENTER := Vector2(360, 450)
const STAGE := 280
const TOKEN_PX := 104.0
const HIT_POINT := Vector2(360, 450)
const CASTER_POINT := Vector2(264, 450)
const FRAME_TIMES_MS := [180, 450]
const ROSTER_PATH := "res://data/roster/pool_24.json"
const SKILL_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
## 与 docs/design/skill-vfx-matrix.md 一致：技能 → 家族（manifest 只做记录与拼图分组）
const DIRECTED := ["wet_towel", "yawn", "chorus_distract"]
const FAMILY_LABEL := {
	"water": "水 WATER",
	"fire": "火 FIRE",
	"ice": "冰 ICE",
	"smoke": "烟 SMOKE",
	"mist": "雾 MIST",
	"poison": "毒 POISON",
	"stun": "眩晕 STUN",
	"mixed": "混合 MIXED",
}

var _out_dir := OUT_DEFAULT
var _backdrop: StageBackdrop
var _manifest := {}


## 圆形草地 + 脚下软影 + 104px 棋子：144px 的圆形草地垫，能看清特效压脸/贴地/绕头。
class StageBackdrop:
	extends Node2D

	const CANVAS := Vector2(720, 900)
	const CENTER := Vector2(360, 450)
	const TOKEN_PX := 104.0

	var token: Texture2D


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, CANVAS), Color("#EFE4CE"))
		## 圆形草地：外圈深一档、内圈浅绿，带几撮草叶（不用整屏底图，便于看颜色对比）
		var ground := CENTER + Vector2(0.0, 40.0)
		draw_circle(ground, 142.0, Color("#8FB168"))
		draw_circle(ground + Vector2(-4.0, -4.0), 126.0, Color("#A6C47E"))
		draw_circle(ground + Vector2(-12.0, -14.0), 84.0, Color("#B4D08C"))
		for i in 10:
			var ang := TAU * float(i) / 10.0 + 0.3
			var base := ground + Vector2(cos(ang) * 112.0, sin(ang) * 112.0 * 0.9)
			var tip := base + Vector2(cos(ang) * 16.0, -18.0 - 4.0 * float(i % 3))
			draw_line(base, tip, Color("#7FA35A"), 3.0, true)
		## 脚下软阴影，让 104px 棋子落地
		var shadow := PackedVector2Array()
		for i in 24:
			var a := TAU * float(i) / 24.0
			shadow.append(CENTER + Vector2(cos(a) * 38.0, sin(a) * 12.0 + 46.0))
		draw_colored_polygon(shadow, Color(0.12, 0.18, 0.08, 0.22))
		if token != null:
			draw_texture_rect(
				token,
				Rect2(CENTER - Vector2(TOKEN_PX, TOKEN_PX) * 0.5, Vector2(TOKEN_PX, TOKEN_PX)),
				false
			)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute("%s/frames" % _out_dir)
	## 关掉项目的 canvas_items 拉伸：窗口按 720×900 原尺寸渲染，裁 280×280 是 1:1 不糊
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	CaptureWindow.configure(root, Vector2i(CANVAS))
	_backdrop = StageBackdrop.new()
	root.add_child(_backdrop)
	await process_frame
	await process_frame
	_manifest = {
		"stage": STAGE,
		"token_px": TOKEN_PX,
		"frame_times_ms": FRAME_TIMES_MS,
		"families": FAMILY_LABEL,
		"skills": [],
	}
	for raw_id in _roster():
		await _capture_skill(str(raw_id))
	_write_manifest()
	print("capture skill vfx grid done -> ", _out_dir)
	_backdrop.queue_free()
	await process_frame
	quit(0)


func _roster() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("units", [])


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _capture_skill(unit_id: String) -> void:
	var unit := _read_json("%s/%s.json" % ["res://data/units", unit_id])
	var skill_id := str(unit.get("skill_id", ""))
	var skill := _read_json("%s/%s.json" % [SKILL_DIR, skill_id])
	var vfx_id := str(skill.get("vfx", ""))
	var raw := _read_json("%s/%s.json" % [VFX_DIR, vfx_id])
	var family := str(raw.get("family", "mixed"))
	var token_path := "%s/%s.png" % [TOKEN_DIR, unit_id]
	_backdrop.token = (load(token_path) as Texture2D) if ResourceLoader.exists(token_path) else null
	_backdrop.queue_redraw()
	await process_frame
	await process_frame
	var vfx_id_ok := vfx_id if VfxRecipe.has_recipe(vfx_id) else ""
	if vfx_id_ok == "":
		push_error("配方加载失败：%s (%s)" % [vfx_id, unit_id])
		return
	var directed := DIRECTED.has(skill_id)
	var from_pt := CASTER_POINT if directed else HIT_POINT
	## 基线帧：只有草地 + 棋子，没有特效（拼图 metrics 的像素差基准）
	var base_img := await _grab_crop()
	base_img.save_png("%s/frames/%s_0000ms.png" % [_out_dir, skill_id])
	var effect := VfxEffect.new()
	effect.name = "Capture_%s" % vfx_id
	effect.setup(vfx_id, from_pt, HIT_POINT, HIT_POINT)
	root.add_child(effect)
	effect.set_process(false)
	var kinds: Array = []
	for layer in effect.layers():
		if not kinds.has(layer.kind):
			kinds.append(layer.kind)
	var total_ms := int(VfxRecipe.total_ms(effect.recipe))
	var entry := {
		"unit_id": unit_id,
		"skill_id": skill_id,
		"vfx_id": vfx_id,
		"family": family,
		"family_label": str(FAMILY_LABEL.get(family, family)),
		"directed": directed,
		"unit_name": str(unit.get("name", unit_id)),
		"skill_name": str(skill.get("name", skill_id)),
		"total_ms": total_ms,
		"kinds": kinds,
		"baseline": "frames/%s_0000ms.png" % skill_id,
		"frames": [],
	}
	for t_ms in FRAME_TIMES_MS:
		var img: Image = null
		## 真渲染偶发抓到上一帧（空白/旧特效）：重摆再抓，直到和基线确有像素差
		for attempt in 6:
			_pose(effect, int(t_ms))
			img = await _grab_crop(1 + attempt)
			if _changed_pixels(base_img, img) > 0:
				break
		var file_name := "%s_%04dms.png" % [skill_id, int(t_ms)]
		img.save_png("%s/frames/%s" % [_out_dir, file_name])
		(entry["frames"] as Array).append({"t_ms": int(t_ms), "file": "frames/%s" % file_name})
	(_manifest["skills"] as Array).append(entry)
	print(
		"captured %-24s %-6s total=%dms kinds=%s"
		% [skill_id, family, total_ms, str(kinds)]
	)
	effect.queue_free()
	await process_frame


func _changed_pixels(a: Image, b: Image) -> int:
	var changed := 0
	for y in range(0, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if (
				absf(ca.r - cb.r) > 0.02
				or absf(ca.g - cb.g) > 0.02
				or absf(ca.b - cb.b) > 0.02
			):
				changed += 1
	return changed


func _pose(effect: VfxEffect, t_ms: int) -> void:
	effect._age = float(t_ms) / 1000.0
	effect._tick_recipe(0.0)


## 抓一帧并裁出 280×280 中心格（1:1，不缩放）：先多等 extra 帧再取视口纹理。
func _grab_crop(extra: int = 1) -> Image:
	for _i in maxi(extra, 1) + 2:
		await process_frame
	var img: Image = _backdrop.get_viewport().get_texture().get_image()
	if img == null:
		push_error("截图失败（需要真渲染，不能 --headless）")
		return Image.new()
	var scale := float(img.get_width()) / CANVAS.x
	var crop_px := int(round(float(STAGE) * scale))
	var cx := int(round(CANVAS_CENTER.x * scale))
	var cy := int(round(CANVAS_CENTER.y * scale))
	var box := Rect2i(cx - crop_px / 2, cy - crop_px / 2, crop_px, crop_px)
	box = box.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop := img.get_region(box)
	if crop.get_width() != STAGE or crop.get_height() != STAGE:
		crop.resize(STAGE, STAGE, Image.INTERPOLATE_LANCZOS)
	return crop


func _write_manifest() -> void:
	var f := FileAccess.open("%s/manifest.json" % _out_dir, FileAccess.WRITE)
	if f == null:
		push_error("无法写 manifest.json")
		return
	f.store_string(JSON.stringify(_manifest, "  "))
	f.close()
