class_name RunDemoBattlePlayback
extends RefCounted

## 战场事件播放：把 Battle.events() 一批批推给动画 / 特效 / 音效 / 反馈调度，
## 并重画双方 5 格卡片。只消费模拟层事件，不决定胜负与伤害。

const ItemCostSignals := preload("res://view/item_cost_signals.gd")
## 施法前摇排程标签：整个播放层只有这一条延迟任务，cancel / flush / 新施法按标签清干净。
const CAST_TAG := "cast"

var _demo: Node
## 前摇 → strike 的唯一时间轴（core/GameScheduler）：可暂停 / 倍速 / 测试步进；不再手写 elapsed 累加。
var _scheduler := GameScheduler.new()
## 本次前摇起点在调度器时间轴上的时刻（pending_elapsed_ms 用）。
var _cast_started_at: float = 0.0
## 本场「饰品代价」提示去重：同一件同一只最多一次。
var _cost_seen: Dictionary = {}
## Phase 2 施法前摇：本拍有技能时先把「技能横幅 + rig skill + 蓄力 tell」立刻演出来，
## 其余事件（主特效 / 前探 / 受击 / 血条 / 飘字 / 3★ tell）推迟到 strike 时刻一起结算。
## 空字典 = 没有待触发的施法；字段：events / windup_ms / elapsed_ms / charge_effects。
var _pending: Dictionary = {}
## 本拍技能演出的节拍门控时长（秒，= 前摇 + 主特效总长，封顶 1.4s）；没有技能时 0。
var _beat_hold_sec: float = 0.0


func setup(demo: Node) -> void:
	_demo = demo


func step_once() -> void:
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	## 手动推拍（测试 / 截图脚本）时上一拍还卡在前摇：先按原顺序把 strike 落实，再步进下一拍。
	flush_cast()
	_beat_hold_sec = 0.0
	var cursor_before: int = _demo._event_cursor
	var cont: bool = _demo._run.step_battle()
	drain_events()
	if _demo._event_cursor == cursor_before:
		refresh_cards()
	if not cont or int(_demo._run.snapshot()["phase"]) != RunLoop.Phase.BATTLE:
		_demo._playing = false
		_demo._refresh_phase()


func drain_events(silent: bool = false) -> void:
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	flush_cast()
	_beat_hold_sec = 0.0
	var evs: Array = battle.events_since(_demo._event_cursor)
	if evs.is_empty():
		return
	var batch: Array = []
	for ev in evs:
		_demo._event_cursor += 1
		batch.append(ev)
	if not silent and _should_stage_cast(batch):
		_begin_cast(batch)
		return
	_present_batch(batch, silent, false)


## 本拍要不要走「前摇 → 命中」两段式：有技能事件、且不是终局（battle_end 立即结算不拖拍）。
func _should_stage_cast(batch: Array) -> bool:
	var has_skill := false
	for ev in batch:
		var etype := str(ev.get("type", ""))
		if etype == "battle_end":
			return false
		if etype == "skill":
			has_skill = true
	return has_skill


## 施法开始：横幅 / rig skill 姿态 / 施法音效 / 脚下家族色蓄力 tell 立刻出；
## 主特效、前探、受击反馈与数值留到 strike。
func _begin_cast(batch: Array) -> void:
	var windup_ms := 0
	var hold_sec := 0.0
	var charges: Array = []
	for ev in batch:
		var etype := str(ev.get("type", ""))
		if etype == "tick":
			_demo._hooks.bind_tick(int(ev.get("slot", 0)), int(ev.get("beat", 0)))
			continue
		if etype != "skill":
			continue
		var skill_id := str(ev.get("skill_id", ""))
		var recipe := _recipe_for_skill(skill_id)
		var windup := SkillCastTiming.windup_ms(skill_id, recipe)
		windup_ms = maxi(windup_ms, windup)
		hold_sec = maxf(hold_sec, SkillCastTiming.beat_hold_sec(windup, VfxRecipe.total_ms(recipe)))
		charges.append_array(_present_cast_start(ev))
	var hold_ms := float(maxi(windup_ms, 1))
	_pending = {
		"events": batch,
		"windup_ms": hold_ms,
		"charge_effects": charges,
	}
	_scheduler.cancel_tag(CAST_TAG)
	_cast_started_at = _scheduler.now()
	_scheduler.schedule(hold_ms / 1000.0, _fire_pending, CAST_TAG)
	_beat_hold_sec = hold_sec


