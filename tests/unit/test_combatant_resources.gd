extends GutTest

## sim/combatant_resources.gd（从 sim/combatant.gd 迁出的护盾 / 攻击加成 / 减伤 / 伸缩 / 记账计量块）直测
## + combatant.gd 薄委托契约：heal 封顶与守门 / 护盾吸收与累计记账 / 攻击加成叠加消费 /
## 伸缩与 _mark_acted / 上一攻击者记账 / _damage_reduce 合计与湿毛巾 tick / setup() 每场初值复位 /
## 创可贴三件套 / 状态谓词薄委托（CombatantStates）+ 薄委托与源码契约（≤360 行 + helper 不反向引用）。
## 行为与原 sim/combatant.gd 实现逐字一致。

const COMBATANT_SRC := "res://sim/combatant.gd"
const HELPER_SRC := "res://sim/combatant_resources.gd"

const HELPER_FUNCS := [
	"heal",
	"_add_shield",
	"_shield_value",
	"shield_gained",
	"_absorb_with_shield",
	"_mark_stretch_ready",
	"consume_stretch_bonus",
	"_add_attack_bonus",
	"_attack_bonus_value",
	"consume_attack_bonus",
	"_damage_reduce",
	"set_temp_damage_reduce",
	"_mark_acted",
	"_tick_towel_cover",
	"_mark_just_yawned",
	"_has_just_yawned",
	"_set_last_attacker",
	"last_attacker_cell",
	"reset_battle_state",
	"enable_bandage_first_skill",
	"has_bandage_first_skill",
	"consume_bandage_first_skill",
]


func _unit(skill: Dictionary = {}) -> Combatant:
	var c := Combatant.new()
	var skill_def: Dictionary = skill
	if skill_def.is_empty():
		skill_def = {"id": "test_skill", "trigger": "passive", "effects": []}
	c.setup({"id": "otter_towel", "atk": 2, "hp": 5, "habits": []}, 0, 0, skill_def)
	return c


func test_thin_delegates_and_source_contract() -> void:
	var combatant_src := FileAccess.get_file_as_string(COMBATANT_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name CombatantResources"))
	for fn in HELPER_FUNCS:
		assert_true(
			helper_src.contains("static func %s(" % fn), "CombatantResources 缺少 static func %s" % fn
		)
		var delegate_src := combatant_src
		if fn == "reset_battle_state":
			## setup() 已迁到 sim/combatant_init.gd（CombatantInit），其内直调 CombatantResources.reset_battle_state(host)。
			delegate_src = FileAccess.get_file_as_string("res://sim/combatant_init.gd")
		var expect_call := (
			"CombatantResources.%s(host" % fn
			if fn == "reset_battle_state"
			else "CombatantResources.%s(self" % fn
		)
		assert_true(
			delegate_src.contains(expect_call), "缺少 %s 的调用（combatant.gd / combatant_init.gd）" % fn
		)
	for gone in [
		"if not is_alive() or _play_dead or amount <= 0:",
		"_shield_gained += amount",
		"var used: int = mini(_shield, amount)",
		"if not _stretch_ready or _acted:",
		"_attack_bonus += amount",
		"if _bathing:\n\t\tn += _bath_damage_reduce",
		"_last_attacker_side = p_side",
		"return Vector2i(_last_attacker_side, _last_attacker_slot)",
		"_temp_damage_reduce = maxi(0, amount)",
		'_bandage_first_skill = false\n\t_piece_uid = 0\n\t_item_id = ""\n\t_temp_damage_reduce = 0',
	]:
		assert_false(combatant_src.contains(gone), "迁出实现不应留在 combatant.gd：%s" % gone)
	var lines := combatant_src.split("\n")
	assert_lte(lines.size(), 345, "sim/combatant.gd 行数红线（实际 %d）" % lines.size())
	var helper_lines := helper_src.split("\n")
	assert_lte(
		helper_lines.size(), 260, "sim/combatant_resources.gd ≤260 行（实际 %d）" % helper_lines.size()
	)
	for raw in helper_lines:
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("Combatant."), "helper 代码不反向引用 Combatant：%s" % code)
		assert_false(code.contains(": Combatant"), "helper 不写 Combatant 类型标注：%s" % code)


