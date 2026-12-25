extends GutTest

## sim/skill_interaction_handlers.gd（从 sim/skill_effect_handlers.gd 拆出的命中·交互 handler 块）直测 +
## SkillEffectHandlers 6 个同名薄委托契约：on_attacker_missed / reduce_incoming /
## maybe_hang_play_dead / apply_lemon_on_lick / apply_drowsy_with_items / friendly_interact。
## 行为与拆分前逐字一致，不改 view/data。

const RUNTIME_SRC := "res://sim/skill_runtime.gd"
const EFFECT_SRC := "res://sim/skill_effect_handlers.gd"
const HELPER_SRC := "res://sim/skill_interaction_handlers.gd"

const INTERACTION_METHODS := [
	"on_attacker_missed",
	"reduce_incoming",
	"maybe_hang_play_dead",
	"apply_lemon_on_lick",
	"apply_drowsy_with_items",
	"friendly_interact",
]

const EFFECT_METHODS := [
	"effect_damage",
	"effect_puddle",
	"effect_yawn",
	"effect_heal_lowest",
	"effect_heal_habits",
	"effect_throw_yarn",
	"effect_sunbathe",
	"effect_lend",
	"effect_slide",
	"effect_roll",
	"effect_wet",
	"pounce_with_squeezers",
	"select_by_key",
	"amount",
	"heal_unit",
	"lowest_ally",
	"invite_lively",
	"needy_adjacent",
	"effect_heal_count",
]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _battle(player: Array, enemy: Array) -> Battle:
	var battle := Battle.new(_catalog())
	for entry in player:
		battle.place(Battle.Side.PLAYER, int(entry[0]), str(entry[1]))
	for entry in enemy:
		battle.place(Battle.Side.ENEMY, int(entry[0]), str(entry[1]))
	battle.start()
	return battle


func _has_event(events: Array, type_name: String, extra: Dictionary = {}) -> bool:
	for ev in events:
		if str(ev.get("type", "")) != type_name:
			continue
		var ok := true
		for k in extra:
			if ev.get(k) != extra[k]:
				ok = false
				break
		if ok:
			return true
	return false


func _line_count(src: String) -> int:
	var lines := src.split("\n")
	var count := lines.size()
	if lines.size() > 0 and lines[lines.size() - 1] == "":
		count -= 1
	return count


func test_thin_delegates_forward_to_interaction_helper() -> void:
	var effect_src := FileAccess.get_file_as_string(EFFECT_SRC)
	assert_true(effect_src.contains("class_name SkillEffectHandlers"))
	for method in INTERACTION_METHODS:
		assert_true(
			effect_src.contains("SkillInteractionHandlers.%s(host" % method),
			"SkillEffectHandlers 薄委托应转调 SkillInteractionHandlers.%s" % method
		)
		assert_true(
			effect_src.contains("static func %s(host" % method),
			"SkillEffectHandlers 应保留同名签名 %s(host" % method
		)
	# 其余效果 handler 仍留宿主（未迁去交互文件）
	for method in EFFECT_METHODS:
		assert_true(
			effect_src.contains("static func %s(" % method),
			"效果 handler 应留在 SkillEffectHandlers：%s" % method
		)
	# runtime 25 个同名薄委托仍指 SkillEffectHandlers（直调路径不变）
	var runtime_src := FileAccess.get_file_as_string(RUNTIME_SRC)
	for method in INTERACTION_METHODS:
		assert_true(
			runtime_src.contains("SkillEffectHandlers.%s(self" % method),
			"skill_runtime 薄委托仍走 SkillEffectHandlers.%s" % method
		)