func _present_cast_start(ev: Dictionary) -> Array:
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	var skill_id := str(ev.get("skill_id", ""))
	_demo._fx.play_skill(side, slot)
	show_skill_banner(side, slot, skill_id)
	_demo._sfx.play("skill")
	return _play_cast_charge(side, slot, skill_id)


## 出手者脚下蓄力环：家族色小光环 / 聚气光池 / 上浮气点（data/vfx/cast_windup_<family>.json）。
func _play_cast_charge(side: int, slot: int, skill_id: String) -> Array:
	var out: Array = []
	var panel := side_slot_panel(side, slot)
	if panel == null:
		return out
	var center := VfxPlayer.center_of(panel)
	if center == Vector2.ZERO:
		return out
	var family := SkillCastTiming.family_for_skill(skill_id)
	var vfx_id := SkillCastTiming.charge_vfx_id(family)
	var effect: VfxEffect = _demo._vfx.play(vfx_id, center, center, null, 0)
	if effect != null:
		out.append(effect)
	return out


func _recipe_for_skill(skill_id: String) -> Dictionary:
	if _demo._catalog == null:
		return {}
	var skill_def: Dictionary = _demo._catalog.get_skill(skill_id)
	var vfx_id := VfxLibrary.vfx_for_skill(skill_def)
	if vfx_id == "":
		return {}
	return VfxRecipe.load_recipe(vfx_id)


## 前摇推进（由 run_demo._process 在非暂停时调用，delta 已含倍速）：时间轴交给 GameScheduler，
## 返回本次是否到 strike。暂停请在调用方拦截（与旧行为一致：暂停不推时间）。
func advance(delta_sec: float, speed: float = 1.0) -> bool:
	if _pending.is_empty():
		return false
	return _scheduler.advance(delta_sec, speed) > 0


## strike 到点：把这一拍剩余事件（主特效 / 前探 / 受击 / 飘字 / 3★ tell）一次性落地。
## 也由 flush_cast 提前调用：先把调度器里那条前摇任务撤掉，别让旧任务打到下一次施法。
func _fire_pending() -> void:
	_scheduler.cancel_tag(CAST_TAG)
	if _pending.is_empty():
		return
	var batch: Array = _pending.get("events", [])
	_pending = {}
	_present_batch(batch, false, true)


## 立刻落实还没到点的施法（手动推拍 / 切相位前），保证事件顺序不丢。
func flush_cast() -> void:
	if _pending.is_empty():
		return
	_fire_pending()


## 取消未到点的施法（退出战斗 / 换相位）：丢掉待播事件并回收蓄力环，不留孤儿节点。
func cancel_cast() -> void:
	_scheduler.cancel_tag(CAST_TAG)
	if _pending.is_empty():
		_beat_hold_sec = 0.0
		return
	for raw in _pending.get("charge_effects", []):
		var effect := raw as VfxEffect
		if effect == null or not is_instance_valid(effect):
			continue
		effect.cancel()
		if effect.get_parent() != null:
			effect.get_parent().remove_child(effect)
		effect.queue_free()
	_pending = {}
	_beat_hold_sec = 0.0


func cast_pending() -> bool:
	return not _pending.is_empty()


func pending_windup_ms() -> int:
	if _pending.is_empty():
		return 0
	return int(_pending.get("windup_ms", 0.0))


func pending_elapsed_ms() -> float:
	if _pending.is_empty():
		return 0.0
	var windup := float(_pending.get("windup_ms", 0.0))
	return clampf((_scheduler.now() - _cast_started_at) * 1000.0, 0.0, windup)


## 供测试 / 调试：调度器上还挂着几条前摇任务（正常只 0 或 1）。
func scheduler_pending_count() -> int:
	return _scheduler.pending_count()


func beat_hold_sec() -> float:
	return _beat_hold_sec


## 节拍门控：前摇没到点不许换下一拍；技能拍按「前摇 + 主特效」多等（封顶 1.4s），
## 其它拍还是原来的 BEAT_INTERVAL_SEC。只改 view 播放节奏，不动 sim 步进顺序与结果。
func beat_ready(beat_timer: float, base_interval: float) -> bool:
	if not _pending.is_empty():
		return false
	return beat_timer >= maxf(base_interval, _beat_hold_sec)


