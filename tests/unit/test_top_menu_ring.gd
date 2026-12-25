extends GutTest

## top-menu-ring-extract：TopMenu 的环菜单构建 / 样式 / 展开动效块拆到 TopMenuRing 后的行为契约。
## 只验证原样搬迁（节点名 / 坐标 / 文案 / 配色 / 开关与选项回调 / 薄委托同源 / 源码红线）。

const MENU_IDS := ["settings", "home", "quit", "reserved"]


class FakeExit:
	extends Node
	var closed_count: int = 0
	var home_count: int = 0
	var quit_count: int = 0

	func close() -> void:
		closed_count += 1

	func open_home() -> void:
		home_count += 1

	func open_quit() -> void:
		quit_count += 1


class FakeDemo:
	extends Node
	var _battle_exit: FakeExit = null
	var _shell: Node = null


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func after_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())


func _build_menu(demo: Node = null) -> TopMenu:
	var host := Control.new()
	add_child_autofree(host)
	var menu := TopMenu.new()
	if demo != null:
		menu.setup(demo)
	menu.build(host)
	return menu


func _fake_demo() -> FakeDemo:
	var demo := FakeDemo.new()
	demo.name = "FakeTopMenuRingDemo"
	demo._battle_exit = FakeExit.new()
	add_child_autofree(demo._battle_exit)
	add_child_autofree(demo)
	return demo


