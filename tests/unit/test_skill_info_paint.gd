extends GutTest

## view/skill_info_paint.gd（SkillInfoPaint：技能说明浮层正文绘制 / 富文本块）直测
## + SkillInfoPanelView 6 个同名薄委托 / 源码契约。
## 从 view/skill_info_panel_view.gd 原样迁出：节点名 / 文案 key / 配色 / 字号 /
## 富文本关键词着色逐字不变，不新增 public 入口。

const PAINT_SCRIPT := preload("res://view/skill_info_paint.gd")
const VIEW_SCRIPT := preload("res://view/skill_info_panel_view.gd")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _has_static_method(script: GDScript, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return int(m.get("flags", 0)) & METHOD_FLAG_STATIC != 0
	return false


func _has_method(script: GDScript, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


func _wc_lines(src: String) -> int:
	return src.count("\n")


func _code_lines(src: String) -> String:
	## 去掉整行注释（`##` / `#`）后的非注释源码：用来判「不反向引用」不被文档注释误伤。
	var out: PackedStringArray = PackedStringArray()
	for line in src.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		out.append(line)
	return "\n".join(out)


func _new_panel() -> SkillInfoPanel:
	var panel := SkillInfoPanel.new()
	add_child_autofree(panel)
	return panel


func _model() -> Dictionary:
	return {
		"unit_id": "otter_towel",
		"name": "水獭毛巾",
		"star": 2,
		"rarity_label": "常见",
		"row_label": "前排",
		"price": 2,
		"atk": 2,
		"hp": 5,
		"stat_ladder":
		[
			{"star": 1, "atk": 2, "hp": 5},
			{"star": 2, "atk": 4, "hp": 8},
		],
		"skill_name": "湿毛巾",
		"skill_trigger": "回合开始",
		"skill_body": "造成 3 点伤害，当前伤害 4。治疗 1 点生命，犯困 1 拍。",
		"star2": "技能演出升级",
		"star3": "毛巾来回甩两次",
		"habits":
		[
			{
				"id": "fluffy",
				"name": "毛茸茸",
				"tier2": "受击时掉毛",
				"progress": {"count": 1, "first_need": 2, "active_tier": 0},
			},
		],
		"item_name": "公园长椅",
		"item_summary": "开场获得护盾",
		"item_cost": "生命 -1",
	}


func _texts(root: Node) -> Array:
	var out: Array = []
	for c in root.get_children():
		if c is Label:
			out.append((c as Label).text)
		out.append_array(_texts(c))
	return out


func _find_rich(root: Node) -> RichTextLabel:
	for c in root.get_children():
		if c is RichTextLabel:
			return c as RichTextLabel
		var sub := _find_rich(c)
		if sub != null:
			return sub
	return null


func test_thin_delegates_source_contract_and_line_locks() -> void:
	for method_name in [
		"paint",
		"habit_progress_label",
		"add_cost_label",
		"rich_skill_body",
		"color_current_damage",
		"add_chip",
	]:
		assert_true(
			_has_static_method(PAINT_SCRIPT, method_name),
			"SkillInfoPaint.%s 是 static" % method_name
		)
		assert_true(
			_has_static_method(VIEW_SCRIPT, method_name),
			"SkillInfoPanelView.%s 保留同名 static 薄委托" % method_name
		)
	for kept in ["hint_for", "build", "frame_style"]:
		assert_true(_has_static_method(VIEW_SCRIPT, kept), "SkillInfoPanelView.%s 仍留宿主" % kept)
		assert_false(_has_method(PAINT_SCRIPT, kept), "SkillInfoPaint 不接管 %s" % kept)

	var view_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/skill_info_panel_view.gd")
	)
	assert_ne(view_src, "", "读到 view/skill_info_panel_view.gd 源码")
	var view_lines := _wc_lines(view_src)
	assert_true(view_lines <= 150, "skill_info_panel_view.gd 应 ≤150 行（现 %d）" % view_lines)
	assert_true(view_src.contains("static func hint_for("), "hint_for 留宿主")
	assert_true(view_src.contains("static func build("), "build 留宿主")
	assert_true(view_src.contains("static func frame_style("), "frame_style 留宿主")
	for gone in [
		"Star1Label",
		"Star2Box",
		"Star3Box",
		"CostLine",
		"HabitProgress_",
		"color=#C85A6A",
		"mini_chip_style",
		"queue_free",
	]:
		assert_false(view_src.contains(gone), "迁出实现不应留在 skill_info_panel_view.gd：%s" % gone)
	for delegate in [
		"SkillInfoPaint.paint(host, model, portrait)",
		"SkillInfoPaint.habit_progress_label(hd)",
		"SkillInfoPaint.add_cost_label(host, cost)",
		"SkillInfoPaint.rich_skill_body(text)",
		"SkillInfoPaint.color_current_damage(text)",
		"SkillInfoPaint.add_chip(parent, text, fill)",
	]:
		assert_true(view_src.contains(delegate), "skill_info_panel_view.gd 应委托：%s" % delegate)

	var paint_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/skill_info_paint.gd")
	)
	assert_ne(paint_src, "", "读到 view/skill_info_paint.gd 源码")
	var paint_lines := _wc_lines(paint_src)
	assert_true(paint_lines <= 290, "skill_info_paint.gd 应 ≤290 行（现 %d）" % paint_lines)
	var paint_code := _code_lines(paint_src)
	assert_false(paint_code.contains("SkillInfoPanel"), "helper 不反向引用 SkillInfoPanel(View)")
	assert_false(view_src.contains("SkillInfoPaint.new()"), "宿主不 new helper")
	assert_true(paint_code.contains("host._body.add_child("), "helper 动态读写 host._body")
	assert_true(
		paint_code.contains("host._portrait.texture = portrait"), "helper 动态读写 host._portrait"
	)
	assert_true(paint_code.contains("host._title.text ="), "helper 动态读写 host._title")
	assert_true(paint_code.contains('host._mode == "shop"'), "helper 动态读 host._mode")

	## 薄委托同源：逐条与 SkillInfoPaint 直调结果一致
	assert_eq(
		SkillInfoPanelView.color_current_damage("当前伤害 8。"),
		SkillInfoPaint.color_current_damage("当前伤害 8。"),
		"color_current_damage 薄委托同源"
	)
	assert_eq(
		SkillInfoPanelView.rich_skill_body("治疗 1").text,
		SkillInfoPaint.rich_skill_body("治疗 1").text,
		"rich_skill_body 薄委托同源"
	)
	SkillInfoPanelView.rich_skill_body("x").free()
	SkillInfoPaint.rich_skill_body("x").free()
	var a := SkillInfoPanelView.habit_progress_label(
		{"id": "p", "progress": {"count": 1, "first_need": 2, "active_tier": 0}}
	)
	var b := SkillInfoPaint.habit_progress_label(
		{"id": "p", "progress": {"count": 1, "first_need": 2, "active_tier": 0}}
	)
	assert_eq(a.text, b.text, "habit_progress_label 薄委托同源")
	a.free()
	b.free()


