extends SceneTree

## 摊位页（stall 路由）真渲染抽帧（人工过目 / OCR 复核，与 golden 无关；队列 `stall-page`）：
##   stall_zh.png  zh_CN 杂货摊（余额 12 金 / 已拥有并佩戴午睡冠军 / 货架 3 件称号）
##   stall_en.png  en_US 同屏，复核长英文描述不溢出
## 用法：
##   godot --path . -s scripts/capture_stall.gd -- --out=/Users/work/loaf-line-artifacts/stall
## 必须真渲染（不能 --headless）；冻结手段同 scripts/capture_profile.gd：
##   root 720×1560 + content_scale_mode=DISABLED、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const STALL_SCENE := preload("res://view/stall.tscn")
const LOCALES := ["zh_CN", "en_US"]
const SAMPLE_META := {
	"coins": 12,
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
		await _capture_locale(str(locale))
	quit(0)


func _capture_locale(locale: String) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameSave.new().save_meta(SAMPLE_META.duplicate(true))
	GameSave.new().set_locale(locale)
	if not I18n.set_locale(locale):
		push_error("locale 不可用: %s" % locale)
		return
	var page: Control = STALL_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await process_frame
	await process_frame
	await _shot("stall_%s.png" % _locale_suffix(locale))
	page.queue_free()
	await process_frame


func _locale_suffix(locale: String) -> String:
	## zh_CN → zh、en_US → en、其它原样。
	var parts := locale.split("_")
	if parts.size() == 2 and (parts[1] == "CN" or parts[1] == "US"):
		return parts[0]
	return locale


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
