extends GutTest

## 摊位莉拉气泡轮换（队列 `stall-bubble-rotate`）：与首页共用 HomeBubbleRotator + 同一 6s 周期，
## 3 句文案 stall.bubble / stall.bubble_2 / stall.bubble_3（zh_CN + en_US 双表）；
## 首帧仍第 1 句；UiMotion.enabled=false 不轮换不重弹；点摊主只重弹当前句不切句；
## 三句文案在 396×88 气泡内 ≤2 行不溢出；首页默认 3 句（HomeBubbleRotator.KEYS）不回归。

const STALL_KEYS: Array[String] = ["stall.bubble", "stall.bubble_2", "stall.bubble_3"]
const HOME_KEYS: Array[String] = ["home.bubble", "home.bubble_2", "home.bubble_3"]

var _screen: StallScreen


func before_each() -> void:
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	SaveStore.set_shared(MemorySaveStore.new())
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false


func after_each() -> void:
	_screen = null
	UiMotion.enabled = true
	UiMotion.reset_cache()
	I18n.reset()
	GameAssets.clear_cache()
	GameRouter.reset_for_tests()
	SaveStore.set_shared(MemorySaveStore.new())


func _build() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	_screen = StallScreen.new()
	var root := _screen.build(host, {})
	root.visible = true
	return root


func _label(root: Control) -> Label:
	return root.find_child("StallBubbleLabel", true, false) as Label


func _rotator(root: Control) -> HomeBubbleRotator:
	var rot := root.find_child("BubbleRotator", true, false) as HomeBubbleRotator
	assert_not_null(rot, "摊位气泡挂 HomeBubbleRotator")
	if rot != null:
		rot.set_process(false)
	return rot


func _anim(root: Control) -> UiMotionAnimator:
	var bubble := root.find_child("StallBubble", true, false) as Control
	assert_not_null(bubble)
	if bubble == null:
		return null
	var anim := bubble.find_child("PopAnimator", true, false) as UiMotionAnimator
	assert_not_null(anim, "气泡挂 UiMotionAnimator pop 驱动")
	if anim != null:
		anim.set_process(false)
	return anim


func _strings(locale: String) -> Dictionary:
	return GameAssets.json("res://data/i18n/%s.json" % locale).get("strings", {}) as Dictionary


func _has_cjk(text: String) -> bool:
	for i in text.length():
		var code := text.unicode_at(i)
		if code >= 0x4E00 and code <= 0x9FFF:
			return true
	return false


func test_three_stall_lines_exist_in_both_locales_and_home_default_unchanged() -> void:
	assert_eq(HomeBubbleRotator.KEYS, HOME_KEYS, "首页默认 3 句不回归")
	assert_almost_eq(UiMotion.bubble_rotate_period_s(), 6.0, 0.001, "与首页同一 6s 周期")
	var zh := _strings("zh_CN")
	var en := _strings("en_US")
	assert_eq(en.size(), zh.size(), "zh/en 双表 key 数一致")
	for key in STALL_KEYS:
		assert_true(zh.has(key), "zh_CN 有 %s" % key)
		assert_true(en.has(key), "en_US 有 %s" % key)
		var zh_text := str(zh.get(key, ""))
		var en_text := str(en.get(key, ""))
		assert_gt(zh_text.length(), 0, "zh_CN %s 非空" % key)
		assert_gt(en_text.length(), 0, "en_US %s 非空" % key)
		assert_false(_has_cjk(en_text), "en_US %s 无中文残留" % key)
		assert_ne(en_text, zh_text, "en_US %s 是真翻译" % key)


func test_attach_generic_keys_and_empty_falls_back_to_home_keys() -> void:
	var label_a := Label.new()
	add_child_autofree(label_a)
	var custom: Array[String] = ["stall.bubble_2", "stall.bubble_3"]
	var rot_a := HomeBubbleRotator.attach(label_a, null, custom)
	rot_a.set_process(false)
	assert_eq(rot_a.keys, custom, "attach 接受自定义 keys")
	assert_eq(rot_a.current_key(), "stall.bubble_2", "current_key 读自定义 keys")
	var label_b := Label.new()
	add_child_autofree(label_b)
	var empty: Array[String] = []
	var rot_b := HomeBubbleRotator.attach(label_b, null, empty)
	rot_b.set_process(false)
	assert_eq(rot_b.keys, HOME_KEYS, "空 keys 回落首页 3 句")
	assert_eq(rot_b.current_key(), "home.bubble", "回落首句 home.bubble")


func test_stall_bubble_first_line_before_first_frame_with_rotator() -> void:
	var root := _build()
	var label := _label(root)
	assert_eq(label.text, I18n.t("stall.bubble"), "首帧前仍显示第 1 句")
	var rot := _rotator(root)
	if rot == null:
		return
	assert_eq(rot.index, 0, "初始句序 0")
	assert_eq(rot.keys, STALL_KEYS, "摊位 keys 为 stall 三句")
	assert_eq(rot.current_key(), "stall.bubble", "当前句 key = stall.bubble")
	assert_almost_eq(rot.period_s(), 6.0, 0.001, "周期读 motion.json")


