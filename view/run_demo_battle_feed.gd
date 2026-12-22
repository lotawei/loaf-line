class_name RunDemoBattleFeed
extends RefCounted

## run_demo 战场事件文案与反馈指令应用，保持 run_demo 行数可控。


static func format_event(ev: Dictionary, skill_names: Dictionary) -> String:
	## 模板与状态/原因/习性名都在 data/i18n/zh_CN.json（battle.feed.* / battle.status.* …）。
	var t := str(ev.get("type", ""))
	var who := str(skill_names.get(str(ev.get("unit_id", "")), ""))
	match t:
		"tick":
			return I18n.t("battle.feed.tick", {"beat": int(ev.get("beat", 0)), "name": who})
		"skill":
			var sid := str(ev.get("skill_id", ""))
			return I18n.t(
				"battle.feed.skill", {"name": who, "skill": str(skill_names.get(sid, sid))}
			)
		"hit":
			return I18n.t(
				"battle.feed.hit",
				{"name": who, "amount": str(ev.get("amount", ev.get("damage", "?")))}
			)
		"heal":
			## 满血单位被治疗时 healed 返回 0：这种「+0」不该入流，整条丢掉
			var healed := int(ev.get("amount", 0))
			if healed <= 0:
				return ""
			return I18n.t("battle.feed.heal", {"name": who, "amount": healed})
		"faint":
			return I18n.t("battle.feed.faint", {"name": who})
		"basic_attack":
			return I18n.t("battle.feed.basic_attack", {"name": who})
		"status_applied":
			return I18n.t(
				"battle.feed.status_applied",
				{"name": who, "status": status_name(str(ev.get("status", "")))}
			)
		"status_cleared":
			return I18n.t(
				"battle.feed.status_cleared",
				{"name": who, "status": status_name(str(ev.get("status", "")))}
			)
		"skip":
			return I18n.t(
				"battle.feed.skip", {"name": who, "reason": reason_name(str(ev.get("reason", "")))}
			)
		"play_dead":
			return I18n.t("battle.feed.play_dead", {"name": who})
		"revive":
			return I18n.t("battle.feed.revive", {"name": who})
		"puddle":
			return I18n.t("battle.feed.puddle")
		"fur_drop":
			return I18n.t("battle.feed.fur_drop", {"name": who})
		"fur_block":
			return I18n.t("battle.feed.fur_block", {"amount": str(ev.get("amount", "?"))})
		"habit":
			return I18n.t("battle.feed.habit", {"effect": habit_name(str(ev.get("effect", "")))})
		"habit_join":
			return I18n.t("battle.feed.habit_join")
		"combo":
			var cid := str(ev.get("combo_id", ""))
			return I18n.t("battle.feed.combo", {"skill": str(skill_names.get(cid, cid))})
		"counter":
			return I18n.t("battle.feed.counter", {"name": who})
		"status_immune":
			return I18n.t(
				"battle.feed.status_immune",
				{"name": who, "status": status_name(str(ev.get("status", "")))}
			)
		"blend":
			return (
				I18n
				. t(
					"battle.feed.blend",
					{
						"name": who,
						"before": int(ev.get("atk_before", 0)),
						"after": int(ev.get("atk_after", 0)),
					}
				)
			)
		"shield_gain":
			return I18n.t(
				"battle.feed.shield_gain", {"name": who, "amount": int(ev.get("amount", 0))}
			)
		"hp_shift":
			return I18n.t("battle.feed.hp_shift", {"name": who, "amount": int(ev.get("amount", 0))})
		_:
			## miss / cancel / battle_start / battle_end 与未知类型都不进流
			return ""


static func merge_bubbles(
	text: Dictionary, ttl: Dictionary, incoming: Dictionary, hold_sec: float
) -> void:
	## 气泡按 TTL 存活，不随下一拍整批清空——否则技能名只闪一帧。
	for key in incoming.keys():
		text[key] = incoming[key]
		ttl[key] = hold_sec


