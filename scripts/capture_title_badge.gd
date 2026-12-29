extends SceneTree

## 首页 TopBar 佩戴称号胶囊 + 摊位佩戴提示 真渲染抽帧（队列 `stall-title-wear-visible`，人工过目 / OCR 复核）：
##   badge_zh.png / badge_en.png       首页（示例存档：12 金 + 已拥有并佩戴「午睡冠军」）
##   stall_hint_zh.png / stall_hint_en.png  摊位页（常驻 stall.wear_hint 提示）
## 走真实 app_shell / stall 场景（与 golden 同一实现）。
## 用法：godot --path . -s scripts/capture_title_badge.gd -- --out=DIR
## 真渲染（不能 --headless）；冻结手段同 scripts/capture_stall.gd。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const APP_SHELL := preload("res://view/app_shell.tscn")
const STALL_SCENE := preload("res://view/stall.tscn")
const LOCALES := ["zh_CN", "en_US"]
const SAMPLE_META := {
	"coins": 12,
	"runs_cleared": 4,
	"stall_owned": ["title_nap_master"],
	"stall_equipped": "title_nap_master",
}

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
		await _capture_home(str(locale))
		await _capture_stall(str(locale))
	quit(0)


func _locale_suffix(locale: String) -> String:
	var parts := locale.split("_")
	if parts.size() == 2 and (parts[1] == "CN" or parts[1] == "US"):
		return parts[0]
	return locale


func _prepare_locale(locale: String) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameSave.new().save_meta(SAMPLE_META.duplicate(true))
	GameSave.new().set_locale(locale)
	if not I18n.set_locale(locale):
		push_error("locale 不可用: %s" % locale)


func _capture_home(locale: String) -> void:
	_prepare_locale(locale)
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await _shot("badge_%s.png" % _locale_suffix(locale))
	shell.queue_free()
	await process_frame


func _capture_stall(locale: String) -> void:
	_prepare_locale(locale)
	var page: Control = STALL_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await _shot("stall_hint_%s.png" % _locale_suffix(locale))
	page.queue_free()
	await process_frame


func _shot(file_name: String) -> void:
	for _i in 10:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("screenshot failed: %s" % file_name)
		return
	var path := "%s/%s" % [_out_dir, file_name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
