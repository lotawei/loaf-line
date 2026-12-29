extends GutTest

## 首页动效补完（队列 `ui-motion-coin`，设计稿 home-codex-redesign.md §4「金币：弹起 18px + 旋转 360°，0.5s；数字滚动 0.4s」）：
## 参数唯一来源 data/ui/motion.json（coin_pop / count_roll）；UiMotion 纯函数（抬升弧线 / 旋转 / 数字插值）；
## 金币胶囊图标走 UiMotionAnimator 新增 coin 模式（transform-only）；数值 Label 走 HomeValueRoller（只改文本）。
## 首帧 _process 才应用起始态 → 暂停态/截图稳态 = 真实值（golden 零像素差异）；`UiMotion.enabled = false` 直接静止。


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


func _title(data: Dictionary = {}) -> Control:
	var host := Control.new()
	add_child_autofree(host)
	return TitleScreen.new().build(host, {}, data)


func _roller(root: Node, label_name: String) -> HomeValueRoller:
	var label := root.find_child(label_name, true, false) as Label
	assert_not_null(label, "标签存在：%s" % label_name)
	if label == null:
		return null
	return label.find_child("ValueRoller", true, false) as HomeValueRoller


func test_coin_motion_params_come_from_data_source() -> void:
	var p := UiMotion.params()
	assert_eq(str(p.get("schema_version", "")), "ui_motion/1")
	var coin := UiMotion.section("coin_pop")
	assert_almost_eq(float(coin.get("bounce_px", 0.0)), 18.0, 0.001, "弹起 18px 来自 motion.json")
	assert_almost_eq(float(coin.get("spin_deg", 0.0)), 360.0, 0.001, "旋转 360° 来自 motion.json")
	assert_almost_eq(float(coin.get("duration_ms", 0.0)), 500.0, 0.001, "弹起 0.5s")
	var roll := UiMotion.section("count_roll")
	assert_almost_eq(float(roll.get("duration_ms", 0.0)), 400.0, 0.001, "数字滚动 0.4s")


func test_coin_lift_spin_and_count_curves() -> void:
	assert_almost_eq(UiMotion.coin_lift_px(0.0), 0.0, 0.0001, "起止都在原位")
	assert_almost_eq(UiMotion.coin_lift_px(1.0), 0.0, 0.0001)
	assert_almost_eq(UiMotion.coin_lift_px(0.5), -18.0, 0.0001, "半程抬升 18px（向上为负）")
	assert_lt(UiMotion.coin_lift_px(0.25), 0.0, "前半程向上抬")
	assert_gt(UiMotion.coin_lift_px(0.25), -18.0, "不过冲超过 18px")
	assert_almost_eq(UiMotion.coin_spin_deg(0.0), 0.0, 0.0001)
	assert_almost_eq(UiMotion.coin_spin_deg(0.5), 180.0, 0.0001, "半程转半圈")
	assert_almost_eq(UiMotion.coin_spin_deg(1.0), 360.0, 0.0001, "整圈 360°")
	assert_eq(UiMotion.count_value(0.0, 0, 1260), 0, "起始值 from")
	assert_eq(UiMotion.count_value(1.0, 0, 1260), 1260, "终值精确等于真实值")
	assert_eq(UiMotion.count_value(1.0, 0, 7), 7)
	var mid := UiMotion.count_value(0.5, 0, 1260)
	assert_gt(mid, 0, "中段已开始滚动")
	assert_lt(mid, 1260, "中段未到终值")
	assert_gt(UiMotion.count_value(0.75, 0, 100), UiMotion.count_value(0.5, 0, 100), "单调递增")
	assert_eq(UiMotion.count_value(0.5, 10, 10), 10, "起终相同则不变")