func test_thin_delegate_and_helper_same_behavior() -> void:
	# 同一场景分别走薄委托与 helper 直调，结果一致（同源）
	var battle_a := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "possum_flop"]]
	)
	var battle_b := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "possum_flop"]]
	)
	for b: Battle in [battle_a, battle_b]:
		var possum: Combatant = b.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
		possum.skill = {
			"id": "test_scare",
			"trigger": "on_lethal",
			"effects":
			[
				{"type": "play_dead", "beats": 1, "revive_hp": 1},
				{"type": "scare_on_miss_while_play_dead", "hesitate_beats": 2},
			],
		}
		possum.enter_play_dead(1, 1)
	var attacker_a := battle_a.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var attacker_b := battle_b.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	SkillEffectHandlers.on_attacker_missed(battle_a._skills, attacker_a)
	SkillInteractionHandlers.on_attacker_missed(battle_b._skills, attacker_b)
	assert_eq(attacker_a._status_beats("hesitate"), attacker_b._status_beats("hesitate"))
	assert_eq(
		battle_a.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT).is_play_dead(),
		battle_b.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT).is_play_dead()
	)
	assert_eq(attacker_a._status_beats("hesitate"), 2, "薄委托与 helper 都施加犹豫 2 拍")


func test_interaction_helper_direct_on_attacker_missed() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "possum_flop"]]
	)
	var attacker := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var possum := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	possum.skill = {
		"id": "test_scare",
		"trigger": "on_lethal",
		"effects":
		[
			{"type": "play_dead", "beats": 1, "revive_hp": 1},
			{"type": "scare_on_miss_while_play_dead", "hesitate_beats": 2},
		],
	}
	possum.enter_play_dead(1, 1)
	var mark := battle.events().size()
	SkillInteractionHandlers.on_attacker_missed(battle._skills, attacker)
	assert_false(possum.is_play_dead(), "打空装死单位会把它吓醒")
	assert_true(
		_has_event(battle.events_since(mark), "revive", {"source": "scare"}),
		"发 revive(source=scare)"
	)
	assert_true(attacker.has_status("hesitate"))
	assert_eq(attacker._status_beats("hesitate"), 2)
	# attacker 为 null 时安全早退
	SkillInteractionHandlers.on_attacker_missed(battle._skills, null)


func test_interaction_helper_direct_reduce_incoming() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.FRONT_RIGHT, "bunny_slipper"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var attacker := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var bunny := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	otter.apply_status("raincoat", 2)
	assert_eq(SkillInteractionHandlers.reduce_incoming(skills, otter, attacker, 5), 5)
	assert_true(attacker.has_status("wet"), "雨衣反击让攻击者湿身")
	var mark := battle.events().size()
	assert_eq(SkillInteractionHandlers.reduce_incoming(skills, bunny, attacker, 5), 4, "拖鞋减 1 伤")
	assert_true(bunny._is_slipper())
	assert_true(_has_event(battle.events_since(mark), "slipper"))
	assert_eq(SkillInteractionHandlers.reduce_incoming(skills, bunny, attacker, 1), 1, "不重复触发")


func test_interaction_helper_direct_play_dead_and_lemon() -> void:
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"], [Board.Slot.BACK_LEFT, "sugar_glider_mail"]],
		[[Board.Slot.FRONT_LEFT, "panda_dumpling"]]
	)
	var skills: SkillRuntime = battle._skills
	var otter := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var mailer := battle.get_combatant(Battle.Side.PLAYER, Board.Slot.BACK_LEFT)
	assert_false(SkillInteractionHandlers.maybe_hang_play_dead(skills, otter), "没挂着不装死")
	assert_false(SkillInteractionHandlers.maybe_hang_play_dead(skills, null), "null 安全")
	SkillStatusEffects.mail(battle, mailer, {"shield": 1, "hang": true})
	assert_true(SkillInteractionHandlers.maybe_hang_play_dead(skills, mailer), "挂着的被打装死")
	assert_true(mailer.is_play_dead())
	# 柠檬片清 drowsy
	var battle2 := _battle(
		[[Board.Slot.FRONT_LEFT, "otter_towel"]], [[Board.Slot.FRONT_LEFT, "bunny_slipper"]]
	)
	var source := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var target := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	source.set_item_id("lemon_slice")
	target.apply_status("drowsy", 2)
	source.apply_status("drowsy", 2)
	SkillInteractionHandlers.apply_lemon_on_lick(battle2._skills, source, target)
	assert_false(target.has_status("drowsy"))
	assert_false(source.has_status("drowsy"))


