extends GutTest

## view/debug/debug_vfx_lab_ui.gd（DebugVfxLabUi：UI 构造块）与
## view/debug/debug_vfx_lab_grid.gd（DebugVfxLabGrid：格栅 + 特效循环块 + LabCell / PadArt）
## 直测 + DebugVfxLab 薄委托 / 常量别名 / 源码契约。
## 从 view/debug/debug_vfx_lab.gd 原样迁出：节点名 / 坐标 / 文案 / 配色 / 信号接线不变。

const DEBUG_LAB := preload("res://view/debug/debug_vfx_lab.tscn")
const HOST_SCRIPT := preload("res://view/debug/debug_vfx_lab.gd")
const UI_SCRIPT := preload("res://view/debug/debug_vfx_lab_ui.gd")
const GRID_SCRIPT := preload("res://view/debug/debug_vfx_lab_grid.gd")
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
	assert_not_null(back, "BtnBack 已建")
	assert_eq(back.text, "返回")
	assert_eq(back.position, Vector2(12.0, 14.0), "BtnBack 坐标")
	assert_eq(back.size.x, 84.0, "BtnBack 宽")
	assert_true(back.size.y >= 40.0, "BtnBack 高不小于 40")
	assert_eq(back.custom_minimum_size, Vector2(84.0, 40.0))
	var title := lab.find_child("LabTitle", true, false) as Label
	assert_not_null(title)
	assert_eq(title.text, "技能特效调试台 · 24 只")
	assert_eq(title.position, Vector2(104.0, 10.0))
	assert_eq(title.size, Vector2(364.0, 44.0))
	assert_eq(title.get_theme_font_size("font_size"), 24)
	assert_eq(title.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT)
	assert_eq(title.get_theme_color("font_color"), UiArt.COL_OUTLINE)
	var status := lab.find_child("LabStatus", true, false) as Label
	assert_not_null(status)
	assert_eq(status.position, Vector2(470.0, 14.0))
	assert_eq(status.size, Vector2(238.0, 36.0))
	assert_eq(status.get_theme_font_size("font_size"), 13)
	assert_eq(status.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	assert_eq(status.get_theme_color("font_color"), UiArt.COL_WOOD_DK)
	assert_eq(status.text, "2★ · 全部 · 1×", "默认状态摘要")
	var controls := lab.find_child("ControlRow", true, false) as HBoxContainer
	assert_not_null(controls)
	assert_eq(controls.position, Vector2(12.0, 62.0))
	assert_eq(controls.size.x, 696.0)
	assert_true(controls.size.y >= 42.0, "ControlRow 高不小于 42")
	assert_eq(controls.get_theme_constant("separation"), 8)
	var replay := lab.find_child("BtnReplayAll", true, false) as Button
	var pause := lab.find_child("BtnPause", true, false) as Button
	var speed := lab.find_child("BtnSpeed", true, false) as Button
	assert_eq(replay.text, "重播全部")
	assert_eq(pause.text, "暂停")
	assert_eq(speed.text, "速度 1×")
	for btn in [replay, pause, speed]:
		assert_eq((btn as Button).custom_minimum_size, Vector2(0.0, 40.0))
		assert_eq((btn as Button).focus_mode, Control.FOCUS_NONE)
	var spacer := controls.find_child("Spacer", true, false) as Control
	assert_not_null(spacer, "Spacer 占位")
	assert_eq(spacer.size_flags_horizontal, Control.SIZE_EXPAND_FILL)
	var star_label := controls.find_child("StarLabel", true, false) as Label
	assert_not_null(star_label)
	assert_eq(star_label.text, "星级")
	assert_eq(star_label.get_theme_font_size("font_size"), 13)
	for value in DebugVfxLabUi.STARS:
		var star_btn := lab.find_child("BtnStar%d" % int(value), true, false) as Button
		assert_not_null(star_btn, "缺 BtnStar%d" % int(value))
		assert_eq(star_btn.text, "%d★" % int(value))
	var families := lab.find_child("FamilyRow", true, false) as HBoxContainer
	assert_not_null(families)
	assert_eq(families.position, Vector2(12.0, 110.0))
	assert_eq(families.size, Vector2(696.0, 44.0))
	assert_eq(families.get_theme_constant("separation"), 6)
	for key in DebugVfxLabUi.FAMILY_ORDER:
		var fam := lab.find_child("BtnFamily_%s" % key, true, false) as Button
		assert_not_null(fam, "缺 BtnFamily_%s" % key)
		assert_eq(fam.text, str(DebugVfxLabUi.FAMILY_SHORT[key]), "家族按钮文案")
		assert_eq(fam.size_flags_horizontal, Control.SIZE_EXPAND_FILL)
	var footer := lab.find_child("LabFooter", true, false) as Label
	assert_not_null(footer)
	assert_eq(footer.text, "调试页 · 每格循环播放该棋子的技能元素特效 · 仅用于查看效果")
	assert_eq(footer.position, Vector2(12.0, 1528.0))
	assert_eq(footer.size.x, 696.0)
	assert_true(footer.size.y >= 20.0, "页脚高不小于 20")
	assert_eq(footer.get_theme_font_size("font_size"), 11)
	assert_eq(footer.get_theme_color("font_color"), UiArt.COL_GREY)
	var overlay := lab.find_child("VfxOverlay", true, false) as Node2D
	assert_not_null(overlay, "VfxOverlay 由 _add_overlay 建出")
	assert_eq(overlay.position, Vector2.ZERO)
	## 按钮接线：重播 / 暂停 / 倍速 / 星级 / 家族
	pause.pressed.emit()
	assert_true(lab.is_paused(), "BtnPause 接暂停")
	assert_eq(pause.text, "继续")
	pause.pressed.emit()
	assert_false(lab.is_paused())
	assert_eq(pause.text, "暂停")
	speed.pressed.emit()
	assert_eq(lab.speed(), 2.0, "BtnSpeed 接 set_speed")
	assert_eq(speed.text, "速度 2×")
	(lab.find_child("BtnStar3", true, false) as Button).pressed.emit()
	assert_eq(lab.star(), 3, "BtnStar3 接 set_star")
	(lab.find_child("BtnFamily_water", true, false) as Button).pressed.emit()
	assert_eq(lab.family(), "water", "BtnFamily_water 接 set_family")
	assert_eq(status.text, "3★ · 水 · 2×")
	(lab.find_child("BtnFamily_all", true, false) as Button).pressed.emit()
	assert_eq(lab.family(), "all")
	lab.step_ms(50.0)
	(lab.find_child("BtnReplayAll", true, false) as Button).pressed.emit()
	assert_almost_eq(lab.effect_for("otter_towel")._age, 0.0, 0.0001, "BtnReplayAll 接 replay_all")


func test_sync_controls_status_text_and_selected_styles() -> void:
	var lab = await _open_lab()
	lab._star = 3
	lab._family = "fire"
	lab._speed = 2.0
	lab._paused = true
	DebugVfxLabUi._sync_controls(lab)
	assert_eq(lab._status_label.text, "3★ · 火 · 2×", "状态摘要拼装")
	assert_eq(lab._btn_pause.text, "继续", "暂停态文案")
	assert_eq(lab._btn_speed.text, "速度 2×", "倍速文案")
	var primary_bg: Color = UiArt.button_styles("primary")["normal"].bg_color
	var paper_bg: Color = UiArt.button_styles("paper")["normal"].bg_color
	var star3_btn: Button = lab._btn_stars[3]
	var star1_btn: Button = lab._btn_stars[1]
	assert_eq(star3_btn.get_theme_stylebox("normal").bg_color, primary_bg, "当前星级按钮 primary")
	assert_eq(star1_btn.get_theme_stylebox("normal").bg_color, paper_bg, "其余星级按钮 paper")
	var fire_btn: Button = lab._btn_families["fire"]
	var water_btn: Button = lab._btn_families["water"]
	assert_eq(fire_btn.get_theme_stylebox("normal").bg_color, primary_bg, "当前家族按钮 primary")
	assert_eq(water_btn.get_theme_stylebox("normal").bg_color, paper_bg, "其余家族按钮 paper")
	assert_eq(fire_btn.get_theme_font_size("font_size"), 14, "家族按钮字号保持 14")
	lab._star = 2
	lab._family = "all"
	lab._speed = 1.0
	lab._paused = false
	DebugVfxLabUi._sync_controls(lab)
	assert_eq(lab._status_label.text, "2★ · 全部 · 1×")
	assert_eq(lab._btn_pause.text, "暂停")
	assert_eq(lab._btn_speed.text, "速度 1×")


func test_grid_cells_effect_lifecycle_and_grid_helpers() -> void:
	var lab = await _open_lab()
	var ids: Array = DebugVfxLabGrid._roster_ids()
	assert_eq(ids.size(), 24, "roster 24 只")
	assert_eq(lab.cell_count(), 24, "24 格由 _build_cells 建出")
	var first := lab.find_child("Cell_%s" % str(ids[0]), true, false)
	assert_not_null(first)
	assert_true(first is DebugVfxLabGrid.LabCell, "格子是 DebugVfxLabGrid.LabCell")
	assert_eq((first as Control).position, Vector2(12.0, 158.0), "首格坐标")
	var last := lab.find_child("Cell_%s" % str(ids[23]), true, false) as Control
	assert_eq(last.position, Vector2(540.0, 1298.0), "末格坐标")
	var pad := first.find_child("Pad", true, false) as Control
	assert_not_null(pad, "PadArt 子节点随迁")
	assert_eq(pad.size, Vector2(168.0, 146.0), "草地垫尺寸")
	var lbl_unit := first.find_child("LblUnit", true, false) as Label
	var lbl_skill := first.find_child("LblSkill", true, false) as Label
	var lbl_family := first.find_child("LblFamily", true, false) as Label
	assert_eq(lbl_unit.position, Vector2(4.0, 152.0))
	assert_eq(lbl_unit.size.x, 160.0)
	assert_true(lbl_unit.size.y >= 22.0, "棋子名行高不小于 22")
	assert_eq(lbl_unit.get_theme_font_size("font_size"), 16)
	assert_eq(lbl_unit.get_theme_color("font_color"), UiArt.COL_OUTLINE)
	assert_eq(lbl_skill.position, Vector2(4.0, 172.0))
	assert_eq(lbl_skill.size.x, 160.0)
	assert_true(lbl_skill.size.y >= 19.0, "技能名行高不小于 19")
	assert_eq(lbl_skill.get_theme_font_size("font_size"), 12)
	assert_eq(lbl_family.position, Vector2(4.0, 190.0))
	assert_eq(lbl_family.size.x, 160.0)
	assert_true(lbl_family.size.y >= 18.0, "家族行高度不小于请求值")
	assert_eq(lbl_family.get_theme_font_size("font_size"), 11)
	var info: Dictionary = lab.cell_info(str(ids[0]))
	var fam_color: Color = info.get("family_color", Color.BLACK)
	assert_eq(lbl_family.get_theme_color("font_color"), fam_color.darkened(0.32), "家族行配色")
	## grid helper 直调
	assert_eq(DebugVfxLabGrid._read_json(ROSTER_PATH).get("units", []).size(), 24)
	assert_eq(DebugVfxLabGrid._read_json("res://data/__missing__.json"), {}, "缺失 JSON 回落 {}")
	var existing := lab.find_child("Cell_otter_towel", true, false)
	lab.remove_child(existing)
	var cell: DebugVfxLabGrid.LabCell = DebugVfxLabGrid._make_cell(lab, "otter_towel", 23)
	assert_eq(cell.name, "Cell_otter_towel", "格节点名按 unit_id")
	assert_eq(cell.position, Vector2(12.0 + 3.0 * 176.0, 158.0 + 5.0 * 228.0), "格位坐标")
	assert_eq(str(cell.info.get("unit_id", "")), "otter_towel")
	assert_eq(cell.center, cell.position + DebugVfxLabUi.TOKEN_OFFSET, "棋子中心")
	assert_true(cell.visible)
	## 特效生成 / 推进 / 姿势 / 回收 块直调
	lab.set_paused(true)
	var center_before := cell.center
	DebugVfxLabGrid._spawn_effect(lab, cell)
	assert_true(cell.effect is VfxEffect, "_spawn_effect 建特效")
	assert_eq(cell.effect.kind, str(cell.info.get("vfx_id", "")))
	assert_eq(int(cell.total_ms), VfxRecipe.total_ms(cell.effect.recipe), "total_ms 取配方")
	assert_gt(int(cell.total_ms), 0)
	assert_eq(cell.effect.get_parent(), lab._overlay, "特效挂在 overlay 下")
	DebugVfxLabGrid._advance_cell(lab, cell, 180.0)
	assert_almost_eq(cell.age_ms, 180.0, 0.0001, "_advance_cell 推进时间轴")
	assert_almost_eq(cell.effect._age, 0.18, 0.0001, "_pose 落 _age")
	DebugVfxLabGrid._advance_cell(lab, cell, float(cell.total_ms) - 180.0 + 1.0)
	assert_null(cell.effect, "超时后回收特效")
	DebugVfxLabGrid._advance_cell(lab, cell, 450.0)
	assert_not_null(cell.effect, "停 450ms 后重播")
	assert_eq(cell.center, center_before, "重播不改格子中心")
	var eff: VfxEffect = cell.effect
	DebugVfxLabGrid._drop_effect(cell)
	assert_null(cell.effect, "_drop_effect 立即清引用并回收")
	assert_false(is_instance_valid(eff), "特效节点已 free")
	DebugVfxLabGrid._spawn_effect(lab, cell)
	DebugVfxLabGrid._drop_all_effects(lab)
	assert_eq(lab.effect_count(), 0, "_drop_all_effects 清空全部格特效")
	assert_almost_eq(cell.age_ms, 0.0, 0.0001)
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
		"STARS",
		"SPEED_X2",
		"COLS",
		"ROWS",
		"CELL_W",
		"CELL_H",
		"CELL_GAP",
		"CELL_SIZE",
		"MARGIN_X",
		"GRID_TOP",
		"TOKEN_OFFSET",
		"CAST_OFFSET_X",
		"REPLAY_DELAY_MS",
		"DEFAULT_STAR",
	]:
		assert_eq(host_consts.get(key), ui_consts.get(key), "宿主常量别名同源：%s" % key)
	for key in ["ROSTER_PATH", "UNITS_DIR", "SKILLS_DIR", "VFX_DIR", "DIRECTED"]:
		assert_eq(host_consts.get(key), grid_consts.get(key), "路径/定向常量别名同源：%s" % key)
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
		"CAST_OFFSET_X",
		"REPLAY_DELAY_MS",
	]:
		assert_eq(grid_consts.get(key), ui_consts.get(key), "grid 常量同源：%s" % key)
	assert_eq((ui_consts.get("FAMILY_ORDER") as Array).size(), 9, "9 个家族项含 all")
	assert_eq(ui_consts.get("CELL_SIZE"), Vector2(168.0, 220.0))
	assert_eq(ui_consts.get("STARS"), [1, 2, 3])
	assert_eq(ui_consts.get("DEFAULT_STAR"), 2)
	assert_eq(ui_consts.get("SPEED_X2"), 2.0)
	assert_eq(ui_consts.get("REPLAY_DELAY_MS"), 450.0)
	assert_eq((ui_consts.get("FAMILY_SHORT") as Dictionary).get("water"), "水")
	assert_eq(grid_consts.get("DIRECTED"), ["wet_towel", "yawn", "chorus_distract"])
	assert_true(grid_consts.has("LabCell"), "LabCell 随迁到 DebugVfxLabGrid")
	assert_true(grid_consts.has("PadArt"), "PadArt 随迁到 DebugVfxLabGrid")


