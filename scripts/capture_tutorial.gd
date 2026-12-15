extends SceneTree

## M1-3 新手引导截图 + 自检（真渲染）：
##   godot --path . -s scripts/capture_tutorial.gd -- --out=DIR
## 第 1~4 步各一张（第 3 步补事件 / 去上阵两个分阶段）+ 跳过并重启后不再出现一张。
## 全程用 MemorySaveStore 注入，不读写真实 user:// 存档目录。

const DEFAULT_OUT := "/Users/work/loaf-line-artifacts/onboarding"
const RUN_DEMO_SCENE := preload("res://view/run_demo.tscn")

var _out_dir := DEFAULT_OUT
var _memory: MemorySaveStore
var _failures: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_memory = MemorySaveStore.new()
	SaveStore.set_shared(_memory)
	Sfx.muted = true
	root.size = Vector2i(720, 1560)
	Engine.time_scale = 0.0
	paused = true

	var demo: Control = _new_demo("warm_pad_keeper")
	await _frames(3)
	var overlay: TutorialOverlay = demo._tutorial
	overlay.sync_now()
	await _frames(2)
	_expect(overlay.is_active() and overlay.current_step_id() == "buy", "首次进局停在第 1 步：买一张")
	_expect(_rect_has_area(overlay._target_rect), "第 1 步高亮货架卡有矩形")
	print("step=buy target=", overlay._target_rect)
	await _shot(demo, "01-step1-buy")

	demo._on_buy(0)
	await _frames(2)
	overlay.sync_now()
	await _frames(2)
	_expect(overlay.current_step_id() == "deploy", "买一张后推进第 2 步：上阵")
	_expect(_rect_has_area(overlay._target_rect), "第 2 步高亮一键上阵有矩形")
	print("step=deploy target=", overlay._target_rect)
	await _shot(demo, "02-step2-deploy")

	demo._on_auto_place()
	await _frames(2)
	overlay.sync_now()
	await _frames(2)
	_expect(overlay.current_step_id() == "battle", "上阵后推进第 3 步：开战")
	_expect(overlay._stage_key == "event_pending", "事件未处理时第 3 步指向事件条")
	print("step=battle stage=", overlay._stage_key, " target=", overlay._target_rect)
	await _shot(demo, "03-step3-event")

	demo._on_skip_event()
	await _frames(2)
	overlay.sync_now()
	await _frames(2)
	_expect(overlay._stage_key == "shop_go", "事件处理后第 3 步指向去上阵")
	print("step=battle stage=", overlay._stage_key, " target=", overlay._target_rect)
	await _shot(demo, "03-step3-go-lineup")

	demo._on_go_lineup()
	await _frames(2)
	overlay.sync_now()
	await _frames(2)
	_expect(overlay._stage_key == "lineup", "布阵页第 3 步指向开战")
	print("step=battle stage=", overlay._stage_key, " target=", overlay._target_rect)
	await _shot(demo, "03-step3-fight")

	demo._on_fight()
	await _frames(2)
	overlay.sync_now()
	await _frames(2)
	_expect(overlay.current_step_id() == "explain", "开战后进入第 4 步：战斗说明")
	_expect(_rect_has_area(overlay._target_rect), "第 4 步高亮 HUD 有矩形")
	print("step=explain target=", overlay._target_rect)
	await _shot(demo, "04-step4-explain")

	## 跳过：写盘收层；重启（重新实例化一趟）不再出现
	var skip_btn := demo.find_child("BtnTutorialSkip", true, false) as Button
	_expect(skip_btn != null and skip_btn.visible, "引导右上角有跳过按钮")
	if skip_btn != null:
		skip_btn.pressed.emit()
	await _frames(2)
	_expect(not overlay.is_active(), "跳过后引导立刻收起")
	_expect(GameSave.new(_memory).tutorial_done(), "跳过写 tutorial_done=true")
	print(
		"after skip: overlay_active=",
		overlay.is_active(),
		" tutorial_done=",
		GameSave.new(_memory).tutorial_done()
	)
	demo.queue_free()
	await _frames(2)

	var fresh: Control = _new_demo("warm_pad_keeper")
	await _frames(3)
	fresh._tutorial.sync_now()
	await _frames(2)
	_expect(not fresh._tutorial.is_active(), "重启后（tutorial_done=true）不再出现引导")
	print("fresh run: overlay_active=", fresh._tutorial.is_active())
	await _shot(fresh, "05-after-skip-restart")
	fresh.queue_free()
	await _frames(2)
	_finish()


func _new_demo(leader_id: String) -> Control:
	var demo: Control = RUN_DEMO_SCENE.instantiate()
	demo.pending_leader_id = leader_id
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	return demo


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _rect_has_area(rect: Rect2) -> bool:
	return rect.size.x > 4.0 and rect.size.y > 4.0


func _shot(control: Control, shot_name: String) -> void:
	for _i in 8:
		await process_frame
	var img: Image = control.get_viewport().get_texture().get_image()
	if img == null:
		_failures.append("screenshot failed: %s" % shot_name)
		return
	var path := "%s/%s.png" % [_out_dir, shot_name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())


func _expect(cond: bool, message: String) -> void:
	if not cond:
		_failures.append(message)
		print("FAIL: ", message)
	else:
		print("ok: ", message)


func _finish() -> void:
	if _failures.is_empty():
		print("tutorial capture: ALL OK")
		quit(0)
	else:
		print("tutorial capture: ", _failures.size(), " failures")
		quit(1)
