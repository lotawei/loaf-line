extends GutTest

## 攻击冲刺的纯逻辑：只测距离 clamp 与方向归一化。
## tween 时长不测 —— 依赖帧率，写成断言必然 flaky。
## Phase 1.6 位移加大：普攻 54% / 上限 80px、技能 34% / 上限 56px、受击后仰 28% / 上限 44px。


func test_lunge_distance_is_fifty_four_percent_of_gap() -> void:
	assert_almost_eq(
		AttackLunge.lunge_distance(100.0), 54.0, 0.01, "中间段按 54% 冲（Phase 1.6：42% 改 54%）"
	)


func test_lunge_distance_clamps_to_floor() -> void:
	assert_almost_eq(AttackLunge.lunge_distance(0.0), AttackLunge.DIST_MIN, 0.01, "贴脸也不许不动")
	assert_almost_eq(AttackLunge.lunge_distance(20.0), AttackLunge.DIST_MIN, 0.01)


func test_lunge_distance_clamps_to_ceiling() -> void:
	assert_almost_eq(AttackLunge.lunge_distance(1000.0), AttackLunge.DIST_MAX, 0.01, "隔排也不许盖住对面")
	assert_almost_eq(AttackLunge.lunge_distance(300.0), AttackLunge.DIST_MAX, 0.01)
	assert_almost_eq(AttackLunge.DIST_MAX, 80.0, 0.01, "普攻冲刺上限 80px（Phase 1.6：64→80）")


func test_lunge_distance_stays_below_gap_when_gap_is_large() -> void:
	for gap in [60.0, 120.0, 240.0, 640.0]:
		var offset := AttackLunge.lunge_distance(gap)
		assert_true(offset < gap, "冲刺距离 %.1f 必须小于间距 %.1f" % [offset, gap])


func test_attack_plus_recoil_still_fits_inside_one_cell() -> void:
	## 后排同类格距 161px（arena_layout 后排 u=0.27/0.50/0.73 × 702 舞台宽）：
	## 冲刺 80 + 后仰 44 = 124px，再猛也不许把两张棋子叠在一起。
	assert_almost_eq(AttackLunge.DIST_MAX_RECOIL, 44.0, 0.01, "受击后仰上限 44px（Phase 1.6：34→44）")
	assert_lt(
		AttackLunge.DIST_MAX + AttackLunge.DIST_MAX_RECOIL, 161.0, "普攻上限 + 后仰上限必须仍小于一格宽 161px"
	)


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
	assert_almost_eq(AttackLunge.skill_distance(gap), 34.0, 0.01, "技能前探 34%（Phase 1.6：26→34）")
	assert_almost_eq(AttackLunge.skill_distance(1000.0), 56.0, 0.01, "技能上限 56px（Phase 1.6：46→56）")


func test_recoil_distance_is_shortest() -> void:
	var gap := 100.0
	assert_lt(AttackLunge.recoil_distance(gap), AttackLunge.skill_distance(gap))
	assert_almost_eq(AttackLunge.recoil_distance(gap), 28.0, 0.01, "受击后仰 28%（Phase 1.6：20→28）")


func test_timing_is_snappier_but_still_beatable() -> void:
	## 普攻：蓄 0.09 + 冲 0.07 + 停 0.07 + 回 0.18 = 0.41s；后仰 0.06 + 0.06 + 0.16 = 0.28s。
	## 都落在 0.9s 一拍以内，不会拖到下一拍。
	var attack := (
		AttackLunge.WIND_SEC + AttackLunge.DASH_SEC + AttackLunge.HOLD_SEC + AttackLunge.BACK_SEC
	)
	var recoil := (
		AttackLunge.RECOIL_OUT_SEC + AttackLunge.RECOIL_HOLD_SEC + AttackLunge.RECOIL_BACK_SEC
	)
	assert_almost_eq(AttackLunge.DASH_SEC, 0.07, 0.0001, "冲刺 0.07s 更利落（Phase 1.5：0.10→0.07）")
	assert_almost_eq(attack, 0.41, 0.001, "普攻整段 0.41s")
	assert_almost_eq(recoil, 0.28, 0.001, "后仰整段 0.28s")
	assert_lt(attack, 0.9, "普攻整段必须在一拍 0.9s 内收完")
	assert_lt(recoil, 0.9, "后仰整段必须在一拍 0.9s 内收完")