static func tick_bubbles(text: Dictionary, ttl: Dictionary, delta: float) -> void:
	if ttl.is_empty():
		return
	for key in ttl.keys():
		var left := float(ttl[key]) - delta
		if left <= 0.0:
			ttl.erase(key)
			text.erase(key)
		else:
			ttl[key] = left


static func status_name(status: String) -> String:
	## 状态签与战斗日志共用一张表（battle.status.<id>）；没有条目的状态/光环原样回显。
	return _label_or_raw("battle.status.", status)


static func reason_name(reason: String) -> String:
	## 「歇一拍」原因名（battle.reason.<id>）。
	return _label_or_raw("battle.reason.", reason)


static func habit_name(effect: String) -> String:
	## 习性/羁绊效果名（battle.habit.<effect>）：日志不显示原始 effect id。
	return _label_or_raw("battle.habit.", effect)


static func _label_or_raw(prefix: String, raw_id: String) -> String:
	if raw_id == "":
		return ""
	var key := prefix + raw_id
	if not I18n.has(key):
		return raw_id
	return I18n.t(key)


static func apply_feedback_cmds(
	cmds: Array,
	highlight: Dictionary,
	status_overlay: Dictionary,
	float_text: Dictionary,
	fx: BattleFx,
	shell: IosShell,
) -> Dictionary:
	## 返回 {bubble_text, pad_shake, float_keys, tells}
	var new_bubbles: Dictionary = {}
	var pad_shake := 0
	var float_keys: Array = []
	var tells: Array = []
	for cmd in cmds:
		var kind := str(cmd.get("kind", ""))
		var side := int(cmd.get("side", 0))
		var slot := int(cmd.get("slot", -1))
		var key := "%d:%d" % [side, slot]
		match kind:
			"highlight":
				highlight.clear()
				highlight[key] = I18n.t("battle.turn_mark")
			"unhighlight":
				## 跳过行动的单位不该挂着「出手」标：tick 刚落的标撤掉，只留气泡。
				highlight.erase(key)
			"bubble":
				new_bubbles[key] = str(cmd.get("text", ""))
			"float_number":
				var amt := int(cmd.get("amount", 0))
				if amt == 0:
					continue
				var is_heal := bool(cmd.get("is_heal", false))
				var prev := str(float_text.get(key, ""))
				## 同一拍里「伤害」优先于「治疗」，避免掉血数字被回血顶掉
				if prev != "":
					var prev_is_heal := prev.begins_with("+")
					if prev_is_heal == is_heal or (prev_is_heal and not is_heal):
						pass
					elif not prev_is_heal and is_heal:
						continue
				float_text[key] = ("+%d" % abs(amt)) if is_heal else ("%d" % amt)
				float_keys.append(key)
			"status_icon":
				if not status_overlay.has(key):
					status_overlay[key] = []
				var lab := str(cmd.get("label", ""))
				if lab != "" and not (status_overlay[key] as Array).has(lab):
					(status_overlay[key] as Array).append(lab)
			"haptic":
				shell.play_haptic(StringName(str(cmd.get("haptic", "light"))))
			"pad_shake":
				pad_shake = maxi(pad_shake, int(cmd.get("frames", 2)))
			"squash":
				fx.push_squash(key, int(cmd.get("frames", 2)))
			"decal":
				fx.push_decal(key, str(cmd.get("decal", "")))
			"pose":
				fx.push_pose(key, str(cmd.get("pose", "")))
			"target_glow":
				## 目标高亮：复用施法闪，时长跟技能停留同量级；不压暗 modulate。
				fx.push_flash(key, 1.2)
			"vfx_tell":
				tells.append(cmd)
			_:
				pass
	return {
		"bubble_text": new_bubbles,
		"pad_shake": pad_shake,
		"float_keys": float_keys,
		"tells": tells,
	}