func test_paint_unit_model_chips_stats_star_habits_baseline() -> void:
	var panel := _new_panel()
	await get_tree().process_frame
	panel._mode = "shop"
	SkillInfoPaint.paint(panel, _model(), null)
	await get_tree().process_frame
	assert_eq(panel._title.text, "水獭毛巾 ★2", "标题带星级")
	var texts := _texts(panel._body)
	for want in [
		"常见",
		I18n.t("skill_info.recommended_row", {"row": "前排"}),
		I18n.t("skill_info.price_chip", {"price": 2}),
		"毛茸茸",
		I18n.t("skill_info.atk", {"atk": 2}),
		I18n.t("skill_info.hp", {"hp": 5}),
		"1★ 2/5  2★ 4/8",
		I18n.t("skill_info.title", {"name": "湿毛巾"}),
		I18n.t("skill_info.trigger", {"trigger": "回合开始"}),
		I18n.t("skill_info.star1"),
		"2★ 技能演出升级",
		"3★ 毛巾来回甩两次",
		I18n.t("skill_info.habit_title"),
		"毛茸茸：受击时掉毛",
		I18n.t(
			"skill_info.habit_progress",
			{"count": 1, "need": 2, "suffix": I18n.t("skill_info.habit_one_short_suffix")}
		),
		I18n.t("skill_info.item_line", {"name": "公园长椅", "summary": "开场获得护盾"}),
		SkillInfoCopy.cost_line("生命 -1"),
	]:
		assert_true(texts.has(want), "面板正文应有：%s" % want)

	var prog := panel.find_child("HabitProgress_fluffy", true, false) as Label
	assert_not_null(prog, "HabitProgress_fluffy 进度行")
	assert_eq(prog.get_meta("habit_id", ""), "fluffy", "进度行 habit_id meta")
	assert_eq(prog.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "差 1 进度色")
	var one := panel.find_child("Star1Label", true, false) as Label
	var box2 := panel.find_child("Star2Box", true, false) as PanelContainer
	var box3 := panel.find_child("Star3Box", true, false) as PanelContainer
	assert_not_null(one, "Star1Label")
	assert_not_null(box2, "Star2Box")
	assert_not_null(box3, "Star3Box")
	assert_eq(
		(box2.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,
		UiArt.flat_style("chip_paper", 12, 5, 12, 5).bg_color,
		"2★ 纸底"
	)
	assert_eq(
		(box3.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,
		UiArt.flat_style("chip_pink", 12, 6, 12, 6).bg_color,
		"3★ 已实装用 chip_pink"
	)
	var rtl := _find_rich(panel._body)
	assert_not_null(rtl, "正文 RichTextLabel")
	assert_true(rtl.text.find("当前伤害 [color=#C85A6A]") >= 0, "当前伤害预处理上色：%s" % rtl.text)
	assert_true(rtl.text.find("[color=#3F6F3A]治疗 1[/color]") >= 0, "治疗关键词染绿")
	assert_true(rtl.text.find("[color=#3A7A8C]犯困 1 拍[/color]") >= 0, "状态关键词染蓝")

	## 重绘：旧星阶块被清掉；无 star 不带 ★；侧标签 + 只读模式不出价格 chip
	var side_model := {
		"name": "敌方棋子",
		"side_label": "敌方",
		"hp": 3,
		"skill_body": "只读说明文本",
		"unit_id": "",
	}
	panel._mode = "readonly"
	SkillInfoPaint.paint(panel, side_model, null)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_null(panel.find_child("Star2Box", true, false), "重绘清掉旧星阶块")
	assert_eq(panel._title.text, "敌方棋子", "无星级不带 ★")
	var texts2 := _texts(panel._body)
	assert_true(texts2.has("敌方"), "只读侧标签 chip")
	assert_false(texts2.has(I18n.t("skill_info.price_chip", {"price": 2})), "只读不出价格 chip")


func test_paint_item_and_summary_cost_baselines() -> void:
	var panel := _new_panel()
	await get_tree().process_frame
	panel._mode = "readonly"
	SkillInfoPaint.paint(panel, _model(), null)
	await get_tree().process_frame
	var cost := panel.find_child("CostLine", true, false) as Label
	assert_not_null(cost, "CostLine")
	assert_eq(cost.text, SkillInfoCopy.cost_line("生命 -1"), "代价行文案")
	assert_eq(cost.get_theme_color("font_color"), UiArt.COL_PINK, "代价行玫瑰色")
	assert_eq(cost.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "代价行自动换行")

	## 散件 summary：unit_id 为空 + skill_body 非空 → summary 行 + 代价行（无 item_line）
	var summary_panel := _new_panel()
	await get_tree().process_frame
	SkillInfoPaint.paint(summary_panel, {"skill_body": "散件说明文本", "item_cost": "攻击 +1"}, null)
	await get_tree().process_frame
	var texts := _texts(summary_panel._body)
	assert_true(texts.has("散件说明文本"), "散件 summary 行")
	assert_true(texts.has(SkillInfoCopy.cost_line("攻击 +1")), "散件代价行")
	assert_false(
		texts.has(I18n.t("skill_info.item_line", {"name": "公园长椅", "summary": "开场获得护盾"})),
		"散件无 item_line"
	)
	var cost2 := summary_panel.find_child("CostLine", true, false) as Label
	assert_not_null(cost2, "散件 CostLine")
	assert_eq(cost2.text, SkillInfoCopy.cost_line("攻击 +1"), "散件代价行文案")

	## 无代价 → 不建 CostLine
	var bare_panel := _new_panel()
	await get_tree().process_frame
	SkillInfoPaint.paint(bare_panel, {"skill_body": "只有说明"}, null)
	await get_tree().process_frame
	assert_true(_texts(bare_panel._body).has("只有说明"), "无代价 summary 行")
	assert_null(bare_panel.find_child("CostLine", true, false), "空代价不建 CostLine")

	## 空 model 不炸：只留空的 tags 容器
	var empty_panel := _new_panel()
	await get_tree().process_frame
	SkillInfoPaint.paint(empty_panel, {}, null)
	await get_tree().process_frame
	assert_eq(empty_panel._body.get_child_count(), 1, "空 model 只留 tags 容器")
	assert_eq(
		(empty_panel._body.get_child(0) as HBoxContainer).get_child_count(), 0, "空 tags 无 chip"
	)


func test_rich_skill_body_and_color_current_damage_keyword_baseline() -> void:
	assert_eq(
		SkillInfoPaint.color_current_damage("当前伤害 8。"), "当前伤害 [color=#C85A6A]8[/color]。", "当前伤害数字染红"
	)
	assert_eq(SkillInfoPaint.color_current_damage("没有关键词"), "没有关键词", "无关键词原样返回")
	assert_eq(SkillInfoPaint.color_current_damage("当前伤害 。"), "当前伤害 。", "无数字原样返回")
	assert_eq(
		SkillInfoPaint.color_current_damage("当前伤害 12点"),
		"当前伤害 [color=#C85A6A]12[/color]点",
		"多位数字整段染红"
	)
	var rtl := SkillInfoPaint.rich_skill_body("造成伤害，当前伤害 4。治疗 1 点生命，装死 1 拍。")
	assert_true(rtl.bbcode_enabled, "bbcode 开启")
	assert_true(rtl.fit_content, "自适应高度")
	assert_false(rtl.scroll_active, "不单独滚动")
	assert_eq(rtl.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART, "自动换行")
	assert_eq(rtl.get_theme_font_size("normal_font_size"), UiThemeConfig.font_size("body"), "正文字号")
	assert_eq(rtl.get_theme_color("default_color"), UiArt.COL_INK, "正文墨色")
	assert_eq(
		rtl.text,
		"造成伤害，当前伤害 [color=#C85A6A]4。[color=#3F6F3A]治疗 1[/color] 点生命，[color=#3A7A8C]装死 1 拍[/color]。",
		"rich_skill_body 关键词着色逐字基线（含「当前伤害 」预处理不闭合的既有行为）"
	)
	assert_true(rtl.text.find("[color=#3F6F3A]治疗 1[/color]") >= 0, "治疗 1 染绿")
	assert_true(rtl.text.find("[color=#3A7A8C]装死 1 拍[/color]") >= 0, "装死染蓝")
	assert_true(rtl.text.find("[color=#C85A6A]一半[/color]") == -1, "未出现「一半」不染色")
	rtl.free()
	var rtl2 := SkillInfoPaint.rich_skill_body("造成等于自身攻击的伤害，必定打空，治疗1点生命，易空 1 拍。")
	assert_true(rtl2.text.find("[color=#C85A6A]等于自身攻击的伤害[/color]") >= 0, "自身攻击伤害染红")
	assert_true(rtl2.text.find("[color=#3A7A8C]必定打空[/color]") >= 0, "必定打空染蓝")
	assert_true(rtl2.text.find("[color=#3F6F3A]治疗1[/color]") >= 0, "治疗1（无空格）染绿")
	assert_true(rtl2.text.find("[color=#3A7A8C]易空 1 拍[/color]") >= 0, "易空染蓝")
	assert_false(rtl2.text.find("[color=#3F6F3A]1 点生命[/color]") >= 0, "原句无「1 点生命」不硬染")
	rtl2.free()
	var rtl3 := SkillInfoPaint.rich_skill_body("回 1 点生命，一半一半。")
	assert_true(rtl3.text.find("[color=#3F6F3A]1 点生命[/color]") >= 0, "1 点生命染绿")
	assert_true(rtl3.text.find("[color=#C85A6A]一半[/color]") >= 0, "一半染红（两处都替换）")
	rtl3.free()


func test_habit_progress_label_three_states_and_add_chip_baseline() -> void:
	var active := SkillInfoPaint.habit_progress_label(
		{"id": "a", "progress": {"count": 2, "first_need": 2, "active_tier": 2}}
	)
	assert_not_null(active, "已激活进度行")
	assert_eq(active.name, "HabitProgress_a", "进度行节点名")
	assert_eq(active.get_theme_color("font_color"), UiArt.COL_LEAF_DK, "已激活用叶绿深色")
	assert_true(active.text.ends_with(I18n.t("skill_info.habit_active_suffix")), "已激活后缀")
	assert_eq(active.get_meta("habit_id", ""), "a", "habit_id meta")
	assert_eq(active.get_theme_font_size("font_size"), UiThemeConfig.font_size("small"), "进度行字号")
	active.free()
	var short := SkillInfoPaint.habit_progress_label(
		{"id": "b", "progress": {"count": 1, "first_need": 2, "active_tier": 0}}
	)
	assert_true(short.text.ends_with(I18n.t("skill_info.habit_one_short_suffix")), "差 1 后缀")
	assert_eq(short.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "差 1 颜色")
	short.free()
	var gray := SkillInfoPaint.habit_progress_label(
		{"id": "c", "progress": {"count": 0, "first_need": 2, "active_tier": 0}}
	)
	assert_eq(gray.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.48), "灰色")
	assert_false(gray.text.find("·") >= 0, "无后缀")
	gray.free()
	assert_null(SkillInfoPaint.habit_progress_label({"id": "d"}), "无 progress 不建行")
	assert_null(
		SkillInfoPaint.habit_progress_label({"id": "d", "progress": {"first_need": 2}}),
		"无 count 不建行"
	)
	assert_null(
		SkillInfoPaint.habit_progress_label({"id": "d", "progress": "not-a-dict"}),
		"progress 非字典不建行"
	)

	var holder := HBoxContainer.new()
	add_child_autofree(holder)
	SkillInfoPaint.add_chip(holder, "", Color.RED)
	assert_eq(holder.get_child_count(), 0, "空文本不加 chip")
	SkillInfoPaint.add_chip(holder, "低透明", Color(1.0, 0.0, 0.0, 0.1))
	var low := holder.get_child(0) as Label
	var low_sb := low.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(low_sb.bg_color, UiArt.mini_chip_style(UiArt.COL_CREAM).bg_color, "低 alpha 回落纸底")
	assert_eq(low.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "chip 字号")
	assert_eq(low.get_theme_color("font_color"), UiArt.COL_INK, "chip 墨色")
	SkillInfoPaint.add_chip(holder, "高透明", Color(1.0, 0.0, 0.0, 0.5))
	var hi_sb := (holder.get_child(1) as Label).get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(
		hi_sb.bg_color, UiArt.mini_chip_style(Color(1.0, 0.0, 0.0, 0.5)).bg_color, "高 alpha 用原色"
	)
	SkillInfoPaint.add_cost_label(holder, "  ")
	assert_eq(holder.get_child_count(), 2, "空代价不追加 CostLine")
