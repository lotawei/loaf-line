extends GutTest

## view/skill_info_panel_view.gd（SkillInfoPanelView：卡片构建 / 绘制 / 样式块）直测
## + SkillInfoPanel 薄委托 / 常量别名 / 源码契约。
## 从 view/skill_info_panel.gd 原样迁出：行为/节点名/文案/配色/字号/布局不变，不新增 public 入口。

const VIEW_SCRIPT := preload("res://view/skill_info_panel_view.gd")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()


func after_each() -> void:
	I18n.reset()


func _has_method(script: Script, method_name: String) -> bool:
	for m in script.get_script_method_list():
		if str(m.get("name", "")) == method_name:
			return true
	return false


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
			}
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


func test_build_nodes_styles_and_layout_baseline() -> void:
	var panel := _new_panel()
	await get_tree().process_frame
	var mask: ColorRect = panel._mask
	assert_not_null(mask, "InfoMask 已建")
	assert_eq(mask.name, "InfoMask", "遮罩节点名")
	assert_eq(mask.color, SkillInfoPanel.MASK_COLOR, "遮罩色")
	assert_eq(mask.mouse_filter, Control.MOUSE_FILTER_STOP, "遮罩吃底层点击")
	assert_false(mask.visible, "初始隐藏")
	assert_true(mask.size.x > 0.0 and mask.size.y > 0.0, "遮罩满铺")

	var card: PanelContainer = panel._card
	assert_not_null(card, "InfoCard 已建")
	assert_eq(card.name, "InfoCard", "卡片节点名")
	assert_eq(card.mouse_filter, Control.MOUSE_FILTER_STOP, "卡片内部点击不穿透")
	assert_almost_eq(card.custom_minimum_size.x, 560.0, 0.01, "卡片最小宽 560")
	assert_almost_eq(card.offset_left, -280.0, 0.01, "居中左偏移")
	assert_almost_eq(card.offset_right, 280.0, 0.01, "居中右偏移")
	assert_almost_eq(card.offset_top, 168.0, 0.01, "默认 UPPER_TOP")
	assert_almost_eq(card.offset_bottom, 168.0 + 520.0, 0.01, "默认 UPPER 高 520")
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(sb, "卡片 StyleBoxFlat")
	assert_eq(sb.border_width_left + sb.border_width_top, 0, "卡片无描边")
	assert_eq(
		sb.corner_radius_top_left,
		UiArt.paper_style(16, 1.0).corner_radius_top_left,
		"圆角取 UiArt.paper_style(16, 1.0)"
	)

	var portrait := panel._portrait
	assert_eq(portrait.custom_minimum_size, Vector2(72, 72), "头像 72×72")
	assert_eq(portrait.expand_mode, TextureRect.EXPAND_IGNORE_SIZE, "头像忽略尺寸")
	assert_eq(portrait.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "头像等比居中")

	assert_eq(panel._title.name, "Title", "标题节点名")
	assert_eq(
		panel._title.get_theme_font_size("font_size"), UiThemeConfig.font_size("h2"), "标题字号 h2"
	)
	assert_eq(panel._title.get_theme_color("font_color"), UiArt.COL_INK, "标题墨色")

	assert_eq(panel._close_btn.text, I18n.t("skill_info.close"), "关闭按钮文案")
	assert_eq(panel._close_btn.custom_minimum_size, Vector2(72, 36), "关闭按钮尺寸")

	assert_eq(panel._scroll.custom_minimum_size, Vector2(0, 360), "滚动区默认最小高 360")
	var body: VBoxContainer = panel._body
	assert_eq(body.name, "Body", "正文列节点名")
	assert_eq(
		body.get_theme_constant("separation"),
		maxi(1, int(UiThemeConfig.spacing("xs") / 4)),
		"正文列间距"
	)
	assert_eq(panel._buy_btn.name, "BuyBtn", "买入按钮节点名")
	assert_eq(panel._buy_btn.custom_minimum_size, Vector2(0, 48), "买入按钮高 48")
	assert_eq(panel._foot_hint.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "底部提示居中")
	assert_eq(
		panel._foot_hint.get_theme_font_size("font_size"),
		UiThemeConfig.font_size("caption"),
		"底部提示字号 caption"
	)
	assert_eq(panel._foot_hint.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.55), "底部提示色")


