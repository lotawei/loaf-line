extends SceneTree

## 图鉴搜索真渲染抽帧（人工过目，与 golden 无关）：
##   search_zh.png        zh_CN 搜索条打开 + 输入「水」→ 4 只（水獭毛巾/水豚随波/浣熊端水/海豚渡水）
##   search_pinyin_zh.png zh_CN 输入拼音首字母「stmj」→ 1 只（水獭毛巾）
##   search_empty_zh.png  zh_CN 无结果 → CodexEmpty 空态纸卡
##   search_en.png        en_US 搜索条 + 输入「otter」→ 1 只（Otter Towel）
##   search_empty_en.png  en_US 无结果空态
## 用法：godot --path . -s scripts/capture_codex_search.gd -- --out=DIR

const CaptureWindow := preload("res://scripts/capture_window.gd")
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
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	var page := await _open_page()
	await _shoot_query(page, "", "search_open_zh.png")
	await _shoot_query(page, "水", "search_zh.png")
	await _shoot_query(page, "stmj", "search_pinyin_zh.png")
	await _shoot_query(page, "zzzz", "search_empty_zh.png")
	page.queue_free()
	await process_frame
	I18n.set_locale("en_US")
	var en_page := await _open_page()
	await _shoot_query(en_page, "", "search_open_en.png")
	await _shoot_query(en_page, "otter", "search_en.png")
	await _shoot_query(en_page, "zzzz", "search_empty_en.png")
	quit(0)


func _open_page() -> Control:
	var page: Control = (load("res://view/collection.tscn") as PackedScene).instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	for _i in 8:
		await process_frame
	var btn := page.find_child("BtnCodexSearch", true, false) as Button
	if btn != null:
		btn.pressed.emit()
	for _i in 6:
		await process_frame
	return page


func _shoot_query(page: Control, query: String, file_name: String) -> void:
	var input := page.find_child("CodexSearchInput", true, false) as LineEdit
	if input != null:
		input.text = query
		input.text_changed.emit(query)
	for _i in 10:
		await process_frame
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [_out_dir, file_name]
	print(
		"saved ",
		path,
		" err=",
		img.save_png(path),
		" size=",
		img.get_width(),
		"x",
		img.get_height()
	)
