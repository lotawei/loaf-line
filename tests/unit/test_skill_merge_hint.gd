extends GutTest

## view/merge_hint.gd（MergeHint：2 合 1 升星可见化）直测 +
## 商店货架「?」技能说明面板的 MergeHintLine 接线。
## 规则读数：同队已有同名棋子按 1★=1 / 2★=2 / 3★=4 张折算（2 合 1 跨备战席+场上），
## 提示「同队已有 N 张 · 再买 M 张升 K★」，满 3★ 走 merge_max。不改 sim 规则 / 存档 / 平衡基线。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const HINT_SCRIPT := preload("res://view/merge_hint.gd")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _run(seed_value: int = 7) -> RunLoop:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(seed_value)
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	return run


func _put_unit_offer(run: RunLoop, slot: int, unit_id: String) -> void:
	run._shop[slot] = {
		"unit_id": unit_id,
		"item_id": "",
		"name": unit_id,
		"star": 1,
		"price": 1,
		"sold": false,
		"frozen": false,
	}
	run._memory.ensure_shop_frozen_flags()


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	return demo


func _has_static_method(script: GDScript, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return int(m.get("flags", 0)) & METHOD_FLAG_STATIC != 0
	return false


func _skip_event(demo: Node) -> void:
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		assert_true(run.skip_shop_event())
	demo._refresh_phase()


func _merge_lines(demo: Node) -> Array:
	var out: Array = []
	var body: Node = demo._skill_info.panel._body
	for c in body.get_children():
		## 重开面板时上一轮 body 子节点还排着 queue_free，同名新节点会被 Godot 改名成 @Label@N → 认 meta
		if not c.is_queued_for_deletion() and c.has_meta("merge_hint"):
			out.append(c)
	return out


func test_star_copies_and_progress_baseline() -> void:
	assert_eq(MergeHint.star_copies(1), 1, "1★ 折合 1 张")
	assert_eq(MergeHint.star_copies(2), 2, "2★ 折合 2 张（2 合 1）")
	assert_eq(MergeHint.star_copies(3), 4, "3★ 折合 4 张（级联合并）")
	var p0 := MergeHint.progress({})
	assert_eq(int(p0["copies"]), 0)
	assert_eq(int(p0["need"]), 2, "还没有 → 再买 2 张升 2★")
	assert_eq(int(p0["target_star"]), 2)
	assert_false(bool(p0["maxed"]))
	var p1 := MergeHint.progress({"1": 1})
	assert_eq([int(p1["copies"]), int(p1["need"]), int(p1["target_star"])], [1, 1, 2])
	var p2 := MergeHint.progress({"2": 1})
	assert_eq(
		[int(p2["copies"]), int(p2["need"]), int(p2["target_star"])],
		[2, 2, 3],
		"已有 2★ → 再凑 2 张升 3★"
	)
	var p3 := MergeHint.progress({"1": 1, "2": 1})
	assert_eq(
		[int(p3["copies"]), int(p3["need"]), int(p3["target_star"])],
		[3, 1, 3],
		"1★+2★ 再买 1 张就连跳 3★"
	)
	var pmax := MergeHint.progress({"3": 1})
	assert_eq(int(pmax["copies"]), 4, "3★ = 4 张")
	assert_true(bool(pmax["maxed"]), "已满 3★")
	assert_eq(int(pmax["need"]), 0)


func test_owned_star_counts_bench_field_and_merge() -> void:
	var run := _run()
	assert_eq(MergeHint.owned_star_counts(run, ""), {"1": 0, "2": 0, "3": 0}, "空 id 不崩回到零")
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_eq(MergeHint.owned_star_counts(run, "otter_towel"), {"1": 1, "2": 0, "3": 0})
	assert_true(bool(run.debug("add_bench", {"unit_id": "sparrow_chorus", "star": 1})))
	assert_eq(MergeHint.owned_star_counts(run, "otter_towel"), {"1": 1, "2": 0, "3": 0}, "别只棋子不计")
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "上阵后那只水獭离开备战席")
	assert_eq(
		MergeHint.owned_star_counts(run, "otter_towel"), {"1": 1, "2": 0, "3": 0}, "跨备战席 + 场上一起来数"
	)
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	assert_eq(
		MergeHint.owned_star_counts(run, "otter_towel"),
		{"1": 0, "2": 1, "3": 0},
		"买第二张仍 2 合 1 变 2★（只数星级，不数张数）"
	)
	var p := MergeHint.progress(MergeHint.owned_star_counts(run, "otter_towel"))
	assert_eq([int(p["copies"]), int(p["need"]), int(p["target_star"])], [2, 2, 3])


func test_text_zh_baseline_and_max() -> void:
	assert_eq(MergeHint.text({}), "同队已有 0 张 · 再买 2 张升 2★")
	assert_eq(MergeHint.text({"1": 1}), "同队已有 1 张 · 再买 1 张升 2★")
	assert_eq(MergeHint.text({"2": 1}), "同队已有 2 张 · 再买 2 张升 3★")
	assert_eq(MergeHint.text({"1": 1, "2": 1}), "同队已有 3 张 · 再买 1 张升 3★")
	assert_eq(MergeHint.text({"3": 1}), "同队已有 4 张 · 已满 3★")


