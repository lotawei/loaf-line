class_name BattleTurn
extends RefCounted

## 回合解析块（原样从 sim/battle.gd 迁出，行为零变化）。
## `host` 为 Battle 实例：动态读 `host._skills` / `host._habits` / `host._beat` / `host._faint_serial` /
## `host._current_actor` / `host._turn_attack` 并调 `host._emit` / `host._deal_direct` /
## `host._perform_action` / `host._notify_wets` 等既有 helper
## （不写 `host: Battle` 也不反向引用 Battle 以避免 class_name 循环，同 sim/battle_damage.gd）。
## battle.gd 保留 `_resolve_actor_turn` / `_resolve_actor_turn_inner` / `_resolve_play_dead_turn` /
## `_resolve_skip_turn` / `_skip` / `_tick_envy_curse` / `_tick_turn_end_statuses` 同名薄委托。


static func resolve_actor_turn(host, actor: Combatant) -> void:
	host._current_actor = actor
	host._turn_attack = false
	var faints_before: int = host._faint_serial
	resolve_actor_turn_inner(host, actor)
	host._current_actor = null
	# 攻击行动结算完（无论是否击杀）：喂给习得性无助等「攻击未击杀」光环。
	if host._turn_attack:
		host._skills.note_attack_resolved(actor, host._beat, host._faint_serial > faints_before)
	tick_turn_end_statuses(host, actor)


static func resolve_actor_turn_inner(host, actor: Combatant) -> void:
	## 湿毛巾 3★ 盖巾：持续 1 拍，到自己下一次行动开始才收掉。
	actor._tick_towel_cover()
	if actor.is_play_dead():
		resolve_play_dead_turn(host, actor)
		return
	# 德不配位：目标每次行动开始先吃 DoT；第 2 次行动被犹豫跳过，第 3 次掉血后清除。
	# 装死期间不 tick（上面已 return），即「装死期间暂停计数」。
	if actor._envy_beats > 0:
		tick_envy_curse(host, actor)
		if not actor.is_alive():
			return
	if resolve_skip_turn(host, actor):
		return
	host._perform_action(actor)
	host._habits.after_action(actor)
	host._notify_wets()


static func resolve_play_dead_turn(host, actor: Combatant) -> void:
	skip(host, actor, "play_dead")
	if actor.tick_play_dead():
		(
			host
			. _emit(
				{
					"type": "revive",
					"side": actor.side,
					"slot": actor.slot,
					"hp": actor.hp,
					"unit_id": actor.unit_id,
				}
			)
		)
		host._skills.on_revive(actor)


static func resolve_skip_turn(host, actor: Combatant) -> bool:
	## 本拍是否「跳过行动」：隐藏 / 拖鞋 / 泡澡 / 无为而治躺平 / drowsy·hesitate。
	## 返回 true 表示这一拍不行动（原因已通过 _skip 广播，躺平学等羁绊在 _skip 里结算）。
	if actor._is_hidden():
		skip(host, actor, "hide")
		if actor._tick_hide() and actor.hide_pounces():
			host._skills.try_pounce(actor)
		return true
	if actor._is_slipper():
		skip(host, actor, "slipper")
		actor._tick_slipper()
		return true
	if actor._is_bathing() and not actor._bath_skipped:
		skip(host, actor, "bath")
		actor._mark_bath_skipped()
		return true
	if actor._is_bathing() and actor._bath_skipped:
		actor._end_bath()
	# 无为而治：躺 2 拍，每次轮到自己跳过行动并给相邻友军 +1 护盾；优先于 drowsy/hesitate 消耗。
	if actor.has_status("wuwei_lay"):
		skip(host, actor, "lay_flat")
		host._skills.on_wuwei_lay_turn(actor)
		return true
	var skip_reason := actor.consume_status_for_action()
	if skip_reason != "":
		skip(host, actor, skip_reason)
		return true
	return false


