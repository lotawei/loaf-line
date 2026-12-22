extends GutTest

## 首页 / 图鉴动效 pass（队列 `ui-motion-pass`，设计稿 docs/design/ui-redesign/home-codex-redesign.md §4）：
## 动效参数唯一来源 data/ui/motion.json；UiMotion 纯函数（easing / 呼吸 / 眨眼 / squash / 气泡 / tab / 轮播）；
## BossLady 分层动画（transform-only）；气泡 pop 驱动；HomeTabBar 选中弹跳；图鉴轮播拖动 + snap + 侧卡 2.5D。

var _rec: Dictionary = {}


func before_each() -> void:
	_rec = {}
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	StoryCopy.reset()


func after_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameRouter.reset_for_tests()
	StoryCopy.reset()
	SaveStore.set_shared(MemorySaveStore.new())


func _title(data: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	return TitleScreen.new().build(host, {}, data)


func _collection() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	var screen := CollectionScreen.new()
	var root := screen.build(host, {"on_back": func() -> void: pass})
	root.visible = true
	return root


func test_motion_data_is_single_source_of_truth() -> void:
	var p := UiMotion.params()
	assert_eq(str(p.get("schema_version", "")), "ui_motion/1", "motion 数据表存在且带 schema")
	assert_eq(UiMotion.max_concurrent(), 8, "单屏同时动画 ≤8")
	var idle := UiMotion.section("boss_idle")
	var breath := UiMotion._pair(idle, "scale_y", Vector2.ZERO)
	assert_almost_eq(breath.x, 1.0, 0.0001)
	assert_almost_eq(breath.y, 1.03, 0.0001)
	assert_almost_eq(float(idle.get("period_ms", 0.0)), 1600.0, 0.001)
	var blink := UiMotion.section("boss_blink")
	var wait_pair := UiMotion._pair(blink, "random_s", Vector2.ZERO)
	assert_almost_eq(wait_pair.x, 4.0, 0.001)
	assert_almost_eq(wait_pair.y, 6.0, 0.001)
	assert_almost_eq(float(blink.get("duration_ms", 0.0)), 120.0, 0.001)
	var tap := UiMotion.section("boss_tap")
	var squash := UiMotion._triple(tap, "squash_y", Vector3.ZERO)
	assert_almost_eq(squash.x, 0.94, 0.0001)
	assert_almost_eq(squash.y, 1.06, 0.0001)
	assert_almost_eq(squash.z, 1.0, 0.0001)
	assert_almost_eq(float(tap.get("duration_ms", 0.0)), 320.0, 0.001)
	assert_almost_eq(float(tap.get("tail_swing_s", 0.0)), 2.4, 0.001)
	var bubble := UiMotion.section("bubble_pop")
	assert_eq(UiMotion._pair(bubble, "scale", Vector2.ZERO), Vector2(0.86, 1.0))
	assert_almost_eq(float(bubble.get("duration_ms", 0.0)), 250.0, 0.001)
	var tab := UiMotion.section("tab_select")
	assert_almost_eq(float(tab.get("jump_px", 0.0)), -6.0, 0.001)
	assert_almost_eq(float(tab.get("duration_ms", 0.0)), 280.0, 0.001)
	var page := UiMotion.section("page_transition")
	assert_almost_eq(float(page.get("page_out_ms", 0.0)), 180.0, 0.001)
	assert_almost_eq(float(page.get("page_in_ms", 0.0)), 240.0, 0.001)
	assert_almost_eq(float(page.get("rise_px", 0.0)), 12.0, 0.001)
	var car := UiMotion.section("carousel_25d")
	assert_almost_eq(UiMotion.drag_px_per_slot(), 120.0, 0.001)
	assert_almost_eq(float(car.get("side_rotate_deg", 0.0)), 8.0, 0.001)
	assert_almost_eq(float(car.get("side_scale", 0.0)), 0.86, 0.001)
	assert_almost_eq(float(car.get("side_opacity", 0.0)), 0.55, 0.001)
	assert_almost_eq(float(car.get("snap_ms", 0.0)), 320.0, 0.001)
	assert_eq(str(car.get("easing", "")), "cubic-bezier(0.22,1,0.36,1)")


func test_easing_and_snap_curve() -> void:
	assert_almost_eq(UiMotion.ease_in_out(0.0), 0.0, 0.000001)
	assert_almost_eq(UiMotion.ease_in_out(0.5), 0.5, 0.000001)
	assert_almost_eq(UiMotion.ease_in_out(1.0), 1.0, 0.000001)
	assert_almost_eq(UiMotion.ease_out_back(0.0), 0.0, 0.000001)
	assert_almost_eq(UiMotion.ease_out_back(1.0), 1.0, 0.000001)
	assert_gt(UiMotion.ease_out_back(0.7), 1.0, "ease-out-back 中段过冲")
	assert_almost_eq(UiMotion.spring(0.0), 0.0, 0.000001)
	assert_almost_eq(UiMotion.spring(1.0), 1.0, 0.000001)
	assert_almost_eq(UiMotion.snap_curve(0.0), 0.0, 0.001)
	assert_almost_eq(UiMotion.snap_curve(1.0), 1.0, 0.001)
	assert_gt(UiMotion.snap_curve(0.3), UiMotion.ease_in_out(0.3), "snap bezier 前段更快")
	assert_true(
		UiMotion.snap_curve(0.5) >= UiMotion.snap_curve(0.4),
		"snap cubic-bezier(0.22,1,0.36,1) 单调不进",
	)


func test_boss_bubble_tab_carousel_state_curves() -> void:
	assert_almost_eq(UiMotion.breath_scale(0.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.breath_scale(0.5), 1.03, 0.0001, "呼吸半周期到最高")
	assert_almost_eq(UiMotion.breath_scale(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.tap_squash(0.0), 0.94, 0.0001)
	assert_almost_eq(UiMotion.tap_squash(0.5), 1.06, 0.0001)
	assert_almost_eq(UiMotion.tap_squash(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.blink_eye_scale(0.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.blink_eye_scale(0.5), 0.08, 0.0001, "眨眼中点闭眼")
	assert_almost_eq(UiMotion.blink_eye_scale(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.tail_wag_deg(0.0), 0.0, 0.0001)
	assert_almost_eq(UiMotion.tail_wag_deg(1.0), 0.0, 0.0001)
	assert_gt(absf(UiMotion.tail_wag_deg(0.125)), 0.5, "尾巴摆动中段有幅度")
	assert_almost_eq(UiMotion.bubble_scale(0.0), 0.86, 0.0001)
	assert_almost_eq(UiMotion.bubble_scale(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.bubble_fade(0.0), 0.0, 0.0001)
	assert_almost_eq(UiMotion.bubble_fade(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.tab_jump_offset(0.0), 0.0, 0.0001)
	assert_lt(UiMotion.tab_jump_offset(0.2), -1.0, "tab 选中上跳为负（向上）")
	assert_gt(UiMotion.tab_jump_offset(0.2), -8.0, "上跳不超 -6px 过冲太多")
	assert_almost_eq(UiMotion.tab_jump_offset(1.0), 0.0, 0.0001)
	assert_almost_eq(UiMotion.tab_pill_scale_x(1.0), 1.0, 0.0001)
	assert_almost_eq(UiMotion.page_rise_offset(0.0), 12.0, 0.0001)
	assert_almost_eq(UiMotion.page_rise_offset(1.0), 0.0, 0.0001)
	assert_eq(UiMotion.drag_step(130.0), 1)
	assert_eq(UiMotion.drag_step(-130.0), -1)
	assert_eq(UiMotion.drag_step(40.0), 0)
	assert_eq(UiMotion.drag_step(-70.0), -1)
	assert_almost_eq(UiMotion.snap_remainder(130.0), 10.0, 0.001)
	assert_almost_eq(UiMotion.snap_remainder(-250.0), -10.0, 0.001)
	var right := UiMotion.carousel_side_transform(1.0)
	assert_almost_eq(float(right.get("rotate_deg", 0.0)), 8.0, 0.0001)
	assert_almost_eq(float(right.get("scale", 0.0)), 0.86, 0.0001)
	assert_almost_eq(float(right.get("opacity", 0.0)), 0.55, 0.0001)
	var left := UiMotion.carousel_side_transform(-1.0)
	assert_almost_eq(float(left.get("rotate_deg", 0.0)), -8.0, 0.0001)
	var center := UiMotion.carousel_side_transform(0.0)
	assert_almost_eq(float(center.get("rotate_deg", 0.0)), 0.0, 0.0001)
	assert_almost_eq(float(center.get("scale", 0.0)), 1.0, 0.0001)
	assert_almost_eq(float(center.get("opacity", 0.0)), 1.0, 0.0001)


func test_boss_lady_breath_blink_tap_are_transform_only() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var boss := BossLady.new()
	boss.size = BossLady.DESIGN_SIZE
	host.add_child(boss)
	boss.set_process(false)
	var eyes := boss.eyes_layer()
	var tail := boss.tail_layer()
	assert_not_null(eyes, "眨眼用自绘分层 BossEyes")
	assert_not_null(tail, "尾巴用自绘分层 BossTail")
	assert_false(eyes is TextureRect)
	assert_false(tail is TextureRect)
	boss._idle_t = 0.0
	boss.step_animation(0.8)
	assert_almost_eq(boss.scale.y, 1.03, 0.002, "呼吸半周期 scaleY = 1.03")
	boss.step_animation(0.8)
	assert_almost_eq(boss.scale.y, 1.0, 0.002, "呼吸整周期回 1")
	boss._blink_wait = 0.0
	boss.step_animation(0.01)
	assert_true(boss.is_blinking(), "4~6s 后触发眨眼")
	boss.step_animation(0.05)
	assert_lt(eyes.scale.y, 0.5, "眨眼靠 BossEyes.scale.y 压扁")
	boss.step_animation(0.2)
	assert_false(boss.is_blinking())
	assert_almost_eq(eyes.scale.y, 1.0, 0.0001, "眨完恢复")
	boss._idle_t = 0.0
	boss.tap()
	assert_true(boss.is_tapping())
	boss.step_animation(0.16)
	assert_gt(boss.scale.y, 1.02, "点击 squash 过冲到 1.06（叠加呼吸）")
	assert_gt(absf(boss.tail_wag_deg()), 0.5, "点击后尾巴摆")
	boss.step_animation(2.5)
	assert_false(boss.is_tapping())
	assert_almost_eq(boss.tail_wag_deg(), 0.0, 0.001, "尾巴摆 2.4s 后归位")
	UiMotion.enabled = false
	var frozen := boss.scale.y
	boss.step_animation(0.8)
	assert_eq(boss.scale.y, frozen, "enabled=false 不驱动动画（golden 稳态）")


func test_bubble_pop_and_boss_tap_replay() -> void:
	var title := _title()
	var bubble := title.find_child("BossBubble", true, false) as Control
	assert_not_null(bubble)
	assert_eq(bubble.scale, Vector2.ONE, "初始稳态 = 终态（暂停截图零差异）")
	assert_almost_eq(bubble.modulate.a, 1.0, 0.0001)
	var anim := bubble.find_child("PopAnimator", true, false) as UiMotionAnimator
	assert_not_null(anim, "气泡挂 UiMotionAnimator pop 驱动")
	anim.set_process(false)
	anim._process(0.05)
	assert_lt(bubble.scale.x, 1.0, "pop 起始 scale 0.86 侧")
	assert_lt(bubble.modulate.a, 1.0, "pop 起始 fade")
	anim._process(1.0)
	assert_almost_eq(bubble.scale.x, 1.0, 0.0001)
	assert_almost_eq(bubble.modulate.a, 1.0, 0.0001)
	assert_true(anim.is_done())
	var boss := title.find_child("BossLady", true, false) as BossLady
	boss.set_process(false)
	boss.tap()
	assert_true(boss.is_tapping(), "点老板娘触发 squash")
	assert_false(anim.is_done(), "点老板娘气泡重弹")
	anim._process(1.0)
	assert_almost_eq(bubble.scale.x, 1.0, 0.0001)


func test_tab_bar_bounce_and_pill_slide() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var bar := HomeTabBar.new().build(host, {}, "house", "BtnCollection")
	bar.set_process(false)
	assert_false(bar.is_bouncing(), "初始选中不播动效（稳态）")
	bar.set_active("collection")
	assert_true(bar.is_bouncing(), "换选中触发弹跳")
	var col := bar.find_child("TabCol_collection", true, false) as Control
	var pill := bar.find_child("TabPill_collection", true, false) as Control
	assert_not_null(col)
	assert_not_null(pill)
	bar._process(0.01)
	assert_lt(col.position.y, 0.0, "选中 tab 上跳")
	assert_lt(pill.scale.x, 1.0, "胶囊从左侧滑入")
	bar._process(0.5)
	assert_false(bar.is_bouncing())
	assert_eq(col.position, Vector2.ZERO, "弹完位置归零")
	assert_eq(pill.scale, Vector2.ONE, "胶囊落 1")


func test_page_rise_animator_keeps_steady_state_before_first_frame() -> void:
	var title := _title()
	var content := title.find_child("HomeContent", true, false) as Control
	assert_not_null(content)
	assert_eq(content.position, Vector2.ZERO, "首帧前是稳态（golden 暂停截图零差异）")
	assert_almost_eq(content.modulate.a, 1.0, 0.0001)
	var anim := content.find_child("RiseAnimator", true, false) as UiMotionAnimator
	assert_not_null(anim, "首页内容挂切页入场 rise 驱动")
	anim.set_process(false)
	anim._process(0.01)
	assert_gt(content.position.y, 0.0, "入场先从下方 12px 起")
	assert_lt(content.modulate.a, 1.0, "入场淡入")
	anim._process(1.0)
	assert_eq(content.position, Vector2.ZERO)
	assert_almost_eq(content.modulate.a, 1.0, 0.0001)
	var col := _collection()
	var col_content := col.find_child("CollectionContent", true, false) as Control
	assert_not_null(col_content.find_child("RiseAnimator", true, false), "图鉴页挂入场 rise")


func test_codex_carousel_drag_snap_and_side_cards_25d() -> void:
	var page := _collection()
	await get_tree().process_frame
	var drag := page.find_child("CarouselDragSurface", true, false) as CodexCarouselDrag
	assert_not_null(drag, "轮播拖动层存在")
	var layer := page.find_child("CodexCarousel", true, false) as Control
	assert_not_null(layer)
	drag.set_process(false)
	var side_next := page.find_child("CarouselSideNext", true, false) as Button
	var side_prev := page.find_child("CarouselSidePrev", true, false) as Button
	assert_almost_eq(side_next.rotation_degrees, 8.0, 0.01, "右侧卡 rotate 8°")
	assert_almost_eq(side_next.scale.x, 0.86, 0.01, "侧卡 scale 0.86")
	assert_almost_eq(side_next.modulate.a, 0.55, 0.01, "侧卡 opacity 0.55")
	assert_almost_eq(side_prev.rotation_degrees, -8.0, 0.01, "左侧卡 rotate -8°")
	var prev_name := (side_prev.find_child("SideName", true, false) as Label).text
	var first_name := _center_name(page)
	## 拖 -130px（> 半格 60px）→ 松手换到上一只（首尾循环）并 snap 归位
	drag._gui_input(_press(Vector2(360, 300)))
	drag._gui_input(_motion(Vector2(230, 300)))
	assert_almost_eq(layer.position.x, -130.0, 0.5, "拖动时轮播层跟随位移（transform）")
	assert_almost_eq(drag.current_offset_px(), -130.0, 0.5)
	drag._gui_input(_release())
	assert_eq(_center_name(page), prev_name, "松手跨格 → 换到左侧卡那只")
	assert_true(drag.is_snapping())
	assert_almost_eq(drag.current_offset_px(), -10.0, 0.5, "snap 起点是扣掉整格后的余量")
	drag.step_snap(0.5)
	assert_false(drag.is_snapping())
	assert_almost_eq(layer.position.x, 0.0, 0.001, "snap 结束回到原位")
	## 小拖动 40px（< 半格）→ 不换格，松手弹回原位
	drag._gui_input(_press(Vector2(360, 250)))
	drag._gui_input(_motion(Vector2(400, 250)))
	drag._gui_input(_release())
	assert_eq(_center_name(page), prev_name, "小拖动不换格")
	assert_true(drag.is_snapping())
	drag.step_snap(0.5)
	assert_almost_eq(layer.position.x, 0.0, 0.001)
	assert_eq(_center_name(page), prev_name)
	## 关动效：拖动不生效
	UiMotion.enabled = false
	drag._gui_input(_press(Vector2(360, 300)))
	drag._gui_input(_motion(Vector2(100, 300)))
	drag._gui_input(_release())
	assert_false(drag.is_snapping())
	assert_almost_eq(layer.position.x, 0.0, 0.001)
	assert_eq(_center_name(page), prev_name)
	assert_ne(first_name, "", "首只名字非空")


func _center_name(page: Node) -> String:
	return (page.find_child("CarouselCenterName", true, false) as Label).text


func _press(pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	return ev


func _release() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	return ev


func _motion(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	return ev
