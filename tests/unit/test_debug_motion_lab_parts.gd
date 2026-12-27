extends GutTest

## view/debug/debug_motion_lab_ui.gd（DebugMotionLabUi：UI 构造块）与
## view/debug/debug_motion_lab_grid.gd（DebugMotionLabGrid：格栅构建块 + LabCell / PadArt）
## 直测 + DebugMotionLab 薄委托 / 常量别名 / 源码契约。
## 从 view/debug/debug_motion_lab.gd 原样迁出：节点名 / 坐标 / 文案 / 配色 / 信号接线不变。

const DEBUG_LAB := preload("res://view/debug/debug_motion_lab.tscn")
const HOST_SCRIPT := preload("res://view/debug/debug_motion_lab.gd")
const UI_SCRIPT := preload("res://view/debug/debug_motion_lab_ui.gd")
const GRID_SCRIPT := preload("res://view/debug/debug_motion_lab_grid.gd")
const ROSTER_PATH := "res://data/roster/pool_24.json"


func before_each() -> void:
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	GameRouter.reset_for_tests()


func _open_lab():
	var lab: Control = DEBUG_LAB.instantiate()
	add_child_autofree(lab)
	await get_tree().process_frame
	lab.set_process(false)
	lab.replay_all()
	return lab


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _is_static_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return int(m.get("flags", 0)) & METHOD_FLAG_STATIC != 0
	return false