func test_paint_unit_model_chips_stats_skill_star_habits_and_item() -> void:
	var panel := _new_panel()
	panel.set_dock(SkillInfoPanel.DOCK_SHOP)
	panel.show_model(_model(), "shop")
	await get_tree().process_frame
	assert_eq(panel.get_title_text(), "水獭毛巾 ★2", "标题带星级")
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
	assert_eq(panel._title.text, "水獭毛巾 ★2")

	var one := panel.find_child("Star1Label", true, false) as Label
	var two := panel.find_child("Star2Label", true, false) as Label
	var three := panel.find_child("Star3Label", true, false) as Label
	var cost := panel.find_child("CostLine", true, false) as Label
	var prog := panel.find_child("HabitProgress_fluffy", true, false) as Label
	assert_not_null(one, "Star1Label")
	assert_not_null(two, "Star2Label")
	assert_not_null(three, "Star3Label")
	assert_not_null(cost, "CostLine")
	assert_not_null(prog, "HabitProgress_fluffy")
	assert_eq(cost.get_theme_color("font_color"), UiArt.COL_PINK, "代价行颜色")
	assert_eq(prog.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "差 1 进度色")
	assert_eq(prog.get_meta("habit_id", ""), "fluffy", "进度行 habit_id meta")
	var rtl := _find_rich(panel._body) as RichTextLabel
	assert_not_null(rtl, "正文 RichTextLabel")
	assert_true(rtl.text.find("当前伤害 [color=#C85A6A]") >= 0, "当前伤害预处理上色：%s" % rtl.text)
	assert_true(rtl.text.find("[color=#3F6F3A]治疗 1[/color]") >= 0, "治疗关键词染绿")
	assert_true(rtl.text.find("[color=#3A7A8C]犯困 1 拍[/color]") >= 0, "状态关键词染蓝")

	var star2_box := panel.find_child("Star2Box", true, false) as PanelContainer
	assert_not_null(star2_box, "Star2Box")
	var s2 := star2_box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(s2.bg_color, UiArt.flat_style("chip_paper", 12, 5, 12, 5).bg_color, "2★ 纸底")

	## 只读模式 + 侧标签：不出价格 chip，改出阵营 chip；无 item 时走散件 summary 分支
	var side_model := {
		"name": "敌方棋子",
		"side_label": "敌方",
		"hp": 3,
		"skill_body": "只读说明文本",
		"unit_id": "",
	}
	panel.show_model(side_model, "readonly")
	await get_tree().process_frame
	var texts2 := _texts(panel._body)
	assert_true(texts2.has("敌方"), "只读侧标签 chip")
	assert_true(texts2.has("只读说明文本"), "散件 summary 行")
	assert_false(texts2.has(I18n.t("skill_info.price_chip", {"price": 2})), "只读不出价格 chip")
	assert_true(panel._title.text == "敌方棋子", "无星级不带 ★")
	await get_tree().process_frame
	assert_null(panel.find_child("Star2Box", true, false), "重绘清掉旧星阶块")


func _find_rich(root: Node) -> Node:
	for c in root.get_children():
		if c is RichTextLabel:
			return c
	var found := _find_rich_children(root)
	return found


func _find_rich_children(node: Node) -> Node:
	for c in node.get_children():
		if c is RichTextLabel:
			return c
		var sub := _find_rich_children(c)
		if sub != null:
			return sub
	return null