## 把一批事件完整演一遍（立即可播的批次，或 strike 到点后的批次）。
## skip_cast_start=true：技能的横幅 / rig 起手 / 技能音效 / 蓄力环已经在前摇起点演过，不重复。
func _present_batch(batch: Array, silent: bool, skip_cast_start: bool) -> void:
	for ev in batch:
		present_event(ev, silent, skip_cast_start)
	var caster_stars: Dictionary = {}
	for ev in batch:
		var s := int(ev.get("side", -1))
		var sl := int(ev.get("slot", -1))
		if s >= 0 and sl >= 0:
			caster_stars["%d:%d" % [s, sl]] = star_of(s, sl)
	var cmds: Array = (
		_demo
		. _feedback
		. schedule(
			batch,
			{
				"skill_names": RunNames.for_battle(_demo._catalog),
				"speed": _demo._speed,
				"gold_wet_towel": _demo.GOLD_WET_TOWEL,
				"caster_stars": caster_stars,
			},
		)
	)
	if silent:
		## 静默回放只重建卡片状态：不震屏、不弹触觉。
		var kept: Array = []
		for cmd in cmds:
			if str(cmd.get("kind", "")) in ["haptic", "pad_shake"]:
				continue
			kept.append(cmd)
		cmds = kept
	var applied: Dictionary = RunDemoBattleFeed.apply_feedback_cmds(
		cmds, _demo._highlight, _demo._status_overlay, _demo._float_text, _demo._fx, _demo._shell
	)
	RunDemoBattleFeed.merge_bubbles(
		_demo._bubble_text, _demo._bubble_ttl, applied.get("bubble_text", {}), _demo.SKILL_HOLD_SEC
	)
	if not silent:
		_demo._vfx.request_shake(
			float(int(applied.get("pad_shake", 0))) * _demo.SHAKE_PX_PER_FRAME, 0.22
		)
		_play_vfx_tells(applied.get("tells", []))
	for key in applied.get("float_keys", []):
		_demo._float_ttl[key] = _demo.FLOAT_HOLD_SEC
	refresh_cards()


## 3★ 机制告诉：按反馈指令再播一层独立 vfx（二段弧 / 范围池 / 邻格连线 / 护盾层叠）。
func _play_vfx_tells(tells: Array) -> void:
	for raw in tells:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cmd: Dictionary = raw
		var vfx_id := str(cmd.get("vfx", "")).strip_edges()
		if vfx_id == "" or not VfxLibrary.has_vfx(vfx_id):
			continue
		var side := int(cmd.get("side", 0))
		var slot := int(cmd.get("slot", 0))
		var from_panel := side_slot_panel(side, slot)
		var to_side := int(cmd.get("target_side", side))
		var to_slot := int(cmd.get("target_slot", slot))
		var to_panel := side_slot_panel(to_side, to_slot)
		var from_g := VfxPlayer.center_of(from_panel)
		var to_g := VfxPlayer.center_of(to_panel) if to_panel != null else from_g
		var star := clampi(int(cmd.get("star", 3)), 1, 3)
		_demo._vfx.play(vfx_id, from_g, to_g, to_panel, star)


func card_key(side: int, slot: int) -> String:
	return "%d:%d" % [side, slot]


## 战场卡片的星级：棋子（piece）在 sim 里带 star，战斗单位（Combatant）只有算完的数值，
## 所以这里回棋盘查棋子本体。取不到（空格 / 已收走）当 1★，不崩也不假装。
func star_of(side: int, slot: int) -> int:
	var run: RunLoop = _demo._run
	if run == null:
		return 1
	var piece: Dictionary = (
		run.enemy_field_piece(slot) if side == Battle.Side.ENEMY else run.field_piece(slot)
	)
	if piece.is_empty():
		return 1
	return clampi(int(piece.get("star", 1)), 1, 3)


func side_slot_panel(side: int, slot: int) -> PanelContainer:
	var slots: Dictionary = _demo._enemy_slots if side == Battle.Side.ENEMY else _demo._player_slots
	return slots.get(slot, null)


func lunge_attack(side: int, slot: int, target_side: int, target_slot: int) -> void:
	## 用目标卡的 Sprite 位置做目标点：冲过去 30% 再弹回，玩家才看得出这一拍谁打谁。
	var src := _sprite_of(side, slot)
	var dst := _sprite_of(target_side, target_slot)
	if src == null or dst == null:
		return
	_demo._lunge.play(src, dst.global_position, _demo._speed, card_key(side, slot))