func test_ui_nodes_coordinates_copy_and_button_wiring_baseline() -> void:
	var lab = await _open_lab()
	var bg := lab.find_child("PaperBg", true, false) as ColorRect
	assert_not_null(bg, "PaperBg 已建")
	assert_eq(bg.color, UiArt.COL_PAPER, "纸底配色")
	var back := lab.find_child("BtnBack", true, false) as Button
	assert_not_null(back)
	assert_eq(back.text, "返回")
	assert_eq(back.position, Vector2(12.0, 8.0), "BtnBack 坐标")
	assert_eq(back.size.x, 84.0, "BtnBack 宽度")
	assert_true(back.size.y >= 34.0, "BtnBack 高度不小于 34")
	assert_eq(back.get_theme_font_size("font_size"), 14, "BtnBack 字号")
	var title := lab.find_child("LabTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "分件动作调试台 · 24 只")
	assert_eq(title.position, Vector2(104.0, 4.0))
	assert_eq(title.size, Vector2(316.0, 42.0))
	assert_eq(title.get_theme_font_size("font_size"), 22)
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT)
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_OUTLINE)
	var status := lab.find_child("LabStatus", true, false) as Label
	assert_not_null(status)
	assert_eq(status.position, Vector2(420.0, 6.0))
	assert_eq(status.size, Vector2(288.0, 38.0))
	assert_eq(status.get_theme_font_size("font_size"), 12)
	assert_eq(status.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	var controls := lab.find_child("ControlRow", true, false) as HBoxContainer
	assert_not_null(controls)
	assert_eq(controls.position, Vector2(12.0, 46.0))
	assert_eq(controls.size.x, 696.0)
	assert_eq(controls.get_theme_constant("separation"), 6)
	var replay := lab.find_child("BtnReplayAll", true, false) as Button
	var pause := lab.find_child("BtnPause", true, false) as Button
	var speed := lab.find_child("BtnSpeed", true, false) as Button
	assert_eq(replay.text, "重播全部")
	assert_eq(replay.custom_minimum_size, Vector2(96.0, 34.0))
	assert_eq(pause.text, "暂停")
	assert_eq(pause.custom_minimum_size, Vector2(70.0, 34.0))
	assert_eq(speed.text, "速度 1×")
	assert_eq(speed.custom_minimum_size, Vector2(92.0, 34.0))
	for btn in [replay, pause, speed]:
		assert_eq((btn as Button).get_theme_font_size("font_size"), 13, "控制行按钮字号 13")
	var hint := lab.find_child("LabHint", true, false) as Label
	assert_not_null(hint)
	assert_eq(hint.text, "UnitRig 分件实机 · 五态循环 / 单态循环")
	assert_eq(hint.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	var mode_row := lab.find_child("ModeRow", true, false) as HBoxContainer
	assert_eq(mode_row.position, Vector2(12.0, 84.0))
	assert_eq(mode_row.size.x, 696.0)
	assert_eq(mode_row.get_theme_constant("separation"), 5)
	var mode_title := lab.find_child("ModeLabel", true, false) as Label
	assert_eq(mode_title.text, "状态模式")
	for key in DebugMotionLabUi.MODES:
		var btn := lab.find_child("BtnMode_%s" % key, true, false) as Button
		assert_not_null(btn, "缺 BtnMode_%s" % key)
		assert_eq(btn.text, str(DebugMotionLabUi.MODE_SHORT[key]), "模式按钮文案")
		assert_eq(btn.get_theme_font_size("font_size"), 12)
	var families := lab.find_child("FamilyRow", true, false) as HBoxContainer
	assert_eq(families.position, Vector2(12.0, 118.0))
	assert_eq(families.size.x, 696.0)
	for key in DebugMotionLabUi.FAMILY_ORDER:
		var fam := lab.find_child("BtnFamily_%s" % key, true, false) as Button
		assert_not_null(fam, "缺 BtnFamily_%s" % key)
		assert_eq(fam.text, str(DebugMotionLabUi.FAMILY_SHORT[key]), "家族按钮文案")
		assert_eq(fam.get_theme_font_size("font_size"), 12)
	var footer := lab.find_child("LabFooter", true, false) as Label
	assert_not_null(footer)
	assert_eq(footer.text, "调试页 · 每格独立 UnitRig 循环演 idle/attack/skill/hit/faint · 仅用于查看分件动作")
	assert_eq(footer.position, Vector2(12.0, 1530.0))
	assert_eq(footer.size.x, 696.0)
	## 按钮接线：模式 / 家族 / 暂停 / 倍速 / 重播
	(lab.find_child("BtnMode_attack", true, false) as Button).pressed.emit()
	assert_eq(lab.mode(), "attack", "BtnMode_attack 接 set_mode")
	(lab.find_child("BtnFamily_ice", true, false) as Button).pressed.emit()
	assert_eq(lab.family(), "ice", "BtnFamily_ice 接 set_family")
	pause.pressed.emit()
	assert_true(lab.is_paused(), "BtnPause 接暂停")
	assert_eq(pause.text, "继续")
	pause.pressed.emit()
	assert_false(lab.is_paused(), "再点恢复")
	assert_eq(pause.text, "暂停")
	speed.pressed.emit()
	assert_eq(lab.speed(), 2.0, "BtnSpeed 接 set_speed")
	assert_eq(speed.text, "速度 2×")
	(lab.find_child("BtnFamily_all", true, false) as Button).pressed.emit()
	assert_eq(lab.family(), "all", "BtnFamily_all 恢复全部")
	lab.step_ms(200.0)
	assert_gt(lab.elapsed_of("otter_towel"), 100.0)
	replay.pressed.emit()
	assert_almost_eq(lab.elapsed_of("otter_towel"), 0.0, 0.001, "BtnReplayAll 接 replay_all")


func test_sync_controls_status_text_and_selected_styles() -> void:
	var lab = await _open_lab()
	lab._mode = "hit"
	lab._family = "fire"
	lab._speed = 2.0
	lab._paused = true
	DebugMotionLabUi._sync_controls(lab)
	assert_eq(lab._status_label.text, "2★ 无关 · 火 · 2× · hit", "状态摘要拼装")
	assert_eq(lab._btn_pause.text, "继续", "暂停态文案")
	assert_eq(lab._btn_speed.text, "速度 2×", "倍速文案")
	var primary_bg: Color = UiArt.button_styles("primary")["normal"].bg_color
	var paper_bg: Color = UiArt.button_styles("paper")["normal"].bg_color
	var hit_btn: Button = lab._btn_modes["hit"]
	var idle_btn: Button = lab._btn_modes["idle"]
	assert_eq(hit_btn.get_theme_stylebox("normal").bg_color, primary_bg, "当前模式按钮 primary")
	assert_eq(idle_btn.get_theme_stylebox("normal").bg_color, paper_bg, "其余模式按钮 paper")
	var fire_btn: Button = lab._btn_families["fire"]
	var water_btn: Button = lab._btn_families["water"]
	assert_eq(fire_btn.get_theme_stylebox("normal").bg_color, primary_bg, "当前家族按钮 primary")
	assert_eq(water_btn.get_theme_stylebox("normal").bg_color, paper_bg, "其余家族按钮 paper")
	assert_eq(hit_btn.get_theme_font_size("font_size"), 12, "模式按钮字号保持 12")
	lab._paused = false
	lab._mode = "cycle"
	lab._family = "all"
	lab._speed = 1.0
	DebugMotionLabUi._sync_controls(lab)
	assert_eq(lab._status_label.text, "2★ 无关 · 全部 · 1× · 五态循环")
	assert_eq(lab._btn_pause.text, "暂停")
	assert_eq(lab._btn_speed.text, "速度 1×")


func test_grid_cells_pad_rig_labels_and_grid_helpers() -> void:
	var lab = await _open_lab()
	var ids: Array = DebugMotionLabGrid._roster_ids()
	assert_eq(ids.size(), 24, "roster 24 只")
	assert_eq(lab.cell_count(), 24, "24 格由 _build_cells 建出")
	var first := lab.find_child("Cell_%s" % str(ids[0]), true, false)
	assert_not_null(first)
	assert_true(first is DebugMotionLabGrid.LabCell, "格子是 DebugMotionLabGrid.LabCell")
	assert_eq((first as Control).position, Vector2(12.0, 158.0), "首格坐标")
	var last := lab.find_child("Cell_%s" % str(ids[23]), true, false) as Control
	assert_eq(last.position, Vector2(540.0, 1298.0), "末格坐标")
	var pad := first.find_child("Pad", true, false) as Control
	assert_not_null(pad, "PadArt 子节点随迁")
	assert_eq(pad.name, "Pad")
	assert_eq(pad.size, Vector2(168.0, 146.0), "草地垫尺寸")
	var sprite := first.find_child("Sprite", true, false) as TextureRect
	assert_eq(sprite.size, Vector2(104.0, 104.0))
	assert_eq(sprite.name, "Sprite")
	assert_not_null(lab.rig_for(str(ids[0])), "UnitRig 挂载")
	var lbl_unit := first.find_child("LblUnit", true, false) as Label
	var lbl_skill := first.find_child("LblSkill", true, false) as Label
	var lbl_family := first.find_child("LblFamily", true, false) as Label
	var lbl_state := first.find_child("LblState", true, false) as Label
	assert_eq(lbl_unit.position, Vector2(4.0, 145.0))
	assert_eq(lbl_unit.size.x, 160.0)
	assert_eq(lbl_unit.get_theme_font_size("font_size"), 15)
	assert_eq(lbl_unit.get_theme_color("font_color"), UiArt.COL_OUTLINE)
	assert_eq(lbl_skill.position, Vector2(4.0, 164.0))
	assert_eq(lbl_skill.size.x, 160.0)
	assert_eq(lbl_skill.get_theme_font_size("font_size"), 11)
	assert_eq(lbl_family.position, Vector2(4.0, 180.0))
	assert_eq(lbl_family.size.x, 160.0)
	assert_eq(lbl_state.position, Vector2(4.0, 196.0))
	assert_eq(lbl_state.size.x, 160.0)
	assert_true(lbl_state.clip_text, "状态行裁字")
	assert_string_contains(lbl_state.text, "idle 待机", "状态行文案基线")
	var info: Dictionary = lab.cell_info(str(ids[0]))
	var fam_color: Color = info.get("family_color", Color.BLACK)
	assert_eq(lbl_family.get_theme_color("font_color"), fam_color.darkened(0.42), "家族行配色")
	## grid helper 直调
	var durations: Dictionary = DebugMotionLabGrid._anim_durations("otter_towel")
	assert_eq(float(durations.get("idle", 0.0)), 900.0, "idle 展示时长 900ms")
	for key in ["attack", "skill", "hit", "faint"]:
		assert_gt(float(durations.get(key, 0.0)), 0.0, "%s 时长 > 0" % key)
	assert_eq(DebugMotionLabGrid._read_json(ROSTER_PATH).get("units", []).size(), 24)
	assert_eq(DebugMotionLabGrid._read_json("res://data/__missing__.json"), {}, "缺失 JSON 回落 {}")
	var existing := lab.find_child("Cell_otter_towel", true, false)
	lab.remove_child(existing)
	var cell := DebugMotionLabGrid._make_cell(lab, "otter_towel", 23)
	assert_true(cell is DebugMotionLabGrid.LabCell)
	assert_eq(cell.name, "Cell_otter_towel", "格节点名按 unit_id")
	assert_eq(cell.position, Vector2(12.0 + 3.0 * 176.0, 158.0 + 5.0 * 228.0), "格位坐标")
	assert_eq(str(cell.info.get("unit_id", "")), "otter_towel")
	assert_eq(int(cell.info.get("hold_ms", 0)), 500, "faint hold 500ms")
	assert_true(cell.visible)
	cell.free()
	lab.add_child(existing)


func test_constant_aliases_same_source() -> void:
	var host_script: Script = HOST_SCRIPT
	var ui_script: Script = UI_SCRIPT
	var grid_script: Script = GRID_SCRIPT
	var host_consts: Dictionary = host_script.get_script_constant_map()
	var ui_consts: Dictionary = ui_script.get_script_constant_map()
	var grid_consts: Dictionary = grid_script.get_script_constant_map()
	for key in [
		"FAMILY_ORDER",
		"FAMILY_SHORT",
		"FAMILY_TAG",
		"FAMILY_COLOR",
		"MODES",
		"MODE_SHORT",
		"COLS",
		"ROWS",
		"CELL_W",
		"CELL_H",
		"CELL_GAP",
		"CELL_SIZE",
		"MARGIN_X",
		"GRID_TOP",
		"TOKEN_OFFSET",
		"TOKEN_PX",
		"IDLE_SHOW_MS",
		"FAINT_HOLD_MS",
		"STAR_NOTE",
		"SPEED_X2",
	]:
		assert_eq(host_consts.get(key), ui_consts.get(key), "宿主常量别名同源：%s" % key)
	for key in ["ROSTER_PATH", "UNITS_DIR", "SKILLS_DIR", "VFX_DIR"]:
		assert_eq(host_consts.get(key), grid_consts.get(key), "路径常量别名同源：%s" % key)
	for key in [
		"FAMILY_TAG",
		"FAMILY_COLOR",
		"COLS",
		"CELL_W",
		"CELL_H",
		"CELL_GAP",
		"CELL_SIZE",
		"MARGIN_X",
		"GRID_TOP",
		"TOKEN_OFFSET",
		"TOKEN_PX",
		"IDLE_SHOW_MS",
		"FAINT_HOLD_MS",
	]:
		assert_eq(grid_consts.get(key), ui_consts.get(key), "grid 常量同源：%s" % key)
	assert_eq((ui_consts.get("FAMILY_ORDER") as Array).size(), 9, "9 个家族项含 all")
	assert_eq(ui_consts.get("CELL_SIZE"), Vector2(168.0, 220.0))
	assert_eq(ui_consts.get("SPEED_X2"), 2.0)
	assert_eq(ui_consts.get("STAR_NOTE"), "2★ 无关")
	assert_eq((ui_consts.get("FAMILY_SHORT") as Dictionary).get("water"), "水")
	assert_eq((ui_consts.get("MODE_SHORT") as Dictionary).get("cycle"), "五态循环")
	assert_true(grid_consts.has("LabCell"), "LabCell 随迁到 DebugMotionLabGrid")
	assert_true(grid_consts.has("PadArt"), "PadArt 随迁到 DebugMotionLabGrid")


func test_thin_delegates_same_source_and_public_interface_kept() -> void:
	var lab = await _open_lab()
	for kept in [
		"_make_label",
		"_make_button",
		"_make_row_button",
		"_build_ui",
		"_add_footer",
		"_sync_controls",
		"_build_cells",
		"_make_cell",
		"_anim_durations",
		"_roster_ids",
		"_read_json",
	]:
		assert_true(lab.has_method(kept), "DebugMotionLab.%s 保留薄委托" % kept)
	for pub in [
		"cell_count",
		"cell_unit_ids",
		"visible_cells",
		"cell_info",
		"rig_for",
		"state_of",
		"elapsed_of",
		"mode",
		"family",
		"speed",
		"is_paused",
		"set_mode",
		"set_family",
		"replay_all",
		"set_paused",
		"set_speed",
		"step_ms",
	]:
		assert_true(lab.has_method(pub), "DebugMotionLab.%s 测试接口保留" % pub)
	assert_eq(lab._roster_ids(), DebugMotionLabGrid._roster_ids(), "_roster_ids 薄委托同源")
	assert_eq(
		lab._anim_durations("otter_towel"),
		DebugMotionLabGrid._anim_durations("otter_towel"),
		"_anim_durations 薄委托同源"
	)
	assert_eq(
		lab._read_json(ROSTER_PATH), DebugMotionLabGrid._read_json(ROSTER_PATH), "_read_json 薄委托同源"
	)
	var tmp_btn: Button = lab._make_button("TmpBtn", "点我", "paper")
	assert_eq(tmp_btn.name, "TmpBtn")
	assert_eq(tmp_btn.text, "点我")
	assert_eq(tmp_btn.focus_mode, Control.FOCUS_NONE)
	assert_eq(tmp_btn.mouse_filter, Control.MOUSE_FILTER_STOP)
	tmp_btn.free()
	var row := HBoxContainer.new()
	lab.add_child(row)
	var row_btn: Button = lab._make_row_button(row, "TmpRowBtn", "行按钮", "paper", 30.0)
	assert_eq(row_btn.name, "TmpRowBtn")
	assert_eq(row_btn.custom_minimum_size, Vector2(0.0, 30.0))
	assert_eq(row_btn.get_parent(), row)
	row.free()
	var lbl: Label = lab._make_label(
		lab, "TmpLbl", "文本", Vector2(1.0, 2.0), Vector2(10.0, 20.0), 13, Color.RED
	)
	assert_eq(lbl.text, "文本")
	assert_eq(lbl.position, Vector2(1.0, 2.0))
	assert_true(lbl.size.x >= 10.0 and lbl.size.y >= 20.0, "Label 尺寸不小于请求值")
	assert_eq(lbl.get_theme_font_size("font_size"), 13)
	assert_eq(lbl.get_theme_color("font_color"), Color.RED)
	assert_eq(lbl.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	lbl.free()
	var existing_cell := lab.find_child("Cell_otter_towel", true, false)
	lab.remove_child(existing_cell)
	var built: DebugMotionLabGrid.LabCell = lab._make_cell("otter_towel", 0)
	assert_true(built is DebugMotionLabGrid.LabCell, "_make_cell 薄委托同源")
	assert_eq(built.name, "Cell_otter_towel")
	assert_eq(built.position, Vector2(12.0, 158.0))
	built.free()
	lab.add_child(existing_cell)
	for method_name in [
		"_make_label",
		"_make_button",
		"_make_row_button",
		"_build_ui",
		"_add_footer",
		"_sync_controls",
	]:
		assert_true(
			_is_static_method(UI_SCRIPT, method_name), "DebugMotionLabUi.%s 全 static" % method_name
		)
	for method_name in [
		"_build_cells",
		"_make_cell",
		"_anim_durations",
		"_roster_ids",
		"_read_json",
	]:
		assert_true(
			_is_static_method(GRID_SCRIPT, method_name),
			"DebugMotionLabGrid.%s 全 static" % method_name
		)


func test_source_contract_line_counts_and_no_reverse_refs() -> void:
	var host_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_motion_lab.gd")
	)
	var ui_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_motion_lab_ui.gd")
	)
	var grid_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_motion_lab_grid.gd")
	)
	assert_ne(host_src, "", "读到宿主源码")
	assert_ne(ui_src, "", "读到 UI helper 源码")
	assert_ne(grid_src, "", "读到格栅 helper 源码")
	var host_lines: int = host_src.split("\n").size()
	var ui_lines: int = ui_src.split("\n").size()
	var grid_lines: int = grid_src.split("\n").size()
	assert_true(host_lines <= 320, "debug_motion_lab.gd 应 ≤320 行（现 %d）" % host_lines)
	assert_true(ui_lines <= 260, "debug_motion_lab_ui.gd 应 ≤260 行（现 %d）" % ui_lines)
	assert_true(grid_lines <= 300, "debug_motion_lab_grid.gd 应 ≤300 行（现 %d）" % grid_lines)
	for gone in [
		"PaperBg",
		"BtnMode_%s",
		"BtnFamily_%s",
		"LabStatus",
		"ControlRow",
		"LabFooter",
		"class LabCell",
		"class PadArt",
		"Cell_%s",
		"LblUnit",
		"draw_circle(Vector2(58.5",
		"Label.new()",
		"Button.new()",
		"ColorRect.new()",
		"UnitRig.attach",
		"UiArt.style_button",
		"GameAssets.json",
	]:
		assert_false(host_src.contains(gone), "迁出实现不应留在宿主：%s" % gone)
	for delegate in [
		"DebugMotionLabUi._build_ui(self)",
		"DebugMotionLabUi._add_footer(self)",
		"DebugMotionLabUi._sync_controls(self)",
		"DebugMotionLabGrid._build_cells(self)",
		"DebugMotionLabGrid._make_cell(self, unit_id, index)",
		"DebugMotionLabGrid._anim_durations(unit_id)",
		"DebugMotionLabGrid._roster_ids()",
		"DebugMotionLabGrid._read_json(path)",
	]:
		assert_true(host_src.contains(delegate), "宿主应委托：%s" % delegate)
	for src in [ui_src, grid_src]:
		assert_false(src.contains("extends BaseScene"), "helper 不继承 BaseScene")
		assert_false(
			src.contains('preload("res://view/debug/debug_motion_lab.gd'), "helper 不反向引用宿主脚本"
		)
	assert_false(ui_src.contains("DebugMotionLabGrid"), "DebugMotionLabUi 不引用格栅块")
	assert_true(grid_src.contains("DebugMotionLabUi."), "DebugMotionLabGrid 单向复用 UI 常量")
	for src in [ui_src, grid_src]:
		for line in src.split("\n"):
			assert_false(
				line.begins_with("func "), "helper 全部函数须 static：%s" % line.strip_edges().left(40)
			)
