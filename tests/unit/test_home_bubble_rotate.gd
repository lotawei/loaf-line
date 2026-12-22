extends GutTest

## 首页气泡轮换（队列 `home-bubble-rotate`，设计稿 home-codex-redesign.md §4「气泡：3 句轮流 6s」）：
## 3 句文案 home.bubble / home.bubble_2 / home.bubble_3（zh_CN + en_US 双表）；
## 每 `bubble_rotate.period_ms`（data/ui/motion.json，6000ms）切下一句并复用 UiMotionAnimator pop 重弹，
## 句序 0→1→2→0 循环；首帧前 / 暂停态仍显示第 1 句（golden 零像素差异）；
## `UiMotion.enabled = false` 不轮换不重弹，保持第 1 句；点老板娘仍立刻重弹当前句、不改句序。

const KEYS := ["home.bubble", "home.bubble_2", "home.bubble_3"]


func before_each() -> void:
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


func _title() -> Control:
	var host := Control.new()
	add_child_autofree(host)
	return TitleScreen.new().build(host, {}, {})


func _label(title: Control) -> Label:
	return title.find_child("BossBubbleLabel", true, false) as Label


func _rotator(title: Control) -> HomeBubbleRotator:
	var rot := title.find_child("BubbleRotator", true, false) as HomeBubbleRotator
	assert_not_null(rot, "气泡挂 HomeBubbleRotator")
	if rot != null:
		rot.set_process(false)
	return rot


func _anim(title: Control) -> UiMotionAnimator:
	var bubble := title.find_child("BossBubble", true, false) as Control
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


func test_bubble_rotate_params_and_three_lines_in_both_locales() -> void:
	var cfg := UiMotion.section("bubble_rotate")
	assert_almost_eq(float(cfg.get("period_ms", 0.0)), 6000.0, 0.001, "6s 周期来自 motion.json")
	assert_almost_eq(UiMotion.bubble_rotate_period_s(), 6.0, 0.001, "纯函数读同一参数")
	assert_eq(HomeBubbleRotator.KEYS, KEYS, "3 句：home.bubble 为首句 + bubble_2/bubble_3")
	var zh := _strings("zh_CN")
	var en := _strings("en_US")
	for key in KEYS:
		assert_true(zh.has(key), "zh_CN 有 %s" % key)
		assert_true(en.has(key), "en_US 有 %s" % key)
		var en_text := str(en.get(key, ""))
		assert_gt(en_text.length(), 0, "en_US %s 非空" % key)
		assert_false(_has_cjk(en_text), "en_US %s 无中文残留" % key)
		assert_ne(en_text, str(zh.get(key, "")), "en_US %s 是真翻译" % key)
	assert_eq(en.size(), zh.size(), "zh/en 双表 key 数一致")


func test_bubble_shows_first_line_before_first_frame_with_rotator() -> void:
	var title := _title()
	var label := _label(title)
	assert_eq(label.text, I18n.t("home.bubble"), "首帧前 / 暂停态仍显示第 1 句")
	var rot := _rotator(title)
	if rot == null:
		return
	assert_eq(rot.index, 0, "初始句序 0")
	assert_eq(rot.current_key(), "home.bubble", "当前句 key = home.bubble")
	assert_almost_eq(rot.period_s(), 6.0, 0.001, "周期读 motion.json")


func test_bubble_rotates_each_period_pops_and_loops_back() -> void:
	var title := _title()
	var label := _label(title)
	var rot := _rotator(title)
	var anim := _anim(title)
	if rot == null or anim == null:
		return
	anim._process(1.0)
	assert_true(anim.is_done(), "首播 pop 已结束")
	rot._process(5.9)
	assert_eq(rot.index, 0, "未满 6s 不切句")
	assert_eq(label.text, I18n.t("home.bubble"))
	assert_true(anim.is_done(), "未满 6s 不重弹")
	rot._process(0.2)
	assert_eq(rot.index, 1, "满 6s 切到第 2 句")
	assert_eq(label.text, I18n.t("home.bubble_2"), "第 2 句文案")
	assert_false(anim.is_done(), "切句复用 UiMotionAnimator pop 重弹")
	anim._process(1.0)
	assert_true(anim.is_done(), "重弹 0.25s 后收尾")
	rot._process(6.0)
	assert_eq(rot.index, 2, "再 6s 切到第 3 句")
	assert_eq(label.text, I18n.t("home.bubble_3"), "第 3 句文案")
	rot._process(6.0)
	assert_eq(rot.index, 0, "第 3 句后回到第 1 句（0→1→2→0 循环）")
	assert_eq(label.text, I18n.t("home.bubble"), "循环回第 1 句文案")
	assert_false(anim.is_done(), "回到第 1 句也重弹")


func test_disabled_motion_keeps_first_line_and_never_replays() -> void:
	var title := _title()
	var label := _label(title)
	var rot := _rotator(title)
	var anim := _anim(title)
	if rot == null or anim == null:
		return
	anim._process(1.0)
	UiMotion.enabled = false
	rot._process(7.0)
	assert_eq(rot.index, 0, "enabled=false 不轮换")
	assert_eq(label.text, I18n.t("home.bubble"), "仍保持第 1 句")
	assert_true(anim.is_done(), "enabled=false 不重弹")


func test_rotation_uses_en_us_copy_after_locale_switch() -> void:
	assert_true(I18n.set_locale("en_US"), "切到 en_US")
	var title := _title()
	var label := _label(title)
	var rot := _rotator(title)
	if rot == null:
		return
	assert_eq(label.text, I18n.t("home.bubble"), "en_US 第 1 句")
	rot._process(6.0)
	assert_eq(label.text, I18n.t("home.bubble_2"), "切到第 2 句英文")
	assert_false(_has_cjk(label.text), "新句英文无中文残留")
	rot._process(6.0)
	assert_eq(label.text, I18n.t("home.bubble_3"), "切到第 3 句英文")
	assert_false(_has_cjk(label.text), "第 3 句英文无中文残留")


func test_boss_tap_still_replays_current_line_without_touching_cycle() -> void:
	var title := _title()
	var label := _label(title)
	var rot := _rotator(title)
	var anim := _anim(title)
	if rot == null or anim == null:
		return
	rot._process(6.0)
	assert_eq(rot.index, 1)
	anim._process(1.0)
	assert_true(anim.is_done())
	var boss := title.find_child("BossLady", true, false) as BossLady
	boss.set_process(false)
	boss.tap()
	assert_false(anim.is_done(), "点老板娘仍立刻重弹当前句")
	assert_eq(rot.index, 1, "点老板娘不改句序")
	assert_eq(label.text, I18n.t("home.bubble_2"), "当前句文案不变")


func test_all_three_lines_fit_bubble_in_both_locales() -> void:
	var title := _title()
	var label := _label(title)
	var rot := _rotator(title)
	if rot == null:
		return
	for locale in ["zh_CN", "en_US"]:
		assert_true(I18n.set_locale(locale), "切到 %s" % locale)
		for key in KEYS:
			label.text = I18n.t(key)
			var need := label.get_line_count() * label.get_line_height()
			assert_lte(need, int(label.size.y), "%s %s 文案不溢出气泡（需 %d ≤ 104）" % [locale, key, need])
