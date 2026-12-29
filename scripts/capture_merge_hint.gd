extends SceneTree

## 技能说明面板「同队已有 N 张 · 再买 M 张升 K★」抽帧复核（zh_CN / en_US，普态 + 满 3★）：
## 真渲染 720×1560，并打印 MergeHintLine 与 Body / Scroll / BuyBtn 的矩形关系确认不溢出不撞按钮。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT := "/Users/work/loaf-line-artifacts/skill-merge-hint"

var _overflow := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	for locale in ["zh_CN", "en_US"]:
		await _shot_case(locale, "owned_1", 1)
		await _shot_case(locale, "owned_3", 3)
	print("overflow_total=", _overflow)
	quit(0)


func _demo(locale: String) -> Control:
	I18n.set_locale(locale)
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _ensure_offer(demo: Control, unit_id: String) -> int:
	var run: RunLoop = demo._run
	var offers: Array = run.shop_offers()
	for i in offers.size():
		var o: Dictionary = offers[i]
		if str(o.get("unit_id", "")) == unit_id and not bool(o.get("sold", false)):
			return i
	run._shop[0] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": str(demo._catalog.get_unit(unit_id).get("name", unit_id)),
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	demo._refresh_phase()
	return 0


func _shot_case(locale: String, tag: String, star: int) -> void:
	var demo := await _demo(locale)
	var run: RunLoop = demo._run
	assert(bool(run.debug("set_gold", {"amount": 30})))
	assert(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": star})))
	var idx := _ensure_offer(demo, "otter_towel")
	demo._refresh_phase()
	demo._skill_info.open_shop_offer(idx)
	for _i in 10:
		await process_frame
	var panel: SkillInfoPanel = demo._skill_info.panel
	var line: Label = null
	for c in panel._body.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("merge_hint"):
			line = c as Label
	var name := "merge-hint-%s-%s" % [locale, tag]
	if line == null:
		_overflow += 1
		print("[overflow] %s missing MergeHintLine" % name)
		demo.queue_free()
		await process_frame
		return
	var lr := line.get_global_rect()
	var body_r := panel._body.get_global_rect()
	var scroll_r := panel._scroll.get_global_rect()
	var buy_r := panel._buy_btn.get_global_rect()
	var text := line.text
	var fits_w := lr.position.x >= body_r.position.x - 1.0 and lr.end.x <= body_r.end.x + 1.0
	var within_scroll := lr.position.y >= scroll_r.position.y - 1.0 and lr.end.y <= scroll_r.end.y + 1.0
	var above_buy := lr.end.y <= buy_r.position.y + 1.0
	print(
		(
			"[check] %s text=\"%s\" rect=%s body=%s scroll=%s buy_y=%.1f fits_w=%s within_scroll=%s above_buy=%s"
			% [name, text, str(lr), str(body_r), str(scroll_r), buy_r.position.y, str(fits_w), str(within_scroll), str(above_buy)]
		)
	)
	if not fits_w or not within_scroll or not above_buy:
		_overflow += 1
	var tex: ViewportTexture = demo.get_viewport().get_texture()
	var img: Image = tex.get_image()
	if img != null:
		var path := "%s/%s.png" % [OUT, name]
		img.save_png(path)
		print("saved ", path, " size=", img.get_width(), "x", img.get_height())
	demo.queue_free()
	await process_frame