func test_ring_nodes_layout_and_copy_baseline() -> void:
	var menu := _build_menu()
	var layer := menu.get_mask().get_parent() as Control
	assert_eq(layer.name, "TopMenuLayer")
	var mask := menu.get_mask() as ColorRect
	assert_eq(mask.name, "TopMenuMask")
	assert_eq(mask.color, Color(UiArt.COL_SHADOW, 0.52), "遮罩颜色原样")
	assert_eq(mask.mouse_filter, Control.MOUSE_FILTER_STOP, "遮罩吃点击")
	assert_false(mask.visible, "起始隐藏")
	var ring := layer.find_child("TopMenuRing", true, false) as Control
	assert_not_null(ring, "环形导轨节点存在")
	assert_true(ring.clip_contents, "导轨层裁切")
	assert_eq(ring.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(ring.visible, "起始隐藏")
	assert_true(ring.draw.is_connected(menu._draw_ring), "导轨绘制接宿主 _draw_ring 委托")
	var main_btn := menu.main_button()
	assert_eq(main_btn.name, "BtnTopMenu")
	assert_eq(main_btn.position, RunDemoLayout.menu_button_rect().position, "主按钮位置同源")
	assert_eq(main_btn.size, RunDemoLayout.menu_button_rect().size, "主按钮尺寸同源")
	assert_eq(main_btn.tooltip_text, I18n.t("top_menu.menu_tip"))
	var main_icon := main_btn.find_child("Icon", true, false) as TextureRect
	assert_not_null(main_icon)
	assert_true(main_icon.texture != null, "主按钮带图标")
	assert_eq(main_icon.texture, UiIcons.texture("menu", UiArt.COL_PAPER_HI), "初始图标 menu 亮纸色")
	var main_style := main_btn.get_theme_stylebox("normal") as StyleBoxFlat
	assert_not_null(main_style)
	assert_eq(main_style.bg_color, UiArt.COL_ACCENT, "主按钮底色焦糖橙")
	assert_eq(main_style.border_width_left, 0, "主按钮无描边")
	for i in menu.OPTIONS.size():
		var spec: Dictionary = menu.OPTIONS[i]
		var id := str(spec.get("id", ""))
		var btn := menu.option_button(id)
		assert_not_null(btn, "选项 %s 存在" % id)
		assert_eq(btn.name, "TopMenuItem_%s" % id)
		assert_eq(btn.size, Vector2(76.0, 76.0), "圆钮 76×76")
		var center := btn.position + btn.size * 0.5
		assert_almost_eq(center.x, menu.option_center(i).x, 0.01, "%s 圆心 x 对齐环" % id)
		assert_almost_eq(center.y, menu.option_center(i).y, 0.01, "%s 圆心 y 对齐环" % id)
		var label := btn.find_child("Label", true, false) as Label
		assert_not_null(label)
		assert_eq(label.text, I18n.t(str(spec.get("label_key", ""))), "%s 文案走 i18n" % id)
		var icon := btn.find_child("Icon", true, false) as TextureRect
		assert_not_null(icon)
		assert_true(icon.texture != null, "%s 带图标" % id)
		assert_false(btn.visible, "未打开时圆钮隐藏")
	assert_true(menu.option_button("reserved").disabled, "预留钮禁用")
	assert_eq(menu.option_button("reserved").tooltip_text, I18n.t("top_menu.reserved_tip"))
	for id in MENU_IDS:
		assert_not_null(menu.option_button(id))
	for i in 4:
		var idx := i
		var center2 := RunDemoLayout.menu_button_rect().get_center()
		var angle := deg_to_rad(float(TopMenuRing.OPTION_ANGLES[idx]))
		var expect := center2 + Vector2(cos(angle), sin(angle)) * TopMenuRing.RING_RADIUS
		assert_almost_eq(menu.option_center(idx).x, expect.x, 0.001)
		assert_almost_eq(menu.option_center(idx).y, expect.y, 0.001)
	assert_almost_eq(menu.option_center(4).x, menu.option_center(0).x, 0.001, "索引取模回绕")


func test_constants_alias_helper_and_palette_baseline() -> void:
	assert_eq(TopMenu.MAIN_SIZE, TopMenuRing.MAIN_SIZE)
	assert_eq(TopMenu.MAIN_SIZE, RunDemoLayout.MENU_BUTTON_SIZE)
	assert_eq(TopMenu.OPTION_SIZE, TopMenuRing.OPTION_SIZE)
	assert_eq(TopMenu.OPTION_SIZE, 76.0)
	assert_eq(TopMenu.RING_RADIUS, TopMenuRing.RING_RADIUS)
	assert_eq(TopMenu.RING_RADIUS, 228.0)
	assert_eq(TopMenu.OPTION_ANGLES, TopMenuRing.OPTION_ANGLES)
	assert_eq(TopMenu.OPTION_ANGLES, [155.0, 133.3, 111.7, 90.0])
	assert_eq(TopMenu.ARC_PAD_DEG, TopMenuRing.ARC_PAD_DEG)
	assert_eq(TopMenu.ARC_PAD_DEG, 6.0)
	assert_eq(TopMenu.OPEN_SEC, TopMenuRing.OPEN_SEC)
	assert_eq(TopMenu.OPEN_SEC, 0.2)
	var menu := _build_menu()
	for kind in ["paper", "danger", "muted", "unknown"]:
		assert_eq(menu._option_palette(kind), TopMenuRing.option_palette(kind), "%s 调色板同源" % kind)
	assert_eq(TopMenuRing.option_palette("danger")["normal"], UiArt.COL_PINK, "危险钮粉底")
	assert_eq(TopMenuRing.option_palette("muted")["normal"], UiArt.COL_WOOD_DK, "预留钮深木底")
	assert_eq(TopMenuRing.option_palette("paper")["normal"], UiArt.COL_PAPER_HI, "纸钮亮纸底")
	assert_eq(menu.option_button("quit").get_theme_stylebox("normal").bg_color, UiArt.COL_PINK)
	assert_eq(menu.option_button("home").get_theme_stylebox("normal").bg_color, UiArt.COL_PAPER_HI)
	assert_eq(
		menu.option_button("reserved").get_theme_stylebox("disabled").bg_color, UiArt.COL_WOOD_DK
	)
	var fresh := TopMenuRing.make_option(menu.OPTIONS[0])
	assert_eq(fresh.name, "TopMenuItem_settings", "helper 直出选项节点同名")
	assert_eq((fresh.find_child("Label", true, false) as Label).text, I18n.t("settings.title"))
	assert_eq(
		fresh.get_theme_stylebox("normal").bg_color,
		UiArt.COL_PAPER_HI,
		"helper 直出纸钮底色",
	)
	fresh.free()
	## 圆形：圆角 = 半径；无描边；focus 为空样式
	var probe := Button.new()
	TopMenuRing.style_circle(probe, 40.0, {"normal": UiArt.COL_ACCENT})
	var probe_style := probe.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(probe_style.corner_radius_top_left, 20, "圆角 = 半径")
	assert_eq(probe_style.corner_radius_bottom_right, 20)
	assert_eq(probe_style.border_width_left, 0, "无描边")
	assert_eq(probe_style.bg_color, UiArt.COL_ACCENT)
	assert_true(probe.get_theme_stylebox("focus") is StyleBoxEmpty, "焦点框空样式")
	probe.free()


func test_open_close_toggle_and_option_callbacks() -> void:
	var demo := _fake_demo()
	demo._battle_exit.closed_count = 0
	var menu := _build_menu(demo)
	var ring := menu.get_mask().get_parent().find_child("TopMenuRing", true, false) as Control
	assert_not_null(ring)
	assert_false(menu.is_open())
	menu.open()
	assert_true(menu.is_open(), "open 后打开")
	assert_eq(demo._battle_exit.closed_count, 1, "打开环形菜单先收离开确认")
	assert_true(menu._mask.visible)
	assert_true(ring.visible)
	assert_false(menu._settings_layer.visible)
	assert_eq(menu._main_icon.texture, UiIcons.texture("exit", UiArt.COL_PAPER_HI), "打开后主图标切 exit")
	for id in MENU_IDS:
		assert_true(menu.option_button(id).visible, "%s 可见" % id)
	menu.close()
	assert_false(menu.is_open())
	assert_false(menu._mask.visible)
	assert_false(ring.visible)
	assert_false(menu._settings_layer.visible)
	assert_eq(menu._main_icon.texture, UiIcons.texture("menu", UiArt.COL_PAPER_HI), "收起后主图标回 menu")
	for i in menu._options.size():
		var btn := menu._options[i]
		assert_false(btn.visible)
		assert_eq(btn.scale, Vector2.ONE, "收起归位缩放")
		assert_eq(btn.modulate, Color(1, 1, 1, 1), "收起归位透明度")
		var center := btn.position + btn.size * 0.5
		assert_almost_eq(center.x, menu.option_center(i).x, 0.01, "收起归位到环上")
		assert_almost_eq(center.y, menu.option_center(i).y, 0.01, "收起归位到环上")
	menu.toggle()
	assert_true(menu.is_open(), "toggle 打开")
	menu.toggle()
	assert_false(menu.is_open(), "toggle 收起")
	## 遮罩点击：左键按下 / 触摸按下关闭；右键不关
	menu.open()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	menu._on_mask_input(ev)
	assert_true(menu.is_open(), "右键不关")
	ev.button_index = MOUSE_BUTTON_LEFT
	menu._on_mask_input(ev)
	assert_false(menu.is_open(), "左键按下关闭")
	menu.open()
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	menu._on_mask_input(touch)
	assert_false(menu.is_open(), "触摸按下关闭")
	## 选项回调：home / quit 先关再弹离开确认；settings 进设置卡
	menu.open()
	menu._on_option_pressed("home")
	assert_false(menu.is_open())
	assert_eq(demo._battle_exit.home_count, 1, "home 走离开确认 open_home")
	menu.open()
	menu._on_option_pressed("quit")
	assert_false(menu.is_open())
	assert_eq(demo._battle_exit.quit_count, 1, "quit 走离开确认 open_quit")
	menu.open()
	menu._on_option_pressed("settings")
	assert_false(menu.is_open())
	assert_true(menu.is_settings_open(), "settings 进设置卡")
	assert_false(ring.visible, "设置卡打开时导轨隐藏")
	assert_true(menu._mask.visible)
	assert_true(menu._settings_layer.visible)
	menu.close()
	assert_false(menu.is_settings_open())
	menu._on_option_pressed("reserved")
	assert_false(menu.is_open(), "未知/预留选项 no-op")


func test_open_anim_starts_from_main_button_and_kills_tween() -> void:
	var menu := _build_menu()
	assert_null(menu._tween, "起始无动效")
	menu.open()
	var host: Control = menu.get_mask().get_parent().get_parent() as Control
	assert_not_null(host, "菜单挂在宿主控件下")
	assert_not_null(menu._tween, "打开时创建展开动效")
	assert_true(menu._tween.is_valid(), "动效有效")
	var origin := RunDemoLayout.menu_button_rect().get_center() - Vector2(76.0, 76.0) * 0.5
	for i in menu._options.size():
		var btn := menu._options[i]
		assert_almost_eq(btn.position.x, origin.x, 0.01, "起始位置在主按钮中心")
		assert_almost_eq(btn.position.y, origin.y, 0.01, "起始位置在主按钮中心")
		assert_eq(btn.scale, Vector2(0.55, 0.55), "起始缩放 0.55")
		assert_eq(btn.modulate.a, 0.0, "起始透明")
	menu._play_open_anim()
	assert_not_null(menu._tween, "重复播放仍保留一个有效动效")
	assert_true(menu._tween.is_valid())
	menu.close()
	assert_null(menu._tween, "收起时 kill 并清空动效")
	menu._kill_tween()
	assert_null(menu._tween, "无动效时 kill 安全")


func test_thin_delegates_match_helper_and_source_contract() -> void:
	var menu := _build_menu()
	menu._set_main_icon("home")
	assert_eq(
		menu._main_icon.texture, UiIcons.texture("home", UiArt.COL_PAPER_HI), "_set_main_icon 委托生效"
	)
	menu._set_main_icon("menu")
	var btn := menu.option_button("home")
	menu._place_option(btn, 2)
	var center := btn.position + btn.size * 0.5
	assert_almost_eq(center.x, menu.option_center(2).x, 0.01, "_place_option 委托走 option_center")
	assert_almost_eq(center.y, menu.option_center(2).y, 0.01, "_place_option 委托走 option_center")
	var made := menu._make_option(menu.OPTIONS[1])
	assert_eq(made.name, "TopMenuItem_home", "_make_option 委托直出")
	made.free()
	var menu_src := FileAccess.get_file_as_string("res://view/top_menu.gd")
	var helper_src := FileAccess.get_file_as_string("res://view/top_menu_ring.gd")
	for call in [
		"TopMenuRing.build_mask(self)",
		"TopMenuRing.build_ring(self)",
		"TopMenuRing.draw_ring(self)",
		"TopMenuRing.build_options(self)",
		"TopMenuRing.make_option(spec)",
		"TopMenuRing.build_main_button(self)",
		"TopMenuRing.style_circle(btn, diameter, palette)",
		"TopMenuRing.option_palette(kind)",
		"TopMenuRing.set_main_icon(self, icon_name)",
		"TopMenuRing.place_option(self, btn, index)",
		"TopMenuRing.play_open_anim(self)",
		"TopMenuRing.kill_tween(self)",
	]:
		assert_true(menu_src.contains(call), "薄委托缺失：%s" % call)
	assert_true(menu_src.contains("TopMenuSettings.build_settings(self)"), "设置块仍走 TopMenuSettings")
	assert_true(
		FileAccess.get_file_as_string("res://view/top_menu_settings.gd").contains(
			"class_name TopMenuSettings"
		),
		"设置块仍在 top_menu_settings.gd",
	)
	assert_true(helper_src.contains("class_name TopMenuRing"), "helper 声明 class_name")
	assert_false(helper_src.contains("extends TopMenu"), "helper 不反向引用 TopMenu")
	assert_false(helper_src.contains("as TopMenu"), "helper 不反向引用 TopMenu")
	assert_false(helper_src.contains(": TopMenu"), "helper 不反向引用 TopMenu")
	assert_false(helper_src.contains("-> TopMenu"), "helper 不反向引用 TopMenu")
	for raw in helper_src.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("func "):
			assert_true(false, "helper 含非 static 函数：%s" % line)
		elif line.begins_with("static func "):
			pass
	var menu_lines := _count_lines(menu_src)
	var helper_lines := _count_lines(helper_src)
	assert_true(menu_lines <= 340, "top_menu.gd ≤340 行（实际 %d）" % menu_lines)
	assert_true(helper_lines <= 260, "top_menu_ring.gd ≤260 行（实际 %d）" % helper_lines)


func _count_lines(src: String) -> int:
	var lines := src.split("\n")
	while lines.size() > 0 and (lines[lines.size() - 1] == "" or lines[lines.size() - 1] == "\n"):
		lines.remove_at(lines.size() - 1)
	return lines.size()