func test_stall_bubble_rotates_each_period_pops_and_loops_back() -> void:
	var root := _build()
	var label := _label(root)
	var rot := _rotator(root)
	var anim := _anim(root)
	if rot == null or anim == null:
		return
	anim._process(1.0)
	assert_true(anim.is_done(), "首播 pop 已结束")
	rot._process(5.9)
	assert_eq(rot.index, 0, "未满 6s 不切句")
	assert_eq(label.text, I18n.t("stall.bubble"))
	assert_true(anim.is_done(), "未满 6s 不重弹")
	rot._process(0.2)
	assert_eq(rot.index, 1, "满 6s 切到第 2 句")
	assert_eq(label.text, I18n.t("stall.bubble_2"), "第 2 句文案")
	assert_false(anim.is_done(), "切句复用 UiMotionAnimator pop 重弹")
	anim._process(1.0)
	assert_true(anim.is_done(), "重弹 0.25s 后收尾")
	rot._process(6.0)
	assert_eq(rot.index, 2, "再 6s 切到第 3 句")
	assert_eq(label.text, I18n.t("stall.bubble_3"), "第 3 句文案")
	rot._process(6.0)
	assert_eq(rot.index, 0, "第 3 句后回到第 1 句（0→1→2→0 循环）")
	assert_eq(label.text, I18n.t("stall.bubble"), "循环回第 1 句文案")
	assert_false(anim.is_done(), "回到第 1 句也重弹")


func test_disabled_motion_keeps_first_line_and_never_replays() -> void:
	var root := _build()
	var label := _label(root)
	var rot := _rotator(root)
	var anim := _anim(root)
	if rot == null or anim == null:
		return
	anim._process(1.0)
	UiMotion.enabled = false
	rot._process(7.0)
	assert_eq(rot.index, 0, "enabled=false 不轮换")
	assert_eq(label.text, I18n.t("stall.bubble"), "仍保持第 1 句")
	assert_true(anim.is_done(), "enabled=false 不重弹")


func test_keeper_tap_replays_current_line_without_changing_cycle() -> void:
	var root := _build()
	var label := _label(root)
	var rot := _rotator(root)
	var anim := _anim(root)
	if rot == null or anim == null:
		return
	rot._process(6.0)
	assert_eq(rot.index, 1)
	anim._process(1.0)
	assert_true(anim.is_done())
	var keeper := root.find_child("StallKeeper", true, false) as BossLady
	assert_not_null(keeper, "摊位摊主节点存在")
	if keeper == null:
		return
	keeper.set_process(false)
	keeper.tap()
	assert_false(anim.is_done(), "点摊主仍立刻重弹当前句")
	assert_eq(rot.index, 1, "点摊主不改句序")
	assert_eq(label.text, I18n.t("stall.bubble_2"), "当前句文案不变")


func test_rotation_uses_en_us_copy_after_locale_switch() -> void:
	assert_true(I18n.set_locale("en_US"), "切到 en_US")
	var root := _build()
	var label := _label(root)
	var rot := _rotator(root)
	if rot == null:
		return
	assert_eq(label.text, I18n.t("stall.bubble"), "en_US 第 1 句")
	rot._process(6.0)
	assert_eq(label.text, I18n.t("stall.bubble_2"), "切到第 2 句英文")
	assert_false(_has_cjk(label.text), "新句英文无中文残留")
	rot._process(6.0)
	assert_eq(label.text, I18n.t("stall.bubble_3"), "切到第 3 句英文")
	assert_false(_has_cjk(label.text), "第 3 句英文无中文残留")


func test_all_three_lines_fit_bubble_in_both_locales() -> void:
	var root := _build()
	var label := _label(root)
	if label == null:
		return
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale), "切到 %s" % locale)
		for key in STALL_KEYS:
			label.text = I18n.t(key)
			var need := label.get_line_count() * label.get_line_height()
			assert_lte(need, int(label.size.y), "%s %s 文案不溢出气泡（需 %d ≤ 88）" % [locale, key, need])


func test_source_contract_and_line_locks() -> void:
	var rot_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/home_bubble_rotator.gd")
	)
	assert_ne(rot_src, "", "读到 home_bubble_rotator.gd")
	assert_true(rot_src.contains("var keys:"), "HomeBubbleRotator 有 keys 字段")
	assert_true(rot_src.contains("keys: Array[String] = KEYS"), "attach 第三参默认 KEYS")
	assert_true(rot_src.contains("keys[index % keys.size()]"), "current_key 读 keys")
	assert_lte(
		rot_src.split("\n").size(),
		130,
		"home_bubble_rotator ≤130 行（现 %d）" % rot_src.split("\n").size()
	)
	var build_src := FileAccess.get_file_as_string(
		ProjectSettings.globalize_path("res://view/stall_screen_build.gd")
	)
	assert_ne(build_src, "", "读到 stall_screen_build.gd")
	assert_true(build_src.contains("BUBBLE_KEYS"), "stall build 定义 BUBBLE_KEYS")
	assert_true(
		build_src.contains("HomeBubbleRotator.attach(label, host._bubble_anim, BUBBLE_KEYS)"),
		"build_bubble 挂 HomeBubbleRotator"
	)
	assert_lte(
		build_src.split("\n").size(),
		240,
		"stall_screen_build ≤240 行（现 %d）" % build_src.split("\n").size(),
	)