func test_heal_caps_and_gates() -> void:
	var c := _unit()
	assert_eq(c.max_hp, 5)
	assert_eq(c.heal(3), 0, "满血 heal 返回 0")
	c.hp = 1
	assert_eq(c.heal(2), 2, "回 2 点到 3")
	assert_eq(c.hp, 3)
	assert_eq(c.heal(100), 2, "封顶 max_hp 只回 2 点")
	assert_eq(c.hp, 5)
	assert_eq(c.heal(0), 0, "amount<=0 不回")
	assert_eq(c.heal(-3), 0, "负 amount 不回")
	c.enter_play_dead(2, 3)
	assert_eq(c.heal(2), 0, "装死中不回血")
	c._force_wake(0)
	c.hp = 0
	c.mark_fainted()
	assert_eq(c.heal(2), 0, "阵亡后不回血")


func test_shield_add_absorb_and_accounting() -> void:
	var c := _unit()
	assert_eq(c._shield_value(), 0)
	assert_eq(c.shield_gained(), 0)
	c._add_shield(0)
	c._add_shield(-2)
	assert_eq(c._shield_value(), 0, "非正数不加盾")
	assert_eq(c.shield_gained(), 0)
	c._add_shield(4)
	assert_eq(c._shield_value(), 4)
	assert_eq(c.shield_gained(), 4)
	assert_eq(c._absorb_with_shield(3), 0, "盾 4 全吸 3 点伤害，剩余 0")
	assert_eq(c._shield_value(), 1, "盾剩 1")
	assert_eq(c.shield_gained(), 4, "累计获得不因消耗回落")
	assert_eq(c._absorb_with_shield(5), 4, "盾 1 吸掉 1 剩 4")
	assert_eq(c._shield_value(), 0)
	assert_eq(c._absorb_with_shield(2), 2, "无盾原样返回")
	assert_eq(c._absorb_with_shield(0), 0, "0 伤害原样")
	c._add_shield(2)
	assert_eq(c._shield_value(), 2)
	assert_eq(c.shield_gained(), 6, "累计获得继续叠加")


func test_attack_bonus_stacks_and_consumes() -> void:
	var c := _unit()
	assert_eq(c._attack_bonus_value(), 0)
	c._add_attack_bonus(0)
	c._add_attack_bonus(-1)
	assert_eq(c._attack_bonus_value(), 0, "非正数不加")
	c._add_attack_bonus(2)
	c._add_attack_bonus(3)
	assert_eq(c._attack_bonus_value(), 5, "多次叠加")
	assert_eq(c.consume_attack_bonus(), 5, "消费取全部并清零")
	assert_eq(c._attack_bonus_value(), 0)
	assert_eq(c.consume_attack_bonus(), 0, "再次消费为 0")


func test_stretch_bonus_and_acted_markers() -> void:
	var c := _unit()
	assert_eq(c.consume_stretch_bonus(), 0, "未就绪不触发")
	c._mark_stretch_ready()
	assert_eq(c.consume_stretch_bonus(), 1, "就绪返回 1")
	assert_eq(c.consume_stretch_bonus(), 0, "一次性消费")
	c._mark_stretch_ready()
	c._mark_acted()
	assert_eq(c.consume_stretch_bonus(), 0, "已行动后不再触发")
	assert_true(c._stretch_ready, "已行动时不清就绪标记")
	assert_false(c._has_just_yawned())
	c._mark_just_yawned()
	assert_true(c._has_just_yawned(), "刚打哈欠标记")
	c._mark_acted()
	assert_false(c._has_just_yawned(), "行动后清刚打哈欠标记")


func test_last_attacker_bookkeeping() -> void:
	var c := _unit()
	assert_eq(c.last_attacker_cell(), Vector2i(-1, -1), "初始未知")
	c._set_last_attacker(1, 2)
	assert_eq(c.last_attacker_cell(), Vector2i(1, 2), "记录上一次攻击者格位")


