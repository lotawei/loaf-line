extends SceneTree

## 图鉴 3★ 达成收集标记真渲染抽帧（人工过目，与 golden 无关）：
##   star3_zh.png / star3_en.png  已升到 3★ 的棋子详情卡（chips 行多一枚橙金「曾升到 3★」胶囊）
##   star3_other_zh.png           未升到 3★ 的棋子（无胶囊，行为与旧版一致）
## 用法：godot --path . -s scripts/capture_codex_star3.gd -- --out=DIR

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
	_save_meta()
	var page := await _open_page()
	await _shoot(page, "star3_zh.png")
	await _select_other(page)
	await _shoot(page, "star3_other_zh.png")
	page.queue_free()
	await process_frame
	I18n.set_locale("en_US")
	var en_page := await _open_page()
	await _shoot(en_page, "star3_en.png")
	quit(0)


func _save_meta() -> void:
	var pool: Array = CodexCollection.pool_ids()
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["seen_units"] = pool.duplicate()
	meta["star3_units"] = [str(pool[0])]
	save.save_meta(meta)


func _open_page() -> Control:
	var page: Control = (load("res://view/collection.tscn") as PackedScene).instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	for _i in 8:
		await process_frame
	return page


func _select_other(page: Control) -> void:
	for node in page.find_children("*", "Control", true, false):
		if node.name == "BtnCarouselNext" and node is Button:
			(node as Button).pressed.emit()
			break
	for _i in 6:
		await process_frame


func _shoot(page: Control, file_name: String) -> void:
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
