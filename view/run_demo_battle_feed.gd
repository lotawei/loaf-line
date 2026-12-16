class_name RunDemoBattleFeed
extends RefCounted

## run_demo 战场事件文案与反馈指令应用，保持 run_demo 行数可控。


static func format_event(ev: Dictionary, skill_names: Dictionary) -> String:
	var t := str(ev.get("type", ""))
	var who := str(skill_names.get(str(ev.get("unit_id", "")), ""))
	var line := ""
	match t:
		"tick":
			line = "[color=#7A4E3E]拍 %d[/color] · %s 出手" % [int(ev.get("beat", 0)), who]
		"skill":
			var sid := str(ev.get("skill_id", ""))
			line = "[color=#8A6A00]技能[/color] %s · %s" % [who, str(skill_names.get(sid, sid))]
		"hit":
			line = (
				"[color=#B3465C]命中[/color] %s -%s"
				% [who, str(ev.get("amount", ev.get("damage", "?")))]
			)
		"heal":
			## 满血单位被治疗时 healed 返回 0：这种「+0」不该入流，整条丢掉
			var healed := int(ev.get("amount", 0))
			if healed <= 0:
				return ""
			line = "[color=#3F7D2E]治疗[/color] %s +%d" % [who, healed]
		"faint":
			line = "[color=#A33B4D]倒下[/color] %s" % who
		"basic_attack":
			line = "[color=#7A4E3E]普攻[/color] %s" % who
		"status_applied":
			line = (
				"[color=#2F7E7A]状态[/color] %s · %s" % [who, _status_name(str(ev.get("status", "")))]
			)
		"status_cleared":
			line = (
				"[color=#2F7E7A]状态解除[/color] %s · %s"
				% [who, _status_name(str(ev.get("status", "")))]
			)
		"skip":
			line = (
				"[color=#6E5A4E]歇一拍[/color] %s（%s）" % [who, _reason_name(str(ev.get("reason", "")))]
			)
		"play_dead":
			line = "[color=#6E5A4E]翻肚皮装死[/color] %s" % who
		"revive":
			line = "[color=#3F7D2E]爬起来了[/color] %s" % who
		"miss", "cancel":
			line = ""
		"puddle":
			line = "[color=#2F7E7A]踩出水洼[/color]"
		"fur_drop":
			line = "[color=#7A4E3E]掉了一团毛[/color] %s" % who
		"fur_block":
			line = "[color=#7A4E3E]毛团挡下 %s 点[/color]" % str(ev.get("amount", "?"))
		"habit":
			line = "[color=#8A6A00]习性[/color] %s" % _habit_name(str(ev.get("effect", "")))
		"habit_join":
			line = "[color=#8A6A00]同伴凑上来补一下[/color]"
		"combo":
			var cid := str(ev.get("combo_id", ""))
			line = "[color=#8A6A00]组合技[/color] %s" % str(skill_names.get(cid, cid))
		"counter":
			line = "[color=#B3465C]反击[/color] %s" % who
		"status_immune":
			line = (
				"[color=#2F7E7A]免疫[/color] %s · %s" % [who, _status_name(str(ev.get("status", "")))]
			)
		"blend":
			line = (
				"[color=#2F7E7A]和光同尘[/color] %s 攻 %d→%d"
				% [who, int(ev.get("atk_before", 0)), int(ev.get("atk_after", 0))]
			)
		"shield_gain":
			line = "[color=#2F7E7A]护盾[/color] %s +%d" % [who, int(ev.get("amount", 0))]
		"hp_shift":
			line = "[color=#7A4E3E]血条变动[/color] %s %d" % [who, int(ev.get("amount", 0))]
		"battle_start", "battle_end":
			line = ""
		_:
			line = ""
	return line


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


static func _status_name(status: String) -> String:
	match status:
		"wet":
			return "湿"
		"drowsy":
			return "犯困"
		"stretch":
			return "伸懒腰"
		"raincoat":
			return "雨衣"
		"nap_blanket":
			return "盖巾"
		"miss_prone":
			return "易空"
		"lured":
			return "被引开"
		"slipper":
			return "拖鞋"
		"hesitate":
			return "犹豫"
		"blend":
			return "和光同尘"
		"wuwei_lay":
			return "无为而治"
		"envy_curse":
			return "德不配位"
		"bath":
			return "泡澡"
		"towel_cover":
			return "浴巾"
		"bury_head":
			return "埋头"
		_:
			return status


static func _reason_name(reason: String) -> String:
	match reason:
		"drowsy":
			return "犯困"
		"play_dead":
			return "装死"
		"hide":
			return "藏着"
		"bath":
			return "泡澡"
		"slipper":
			return "拖鞋"
		"hesitate":
			return "犹豫"
		"lay_flat":
			return "无为而治"
		_:
			return reason


static func _habit_name(effect: String) -> String:
	match effect:
		"drop_fur_on_hit":
			return "毛茸茸掉毛"
		"puddle_slip":
			return "湿漉漉滑倒"
		"puddle_spill":
			return "水洼溅开"
		"yawn_after_action":
			return "午睡传染哈欠"
		"join_single_target_action":
			return "凑热闹帮打"
		"wool_wall_share":
			return "毛墙分摊"
		"team_nap_blanket":
			return "集体盖巾"
		"share_treat_on_faint":
			return "分小鱼干"
		"grant_play_dead":
			return "翻肚皮"
		"steal_snack_at_start":
			return "偷零食"
		"stretch_smash":
			return "伸懒腰"
		"improv_party":
			return "围殴"
		## 处世哲学首批 6 只的羁绊/光环：日志不显示原始 effect id
		"thick_skin_first_hits":
			return "老油条·脸皮厚"
		"pass_buck_on_hit":
			return "老油条·甩锅"
		"death_cheat_once":
			return "天命人·命硬"
		"blessing_after_cheat":
			return "大难不死"
		"lay_flat_shield":
			return "躺平学·护盾"
		"lay_flat_front_damage":
			return "躺平学·躺赢"
		"learned_helplessness":
			return "习得性无助"
		"attacker_sneeze":
			return "被喷嚏惊到"
		"shake_dry_spray":
			return "抖水"
		"wool_wall_share_apply":
			return "毛墙分摊"
		"hoard_charge":
			return "厚积薄发"
		"misstep_swing":
			return "塞翁失马"
		"head_in_sand":
			return "掩耳盗铃"
		"extra_step":
			return "画蛇添足"
		"last_man":
			return "破罐破摔"
		"still_counter":
			return "以静制动"
		_:
			return effect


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
				highlight[key] = "出手"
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
