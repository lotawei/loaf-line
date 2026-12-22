extends SceneTree

## 图鉴页真渲染抽帧（人工过目用，与 golden 无关）：
##   collection_units.png           棋子标签首屏（立绘 / 名字 / 稀有度价格 / 羁绊 / 台词 / 1★2★3★ 技文案）
##   collection_units_scrolled.png  棋子标签下滚后（更多卡）
##   collection_items.png           饰品标签（图标 / 名字 / 类型价格 / benefit / cost）
##   collection_habits.png          羁绊标签（名字 / blurb / 两档效果）
## 用法：godot --path . -s scripts/capture_collection.gd -- --out=DIR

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
	var page: Control = (load("res://view/collection.tscn") as PackedScene).instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	await _shot("collection_units.png")
	var scroll := page.find_child("CollectionScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 980
	await _shot("collection_units_scrolled.png")
	(page.find_child("BtnTab_items", true, false) as Button).pressed.emit()
	await _shot("collection_items.png")
	(page.find_child("BtnTab_habits", true, false) as Button).pressed.emit()
	await _shot("collection_habits.png")
	quit(0)


func _shot(file_name: String) -> void:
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
