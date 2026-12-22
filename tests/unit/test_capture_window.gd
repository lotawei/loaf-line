extends GutTest

## 抽帧脚本统一窗口 helper（队列 `capture-1080p-borderless`）：
## - `scripts/capture_window.gd:configure(window, size)` 设无边框窗口 + 窗口尺寸（1080p 屏不再夹高）；
## - 所有抽帧/录帧脚本（`scripts/capture_*.gd`、`visual_capture.gd`、`visual_battle_movie.gd`）
##   一律走 helper，不再裸设 `root.size` 或直接 `window_set_flag(WINDOW_FLAG_BORDERLESS)`。

const HELPER_PATH := "res://scripts/capture_window.gd"
const EXTRA_SCRIPTS := ["res://scripts/visual_capture.gd", "res://scripts/visual_battle_movie.gd"]


func _helper_source() -> String:
	return FileAccess.get_file_as_string(HELPER_PATH)


func _capture_scripts() -> Array[String]:
	var paths: Array[String] = []
	for file_name in DirAccess.get_files_at("res://scripts"):
		if file_name.begins_with("capture_") and file_name.ends_with(".gd"):
			if file_name == "capture_window.gd":
				continue
			paths.append("res://scripts/%s" % file_name)
	for path in EXTRA_SCRIPTS:
		paths.append(path)
	paths.sort()
	return paths


func test_helper_exists_and_sets_borderless_window_size() -> void:
	assert_true(FileAccess.file_exists(HELPER_PATH), "缺少 scripts/capture_window.gd")
	var source := _helper_source()
	assert_string_contains(
		source,
		"static func configure(window: Window, size: Vector2i)",
		"helper 应暴露 static configure(window, size)"
	)
	assert_string_contains(source, "DisplayServer.WINDOW_FLAG_BORDERLESS", "configure 应设无边框窗口标志")
	assert_string_contains(source, "window.size = size", "configure 应按传入尺寸设窗口大小")


func test_helper_configure_applies_to_window() -> void:
	var helper: GDScript = load(HELPER_PATH)
	assert_not_null(helper, "helper 应可 load")
	var win := Window.new()
	add_child_autofree(win)
	helper.configure(win, Vector2i(720, 1560))
	assert_eq(win.size, Vector2i(720, 1560), "configure 后窗口尺寸应为 720×1560")


func test_capture_scripts_use_helper_without_bare_size_or_borderless() -> void:
	var scripts := _capture_scripts()
	assert_gte(scripts.size(), 20, "应扫描到全部抽帧/录帧脚本")
	for path in scripts:
		var source := FileAccess.get_file_as_string(path)
		assert_string_contains(
			source, 'preload("res://scripts/capture_window.gd")', "%s 应 preload helper" % path
		)
		assert_string_contains(
			source,
			"CaptureWindow.configure(root, ",
			"%s 应走 CaptureWindow.configure(root, …)" % path
		)
		assert_false(source.contains("root.size = "), "%s 不应再裸设 root.size" % path)
		assert_false(
			source.contains("window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS"),
			"%s 不应自己设无边框标志（统一走 helper）" % path
		)


func test_i18n_and_profile_captures_pass_720x1560() -> void:
	for path in ["res://scripts/capture_i18n_en_us.gd", "res://scripts/capture_profile.gd"]:
		var source := FileAccess.get_file_as_string(path)
		assert_string_contains(
			source,
			"CaptureWindow.configure(root, Vector2i(720, 1560))",
			"%s 应用 helper 配 720×1560" % path
		)
		assert_string_contains(
			source, "Window.CONTENT_SCALE_MODE_DISABLED", "%s 应保持 1:1（DISABLED）" % path
		)
