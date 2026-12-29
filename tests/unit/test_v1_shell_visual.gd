extends GutTest

## v1.0 观感契约：对照 prototype-v3，商店整屏木框、上阵底栏、木垫名牌、无 scrim、整趟结束整页。
## 不改模拟层规则；只断言表现层节点关系与样式信号。

const RUN_DEMO := preload("res://view/run_demo.tscn")
const APP_SHELL := preload("res://view/app_shell.tscn")


func test_run_demo_has_no_edge_scrims() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	assert_null(demo.find_child("ScrimTop", true, false), "纸纹底不要顶部压暗 scrim")
	assert_null(demo.find_child("ScrimBottom", true, false), "纸纹底不要底部压暗 scrim")
	## 兼容无名节点：UiArt.scrim_* 若未命名，也不应再挂 GradientTexture 压边
	for child in demo.get_children():
		if child is TextureRect and child != demo.get_node_or_null("PaperBg"):
			var tex: Texture = (child as TextureRect).texture
			assert_false(tex is GradientTexture2D, "不要再用渐变 TextureRect 做上下压暗")


func test_shop_is_unified_frost_container_over_forest_background() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	if str(demo._run.shop_event().get("state", "")) == "pending":
		demo._run.skip_shop_event()
	demo._refresh_phase()
	await get_tree().process_frame
	var card: PanelContainer = demo._shop_card
	assert_not_null(card)
	assert_true(card.visible)
	## 统一深色磨砂容器：暖墨底 alpha 0.88~0.96，遮住背后木屋/小路，浅纸字对比稳定
	var style := card.get_theme_stylebox("panel")
	assert_true(style is StyleBoxFlat, "商店浮层用深色磨砂色块，不铺整块 9-slice 面板贴图")
	var flat := style as StyleBoxFlat
	assert_gte(flat.bg_color.a, 0.88, "深色磨砂容器遮住底图杂物")
	assert_lte(flat.bg_color.a, 0.96, "留一点透气质感，不退化成纯黑实底")
	assert_lt(flat.bg_color.get_luminance(), 0.2, "遮罩是暖墨深色而不是亮纸")
	assert_true(bool(card.get_meta("panel_frost", false)), "商店与上阵底塢共用同一套磨砂语言")
	## 无描边 + 大圆角 + 柔影：围栏只画上方横栏 + 两侧胶囊立柱
	assert_eq(flat.border_width_left + flat.border_width_top, 0, "不做四边封闭描边")
	assert_eq(flat.border_width_right + flat.border_width_bottom, 0, "不做四边封闭描边")
	assert_eq(flat.corner_radius_top_left, UiThemeConfig.radius("xl"), "浮层大圆角")
	assert_gte(flat.shadow_size, 4, "浮层带柔和投影")
	assert_true(bool(card.get_meta("shop_fence", false)), "围栏造型由卡片代码自绘")
	## 无背景图：浮层本身不挂任何 TextureRect 底图（卡片内部的小图标不算）
	for child in card.get_children():
		assert_false(child is TextureRect, "商店浮层不要塞背景贴图：%s" % child.name)
	## 事件条抬一档暖棕半透明块托住小字，比容器亮（不是更黑）
	var event_style := (demo._event_card as PanelContainer).get_theme_stylebox("panel")
	assert_true(event_style is StyleBoxFlat, "事件条不盖整块木牌贴图")
	var ev := event_style as StyleBoxFlat
	assert_between(ev.bg_color.a, 0.45, 0.65, "事件条保持半透明暖棕底")
	assert_gt(ev.bg_color.get_luminance(), flat.bg_color.get_luminance(), "事件条比容器亮一档，小字有对比")
	assert_null(demo.find_child("ShopGrabber", true, false), "去掉 sheet grabber 条")
	## 主 CTA 在商店内容底部
	var go: Button = demo._btn_shop_cta
	assert_not_null(go)
	assert_true(go.is_visible_in_tree())
	var bench: Control = demo._shop_bench_row as Control
	assert_true(
		go.global_position.y + 1.0 >= bench.global_position.y, "「去上阵」应在备战席同一屏靠下，而不是飘在 sheet 顶栏"
	)