func test_thin_delegates_same_source_and_public_interface_kept() -> void:
	var lab = await _open_lab()
	for kept in [
		"_make_label",
		"_make_button",
		"_make_row_button",
		"_build_ui",
		"_add_overlay",
		"_add_footer",
		"_sync_controls",
		"_build_cells",
		"_make_cell",
		"_roster_ids",
		"_read_json",
		"_apply_family_visibility",
		"_advance",
		"_advance_cell",
		"_spawn_effect",
		"_pose",
		"_drop_effect",
		"_drop_all_effects",
	]:
		assert_true(lab.has_method(kept), "DebugVfxLab.%s 保留薄委托" % kept)
	for pub in [
		"cell_count",
		"cell_unit_ids",
		"visible_cells",
		"effect_count",
		"cell_info",
		"effect_for",
		"star",
		"family",
		"speed",
		"is_paused",
		"set_star",
		"set_family",
		"replay_all",
		"set_paused",
		"set_speed",
		"step_ms",
	]:
		assert_true(lab.has_method(pub), "DebugVfxLab.%s 测试接口保留" % pub)
	assert_eq(lab._roster_ids(), DebugVfxLabGrid._roster_ids(), "_roster_ids 薄委托同源")
	assert_eq(
		lab._read_json(ROSTER_PATH), DebugVfxLabGrid._read_json(ROSTER_PATH), "_read_json 薄委托同源"
	)
	var tmp_btn: Button = lab._make_button("TmpBtn", "点我", "paper")
	assert_eq(tmp_btn.name, "TmpBtn")
	assert_eq(tmp_btn.text, "点我")
	assert_eq(tmp_btn.focus_mode, Control.FOCUS_NONE)
	assert_eq(tmp_btn.mouse_filter, Control.MOUSE_FILTER_STOP)
	tmp_btn.free()
	var row := HBoxContainer.new()
	lab.add_child(row)
	var row_btn: Button = lab._make_row_button(row, "TmpRowBtn", "行按钮", "paper")
	assert_eq(row_btn.name, "TmpRowBtn")
	assert_eq(row_btn.custom_minimum_size, Vector2(0.0, 40.0))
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
	var built: DebugVfxLabGrid.LabCell = lab._make_cell("otter_towel", 0)
	assert_true(built is DebugVfxLabGrid.LabCell, "_make_cell 薄委托同源")
	assert_eq(built.name, "Cell_otter_towel")
	assert_eq(built.position, Vector2(12.0, 158.0))
	lab._spawn_effect(built)
	assert_not_null(built.effect, "_spawn_effect 薄委托同源")
	lab._advance_cell(built, 100.0)
	assert_almost_eq(built.age_ms, 100.0, 0.0001, "_advance_cell 薄委托同源")
	lab._pose(built)
	assert_almost_eq(built.effect._age, 0.1, 0.0001, "_pose 薄委托同源")
	lab._drop_effect(built)
	assert_null(built.effect, "_drop_effect 薄委托同源")
	built.free()
	lab.add_child(existing_cell)
	for method_name in [
		"_make_label",
		"_make_button",
		"_make_row_button",
		"_build_ui",
		"_add_overlay",
		"_add_footer",
		"_sync_controls",
	]:
		assert_true(
			_is_static_method(UI_SCRIPT, method_name), "DebugVfxLabUi.%s 全 static" % method_name
		)
	for method_name in [
		"_build_cells",
		"_make_cell",
		"_roster_ids",
		"_read_json",
		"_apply_family_visibility",
		"_advance",
		"_advance_cell",
		"_spawn_effect",
		"_pose",
		"_drop_effect",
		"_drop_all_effects",
	]:
		assert_true(
			_is_static_method(GRID_SCRIPT, method_name), "DebugVfxLabGrid.%s 全 static" % method_name
		)