func test_damage_reduce_sum_and_towel_cover_tick() -> void:
	var c := _unit()
	assert_eq(c._damage_reduce(), 0)
	c._enter_bath(2, false)
	assert_eq(c._damage_reduce(), 2, "洗澡减伤")
	c.apply_status("towel_cover", 2)
	c.set_temp_damage_reduce(3)
	assert_eq(c._damage_reduce(), 5, "洗澡 + 湿毛巾")
	c.set_temp_damage_reduce(-4)
	assert_eq(c._damage_reduce(), 2, "负值夹回 0")
	c.set_temp_damage_reduce(3)
	c.apply_status("wuwei_lay", 3)
	c._lay_damage_reduce = 4
	assert_eq(c._damage_reduce(), 9, "三源合计")
	c._tick_towel_cover()
	assert_false(c.has_status("towel_cover"), "湿毛巾 tick 清状态")
	assert_eq(c._temp_damage_reduce, 0, "湿毛巾 tick 清减伤点数")
	assert_eq(c._damage_reduce(), 6, "剩洗澡 + 躺平")
	c._tick_towel_cover()
	assert_eq(c._damage_reduce(), 6, "无状态时 tick 无副作用")
	c._end_bath()
	assert_eq(c._damage_reduce(), 4, "结束洗澡只剩躺平")


func test_resources_reset_on_setup() -> void:
	var c := _unit()
	c._add_shield(3)
	c._mark_stretch_ready()
	c._mark_acted()
	c._mark_just_yawned()
	c._set_last_attacker(1, 2)
	c.set_temp_damage_reduce(4)
	c._add_attack_bonus(2)
	c.enable_bandage_first_skill()
	c.set_meta_uid(9)
	c.set_item_id("park_bench")
	c._enter_bath(2, true)
	c.apply_status("drowsy", 3)
	c.setup(
		{"id": "otter_towel", "atk": 2, "hp": 5, "habits": []}, 0, 0, {"id": "s", "effects": []}
	)
	assert_eq(c._shield_value(), 0, "setup 重置护盾")
	assert_eq(c.shield_gained(), 0, "setup 重置累计获得")
	assert_eq(c._attack_bonus_value(), 0)
	assert_eq(c._damage_reduce(), 0, "setup 重置减伤")
	assert_eq(c.last_attacker_cell(), Vector2i(-1, -1))
	assert_eq(c.consume_stretch_bonus(), 0)
	assert_false(c.has_bandage_first_skill(), "setup 重置创可贴标记")
	assert_eq(c.meta_uid(), 0, "setup 重置 piece_uid")
	assert_eq(c.item_id(), "", "setup 重置 item_id")
	assert_false(c.has_status("drowsy"), "setup 重置状态表")
	assert_false(c._is_bathing(), "setup 重置洗澡")


func test_bandage_trio_and_state_predicate_delegates() -> void:
	var c := _unit()
	assert_false(c.consume_bandage_first_skill(), "未置位消费返回 false")
	assert_false(c.has_bandage_first_skill())
	c.enable_bandage_first_skill()
	assert_true(c.has_bandage_first_skill())
	c.set_temp_damage_reduce(3)
	c.set_meta_uid(7)
	c.set_item_id("park_bench")
	assert_true(c.consume_bandage_first_skill(), "已置位消费返回 true")
	assert_false(c.has_bandage_first_skill(), "消费后清标记")
	assert_eq(c.meta_uid(), 0, "消费清 piece_uid")
	assert_eq(c.item_id(), "", "消费清 item_id")
	assert_eq(c._temp_damage_reduce, 0, "消费清临时减伤")
	assert_false(c.consume_bandage_first_skill(), "不可二次消费")
	assert_true(c.can_act(), "正常可行动")
	assert_false(c.is_untargetable())
	assert_false(c.has_fool_immunity())
	c._mark_squeezed(3)
	assert_true(c._is_squeezed())
	assert_eq(c._hidden_beats, 3, "_mark_squeezed 同步隐藏拍数")
	c.enter_play_dead(2, 2)
	assert_true(c.is_untargetable(), "装死不可选中")
	assert_false(c.can_act(), "装死不可行动")
	c._force_wake(0)
	var fool := _unit({"id": "s", "trigger": "passive", "effects": [{"type": "fool_immunity"}]})
	assert_true(fool.has_fool_immunity(), "fool_immunity 技能置免疫名单")
	assert_true(fool._immune_statuses.has("drowsy"), "缺省免疫名单含 drowsy")
	fool.apply_status("drowsy", 2)
	assert_false(fool.has_status("drowsy"), "免疫状态不写入")
	fool.apply_status("hesitate", 1)
	assert_false(fool.has_status("hesitate"), "缺省免疫名单含 hesitate")
	assert_true(fool.can_act(), "免疫控制后仍可行动")
	var plain := _unit()
	plain.apply_status("drowsy", 1)
	assert_false(plain.can_act(), "犯困不可行动")
