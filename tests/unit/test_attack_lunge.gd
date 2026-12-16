extends GutTest

## 攻击冲刺的纯逻辑：只测距离 clamp 与方向归一化。
## tween 时长不测 —— 依赖帧率，写成断言必然 flaky。


func test_lunge_distance_is_thirty_percent_of_gap() -> void:
	assert_almost_eq(AttackLunge.lunge_distance(100.0), 30.0, 0.01, "中间段按 30% 冲")


func test_lunge_distance_clamps_to_floor() -> void:
	assert_almost_eq(AttackLunge.lunge_distance(0.0), AttackLunge.DIST_MIN, 0.01, "贴脸也不许不动")
	assert_almost_eq(AttackLunge.lunge_distance(20.0), AttackLunge.DIST_MIN, 0.01)


func test_lunge_distance_clamps_to_ceiling() -> void:
	assert_almost_eq(AttackLunge.lunge_distance(1000.0), AttackLunge.DIST_MAX, 0.01, "隔排也不许盖住对面")
	assert_almost_eq(AttackLunge.lunge_distance(300.0), AttackLunge.DIST_MAX, 0.01)


func test_lunge_distance_stays_below_gap_when_gap_is_large() -> void:
	for gap in [60.0, 120.0, 240.0, 640.0]:
		var offset := AttackLunge.lunge_distance(gap)
		assert_true(offset < gap, "冲刺距离 %.1f 必须小于间距 %.1f" % [offset, gap])


func test_lunge_dir_points_from_attacker_to_target() -> void:
	var down := AttackLunge.lunge_dir(Vector2(100, 100), Vector2(100, 300))
	assert_almost_eq(down.x, 0.0, 0.001)
	assert_almost_eq(down.y, 1.0, 0.001, "下方目标：方向向下")
	var up := AttackLunge.lunge_dir(Vector2(100, 300), Vector2(100, 100))
	assert_almost_eq(up.y, -1.0, 0.001, "上方目标：方向向上")


func test_lunge_dir_is_unit_length() -> void:
	var dir := AttackLunge.lunge_dir(Vector2(10, 40), Vector2(310, 90))
	assert_almost_eq(dir.length(), 1.0, 0.001, "必须是单位向量，位移量才只由距离决定")


func test_lunge_dir_is_zero_when_points_coincide() -> void:
	var dir := AttackLunge.lunge_dir(Vector2(50, 50), Vector2(50, 50))
	assert_eq(dir, Vector2.ZERO, "两点重合返回零向量")
	assert_false(is_nan(dir.x) or is_nan(dir.y), "零距离不得除出 NaN")


func test_skill_distance_is_shorter_than_attack() -> void:
	var gap := 100.0
	assert_lt(AttackLunge.skill_distance(gap), AttackLunge.lunge_distance(gap))
	assert_almost_eq(AttackLunge.skill_distance(gap), 18.0, 0.01)


func test_recoil_distance_is_shortest() -> void:
	var gap := 100.0
	assert_lt(AttackLunge.recoil_distance(gap), AttackLunge.skill_distance(gap))
	assert_almost_eq(AttackLunge.recoil_distance(gap), 12.0, 0.01)
