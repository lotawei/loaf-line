class_name SkillInfoCopyParts
extends RefCounted

## 从 view/skill_info_copy.gd 拆出的纯文案函数块（全 static、入参 dict，不反向引用 SkillInfoCopy）。
## 具体效果短语 _effect_phrase 与带队人阶段三行/摘要/提示；文案逐字不变。


static func effect_phrase(eff: Dictionary, atk: int) -> String:
	var t := str(eff.get("type", ""))
	match t:
		"heal_lowest_ally":
			return "给生命最低的队友治疗 %d" % int(eff.get("amount", 1))
		"heal_allies_count":
			return "治疗生命最低的 %d 只（含自己）各 %d" % [int(eff.get("count", 1)), int(eff.get("amount", 1))]
		"damage_enemy_front":
			if str(eff.get("amount_from", "")) == "atk" and atk > 0:
				return "对对面前排造成 %d 点伤害" % atk
			return "对对面前排造成等于自身攻击的伤害"
		"leave_puddle":
			return "留下水洼"
		"delay_action":
			return "让目标犯困 %d 拍" % int(eff.get("beats", 1))
		"miss_prone":
			return "让目标易空 %d 拍（下一次出手必定打空）" % int(eff.get("beats", 1))
		"miss_prone_row":
			return "让对面前排整排易空 %d 拍" % int(eff.get("beats", 1))
		"redirect_hit":
			return "把伤害的一半吸到自己身上"
		"play_dead":
			return "装死 %d 拍后以 %d 血爬起" % [int(eff.get("beats", 1)), int(eff.get("revive_hp", 1))]
		"grant_self_shield":
			return "自己获得 %d 点护盾" % int(eff.get("amount", 1))
		"grant_self_damage_reduce":
			return "自己减伤 %d，持续 %d 拍" % [int(eff.get("amount", 1)), int(eff.get("beats", 1))]
		"blend_in":
			return "攻击改成全场存活平均值，并进入 %d 拍「和光同尘」（不可被单体选中）" % int(eff.get("beats", 2))
		"lay_flat":
			return (
				"躺平 %d 拍：跳过行动、受伤 −%d，并给相邻友军各 +%d 护盾"
				% [
					int(eff.get("beats", 2)),
					int(eff.get("damage_reduce", 1)),
					int(eff.get("ally_shield", 1))
				]
			)
		"curse_envy":
			return (
				"给对面带饰品的敌人挂 %d 拍「德不配位」（每行动掉血，第 %d 次行动犹豫 %d 拍）"
				% [
					int(eff.get("beats", 3)),
					int(eff.get("hesitate_on_tick", 2)),
					int(eff.get("hesitate_beats", 1))
				]
			)
		"sacrifice_shield":
			return (
				"抽最近友军当前生命的 %d%%，换成等量护盾再 +%d"
				% [int(round(float(eff.get("pct", 0.3)) * 100.0)), int(eff.get("bonus_shield", 1))]
			)
		"learned_helplessness":
			return (
				"对面连续 %d 次出手未击倒，让出手的那只犹豫 %d 拍"
				% [int(eff.get("streak_needed", 3)), int(eff.get("hesitate_beats", 1))]
			)
		"fool_immunity":
			return "不吃控制（犯困/犹豫/诱导/易空），普攻目标随缘挑"
		"over_work":
			return (
				"全场记账：输出唯一最高者造成伤害 ×%s，承伤唯一最高者受伤 ×%s"
				% [str(eff.get("work_mult", 0.7)), str(eff.get("hit_mult", 1.3))]
			)
		"link_water":
			return "开场链接己方生命最高与最低的两只不同单位，伤害与治疗 50/50 平摊"
		"karma_debt":
			return (
				"前 %d 拍受伤记为债，第 %d 拍对敌方攻击最高者讨还债 ×%s 真伤（上限目标最大生命一半）"
				% [
					int(eff.get("window_beats", 3)),
					int(eff.get("settle_beat", 4)),
					str(eff.get("multiplier", 1.2)),
				]
			)
		"fortune":
			return (
				"单次伤害达最大生命 %d%% 算重击：第 1 次先加 %s 倍护盾，第 2 次伤害 +%d%%，福祸交替"
				% [
					int(round(float(eff.get("heavy_pct", 0.4)) * 100.0)),
					str(eff.get("bless_mult", 2)),
					int(round((float(eff.get("curse_mult", 1.5)) - 1.0) * 100.0)),
				]
			)
		"enlighten":
			return (
				"己方存活不超过上阵一半时悟道一次：回满血、%d 拍不可被单体选中，结束对敌方前排各 1 点真伤并自回 1 血" % int(eff.get("beats", 2))
			)
		"blur_counter":
			return (
				"每 %d 次单体受击第 2、4 次闪避；每 %d 次普攻第 2、4 次打偏"
				% [int(eff.get("cycle", 5)), int(eff.get("cycle", 5))]
			)
		"hoard_charge":
			return (
				"每 %d 次行动攒 1 层，第 %d 次攻击 +%d 伤害"
				% [
					int(eff.get("actions", 3)),
					int(eff.get("actions", 3)) + 1,
					int(eff.get("bonus", 2)),
				]
			)
		"misstep_swing":
			return "己方有单位阵亡时，下次攻击 +%d 伤害" % int(eff.get("bonus", 1))
		"head_in_sand":
			return (
				"埋头 %d 拍不可被单体选中，下一拍攻击对面前排并 +%d 伤害"
				% [int(eff.get("beats", 1)), int(eff.get("bonus_damage", 2))]
			)
		"last_man":
			return (
				"生命不超过最大生命的 %d/%d 时，攻击 +%d 伤害"
				% [int(eff.get("hp_num", 1)), int(eff.get("hp_den", 3)), int(eff.get("bonus", 1))]
			)
		"extra_step":
			return (
				"对对面前排造成攻击 +%d 的伤害，自己下一拍犹豫 %d 拍"
				% [int(eff.get("bonus_damage", 1)), int(eff.get("hesitate_beats", 1))]
			)
		"still_counter":
			return (
				"每跳过 1 拍，下次攻击 +%d 伤害（最多攒 %d 层）"
				% [int(eff.get("bonus_per_skip", 1)), int(eff.get("cap", 2))]
			)
		_:
			return t


