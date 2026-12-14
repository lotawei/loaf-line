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


func test_shop_is_opaque_wood_frame_not_bottom_sheet() -> void:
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
	## 像素风：厚木面板 9-slice 贴图（无描边，靠色块 + 硬投影分层），不是贴底半透 sheet
	var style := card.get_theme_stylebox("panel")
	assert_true(style is StyleBoxTexture, "商店整屏须用像素 9-slice 面板")
	var tex_style := style as StyleBoxTexture
	assert_eq(str(tex_style.get_meta("pixel", "")), "panel_wood")
	assert_true(tex_style.texture != null)
	assert_gte(int(tex_style.get_meta("pixel_shadow", 0)), 2, "面板靠 2px 右下硬投影浮起")
	assert_lte(tex_style.texture_margin_left, 16.0, "小切边，不要大圆角")
	assert_false(style is StyleBoxFlat, "像素面板不用带描边的 StyleBoxFlat")
	assert_null(demo.find_child("ShopGrabber", true, false), "去掉 sheet grabber 条")
	## 主 CTA 在商店内容底部
	var go: Button = demo._btn_go_lineup
	assert_not_null(go)
	assert_true(go.is_visible_in_tree())
	var bench: Control = demo._shop_bench_row as Control
	assert_true(
		go.global_position.y + 1.0 >= bench.global_position.y, "「去上阵」应在备战席同一屏靠下，而不是飘在 sheet 顶栏"
	)


func test_lineup_main_actions_sit_below_bench() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	if str(demo._run.shop_event().get("state", "")) == "pending":
		demo._run.skip_shop_event()
	demo._run.debug("add_bench", {"unit_id": "otter_towel", "star": 1})
	demo._run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	assert_true(demo._run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	assert_true(demo._lineup_actions.is_visible_in_tree())
	assert_true(demo._bench_row.is_visible_in_tree())
	assert_gt(
		demo._lineup_actions.global_position.y,
		demo._bench_row.global_position.y,
		"回商店/开战须在备战席下方底部，不要留在屏幕上方"
	)
	var texts: PackedStringArray = PackedStringArray()
	for child in demo._lineup_actions.get_children():
		if child is Button:
			texts.append((child as Button).text)
	var joined := " ".join(texts)
	assert_true(joined.find("回商店") >= 0)
	assert_true(joined.find("开战") >= 0)


func test_board_slots_use_wood_pad_not_gray_capsule() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var slot: PanelContainer = demo._player_slots[Board.Slot.FRONT_LEFT]
	assert_not_null(slot)
	var style := slot.get_theme_stylebox("panel")
	assert_true(style is StyleBoxTexture, "棋盘格须是像素木垫 9-slice")
	var tex_style := style as StyleBoxTexture
	assert_true(str(tex_style.get_meta("pixel", "")).begins_with("wood_pad_"))
	assert_gte(int(tex_style.get_meta("pixel_shadow", 0)), 2, "木垫靠硬投影浮起")
	assert_lte(tex_style.texture_margin_left, 14.0, "不要大圆角灰色凹槽")
	## 空格不以醒目「+」为主视觉：EmptySlotMark 默认隐藏或极淡，站位字在名牌位
	var mark: EmptySlotMark = EmptySlotMark.of(slot)
	assert_not_null(mark)
	## 木垫空位用站位提示，不靠灰色大加号抢注意力
	assert_lte(EmptySlotMark.ALPHA_IDLE_CROSS, 0.20, "空位十字须更淡，或由木垫缝线承担")


func test_hud_uses_wood_frame_not_large_capsule() -> void:
	var demo: Node = RUN_DEMO.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame
	var left: PanelContainer = demo.find_child("HudLeft", true, false) as PanelContainer
	assert_not_null(left)
	var style := left.get_theme_stylebox("panel")
	assert_true(style is StyleBoxTexture, "HUD 须是像素厚木小牌")
	var tex_style := style as StyleBoxTexture
	assert_eq(str(tex_style.get_meta("pixel", "")), "panel_wood")
	assert_lte(tex_style.texture_margin_left, 16.0, "HUD 不要两端大圆角胶囊")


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
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	var plaque: PanelContainer = shell.find_child("TitlePlaque", true, false) as PanelContainer
	assert_not_null(plaque, "标题牌须单独木框 TitlePlaque")
	if plaque == null:
		return
	var style := plaque.get_theme_stylebox("panel")
	assert_true(style is StyleBoxTexture, "标题牌须是像素厚木面板")
	assert_eq(str((style as StyleBoxTexture).get_meta("pixel", "")), "panel_wood")
	var tree_text := _collect_label_text(shell)
	assert_true(tree_text.find("预留") < 0)
	assert_true(tree_text.find("进度位置") < 0)


func _force_run_clear(demo: Node) -> void:
	var run: RunLoop = demo._run
	while int(run.snapshot()["phase"]) != RunLoop.Phase.RUN_CLEAR:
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
