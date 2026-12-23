class_name BattlePlaybackCast
extends RefCounted

## 施法前摇 / cast staging 块：原样从 view/run_demo_battle_playback.gd 迁出（队列
## `battle-playback-cast-extract`，行为零变化）。全 static，`host` 为宿主播放层实例：
## 动态读写 `_demo` / `_scheduler` / `_pending` / `_cast_started_at` / `_beat_hold_sec` 并调 host 既有
## helper（`_present_batch` / `show_skill_banner` / `side_slot_panel`；不写具体类型以避免 class_name
## 循环引用，同 view/battle_fx_card.gd / view/stall_screen_build.gd）。
## 前摇 → strike 的唯一时间轴仍是 core/GameScheduler（tag = CAST_TAG），不手写 elapsed 累加。

## 施法前摇排程标签：整个播放层只有这一条延迟任务，cancel / flush / 新施法按标签清干净。
const CAST_TAG := "cast"


## 本拍要不要走「前摇 → 命中」两段式：有技能事件、且不是终局（battle_end 立即结算不拖拍）。
static func should_stage_cast(batch: Array) -> bool:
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
static func begin_cast(host, batch: Array) -> void:
	var windup_ms := 0
	var hold_sec := 0.0
	var charges: Array = []
	for ev in batch:
		var etype := str(ev.get("type", ""))
		if etype == "tick":
			host._demo._hooks.bind_tick(int(ev.get("slot", 0)), int(ev.get("beat", 0)))
			continue
		if etype != "skill":
			continue
		var skill_id := str(ev.get("skill_id", ""))
		var recipe := recipe_for_skill(host, skill_id)
		var windup := SkillCastTiming.windup_ms(skill_id, recipe)
		windup_ms = maxi(windup_ms, windup)
		hold_sec = maxf(hold_sec, SkillCastTiming.beat_hold_sec(windup, VfxRecipe.total_ms(recipe)))
		charges.append_array(present_cast_start(host, ev))
	var hold_ms := float(maxi(windup_ms, 1))
	host._pending = {
		"events": batch,
		"windup_ms": hold_ms,
		"charge_effects": charges,
	}
	host._scheduler.cancel_tag(CAST_TAG)
	host._cast_started_at = host._scheduler.now()
	host._scheduler.schedule(hold_ms / 1000.0, Callable(host, "_fire_pending"), CAST_TAG)
	host._beat_hold_sec = hold_sec


static func present_cast_start(host, ev: Dictionary) -> Array:
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	var skill_id := str(ev.get("skill_id", ""))
	host._demo._fx.play_skill(side, slot)
	host.show_skill_banner(side, slot, skill_id)
	host._demo._sfx.play("skill")
	return play_cast_charge(host, side, slot, skill_id)


## 出手者脚下蓄力环：家族色小光环 / 聚气光池 / 上浮气点（data/vfx/cast_windup_<family>.json）。
static func play_cast_charge(host, side: int, slot: int, skill_id: String) -> Array:
	var out: Array = []
	var panel: PanelContainer = host.side_slot_panel(side, slot)
	if panel == null:
		return out
	var center := VfxPlayer.center_of(panel)
	if center == Vector2.ZERO:
		return out
	var family := SkillCastTiming.family_for_skill(skill_id)
	var vfx_id := SkillCastTiming.charge_vfx_id(family)
	var effect: VfxEffect = host._demo._vfx.play(vfx_id, center, center, null, 0)
	if effect != null:
		out.append(effect)
	return out


static func recipe_for_skill(host, skill_id: String) -> Dictionary:
	if host._demo._catalog == null:
		return {}
	var skill_def: Dictionary = host._demo._catalog.get_skill(skill_id)
	var vfx_id := VfxLibrary.vfx_for_skill(skill_def)
	if vfx_id == "":
		return {}
	return VfxRecipe.load_recipe(vfx_id)


## 前摇推进（由 run_demo._process 在非暂停时调用，delta 已含倍速）：时间轴交给 GameScheduler，
## 返回本次是否到 strike。暂停请在调用方拦截（与旧行为一致：暂停不推时间）。
static func advance(host, delta_sec: float, speed: float = 1.0) -> bool:
	if host._pending.is_empty():
		return false
	return host._scheduler.advance(delta_sec, speed) > 0


## strike 到点：把这一拍剩余事件（主特效 / 前探 / 受击 / 飘字 / 3★ tell）一次性落地。
## 也由 flush_cast 提前调用：先把调度器里那条前摇任务撤掉，别让旧任务打到下一次施法。
static func fire_pending(host) -> void:
	host._scheduler.cancel_tag(CAST_TAG)
	if host._pending.is_empty():
		return
	var batch: Array = host._pending.get("events", [])
	host._pending = {}
	present_batch(host, batch, false, true)


## 立刻落实还没到点的施法（手动推拍 / 切相位前），保证事件顺序不丢。
static func flush_cast(host) -> void:
	if host._pending.is_empty():
		return
	fire_pending(host)