func test_source_contract_line_counts_and_no_reverse_refs() -> void:
	var host_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_vfx_lab.gd")
	)
	var ui_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_vfx_lab_ui.gd")
	)
	var grid_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/debug/debug_vfx_lab_grid.gd")
	)
	assert_ne(host_src, "", "读到宿主源码")
	assert_ne(ui_src, "", "读到 UI helper 源码")
	assert_ne(grid_src, "", "读到格栅 helper 源码")
	var host_lines: int = host_src.split("\n").size()
	var ui_lines: int = ui_src.split("\n").size()
	var grid_lines: int = grid_src.split("\n").size()
	assert_true(host_lines <= 320, "debug_vfx_lab.gd 应 ≤320 行（现 %d）" % host_lines)
	assert_true(ui_lines <= 260, "debug_vfx_lab_ui.gd 应 ≤260 行（现 %d）" % ui_lines)
	assert_true(grid_lines <= 320, "debug_vfx_lab_grid.gd 应 ≤320 行（现 %d）" % grid_lines)
	for gone in [
		"PaperBg",
		"BtnStar_",
		"BtnFamily_%s",
		"LabStatus",
		"ControlRow",
		"LabFooter",
		"VfxOverlay",
		"class LabCell",
		"class PadArt",
		"Cell_%s",
		"LblUnit",
		"draw_circle(Vector2(58.5",
		"Label.new()",
		"Button.new()",
		"ColorRect.new()",
		"HBoxContainer.new()",
		"Node2D.new()",
		"VfxEffect.new()",
		"UiArt.style_button",
		"GameAssets.json",
	]:
		assert_false(host_src.contains(gone), "迁出实现不应留在宿主：%s" % gone)
	for delegate in [
		"DebugVfxLabUi._build_ui(self)",
		"DebugVfxLabUi._add_overlay(self)",
		"DebugVfxLabUi._add_footer(self)",
		"DebugVfxLabUi._sync_controls(self)",
		"DebugVfxLabGrid._build_cells(self)",
		"DebugVfxLabGrid._make_cell(self, unit_id, index)",
		"DebugVfxLabGrid._roster_ids()",
		"DebugVfxLabGrid._read_json(path)",
		"DebugVfxLabGrid._apply_family_visibility(self)",
		"DebugVfxLabGrid._advance(self, ms)",
		"DebugVfxLabGrid._advance_cell(self, cell, ms)",
		"DebugVfxLabGrid._spawn_effect(self, cell)",
		"DebugVfxLabGrid._pose(cell)",
		"DebugVfxLabGrid._drop_effect(cell)",
		"DebugVfxLabGrid._drop_all_effects(self)",
	]:
		assert_true(host_src.contains(delegate), "宿主应委托：%s" % delegate)
	for src in [ui_src, grid_src]:
		assert_false(src.contains("extends BaseScene"), "helper 不继承 BaseScene")
		assert_false(src.contains('preload("res://view/debug/debug_vfx_lab.gd'), "helper 不反向引用宿主脚本")
	assert_false(ui_src.contains("DebugVfxLabGrid"), "DebugVfxLabUi 不引用格栅块")
	assert_true(grid_src.contains("DebugVfxLabUi."), "DebugVfxLabGrid 单向复用 UI 常量")
	for src in [ui_src, grid_src]:
		for line in src.split("\n"):
			assert_false(
				line.begins_with("func "), "helper 全部函数须 static：%s" % line.strip_edges().left(40)
			)