## 技能前探：用与特效相同的落点解析；自施法/无目标则不动。
func lunge_skill(side: int, slot: int, skill_id: String, ev: Dictionary) -> void:
	var src := _sprite_of(side, slot)
	if src == null:
		return
	var skill_def: Dictionary = _demo._catalog.get_skill(skill_id)
	var pts: Array[Vector2] = VfxPlayer.endpoints(
		ev, Callable(self, "_pos_of_slot"), skill_def, Callable(self, "_slot_occupied")
	)
	if pts.size() < 2:
		return
	var to_global: Vector2 = pts[1]
	if src.global_position.distance_to(to_global) < AttackLunge.MIN_GAP_PX:
		return
	_demo._lunge.play_skill(src, to_global, _demo._speed, card_key(side, slot))


## 受击后仰：沿上一次攻击者方向退一小段。
func recoil_hit(side: int, slot: int) -> void:
	var victim := _sprite_of(side, slot)
	if victim == null:
		return
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	var unit: Combatant = battle.get_combatant(side, slot)
	if unit == null:
		return
	var cell: Vector2i = unit.last_attacker_cell()
	if cell.x < 0 or cell.y < 0:
		return
	var attacker := _sprite_of(cell.x, cell.y)
	if attacker == null:
		return
	_demo._lunge.play_recoil(
		victim, attacker.global_position, _demo._speed, "recoil:%s" % card_key(side, slot)
	)


func _sprite_of(side: int, slot: int) -> TextureRect:
	var panel := side_slot_panel(side, slot)
	if panel == null:
		return null
	return panel.get_node_or_null("VBoxContainer/Sprite") as TextureRect


func _pos_of_slot(side: int, slot: int) -> Vector2:
	return VfxPlayer.center_of(side_slot_panel(side, slot))


func _slot_occupied(side: int, slot: int) -> bool:
	return VfxTargeting.panel_occupied(side_slot_panel(side, slot))


func show_skill_banner(side: int, slot: int, skill_id: String) -> void:
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	var unit: Combatant = battle.get_combatant(side, slot)
	if unit == null:
		return
	var names := RunNames.for_battle(_demo._catalog)
	_demo._skill_banner.show_cast(
		"%s · %s" % [RunNames.unit(_demo._catalog, unit.unit_id), RunNames.skill(names, skill_id)],
		star_of(side, slot)
	)
	_demo._fx.push_flash("%d:%d" % [side, slot], _demo.SKILL_HOLD_SEC)


func present_event(ev: Dictionary, silent: bool = false, skip_cast_start: bool = false) -> void:
	## silent=true：静默回放，只重建卡片状态；跳过音效 / 特效 / 冲刺 / 触觉 / 顿帧 / 日志。
	## skip_cast_start=true：该技能事件的横幅 / rig 起手 / 技能音效已在 strike 前演过，
	## 这里只补 strike 侧（前探 + 主特效 + 日志），不重复起手。
	var etype := str(ev.get("type", ""))
	if etype == "battle_start" and not silent:
		_cost_seen.clear()
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	match etype:
		"tick":
			_demo._hooks.bind_tick(slot, int(ev.get("beat", 0)))
		"basic_attack":
			_demo._fx.play(side, slot, &"attack")
			if not silent:
				lunge_attack(
					side, slot, int(ev.get("target_side", side)), int(ev.get("target_slot", slot))
				)
				_demo._sfx.play("attack")
		"skill":
			if not skip_cast_start:
				_demo._fx.play_skill(side, slot)
			if not silent:
				var skill_id := str(ev.get("skill_id", ""))
				if not skip_cast_start:
					show_skill_banner(side, slot, skill_id)
					_demo._sfx.play("skill")
				lunge_skill(side, slot, skill_id, ev)
		"hit":
			_demo._hooks.bind_hit(slot, int(ev.get("amount", ev.get("damage", 0))))
			_demo._fx.play(side, slot, &"hit")
			var hit_key := "%d:%d" % [side, slot]
			_demo._fx.push_flash(hit_key, 0.32, "hit")
			## 星芒已由独立特效层的 impact_burst 接管；两套并存会「双爆」，这里不再画
			_demo._fx.push_hit_flash(hit_key, 0.12)
			if not silent:
				recoil_hit(side, slot)
				_demo._vfx.request_shake(2.0 * _demo.SHAKE_PX_PER_FRAME, 0.18)
				_demo._sfx.play("hit")
		"faint":
			_demo._fx.play(side, slot, &"faint")
			if not silent:
				_demo._lunge.cancel(card_key(side, slot))
				_demo._lunge.cancel("recoil:%s" % card_key(side, slot))
				_demo._sfx.play("faint")
		"cancel":
			_demo._hooks.bind_cancel(slot, StringName(str(ev.get("reason", ""))))
			_demo._fx.cancel(side, slot)
			if not silent:
				_demo._lunge.cancel(card_key(side, slot))
				_demo._lunge.cancel("recoil:%s" % card_key(side, slot))
		_:
			pass
	## 特效层统一入口：含装死独立事件；未知类型在库内回退。
	## 星级由出手者的棋子给（sim 不往事件里塞星级），同一套配方按 1★/2★/3★ 演成三档强度。
	if not silent and etype in ["basic_attack", "skill", "hit", "play_dead"]:
		_demo._vfx.play_event(etype, ev, _demo._catalog, star_of(side, slot))
	if not silent:
		if _demo._log_enabled:
			var line := RunDemoBattleFeed.format_event(ev, RunNames.for_battle(_demo._catalog))
			if line != "":
				_demo._append_log(line)
		_maybe_show_item_cost(ev)


