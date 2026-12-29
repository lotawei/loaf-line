extends SceneTree

## 图鉴饰品收集目标真渲染抽帧（人工过目，与 golden 无关）：
##   items_zh.png        部分已遇见（前 4 件已遇见无角标，其余 8 件右上「未遇见」纸胶囊）
##   items_empty_zh.png  空存档（12 件全未遇见，分段计数 饰品 0/12）
##   items_en.png        英文对照（Not met / Trinkets N/12，无中文残留）
## 用法：godot --path . -s scripts/capture_codex_items_seen.gd -- --out=DIR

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
	_save_items(CodexCollection.item_pool_ids().slice(0, 4))
	var page := await _open_items_page()
	await _shoot(page, "items_zh.png")
	page.queue_free()
	await process_frame
	_save_items([])
	page = await _open_items_page()
	await _shoot(page, "items_empty_zh.png")
	page.queue_free()
	await process_frame
	I18n.set_locale("en_US")
	_save_items(CodexCollection.item_pool_ids().slice(0, 4))
	page = await _open_items_page()
	await _shoot(page, "items_en.png")
	quit(0)


func _save_items(ids: Array) -> void:
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["seen_items"] = ids.duplicate()
	save.save_meta(meta)


func _open_items_page() -> Control:
	var page: Control = (load("res://view/collection.tscn") as PackedScene).instantiate()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(page)
	for _i in 8:
		await process_frame
	for node in page.find_children("BtnTab_items", "Button", true, false):
		(node as Button).pressed.emit()
		break
	for _i in 6:
		await process_frame
	return page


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