static func skip(host, actor: Combatant, reason: String) -> void:
	(
		host
		. _emit(
			{
				"type": "skip",
				"side": actor.side,
				"slot": actor.slot,
				"reason": reason,
				"unit_id": actor.unit_id,
			}
		)
	)
	host._habits.on_unit_skipped(actor, reason)
	host._skills.on_skip_tick(actor)


static func tick_envy_curse(host, actor: Combatant) -> void:
	## 德不配位 DoT：每个目标行动开始掉 max(1, floor(max_hp * pct)) 真伤（不吃护盾/减伤、
	## 不触发受击类羁绊）；第 hesitate 个目标行动额外 hesitate 拍；最后一次掉血后清除诅咒。
	## 犹豫 tick 序号表来自 effect.hesitate_ticks（缺省回退单个 hesitate_on_tick）。
	var dmg := maxi(1, int(floor(float(actor.max_hp) * actor._envy_pct)))
	var tick_index := actor._envy_beats_total - actor._envy_beats + 1
	actor._envy_beats -= 1
	host._deal_direct(null, actor, dmg, true, true, true, true)
	if not actor.is_alive():
		actor._envy_beats = 0
		actor._envy_beats_total = 0
		actor.clear_status("envy_curse")
		return
	var hesitate_now := envy_hesitate_on(actor, tick_index)
	if actor._envy_beats == 0:
		actor._envy_beats_total = 0
		actor.clear_status("envy_curse")
		(
			host
			. _emit(
				{
					"type": "status_cleared",
					"status": "envy_curse",
					"side": actor.side,
					"slot": actor.slot,
				}
			)
		)
		if hesitate_now:
			apply_envy_hesitate(host, actor)
		return
	if hesitate_now:
		apply_envy_hesitate(host, actor)


static func envy_hesitate_on(actor: Combatant, tick_index: int) -> bool:
	if actor._envy_hesitate_ticks.is_empty():
		return tick_index == actor._envy_hesitate_on_tick
	for tick in actor._envy_hesitate_ticks:
		if int(tick) == tick_index:
			return true
	return false


static func apply_envy_hesitate(host, actor: Combatant) -> void:
	var hesitate := actor._envy_hesitate_beats
	actor.apply_status("hesitate", hesitate)
	(
		host
		. _emit(
			{
				"type": "status_applied",
				"status": "hesitate",
				"side": actor.side,
				"slot": actor.slot,
				"beats": hesitate,
				"source": "envy_curse",
			}
		)
	)


static func tick_turn_end_statuses(host, actor: Combatant) -> void:
	## 和光同尘：blend 按自己的行动拍 tick，2 拍结束后恢复原 atk（施放拍本身不 tick）。
	## 上善若水：enlighten 同样按自己的行动拍 tick，2 拍结束时结算普度众生 + 自回 1 血。
	if actor == null:
		return
	if actor.has_status("blend"):
		if actor._blend_skip_tick:
			actor._blend_skip_tick = false
		else:
			var left := actor._status_beats("blend") - 1
			if left <= 0:
				actor.clear_status("blend")
				if actor.is_alive():
					actor.atk = maxi(1, actor._blend_orig_atk)
				(
					host
					. _emit(
						{
							"type": "blend_end",
							"side": actor.side,
							"slot": actor.slot,
							"unit_id": actor.unit_id,
							"atk": actor.atk,
						}
					)
				)
			else:
				actor._statuses["blend"] = left
	if actor.has_status("enlighten"):
		var left_en := actor._status_beats("enlighten") - 1
		if left_en <= 0:
			actor.clear_status("enlighten")
			(
				host
				. _emit(
					{
						"type": "status_cleared",
						"status": "enlighten",
						"side": actor.side,
						"slot": actor.slot,
						"source": "enlighten",
					}
				)
			)
			host._skills.on_enlighten_end(actor)
		else:
			actor._statuses["enlighten"] = left_en