func _maybe_show_item_cost(ev: Dictionary) -> void:
	## 代价真的发生：弹出一次短提示；每局每件同一只最多 1 次。
	var battle: Battle = _demo._run.battle()
	var item_id := ItemCostSignals.detect(ev, battle)
	if item_id == "":
		return
	var key := "%s:%d:%d" % [item_id, int(ev.get("side", 0)), int(ev.get("slot", 0))]
	if _cost_seen.has(key):
		return
	_cost_seen[key] = true
	var text := ItemCostSignals.line_for(item_id)
	if text != "":
		_demo._toast_show(text)


func refresh_cards() -> void:
	## 前摇进行中不重画战斗卡：sim 已经结算到 strike 之后，提前画会把血条 / 飘字 / 状态
	## 先于出手演出来（先扣血后出手）。strike 到点时 _pending 已清，再统一重画。
	if cast_pending():
		return
	var battle: Battle = _demo._run.battle()
	if battle == null:
		return
	var sides: Array = [
		[Battle.Side.ENEMY, _demo._enemy_slots],
		[Battle.Side.PLAYER, _demo._player_slots],
	]
	for side_pair in sides:
		var side: int = side_pair[0]
		var slots: Dictionary = side_pair[1]
		for slot in Board.SLOT_COUNT:
			var unit: Combatant = battle.get_combatant(side, slot)
			var panel: PanelContainer = slots[slot]
			var key := "%d:%d" % [side, slot]
			if unit == null:
				_demo._paint_idle_card(panel, "", 0, 1)
				_demo._fx.clear_card_fx(panel)
				StarAura.clear(panel)
				## 空格上的地面贴花（如开场水洼）仍要画出来；其余瞬时层照旧清掉。
				var ground: String = _demo._fx.decal_id_of(key)
				if ground != "":
					BattleFx._apply_decal_node(panel.find_child("Decal", true, false), ground)
				continue
			(
				_demo
				. _fx
				. paint_battle_card(
					panel,
					unit,
					key,
					{
						"idle_tex": _demo._idle_textures.get(unit.unit_id, null),
						"unit_name": RunNames.unit(_demo._catalog, unit.unit_id),
						"star": star_of(side, slot),
						"unit_color": _demo.UNIT_COLORS.get(unit.unit_id, _demo.COL_PAPER),
						"highlight": _demo._highlight,
						"status_overlay": _demo._status_overlay,
						"bubble_text": _demo._bubble_text,
						"float_text": _demo._float_text,
						"col_accent": _demo.COL_ACCENT,
						"col_ink": _demo.COL_INK,
						"col_teal": _demo.COL_TEAL,
						"col_pink": _demo.COL_PINK,
						"col_paper": _demo.COL_PAPER,
					},
				)
			)
			## 战场卡片也带星级光：同一张卡按棋子星级重配光效（节点复用，不重建卡片）
			StarAura.sync(panel, star_of(side, slot), unit.unit_id)
