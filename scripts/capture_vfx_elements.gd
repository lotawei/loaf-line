extends SceneTree

## 元素系粒子特效实机抽帧（真渲染，不能 --headless）：7 套配方在草地 + 104px 棋子背景上播放，
## 在关键时间点冻结拍帧 + 每 125ms 密帧（给 GIF 用）。
## 用法：godot --path . -s scripts/capture_vfx_elements.gd -- --out=DIR
## 默认输出 /Users/work/loaf-line-artifacts/vfx-elements/：
##   baseline.png + frames/<elem>_<ms>.png（关键帧）+ frames/<elem>_anim_<ms>.png（密帧）+ manifest.json
## 后续 scripts/vfx_elements_sheet.py 拼 strip/contact_sheet/sheet_small/elements_preview.gif。
## 冻结方式：关掉 VfxEffect._process，手动写 _age 后调 _tick_recipe(0.0)（与真实播放同一路径）。
## 坐标用真实逻辑画布 720×1560（与 run_demo 同尺度），截完从中心裁 280×280 输出。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/vfx-elements"
const BG_PATH := "res://art/ui/arena_bg.png"
const TOKEN_PATH := "res://art/units_flat/units/otter_towel.png"
const CANVAS := Vector2(720, 1560)
const CANVAS_CENTER := Vector2(360, 780)
const STAGE := 280
const TOKEN_PX := 104.0
const SCALE_FROM := Vector2(260, 780)
const SCALE_HIT := Vector2(360, 780)
const FRAME_TIMES_MS := [0, 80, 180, 320, 500, 750]
const GIF_STEP_MS := 125
const ELEMENTS := [
	{"id": "elem_fire", "label": "FIRE 火", "focus": "向上升腾的叶形火舌 + 上飘火星"},
	{"id": "elem_ice", "label": "ICE 冰", "focus": "硬切面冰晶飞散 + 贴地霜环 + 冰尘"},
	{"id": "elem_water", "label": "WATER 水", "focus": "压扁水波纹 + 抛物弧水花 + 水滴"},
	{"id": "elem_smoke", "label": "SMOKE 烟", "focus": "多瓣不规则软烟团上升扩散"},
	{"id": "elem_mist", "label": "MIST 雾", "focus": "横向飘移的宽扁半透明薄雾"},
	{"id": "elem_poison", "label": "POISON 毒", "focus": "贴地漫开黄绿毒雾 + 上升气泡 + 毒池"},
	{"id": "elem_stun", "label": "STUN 眩晕", "focus": "绕头顶椭圆轨道转圈的五角星 + 星屑"},
]

var _out_dir := OUT_DEFAULT
var _backdrop: StageBackdrop
var _manifest := {}


## 草地背景 + 104px 棋子（真实 otter_towel 合成图）：验证特效叠在角色上的可读性与遮挡。
class StageBackdrop:
	extends Node2D

	const CANVAS := Vector2(720, 1560)
	const CENTER := Vector2(360, 780)
	const TOKEN_PX := 104.0

	var bg: Texture2D
	var token: Texture2D


	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, CANVAS), Color("#EFE4CE"))
		if bg != null:
			## 底图草坪裁切带 [0,559,1080,1240] 等比铺满逻辑画布
			draw_texture_rect_region(
				bg, Rect2(-320, 0, 1360, 1560), Rect2(0, 559, 1080, 1240)
			)
		## 脚下软阴影（椭圆），让棋子落地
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
	CaptureWindow.configure(root, Vector2i(CANVAS))
	_backdrop = StageBackdrop.new()
	_backdrop.bg = load(BG_PATH) as Texture2D
	_backdrop.token = load(TOKEN_PATH) as Texture2D
	root.add_child(_backdrop)
	await process_frame
	await process_frame
	_manifest = {
		"stage": STAGE,
		"token_px": TOKEN_PX,
		"hit": [SCALE_HIT.x - CANVAS_CENTER.x + STAGE * 0.5, SCALE_HIT.y - CANVAS_CENTER.y + STAGE * 0.5],
		"frame_times_ms": FRAME_TIMES_MS,
		"gif_step_ms": GIF_STEP_MS,
		"elements": [],
	}
	await _save_frame("%s/baseline.png" % _out_dir)
	for spec in ELEMENTS:
		await _capture_element(spec)
	_write_manifest()
	print("capture vfx elements done -> ", _out_dir)
	_backdrop.queue_free()
	await process_frame
	quit(0)


func _capture_element(spec: Dictionary) -> void:
	var vfx_id := str(spec.get("id", ""))
	var effect := VfxEffect.new()
	effect.name = "Capture_%s" % vfx_id
	effect.setup(vfx_id, SCALE_FROM, SCALE_HIT, SCALE_HIT)
	root.add_child(effect)
	effect.set_process(false)
	if effect.recipe.is_empty():
		push_error("配方加载失败：%s" % vfx_id)
		effect.queue_free()
		return
	var total_ms := int(VfxRecipe.total_ms(effect.recipe))
	var entry := {
		"id": vfx_id,
		"label": str(spec.get("label", vfx_id)),
		"focus": str(spec.get("focus", "")),
		"total_ms": total_ms,
		"key_frames": [],
		"anim_frames": [],
	}
	for t_ms in FRAME_TIMES_MS:
		_pose(effect, int(t_ms))
		var file_name := "%s_%04dms.png" % [vfx_id, int(t_ms)]
		await _save_frame("%s/frames/%s" % [_out_dir, file_name])
		entry["key_frames"].append({"t_ms": int(t_ms), "file": "frames/%s" % file_name})
	var t := 0
	while t < total_ms:
		_pose(effect, t)
		var anim_name := "%s_anim_%04dms.png" % [vfx_id, t]
		await _save_frame("%s/frames/%s" % [_out_dir, anim_name])
		entry["anim_frames"].append({"t_ms": t, "file": "frames/%s" % anim_name})
		t += GIF_STEP_MS
	(_manifest["elements"] as Array).append(entry)
	print(
		"captured %s total=%dms layers=%d key=%d anim=%d"
		% [
			vfx_id,
			total_ms,
			effect.layers().size(),
			(entry["key_frames"] as Array).size(),
			(entry["anim_frames"] as Array).size(),
		]
	)
	effect.queue_free()
	await process_frame


func _pose(effect: VfxEffect, t_ms: int) -> void:
	effect._age = float(t_ms) / 1000.0
	effect._tick_recipe(0.0)


func _save_frame(path: String) -> void:
	await process_frame
	await process_frame
	var img: Image = _backdrop.get_viewport().get_texture().get_image()
	if img == null:
		push_error("截图失败（需要真渲染，不能 --headless）：%s" % path)
		return
	var scale := float(img.get_width()) / CANVAS.x
	var crop_px := int(round(float(STAGE) * scale))
	var cx := int(round(CANVAS_CENTER.x * scale))
	var cy := int(round(CANVAS_CENTER.y * scale))
	var box := Rect2i(cx - crop_px / 2, cy - crop_px / 2, crop_px, crop_px)
	box = box.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop := img.get_region(box)
	if crop.get_width() != STAGE or crop.get_height() != STAGE:
		crop.resize(STAGE, STAGE, Image.INTERPOLATE_LANCZOS)
	var err := crop.save_png(path)
	if err != OK:
		push_error("保存失败 %s err=%s" % [path, str(err)])


func _write_manifest() -> void:
	var f := FileAccess.open("%s/manifest.json" % _out_dir, FileAccess.WRITE)
	if f == null:
		push_error("无法写 manifest.json")
		return
	f.store_string(JSON.stringify(_manifest, "  "))
	f.close()