## 取消未到点的施法（退出战斗 / 换相位）：丢掉待播事件并回收蓄力环，不留孤儿节点。
static func cancel_cast(host) -> void:
	host._scheduler.cancel_tag(CAST_TAG)
	if host._pending.is_empty():
		host._beat_hold_sec = 0.0
		return
	for raw in host._pending.get("charge_effects", []):
		var effect := raw as VfxEffect
		if effect == null or not is_instance_valid(effect):
			continue
		effect.cancel()
		if effect.get_parent() != null:
			effect.get_parent().remove_child(effect)
		effect.queue_free()
	host._pending = {}
	host._beat_hold_sec = 0.0


static func cast_pending(host) -> bool:
	return not host._pending.is_empty()


static func pending_windup_ms(host) -> int:
	if host._pending.is_empty():
		return 0
	return int(host._pending.get("windup_ms", 0.0))


static func pending_elapsed_ms(host) -> float:
	if host._pending.is_empty():
		return 0.0
	var windup := float(host._pending.get("windup_ms", 0.0))
	var elapsed := float(host._scheduler.now()) - float(host._cast_started_at)
	return clampf(elapsed * 1000.0, 0.0, windup)


## 供测试 / 调试：调度器上还挂着几条前摇任务（正常只 0 或 1）。
static func scheduler_pending_count(host) -> int:
	return host._scheduler.pending_count()


static func beat_hold_sec(host) -> float:
	return host._beat_hold_sec


## 节拍门控：前摇没到点不许换下一拍；技能拍按「前摇 + 主特效」多等（封顶 1.4s），
## 其它拍还是原来的 BEAT_INTERVAL_SEC。只改 view 播放节奏，不动 sim 步进顺序与结果。
static func beat_ready(host, beat_timer: float, base_interval: float) -> bool:
	if not host._pending.is_empty():
		return false
	return beat_timer >= maxf(base_interval, float(host._beat_hold_sec))


## 把一批事件完整演一遍（立即可播的批次，或 strike 到点后的批次）。
## skip_cast_start=true：技能的横幅 / rig 起手 / 技能音效 / 蓄力环已经在前摇起点演过，不重复。
static func present_batch(host, batch: Array, silent: bool, skip_cast_start: bool) -> void:
	for ev in batch:
		host.present_event(ev, silent, skip_cast_start)
	var caster_stars: Dictionary = {}
	for ev in batch:
		var s := int(ev.get("side", -1))
		var sl := int(ev.get("slot", -1))
		if s >= 0 and sl >= 0:
			caster_stars["%d:%d" % [s, sl]] = host.star_of(s, sl)
	var cmds: Array = (
		host
		. _demo
		. _feedback
		. schedule(
			batch,
			{
				"skill_names": RunNames.for_battle(host._demo._catalog),
				"speed": host._demo._speed,
				"gold_wet_towel": host._demo.GOLD_WET_TOWEL,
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
	var applied: Dictionary = (
		RunDemoBattleFeed
		. apply_feedback_cmds(
			cmds,
			host._demo._highlight,
			host._demo._status_overlay,
			host._demo._float_text,
			host._demo._fx,
			host._demo._shell,
		)
	)
	(
		RunDemoBattleFeed
		. merge_bubbles(
			host._demo._bubble_text,
			host._demo._bubble_ttl,
			applied.get("bubble_text", {}),
			host._demo.SKILL_HOLD_SEC,
		)
	)
	if not silent:
		host._demo._vfx.request_shake(
			float(int(applied.get("pad_shake", 0))) * host._demo.SHAKE_PX_PER_FRAME, 0.22
		)
		play_vfx_tells(host, applied.get("tells", []))
	for key in applied.get("float_keys", []):
		host._demo._float_ttl[key] = host._demo.FLOAT_HOLD_SEC
	host.refresh_cards()


## 3★ 机制告诉：按反馈指令再播一层独立 vfx（二段弧 / 范围池 / 邻格连线 / 护盾层叠）。
static func play_vfx_tells(host, tells: Array) -> void:
	for raw in tells:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cmd: Dictionary = raw
		var vfx_id := str(cmd.get("vfx", "")).strip_edges()
		if vfx_id == "" or not VfxLibrary.has_vfx(vfx_id):
			continue
		var side := int(cmd.get("side", 0))
		var slot := int(cmd.get("slot", 0))
		var from_panel: PanelContainer = host.side_slot_panel(side, slot)
		var to_side := int(cmd.get("target_side", side))
		var to_slot := int(cmd.get("target_slot", slot))
		var to_panel: PanelContainer = host.side_slot_panel(to_side, to_slot)
		var from_g := VfxPlayer.center_of(from_panel)
		var to_g := VfxPlayer.center_of(to_panel) if to_panel != null else from_g
		var star := clampi(int(cmd.get("star", 3)), 1, 3)
		host._demo._vfx.play(vfx_id, from_g, to_g, to_panel, star)
