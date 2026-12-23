extends SceneTree

## 我的页（profile 路由）真渲染抽帧（人工过目 / OCR 复核，与 golden 无关；队列 `profile-capture-enus`）：
##   profile_zh.png  zh_CN 三张高光纸卡（战绩 / 每日挑战 / 手记）读示例 meta + Header 佩戴称号胶囊（`stall-title-wear`）
##   profile_en.png  en_US 同屏，复核长英文标签 / 称号不溢出
## 用法：
##   godot --path . -s scripts/capture_profile.gd -- --out=/Users/work/loaf-line-artifacts/profile-screen
## 必须真渲染（不能 --headless）；冻结手段同 scripts/visual_capture.gd：
##   root 720×1560 + content_scale_mode=DISABLED、Engine.time_scale=0、SceneTree.paused=true。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const PROFILE_SCENE := preload("res://view/profile.tscn")
const CAPTURE_DATE := "2026-12-22"
const LOCALES := ["zh_CN", "en_US"]
const SAMPLE_META := {
	"runs_cleared": 4,
	"runs_lost": 2,
	"runs_started": 7,
	"best_round": 5,
	"daily_best":
	{
		"2026-12-21": {"cleared": true, "rounds": 6},
		"2026-12-22": {"cleared": true, "rounds": 6},
	},
	"unlocks": [],
	"coins": 9,
	"stall_owned": ["title_nap_master", "title_shop_legend"],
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
	DailyChallenge.override_today(CAPTURE_DATE)
	for locale in LOCALES:
		await _capture_locale(str(locale))
	DailyChallenge.override_today("")
	quit(0)


func _capture_locale(locale: String) -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	GameSave.new().save_meta(SAMPLE_META.duplicate(true))
	GameSave.new().set_locale(locale)
	if not I18n.set_locale(locale):
		push_error("locale 不可用: %s" % locale)
		return
	var page: Control = PROFILE_SCENE.instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await process_frame
	await process_frame
	await _shot("profile_%s.png" % _locale_suffix(locale))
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