func test_shop_keeps_single_accent_cta_and_text_buttons() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	demo._refresh_phase()
	await get_tree().process_frame
	var primary: Button = demo._btn_shop_cta
	var style := primary.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(style)
	if style != null:
		assert_eq(str(style.get_meta("flat", "")), "btn_primary_normal", "去上阵是唯一实心焦糖橙主 CTA")
	## 刷新 / 一键上阵 / 出售都是无底文字按钮，不再是一排米色圆角块
	for btn in [
		demo._shop_sheet.reroll,
		demo._shop_sheet.auto,
		demo._btn_sell,
	]:
		var b := btn as Button
		var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_almost_eq(sb.bg_color.a, 0.0, 0.001, "%s 应为无底文字按钮" % b.text)
			assert_eq(sb.shadow_size, 0, "%s 文字按钮不带块状投影" % b.text)
		var font_col := b.get_theme_color("font_color")
		assert_gt(font_col.get_luminance(), 0.6, "%s 在深色磨砂底上用浅纸字" % b.text)
	## 事件带两个决策保留纸面淡底（仍弱于焦糖橙）
	for btn in [demo._shop_sheet.accept, demo._shop_sheet.skip]:
		var sb := (btn as Button).get_theme_stylebox("normal") as StyleBoxFlat
		assert_not_null(sb)
		if sb != null:
			assert_eq(str(sb.get_meta("flat", "")), "btn_paper_normal", "事件带按钮是纸面淡底")
	## 事件未处理：去上阵置灰（暗墨半透明、无投影），与可用态焦糖橙明显不同
	assert_true(primary.disabled, "事件待处理时去上阵不可用")
	var disabled_style := primary.get_theme_stylebox("disabled") as StyleBoxFlat
	assert_not_null(disabled_style)
	if disabled_style != null:
		assert_eq(disabled_style.shadow_size, 0, "禁用主 CTA 不带投影")
		assert_ne(disabled_style.bg_color, style.bg_color, "禁用态与可用态底色不同")
		assert_lt(disabled_style.bg_color.get_luminance(), 0.3, "禁用主 CTA 不是米色块")


func test_shop_action_bar_sits_below_bench_and_is_centered() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	if str(demo._run.shop_event().get("state", "")) == "pending":
		demo._run.skip_shop_event()
	demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	demo._refresh_phase()
	await get_tree().process_frame
	## 空场：主 CTA 就是一键上阵（次按钮 auto 隐藏），出售同排靠左
	var row: HBoxContainer = demo._shop_sheet.action_row
	var bench: Control = demo._shop_bench_row as Control
	assert_true(row.is_visible_in_tree())
	assert_eq(row.alignment, BoxContainer.ALIGNMENT_CENTER, "底部动作条水平居中")
	assert_gt(row.global_position.y, bench.global_position.y, "动作条在备战席下方底部")
	assert_true(
		(demo._shop_card as Control).get_global_rect().encloses(row.get_global_rect()), "动作条在货架内底部"
	)
	var primary: Button = demo._btn_shop_cta
	assert_eq(primary.text, "一键上阵", "空场主按钮=一键上阵")
	assert_true(primary.is_visible_in_tree())
	assert_false(demo._shop_sheet.auto.is_visible_in_tree(), "主按钮已是一键上阵时不再重复第二个")
	assert_true(demo._btn_sell.is_visible_in_tree(), "出售按钮可见")
	## 焦糖橙唯一主 CTA + 出售无底浅纸字
	var p_sb := primary.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(p_sb)
	if p_sb != null:
		assert_eq(str(p_sb.get_meta("flat", "")), "btn_primary_normal", "主按钮是唯一实心焦糖橙")
	var sell_sb := demo._btn_sell.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(sell_sb)
	if sell_sb != null:
		assert_almost_eq(sell_sb.bg_color.a, 0.0, 0.001, "出售是无底文字按钮")
	## 一键上阵后：主按钮变「开始本回合」，次按钮「一键上阵」出现；同组居中
	primary.pressed.emit()
	await get_tree().process_frame
	assert_eq(demo._run.field_unit_id(Board.Slot.FRONT_LEFT), "otter_towel", "点主按钮真的上阵")
	assert_eq(primary.text, "开始本回合", "有棋后主按钮变开始本回合")
	assert_true(demo._shop_sheet.auto.is_visible_in_tree(), "有棋后一键上阵作为次按钮保留（补位）")
	assert_true(demo._shop_sheet.auto.disabled, "备战席空时一键上阵置灰")
	var texts: PackedStringArray = PackedStringArray()
	var accent_count := 0
	var group := Rect2()
	var has_group := false
	for child in row.get_children():
		if not (child is Button) or not (child as Button).is_visible_in_tree():
			continue
		var b := child as Button
		texts.append(b.text)
		var gr := b.get_global_rect()
		group = gr if not has_group else group.merge(gr)
		has_group = true
		var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
		if sb != null and sb.bg_color.a > 0.5 and sb.bg_color.r > 0.8 and b != primary:
			accent_count += 1
		if b != primary:
			assert_gt(b.get_theme_color("font_color").get_luminance(), 0.6, "%s 用浅纸字" % b.text)
	assert_true("出售" in texts and "一键上阵" in texts and "开始本回合" in texts, "三按钮文案齐全：%s" % str(texts))
	assert_eq(accent_count, 0, "底部只有主按钮一个强调色块")
	assert_almost_eq(group.get_center().x, row.get_global_rect().get_center().x, 1.0, "按钮组整体水平居中")