func test_star3_pending_block_and_empty_model() -> void:
	var panel := _new_panel()
	(
		panel
		. show_model(
			{
				"name": "占位",
				"star3": "（3★ 升级待实装）占位效果",
				"star3_pending": true,
			},
			"readonly"
		)
	)
	await get_tree().process_frame
	var three := panel.find_child("Star3Label", true, false) as Label
	assert_not_null(three, "Star3Label")
	assert_eq(three.text, "（3★ 升级待实装）占位效果", "待实装不再重复 3★ 前缀")
	assert_eq(three.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "待实装文案变淡")
	var box := panel.find_child("Star3Box", true, false) as PanelContainer
	assert_not_null(box)
	assert_eq(
		(box.get_theme_stylebox("panel") as StyleBoxFlat).bg_color,
		UiArt.flat_style("chip_paper", 12, 6, 12, 6).bg_color,
		"待实装用 chip_paper"
	)
	## 空 model 不炸，只保留标题（空串）
	panel.show_model({}, "readonly")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(panel.get_title_text(), "", "空 model 标题空串")
	assert_eq(panel._body.get_child_count(), 1, "空 model 只留 tags 容器")
	assert_eq((panel._body.get_child(0) as HBoxContainer).get_child_count(), 0, "空 tags 无 chip")


func test_habit_progress_label_and_text_helpers_baseline() -> void:
	var active := SkillInfoPanelView.habit_progress_label(
		{"id": "a", "progress": {"count": 2, "first_need": 2, "active_tier": 2}}
	)
	assert_not_null(active, "已激活进度行")
	assert_eq(active.name, "HabitProgress_a", "进度行节点名")
	assert_eq(active.get_theme_color("font_color"), UiArt.COL_LEAF_DK, "已激活用叶绿深色")
	assert_true(active.text.ends_with(I18n.t("skill_info.habit_active_suffix")), "已激活后缀")
	var short := SkillInfoPanelView.habit_progress_label(
		{"id": "b", "progress": {"count": 1, "first_need": 2, "active_tier": 0}}
	)
	assert_true(short.text.ends_with(I18n.t("skill_info.habit_one_short_suffix")), "差 1 后缀")
	assert_eq(short.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.68), "差 1 颜色")
	var gray := SkillInfoPanelView.habit_progress_label(
		{"id": "c", "progress": {"count": 0, "first_need": 2, "active_tier": 0}}
	)
	assert_eq(gray.get_theme_color("font_color"), Color(UiArt.COL_INK, 0.48), "灰色")
	assert_false(gray.text.find("·") >= 0, "无后缀")
	assert_null(SkillInfoPanelView.habit_progress_label({"id": "d"}), "无 progress 不建行")
	assert_null(
		SkillInfoPanelView.habit_progress_label({"id": "d", "progress": {"first_need": 2}}),
		"无 count 不建行"
	)

	assert_eq(
		SkillInfoPanelView.color_current_damage("当前伤害 8。"),
		"当前伤害 [color=#C85A6A]8[/color]。",
		"当前伤害数字染红"
	)
	assert_eq(SkillInfoPanelView.color_current_damage("没有关键词"), "没有关键词", "无关键词原样返回")
	assert_eq(SkillInfoPanelView.color_current_damage("当前伤害 。"), "当前伤害 。", "无数字原样返回")
	var rtl := SkillInfoPanelView.rich_skill_body("造成伤害，当前伤害 4。治疗 1 点生命，装死 1 拍。")
	assert_true(rtl.bbcode_enabled, "bbcode 开启")
	assert_true(rtl.fit_content, "自适应高度")
	assert_false(rtl.scroll_active, "不单独滚动")
	assert_true(rtl.text.find("当前伤害 [color=#C85A6A]") >= 0, "当前伤害预处理上色")
	assert_true(rtl.text.find("[color=#3F6F3A]治疗 1[/color]") >= 0, "治疗 1 染绿")
	assert_true(rtl.text.find("[color=#3A7A8C]装死 1 拍[/color]") >= 0, "装死染蓝")
	assert_true(rtl.text.find("[color=#C85A6A]一半[/color]") == -1, "未出现「一半」不染色")
	rtl.free()

	var holder := HBoxContainer.new()
	add_child_autofree(holder)
	SkillInfoPanelView.add_chip(holder, "", Color.RED)
	assert_eq(holder.get_child_count(), 0, "空文本不加 chip")
	SkillInfoPanelView.add_chip(holder, "低透明", Color(1.0, 0.0, 0.0, 0.1))
	var low := holder.get_child(0) as Label
	var low_sb := low.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(low_sb.bg_color, UiArt.mini_chip_style(UiArt.COL_CREAM).bg_color, "低 alpha 回落纸底")
	assert_eq(low.get_theme_font_size("font_size"), UiThemeConfig.font_size("caption"), "chip 字号")
	SkillInfoPanelView.add_chip(holder, "高透明", Color(1.0, 0.0, 0.0, 0.5))
	var hi_sb := (holder.get_child(1) as Label).get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(
		hi_sb.bg_color, UiArt.mini_chip_style(Color(1.0, 0.0, 0.0, 0.5)).bg_color, "高 alpha 用原色"
	)


