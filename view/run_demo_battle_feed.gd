class_name RunDemoBattleFeed
extends RefCounted

## run_demo 战场事件文案与反馈指令应用，保持 run_demo 行数可控。


static func format_event(ev: Dictionary, skill_names: Dictionary) -> String:
	var t := str(ev.get("type", ""))
	var line := t
	match t:
		"tick":
			line = "拍 %d · 出手" % int(ev.get("beat", 0))
		"skill":
			var sid := str(ev.get("skill_id", ""))
			line = "[color=#F5D15A]技能[/color] %s" % str(skill_names.get(sid, sid))
		"hit":
			line = "[color=#F29AA8]命中[/color] -%s" % str(ev.get("amount", ev.get("damage", "?")))
		"heal":
			line = "[color=#7DAF5A]治疗[/color] +%s" % str(ev.get("amount", "?"))
		"faint":
			line = "[color=#C85A6A]倒下[/color]"
		"basic_attack":
			line = "普攻"
		"battle_start", "battle_end":
			line = ""
		_:
			pass
	return line


static func apply_feedback_cmds(
	cmds: Array,
	highlight: Dictionary,
	status_overlay: Dictionary,
	float_text: Dictionary,
	fx: BattleFx,
	shell: IosShell,
) -> Dictionary:
	## 返回 {bubble_text, pad_shake_frames_delta_max}
	var new_bubbles: Dictionary = {}
	var pad_shake := 0
	for cmd in cmds:
		var kind := str(cmd.get("kind", ""))
		var side := int(cmd.get("side", 0))
		var slot := int(cmd.get("slot", -1))
		var key := "%d:%d" % [side, slot]
		match kind:
			"highlight":
				highlight.clear()
				highlight[key] = "出手"
			"bubble":
				new_bubbles[key] = str(cmd.get("text", ""))
			"float_number":
				var amt := int(cmd.get("amount", 0))
				if bool(cmd.get("is_heal", false)):
					float_text[key] = "+%d" % abs(amt)
				else:
					float_text[key] = "%d" % amt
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
			_:
				pass
	return {"bubble_text": new_bubbles, "pad_shake": pad_shake}