func test_coin_icon_bounces_and_spins_then_settles() -> void:
	var title := _title({"coins": 1260})
	var icon := title.find_child("HomeCoinIcon", true, false) as TextureRect
	assert_not_null(icon, "金币图标存在")
	var label := title.find_child("HomeCoinsLabel", true, false) as Label
	assert_eq(label.text, "1,260", "首帧前（暂停态）Label 已是真实值")
	assert_eq(icon.position, Vector2(18, 18), "首帧前图标在稳态原位（首页 v2 胶囊 64 高）")
	assert_almost_eq(icon.rotation_degrees, 0.0, 0.0001, "首帧前无旋转")
	assert_eq(icon.pivot_offset, Vector2(14, 14), "绕图标自身中心旋转")
	var anim := icon.find_child("CoinAnimator", true, false) as UiMotionAnimator
	assert_not_null(anim, "金币图标挂 UiMotionAnimator（coin 模式）")
	if anim == null:
		return
	anim.set_process(false)
	anim._process(0.1)
	assert_lt(icon.position.y, 18.0, "弹起时向上位移（transform）")
	assert_gt(icon.rotation_degrees, 0.0, "弹起时旋转")
	assert_almost_eq(icon.position.x, 18.0, 0.0001, "只上下弹、不横向漂移")
	var mid_rot := icon.rotation_degrees
	anim._process(0.15)
	assert_gt(icon.rotation_degrees, mid_rot, "旋转持续到 360°")
	anim._process(1.0)
	assert_true(anim.is_done(), "0.5s 后结束")
	assert_eq(icon.position, Vector2(18, 18), "结束后回到原位")
	assert_almost_eq(icon.rotation_degrees, 0.0, 0.0001, "结束后旋转归零（整圈视觉等价）")


func test_coin_and_stat_numbers_roll_up_to_real_meta_values() -> void:
	var title := _title(
		{
			"coins": 1260,
			"wins": 7,
			"codex_done": 24,
			"codex_total": 24,
			"deepest": 5,
		}
	)
	var coins_roller := _roller(title, "HomeCoinsLabel")
	var wins_roller := _roller(title, "HomeStatValue_wins")
	var codex_roller := _roller(title, "HomeStatValue_codex")
	var deepest_roller := _roller(title, "HomeStatValue_deepest")
	assert_not_null(coins_roller, "金币数字挂滚动器")
	assert_not_null(wins_roller, "胜场数字挂滚动器")
	assert_not_null(codex_roller, "图鉴数字挂滚动器")
	assert_not_null(deepest_roller, "最深数字挂滚动器")
	if (
		coins_roller == null
		or wins_roller == null
		or codex_roller == null
		or deepest_roller == null
	):
		return
	var coins_label := title.find_child("HomeCoinsLabel", true, false) as Label
	var wins_label := title.find_child("HomeStatValue_wins", true, false) as Label
	var codex_label := title.find_child("HomeStatValue_codex", true, false) as Label
	var deepest_label := title.find_child("HomeStatValue_deepest", true, false) as Label
	assert_eq(coins_label.text, "1,260", "首帧前金币是真实值")
	assert_eq(wins_label.text, "7")
	assert_eq(codex_label.text, "24 / 24")
	assert_eq(deepest_label.text, "5 回合")
	for r in [coins_roller, wins_roller, codex_roller, deepest_roller]:
		r.set_process(false)
	wins_roller._process(0.05)
	assert_ne(wins_label.text, "7", "首帧离开终值（从 0 起滚）")
	assert_eq(wins_label.text, "0", "0.05/0.4 处 7 的滚动值 = 0")
	wins_roller._process(0.15)
	var mid_wins := int(wins_label.text)
	assert_gt(mid_wins, 0, "中段继续向上滚")
	assert_lt(mid_wins, 7, "中段尚未到终值")
	wins_roller._process(1.0)
	assert_eq(wins_label.text, "7", "终值等于真实 meta 胜场")
	assert_true(wins_roller.is_done())
	coins_roller._process(0.3)
	assert_ne(coins_label.text, "1,260", "金币数字也在滚")
	assert_true(coins_label.text.contains(","), "滚动中仍按千分位格式")
	coins_roller._process(1.0)
	assert_eq(coins_label.text, "1,260", "金币终值等于真实 meta 金币")
	codex_roller._process(1.0)
	assert_eq(codex_label.text, "24 / 24", "图鉴终值等于真实池子计数")
	deepest_roller._process(1.0)
	assert_eq(deepest_label.text, "5 回合", "最深终值等于真实 best_round")


