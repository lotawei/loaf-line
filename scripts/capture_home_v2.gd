extends SceneTree

## 首页 v2 真渲染抽帧（队列 `ux-home-v2`，人工过目 / OCR 复核）：
##   home_zh.png / home_en.png   720×1560 真实 app_shell 首页（示例存档：1260 金 / 46 胜 / 18/24 图鉴 / 最深 6）
## 走真实 app_shell 场景（与 golden 同一实现）；真渲染（不能 --headless）。
## 用法：godot --path . -s scripts/capture_home_v2.gd -- --out=DIR

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")
const LOCALES := ["zh_CN", "en_US"]

var _out_dir := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	if _out_dir == "":
		push_error("缺少 --out=DIR")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Engine.time_scale = 0.0
	paused = true
	for locale in LOCALES:
		await _capture(str(locale))
	quit(0)


func _sample_meta() -> Dictionary:
	var seen: Array = CodexCollection.pool_ids().slice(0, 18)
	return {
		"coins": 1260,
		"runs_cleared": 46,
		"best_round": 6,
		"seen_units": seen,
		"stall_owned": ["title_nap_master"],
		"stall_equipped": "title_nap_master",
	}


func _capture(locale: String) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameSave.new().save_meta(_sample_meta())
	GameSave.new().set_locale(locale)
	if not I18n.set_locale(locale):
		push_error("locale 不可用: %s" % locale)
		return
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	for _i in 10:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % locale)
		shell.queue_free()
		return
	var suffix := locale.split("_")[0]
	var path := "%s/home_%s.png" % [_out_dir, suffix]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
	shell.queue_free()
	await process_frame