static func leader_stage_line(leader_def: Dictionary) -> String:
	## 带队人卡片阶段摘要：阶段名 + at_round（只读 leader json 的 stages[]）；
	## 阶段 name/text 走内容文本覆写（leaders.<leader_id>.stage<N>_name|text，N = 阶段 index）。
	var raw: Variant = leader_def.get("stages", [])
	if typeof(raw) != TYPE_ARRAY or (raw as Array).is_empty():
		return ""
	var leader_id := str(leader_def.get("id", ""))
	var parts: Array = []
	for pos in (raw as Array).size():
		var entry: Variant = (raw as Array)[pos]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = entry
		var index := int(st.get("index", pos + 1))
		var stage_name := I18n.content_text(
			"leaders", leader_id, "stage%d_name" % index, str(st.get("name", ""))
		)
		(
			parts
			. append(
				(
					I18n
					. t(
						"leader.stage_line_item",
						{"round": int(st.get("at_round", 0)), "name": stage_name},
					)
				)
			)
		)
	if parts.is_empty():
		return ""
	return I18n.t("leader.stage_line", {"list": I18n.t("leader.stage_line_join").join(parts)})


static func leader_stage_rows(leader_def: Dictionary) -> Array[String]:
	## 三阶段完整文案行：每行「第{round}回合 {阶段名}：{效果文本}」（走内容文本覆写）。
	var rows: Array[String] = []
	var raw: Variant = leader_def.get("stages", [])
	if typeof(raw) != TYPE_ARRAY:
		return rows
	var leader_id := str(leader_def.get("id", ""))
	for pos in (raw as Array).size():
		var entry: Variant = (raw as Array)[pos]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = entry
		var index := int(st.get("index", pos + 1))
		var stage_name := I18n.content_text(
			"leaders", leader_id, "stage%d_name" % index, str(st.get("name", ""))
		)
		var stage_text := I18n.content_text(
			"leaders", leader_id, "stage%d_text" % index, str(st.get("text", ""))
		)
		(
			rows
			. append(
				(
					I18n
					. t(
						"leader.stage_tooltip_item",
						{
							"round": int(st.get("at_round", 0)),
							"name": stage_name,
							"text": stage_text,
						},
					)
				)
			)
		)
	return rows


static func leader_stage_tooltip(leader_def: Dictionary) -> String:
	return "\n".join(leader_stage_rows(leader_def))