func test_hint_dock_and_show_model_modes() -> void:
	var panel := _new_panel()
	await get_tree().process_frame
	assert_eq(SkillInfoPanelView.hint_for("shop"), I18n.t("skill_info.hint_shop"), "shop 底部提示")
	assert_eq(
		SkillInfoPanelView.hint_for("readonly"), I18n.t("skill_info.hint_readonly"), "readonly 底部提示"
	)
	assert_eq(
		SkillInfoPanelView.hint_for("select"), I18n.t("skill_info.hint_readonly"), "未知 mode 回落只读"
	)
	var closed_count := [0]
	panel.closed.connect(func() -> void: closed_count[0] += 1)

	panel.show_model(_model(), "shop")
	await get_tree().process_frame
	assert_true(panel.is_open(), "打开")
	assert_true(panel.has_buy_button(), "商店 + price + unit_id 出买入按钮")
	assert_eq(panel._buy_btn.text, I18n.t("skill_info.buy", {"price": 2}), "买入按钮文案")
	assert_eq(panel._foot_hint.text, I18n.t("skill_info.hint_shop"), "shop 提示")
	assert_true(panel.get_mask().visible, "遮罩显示")
	panel.close_panel()
	assert_false(panel.is_open(), "关闭")
	assert_eq(closed_count[0], 1, "closed 信号")
	assert_false(panel.get_mask().visible, "遮罩隐藏")

	panel.show_model({"name": "x", "price": 1, "unit_id": ""}, "shop")
	assert_false(panel.has_buy_button(), "无 unit_id 不出买入按钮")
	panel.show_model(_model(), "readonly")
	assert_false(panel.has_buy_button(), "只读不出买入按钮")
	assert_eq(panel._foot_hint.text, I18n.t("skill_info.hint_readonly"), "readonly 提示")

	panel.set_dock(SkillInfoPanel.DOCK_SHOP)
	assert_eq(panel.get_dock(), SkillInfoPanel.DOCK_SHOP, "dock 记住 shop")
	assert_almost_eq(panel._card.offset_top, SkillInfoPanel.SHOP_TOP, 0.01, "shop 顶部")
	assert_almost_eq(panel._card.offset_bottom, SkillInfoPanel.SHOP_BOTTOM, 0.01, "shop 底部")
	assert_eq(panel._scroll.custom_minimum_size, Vector2(0, 0), "shop 滚动区不设最小高")
	panel.set_dock(SkillInfoPanel.DOCK_UPPER)
	assert_almost_eq(panel._card.offset_top, SkillInfoPanel.UPPER_TOP, 0.01, "upper 顶部")
	assert_almost_eq(
		panel._card.offset_bottom,
		SkillInfoPanel.UPPER_TOP + SkillInfoPanel.UPPER_HEIGHT,
		0.01,
		"upper 底部"
	)
	assert_eq(panel._scroll.custom_minimum_size, Vector2(0, 360), "upper 滚动区 360")