func test_interaction_helper_direct_drowsy_items_and_friendly() -> void:
	# 小被子：被哈欠时回 1 血再睡
	var battle := _battle(
		[[Board.Slot.FRONT_LEFT, "sloth_mochi"]], [[Board.Slot.FRONT_LEFT, "otter_towel"]]
	)
	var skills: SkillRuntime = battle._skills
	var enemy := battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	enemy.hp = enemy.max_hp - 3
	enemy.set_item_id("small_quilt")
	var mark := battle.events().size()
	SkillInteractionHandlers.apply_drowsy_with_items(skills, enemy, 2)
	assert_eq(enemy.hp, enemy.max_hp - 2, "小被子回 1 血")
	assert_eq(enemy._status_beats("drowsy"), 2)
	assert_true(
		_has_event(battle.events_since(mark), "status_applied", {"source": "small_quilt"}),
		"小被子 status_applied 带 source"
	)
	SkillInteractionHandlers.apply_drowsy_with_items(skills, enemy, 0)
	assert_eq(enemy._status_beats("drowsy"), 2, "beats<=0 早退不改状态")
	# friendly_interact：装死友军被舔醒反击
	var battle2 := Battle.new(_catalog())
	battle2.place(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT, "alpaca_scarf")
	battle2.place(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT, "hamster_cheek", 1)
	battle2.place(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT, "koala_pillow")
	battle2.start()
	var skills2: SkillRuntime = battle2._skills
	var actor := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var hamster := battle2.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var target2 := battle2.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert_false(
		SkillInteractionHandlers.friendly_interact(skills2, actor, hamster), "正常友军返回 false"
	)
	assert_false(SkillInteractionHandlers.friendly_interact(skills2, null, hamster), "null 安全")
	hamster.enter_play_dead(1, 1)
	var hp_before := target2.hp
	assert_true(SkillInteractionHandlers.friendly_interact(skills2, actor, hamster), "装死被舔醒 true")
	assert_false(hamster.is_play_dead())
	assert_eq(target2.hp, hp_before - (hamster.atk + 1), "装死反击 atk+1")


func test_interaction_helper_source_contract() -> void:
	var effect_src := FileAccess.get_file_as_string(EFFECT_SRC)
	var effect_lines := _line_count(effect_src)
	assert_true(effect_lines <= 400, "skill_effect_handlers.gd ≤400 行（实际 %d）" % effect_lines)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	var helper_lines := _line_count(helper_src)
	assert_true(helper_lines <= 260, "skill_interaction_handlers.gd ≤260 行（实际 %d）" % helper_lines)
	assert_true(helper_src.contains("class_name SkillInteractionHandlers"))
	for method in INTERACTION_METHODS:
		assert_true(
			helper_src.contains("static func %s(host" % method),
			"SkillInteractionHandlers 缺少 static func %s(host" % method
		)
	# helper 全 static、不反向引用 SkillRuntime / SkillEffectHandlers
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#"):
			continue
		assert_false(code.contains("SkillRuntime"), "helper 不反向引用 SkillRuntime：%s" % code)
		assert_false(
			code.contains("SkillEffectHandlers"), "helper 不反向引用 SkillEffectHandlers：%s" % code
		)
		if code.begins_with("func "):
			assert_true(false, "helper 不应有非 static 顶层函数：%s" % code)
	# 交互实现已迁出宿主
	for gone in [
		"scare_on_miss_while_play_dead",
		"slipper_flop",
		"lemon_slice",
		"small_quilt",
		"on_hit_play_dead_beats",
		"on_friendly_wake",
	]:
		assert_false(effect_src.contains(gone), "迁出的交互实现不应留在 SkillEffectHandlers：%s" % gone)