func test_board_slots_are_transparent_arena_hotspots_not_card_shells() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var slot: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	assert_not_null(slot)
	var style := slot.get_theme_stylebox("panel")
	assert_true(style is StyleBoxEmpty, "棋盘格位不再画矩形底/框（站位由底图草垫表达）")
	assert_true(UnitCard.is_arena(slot), "棋盘棋子是竞技场面板")
	## 空格不靠醒目「+」或「前/后」站位字：EmptySlotMark 保留节点但收起
	var mark: EmptySlotMark = EmptySlotMark.of(slot)
	assert_not_null(mark)
	assert_false(mark.visible, "空位记号收起，不靠灰色大加号抢注意力")


func test_hud_uses_wood_frame_not_large_capsule() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var left: PanelContainer = demo.find_child("HudLeft", true, false) as PanelContainer
	assert_not_null(left)
	var style := left.get_theme_stylebox("panel")
	assert_true(style is StyleBoxFlat, "HUD 须是扁平圆角小牌")
	var flat := style as StyleBoxFlat
	assert_eq(str(flat.get_meta("flat", "")), "panel_wood")
	assert_eq(flat.corner_radius_top_left, UiThemeConfig.radius("lg"), "圆角跟 radius.lg 走，不是大胶囊")
	assert_eq(flat.border_width_left + flat.border_width_top, 0, "HUD 小牌无描边")
	assert_gte(flat.shadow_size, 4, "HUD 小牌带柔和投影")


func test_run_end_is_full_page_not_dimmed_modal() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	_force_run_clear(demo)
	demo._refresh_phase()
	await get_tree().process_frame
	assert_eq(int(demo._run.snapshot()["phase"]), RunLoop.Phase.RUN_CLEAR)
	var dim: CanvasItem = demo.find_child("ModalDim", true, false) as CanvasItem
	assert_true(dim == null or not dim.visible, "整趟结束不要压暗战场弹窗")
	assert_true(demo._settle_card.visible)
	## 整页：结算卡应接近满宽，而不是小浮层
	assert_gte(demo._settle_card.size.x, 600, "整趟结束应是整页纸纹，不是窄弹窗")
	var harvest := demo.find_child("RunHarvestSlot", true, false)
	assert_not_null(harvest)
	assert_true((harvest as CanvasItem).visible)
	var back: Button = demo.find_child("BtnBackToTitle", true, false) as Button
	assert_not_null(back)
	assert_true(back.visible)
	var tree_text := _collect_label_text(demo._settle_panel)
	assert_true(tree_text.find("后置") < 0)
	assert_true(tree_text.find("预留") < 0)


func test_title_uses_wood_plaque_without_reserved_footer() -> void:
	## 首页 v2（ux-home-v2）：标题牌从重木框改纸卡 276×88 圆角 26 + 柔影（纸底无描边）。
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var plaque: PanelContainer = shell.find_child("TitlePlaque", true, false) as PanelContainer
	assert_not_null(plaque, "标题牌须单独 TitlePlaque 容器")
	if plaque == null:
		return
	var style := plaque.get_theme_stylebox("panel")
	assert_true(style is StyleBoxFlat, "标题牌须是扁平圆角面板")
	var flat := style as StyleBoxFlat
	assert_eq(flat.bg_color, Color(UiArt.COL_PAPER_HI, 0.95), "纸卡底 #FFF6E6F2")
	assert_eq(flat.corner_radius_top_left, 26, "圆角 26")
	assert_eq(flat.shadow_size, 16, "柔影 blur 16")
	assert_eq(flat.border_width_left + flat.border_width_top, 0, "标题牌无描边")
	var tree_text := _collect_label_text(shell)
	assert_true(tree_text.find("预留") < 0)
	assert_true(tree_text.find("进度位置") < 0)


func _force_run_clear(demo: Node) -> void:
	var run: RunLoop = demo._run
	var guard := 0
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
		# 失败时若流程卡住不推进，未加保护的 while 会无限循环；GUT 在 headless 下
		# 仍往 RichTextLabel 追加输出，耗尽 RID 后会递归刷错把日志撑到 GB 级。
		guard += 1
		if guard > 64:
			assert_true(false, "run did not reach RUN_CLEAR within 64 transitions")
			return
		var phase := int(run.snapshot()["phase"])
		if phase == RunLoop.Phase.SHOP:
			if str(run.shop_event().get("state", "")) == "pending":
				run.skip_shop_event()
			if run.field_unit_id(Board.Slot.FRONT_LEFT) == "":
				run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
				run.place_from_bench(0, Board.Slot.FRONT_LEFT)
			assert_true(run.go_to_lineup())
		elif phase == RunLoop.Phase.LINEUP:
			assert_true(run.begin_battle())
		elif phase == RunLoop.Phase.BATTLE:
			run.debug("finish_battle", {"won": true})
		elif phase == RunLoop.Phase.SETTLE:
			assert_true(run.return_to_shop())
		else:
			assert_true(false, "unexpected phase %d" % phase)
			return


func _collect_label_text(node: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	_walk_labels(node, parts)
	return "\n".join(parts)


func _walk_labels(node: Node, parts: PackedStringArray) -> void:
	if node is Label:
		parts.append((node as Label).text)
	elif node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		_walk_labels(child, parts)