func test_thin_delegates_constant_aliases_and_source_contract() -> void:
	var panel := _new_panel()
	await get_tree().process_frame
	for name_kept in [
		"_hint_for",
		"_build",
		"_paint",
		"_habit_progress_label",
		"_add_cost_label",
		"_rich_skill_body",
		"_color_current_damage",
		"_add_chip",
		"_frame_style",
	]:
		assert_true(panel.has_method(name_kept), "SkillInfoPanel.%s 保留薄委托" % name_kept)
	var style := panel._frame_style() as StyleBoxFlat
	var direct := SkillInfoPanelView.frame_style() as StyleBoxFlat
	assert_eq(style.corner_radius_top_left, direct.corner_radius_top_left, "_frame_style 薄委托同源")
	assert_eq(style.bg_color, direct.bg_color, "frame_style 底色一致")
	assert_eq(panel._hint_for("shop"), SkillInfoPanelView.hint_for("shop"), "_hint_for 薄委托同源")
	assert_eq(
		panel._color_current_damage("当前伤害 8。"),
		SkillInfoPanelView.color_current_damage("当前伤害 8。"),
		"_color_current_damage 薄委托同源"
	)
	assert_eq(
		panel._rich_skill_body("治疗 1").text,
		SkillInfoPanelView.rich_skill_body("治疗 1").text,
		"_rich_skill_body 薄委托同源"
	)
	panel._rich_skill_body("x").free()
	panel._rich_skill_body("y").free()
	for method_name in [
		"hint_for",
		"build",
		"paint",
		"habit_progress_label",
		"add_cost_label",
		"rich_skill_body",
		"color_current_damage",
		"add_chip",
		"frame_style",
	]:
		assert_true(
			_has_method(VIEW_SCRIPT, method_name), "SkillInfoPanelView.%s 迁出实现" % method_name
		)
	assert_eq(SkillInfoPanel.COL_BORDER, SkillInfoPanelView.COL_BORDER, "COL_BORDER 别名同源")
	assert_eq(SkillInfoPanel.COL_DMG, SkillInfoPanelView.COL_DMG, "COL_DMG 别名同源")
	assert_eq(SkillInfoPanel.COL_HEAL, SkillInfoPanelView.COL_HEAL, "COL_HEAL 别名同源")
	assert_eq(SkillInfoPanel.COL_STATUS, SkillInfoPanelView.COL_STATUS, "COL_STATUS 别名同源")
	assert_eq(SkillInfoPanel.COL_STAR3_BG, SkillInfoPanelView.COL_STAR3_BG, "COL_STAR3_BG 别名同源")
	assert_eq(SkillInfoPanel.MASK_COLOR, SkillInfoPanelView.MASK_COLOR, "MASK_COLOR 别名同源")

	var src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/skill_info_panel.gd")
	)
	assert_ne(src, "", "读到 view/skill_info_panel.gd 源码")
	var line_count: int = src.split("\n").size()
	assert_true(line_count <= 360, "skill_info_panel.gd 应 ≤360 行（现 %d）" % line_count)
	for gone in [
		"InfoMask",
		"InfoCard",
		"BuyBtn",
		"Star1Label",
		"Star2Box",
		"Star3Box",
		"CostLine",
		"HabitProgress_",
		"recommended_row",
		"color=#C85A6A",
		"paper_style",
		"mini_chip_style",
		"queue_free",
	]:
		assert_false(src.contains(gone), "迁出实现不应留在 skill_info_panel.gd：%s" % gone)
	for delegate in [
		"SkillInfoPanelView.build(self)",
		"SkillInfoPanelView.paint(self, model, portrait)",
		"SkillInfoPanelView.hint_for(mode)",
		"SkillInfoPanelView.habit_progress_label(hd)",
		"SkillInfoPanelView.add_cost_label(self, cost)",
		"SkillInfoPanelView.rich_skill_body(text)",
		"SkillInfoPanelView.color_current_damage(text)",
		"SkillInfoPanelView.add_chip(parent, text, fill)",
		"SkillInfoPanelView.frame_style()",
	]:
		assert_true(src.contains(delegate), "skill_info_panel.gd 应委托：%s" % delegate)
	var view_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/skill_info_panel_view.gd")
	)
	assert_ne(view_src, "", "读到 view/skill_info_panel_view.gd 源码")
	assert_false(
		view_src.contains("SkillInfoPanel."), "skill_info_panel_view.gd 不反向引用 SkillInfoPanel"
	)
