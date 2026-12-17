extends GutTest

## 伤害跳字体量：只按「伤害占目标最大生命的比例」插值，并硬夹在上下限内。
## 玩家侧血量低、挨的绝对伤害相对更大；如果字号跟着绝对伤害线性放大，
## 我方的数字就会比敌方大一圈——观感诡异。这里锁死映射规则与数据落点。

const DATA_PATH := "res://data/vfx/float_number.json"
const MIN_PX := 12
## Phase 1.5 打击感：font_size_min 13→16 / font_size_max 20→26 / heal 16→20（104px 立绘上 13px 跳字太小）
const MAX_PX := 26


func test_float_number_config_lives_in_data_with_sane_bounds() -> void:
	assert_true(FileAccess.file_exists(DATA_PATH), "跳字体量参数必须落在 data/，不许写死在代码里")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	assert_true(raw is Dictionary, "配置要能解析成字典")
	var cfg: Dictionary = raw
	var lo := int(cfg.get("font_size_min", -1))
	var hi := int(cfg.get("font_size_max", -1))
	assert_gte(lo, MIN_PX, "最小字号不许小于 12px")
	assert_lte(hi, MAX_PX, "最大字号不许大于 26px（Phase 1.5 的上限；再大就糊住立绘）")
	assert_gte(lo, 16, "最小字号至少 16px：13px 的跳字在 104px 立绘上几乎读不出来")
	assert_gte(hi, 26, "最大字号至少 26px：满血伤害要一眼看得见")
	assert_gte(int(cfg.get("heal_font_size", 0)), 20, "治疗字号 20px（Phase 1.5：16→20）")
	assert_lte(lo, hi, "下限不许大于上限")
	assert_lt(float(cfg.get("ratio_min", -1.0)), float(cfg.get("ratio_max", -1.0)), "比例区间要递增")
	assert_gte(int(cfg.get("heal_font_size", 0)), lo, "治疗字号不许低于下限")
	assert_lte(int(cfg.get("heal_font_size", 0)), hi, "治疗字号不许高于上限")


func test_font_size_is_bounded_and_monotonic_in_damage() -> void:
	var small := FloatNumberStyle.font_size_for(1, 20)
	var big := FloatNumberStyle.font_size_for(20, 20)
	assert_between(small, MIN_PX, MAX_PX, "amount=1 的字号必须落在 12~20")
	assert_between(big, MIN_PX, MAX_PX, "amount=20 的字号必须落在 12~20")
	assert_lte(small, big, "字号随伤害单调不逆")
	var huge := FloatNumberStyle.font_size_for(999, 20)
	assert_eq(huge, FloatNumberStyle.font_size_for(999, 1), "超大伤害一律顶到上限，不许无限放大")
	assert_lte(huge, MAX_PX, "上限必须硬夹住")


func test_same_ratio_gets_the_same_size_across_different_max_hp() -> void:
	## 20 血单位挨 4 点 = 10 血单位挨 2 点：比例一样，体量必须一样。
	assert_eq(
		FloatNumberStyle.font_size_for(4, 20),
		FloatNumberStyle.font_size_for(2, 10),
		"同比例伤害对不同血量的单位要给出同一字号"
	)
	## 血量差一倍、伤害相同：血少的那个比例更大 → 字号不许更小（方向不能反）
	assert_gte(
		FloatNumberStyle.font_size_for(4, 8), FloatNumberStyle.font_size_for(4, 20), "比例更大的伤害不许画得更小"
	)


func test_heal_numbers_stay_inside_the_same_bounds() -> void:
	var heal := FloatNumberStyle.font_size_for(99, 20, true)
	assert_between(heal, MIN_PX, MAX_PX, "治疗跳字也必须在同一区间内")


func test_text_numbers_map_the_same_way_as_amounts() -> void:
	assert_eq(
		FloatNumberStyle.font_size_for_text("-20", 20), FloatNumberStyle.font_size_for(20, 20)
	)
	assert_eq(
		FloatNumberStyle.font_size_for_text("+3", 20), FloatNumberStyle.font_size_for(3, 20, true)
	)
	assert_between(FloatNumberStyle.font_size_for_text("", 20), MIN_PX, MAX_PX, "空文本也要给合法字号")


func test_battle_card_paints_the_bounded_font_size() -> void:
	## 真卡集成：同一场里 1 点伤害与 20 点伤害，画到卡片上的字号都要在区间内，且不随数值无限放大。
	var catalog := UnitCatalog.new()
	catalog.load_all()
	var run := RunLoop.new(catalog)
	run.start_run(7)
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "snore_cotton", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.go_to_lineup()
	run.begin_battle()
	var unit: Combatant = run.battle().get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	assert_not_null(unit, "前置：拿到一个真实战斗单位")

	var host := Control.new()
	add_child_autofree(host)
	var panel := UnitCard.build(host, false, 0, Callable())
	var fx := BattleFx.new()
	var key := "%d:%d" % [Battle.Side.PLAYER, Board.Slot.FRONT_LEFT]
	var small := _paint_with_float(panel, fx, unit, key, "-1")
	var big := _paint_with_float(panel, fx, unit, key, "-%d" % unit.max_hp)
	assert_between(small, MIN_PX, MAX_PX, "1 点伤害的字号必须在 12~20")
	assert_between(big, MIN_PX, MAX_PX, "满血伤害的字号必须在 12~20")
	assert_lte(small, big, "更大的比例不许画得更小")


func _paint_with_float(
	panel: PanelContainer, fx: BattleFx, unit: Combatant, key: String, text: String
) -> int:
	(
		fx
		. paint_battle_card(
			panel,
			unit,
			key,
			{
				"idle_tex": null,
				"unit_name": "测试",
				"unit_color": Color.WHITE,
				"highlight": {},
				"status_overlay": {},
				"bubble_text": {},
				"float_text": {key: text},
				"col_accent": Color.ORANGE,
				"col_ink": Color.BLACK,
				"col_teal": Color.TEAL,
				"col_pink": Color.PINK,
				"col_paper": Color.WHITE,
			},
		)
	)
	var flo: Label = panel.find_child("Float", true, false)
	return flo.get_theme_font_size("font_size")