func test_text_en_us_no_cjk() -> void:
	I18n.set_locale("en_US")
	var s1 := MergeHint.text({"1": 1})
	var s2 := MergeHint.text({"3": 1})
	assert_true(s1.contains("Owned"), "英文提示含 Owned：%s" % s1)
	assert_true(s2.contains("Owned"), "英文满星提示含 Owned：%s" % s2)
	assert_false(s1.contains("张"), "en_US 无中文残留：%s" % s1)
	assert_false(s2.contains("张"), "en_US 无中文残留：%s" % s2)


func test_make_line_node_and_model_entry() -> void:
	var label := MergeHint.make_line(MergeHint.progress({"1": 1}))
	add_child_autofree(label)
	assert_eq(label.name, "MergeHintLine")
	assert_eq(label.text, "同队已有 1 张 · 再买 1 张升 2★")
	assert_false(label.has_theme_stylebox_override("normal"), "提示是纯 Label，不铺描边/卡片底")
	assert_eq(MergeHint.line_text({}), "", "模型没有 merge_hint → 空串（不建节点）")
	var model := {"unit_id": "otter_towel", "merge_hint": MergeHint.progress({"1": 1})}
	assert_eq(MergeHint.line_text(model), "同队已有 1 张 · 再买 1 张升 2★")


func test_build_passes_merge_hint_through_skill_info_copy() -> void:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var hint := MergeHint.progress({"1": 1})
	var model := SkillInfoCopy.build(catalog, "otter_towel", 1, {"merge_hint": hint})
	assert_eq(int(model.get("merge_hint", {}).get("target_star", 0)), 2, "build 透传 merge_hint")
	var plain := SkillInfoCopy.build(catalog, "otter_towel", 1)
	assert_false(plain.has("merge_hint"), "不带 opts 时不凭空造 merge_hint")
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	panel.show_model(model, "shop", null)
	var lines := 0
	for c in panel._body.get_children():
		if c.has_meta("merge_hint") and str(c.name) == "MergeHintLine":
			lines += 1
	assert_eq(lines, 1, "paint 画出 MergeHintLine")
	panel.show_model(plain, "readonly", null)
	var lines2 := 0
	for c in panel._body.get_children():
		if not c.is_queued_for_deletion() and c.has_meta("merge_hint"):
			lines2 += 1
	assert_eq(lines2, 0, "没有 merge_hint 的只读详情不画这行")


func test_shop_offer_panel_shows_merge_hint() -> void:
	var demo := await _demo()
	_skip_event(demo)
	var run: RunLoop = demo._run
	assert_true(bool(run.debug("set_gold", {"amount": 20})))
	assert_true(bool(run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})))
	_put_unit_offer(run, 0, "otter_towel")
	demo._refresh_phase()
	demo._skill_info.open_shop_offer(0)
	var panel: SkillInfoPanel = demo._skill_info.panel
	assert_true(panel.is_open(), "「?」打开技能说明")
	var lines := _merge_lines(demo)
	assert_eq(lines.size(), 1, "货架棋子详情多一行 merge 提示")
	assert_eq((lines[0] as Label).text, "同队已有 1 张 · 再买 1 张升 2★")
	panel.close_panel()
	await get_tree().process_frame
	assert_true(run.place_from_bench(0, Board.Slot.FRONT_LEFT), "上阵后仍算同队")
	demo._refresh_phase()
	demo._skill_info.open_shop_offer(0)
	assert_eq((_merge_lines(demo)[0] as Label).text, "同队已有 1 张 · 再买 1 张升 2★", "场上棋子也算")
	panel.close_panel()
	await get_tree().process_frame
	demo._on_buy(0)
	demo._refresh_phase()
	_put_unit_offer(run, 0, "otter_towel")
	demo._refresh_phase()
	demo._skill_info.open_shop_offer(0)
	assert_eq((_merge_lines(demo)[0] as Label).text, "同队已有 2 张 · 再买 2 张升 3★", "第二张合 2★ 后提示按张数推进")


func test_source_contract() -> void:
	var src := FileAccess.get_file_as_string("res://view/merge_hint.gd")
	assert_true(src.contains("class_name MergeHint"), "merge_hint.gd 有 class_name MergeHint")
	assert_true(src.split("\n").size() <= 120, "merge_hint.gd ≤120 行")
	var code: PackedStringArray = PackedStringArray()
	for line in src.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		code.append(line)
	var body := "\n".join(code)
	assert_false(body.contains("SkillInfoPaint"), "不反向引用 SkillInfoPaint")
	assert_false(body.contains("RunDemoSkillInfo"), "不反向引用 RunDemoSkillInfo")
	for method_name in [
		"star_copies",
		"owned_star_counts",
		"progress",
		"text_for_progress",
		"text",
		"line_text",
		"make_line"
	]:
		assert_true(
			_has_static_method(HINT_SCRIPT, method_name), "MergeHint.%s 应为 static" % method_name
		)