func test_roll_can_be_disabled_and_zero_values_stay_steady() -> void:
	UiMotion.enabled = false
	var title := _title(
		{"coins": 1260, "wins": 7, "codex_done": 24, "codex_total": 24, "deepest": 0}
	)
	var icon := title.find_child("HomeCoinIcon", true, false) as TextureRect
	var anim := icon.find_child("CoinAnimator", true, false) as UiMotionAnimator
	anim.set_process(false)
	anim._process(0.1)
	assert_eq(icon.position, Vector2(18, 18), "enabled=false 金币不弹起")
	assert_almost_eq(icon.rotation_degrees, 0.0, 0.0001, "enabled=false 金币不旋转")
	assert_true(anim.is_done())
	var wins_roller := _roller(title, "HomeStatValue_wins")
	wins_roller.set_process(false)
	wins_roller._process(0.1)
	assert_eq(
		(title.find_child("HomeStatValue_wins", true, false) as Label).text,
		"7",
		"enabled=false 数字不滚"
	)
	assert_true(wins_roller.is_done())
	var deepest_roller := _roller(title, "HomeStatValue_deepest")
	assert_eq(
		(title.find_child("HomeStatValue_deepest", true, false) as Label).text, "—", "无记录显示破折号"
	)
	deepest_roller.set_process(false)
	deepest_roller._process(0.1)
	assert_eq((title.find_child("HomeStatValue_deepest", true, false) as Label).text, "—", "0 值不滚")
	UiMotion.enabled = true
	var plain := _title({"wins": 0, "coins": 0})
	var zero_roller := _roller(plain, "HomeStatValue_wins")
	zero_roller.set_process(false)
	zero_roller._process(0.1)
	assert_eq(
		(plain.find_child("HomeStatValue_wins", true, false) as Label).text, "0", "值为 0 时保持 0"
	)
	assert_true(zero_roller.is_done(), "值为 0 直接结束不空转")


func test_refresh_home_retargets_to_new_real_values() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var screen := TitleScreen.new()
	var root := screen.build(host, {}, {})
	var wins_label := root.find_child("HomeStatValue_wins", true, false) as Label
	assert_eq(wins_label.text, "0")
	screen.refresh_home({"coins": 40, "wins": 3, "codex_done": 12, "codex_total": 24, "deepest": 2})
	assert_eq(wins_label.text, "3", "刷新后稳态立刻等于新真实值")
	assert_eq((root.find_child("HomeStatValue_codex", true, false) as Label).text, "12 / 24")
	assert_eq((root.find_child("HomeStatValue_deepest", true, false) as Label).text, "2 回合")
	assert_eq((root.find_child("HomeCoinsLabel", true, false) as Label).text, "40")
	var wins_roller := _roller(root, "HomeStatValue_wins")
	wins_roller.set_process(false)
	wins_roller._process(0.1)
	assert_ne(wins_label.text, "3", "刷新后首次播放从 0 滚到新值")
	wins_roller._process(1.0)
	assert_eq(wins_label.text, "3")
	screen.refresh_home({"coins": 0, "wins": 9, "codex_done": 24, "codex_total": 24, "deepest": 0})
	assert_eq(wins_label.text, "9", "再次刷新直接落到新值（不重复滚）")
	assert_eq((root.find_child("HomeStatValue_deepest", true, false) as Label).text, "—")
	assert_eq((root.find_child("HomeCoinsLabel", true, false) as Label).text, "0")
