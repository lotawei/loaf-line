class_name BattleFxCard
extends RefCounted

## BattleFx 的棋子卡绘制 / HP 叠层块（全 static，host 为 BattleFx 实例；不反向引用 BattleFx 以免 class_name 循环）。

const POSE_KEYS := {
	"belly_up": "battle.pose.belly_up",
	"hide": "battle.pose.hide",
	"bath": "battle.pose.bath",
	"slipper": "battle.pose.slipper",
	"towel_cover": "battle.pose.towel_cover",
	"yawn": "battle.pose.yawn",
	"share_fish": "battle.pose.share_fish",
	"tail_guard": "battle.pose.tail_guard",
	"sing": "battle.pose.sing",
	"swing_towel": "battle.pose.swing_towel",
}


static func pose_text(pose: String) -> String:
	## 姿态签文案：走 POSE_KEYS（battle.pose.*）；未知 pose 原样返回。
	var key := str(POSE_KEYS.get(pose, ""))
	if key == "":
		return pose
	return I18n.t(key)


static func paint_battle_card(
	host, panel: PanelContainer, unit: Combatant, key: String, opts: Dictionary
) -> void:
	var idle_tex: Texture2D = opts.get("idle_tex", null)
	var unit_name := str(opts.get("unit_name", ""))
	var highlight: Dictionary = opts.get("highlight", {})
	var status_overlay: Dictionary = opts.get("status_overlay", {})
	var bubble_text: Dictionary = opts.get("bubble_text", {})
	var float_text: Dictionary = opts.get("float_text", {})
	var col_pink: Color = opts.get("col_pink", Color.PINK)
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	var name_l: Label = panel.get_node("VBoxContainer/Name")
	var star_l: Label = panel.get_node_or_null("VBoxContainer/Star") as Label
	var hp_l: Label = panel.get_node("VBoxContainer/Hp")
	var bar: ProgressBar = panel.get_node("VBoxContainer/Bar")
	var st: Label = panel.get_node("VBoxContainer/Status")
	var decal: Control = panel.find_child("Decal", true, false)
	var bubble: Label = panel.find_child("Bubble", true, false)
	var flo: Label = panel.find_child("Float", true, false)
	sprite.texture = host.texture_for(key, idle_tex)
	## 扁平矢量合成图平滑缩放（linear + mipmap）；像素兜底图仍是 NEAREST
	UnitArtFlat.sync_filter(sprite)
	## 该格现在是谁：立绘按这只的脚底枢轴（pivot_feet / bbox 底）落位，换卡要重新锚一次
	panel.set_meta("arena_unit_id", unit.unit_id)
	var motion := UnitMotion.of(sprite)
	if motion != null:
		host.motions[key] = motion
	var rig := UnitCard.bind_rig(sprite, unit.unit_id)
	if rig != null:
		host.rigs[key] = rig
	else:
		host.rigs.erase(key)
	host.apply_sprite_fx(sprite, key)
	## 精灵只在倒地时压暗；有分件 rig 时合成图底图隐藏（素材仍留在 sprite.texture 供回退/测试），
	## 压暗改由 rig 的 RGB tint 承担，各件 alpha 在 rig 内沿链相乘。
	var base_tint := Color(0.55, 0.55, 0.55) if unit.is_fainted() else Color(1, 1, 1, 1)
	if rig != null:
		sprite.self_modulate = Color(base_tint.r, base_tint.g, base_tint.b, 0.0)
		rig.set_tint(base_tint)
	else:
		sprite.self_modulate = base_tint
	var arena := UnitCard.is_arena(panel)
	if arena:
		## 棋盘不显示棋子名：Name 收起，星级写在极小 Star 标签上
		name_l.text = ""
		name_l.visible = false
		if star_l != null:
			star_l.text = "★%d" % clampi(int(opts.get("star", 1)), 1, 3)
			star_l.visible = true
			StarBadge.sync(star_l, int(opts.get("star", 1)))
	else:
		name_l.text = unit_name
		name_l.add_theme_color_override("font_color", UnitCard.name_color(panel, 0.72))
		if star_l != null:
			star_l.text = ""
			star_l.visible = false
	panel.set_meta("battle_key", key)
	## 血条伤害反馈：检测本格 hp 变化（掉血→拖尾+闪白+数字跳动，回血→数字跳动），
	## 全部状态存在 hp_states 里，重画卡片不重建节点、不丢动画进度。
	var hp_cfg := HpBarFx.config()
	var hp_st := hp_state_for(host, key, unit, hp_cfg)
	var hp_denom := float(maxi(unit.max_hp, 1))
	var target_ratio := float(unit.hp) / hp_denom
	if unit.is_fainted():
		target_ratio = 0.0
	elif unit.is_play_dead():
		target_ratio = 0.0
		hp_st["lag_active"] = false
	if not bool(hp_st.get("lag_active", false)):
		hp_st["trail"] = target_ratio
	hp_st["target"] = target_ratio
	if unit.is_fainted():
		hp_l.text = I18n.t("battle.hp_bar.fainted")
	elif unit.is_play_dead():
		hp_l.text = I18n.t("battle.hp_bar.play_dead")
	else:
		hp_l.text = "%d/%d" % [unit.hp, unit.max_hp]
	bar.max_value = maxi(unit.max_hp, 1)
	bar.value = target_ratio * float(maxi(unit.max_hp, 1))
	var bar_fx := HpBarFx.of(panel)
	if bar_fx != null:
		var flash_left := float(hp_st.get("flash_left", 0.0))
		var flash_alpha := 0.0
		if flash_left > 0.0:
			var flash_total := maxf(float(hp_st.get("flash_total", 0.001)), 0.001)
			flash_alpha = (
				float(hp_cfg["bar_flash_alpha"]) * clampf(flash_left / flash_total, 0.0, 1.0)
			)
		bar_fx.visible = true
		bar_fx.apply(target_ratio, float(hp_st.get("trail", target_ratio)), flash_alpha)
	apply_hp_pop(hp_l, hp_st, hp_cfg, arena)
	var marks: PackedStringArray = []
	if status_overlay.has(key):
		for lab in status_overlay[key]:
			marks.append(str(lab))
	if not unit.is_fainted() and highlight.has(key):
		marks.append(str(highlight[key]))
	var pose := str(host.pose_tag.get(key, ""))
	if pose != "" and pose != "faint" and not unit.is_fainted():
		marks.append(pose_text(pose))
	if unit.is_fainted():
		st.text = I18n.t("battle.hp_bar.fainted")
	elif marks.size() > 2:
		var extra := marks.size() - 2
		var head: PackedStringArray = []
		head.append(marks[0])
		head.append(marks[1])
		head.append("+%d" % extra)
		st.text = " ".join(head)
	else:
		st.text = " ".join(marks)
	apply_decal_node(decal, str(host.decal_ids.get(key, "")))
	bubble.text = str(bubble_text.get(key, ""))
	flo.text = str(float_text.get(key, ""))
	## 跳字体量按「伤害占目标最大生命的比例」取（上下限在 data/vfx/float_number.json），
	## 绝不按绝对值线性放大：我方血少挨得重，按绝对值放大会比敌方数字大一圈。
	flo.add_theme_font_size_override(
		"font_size", FloatNumberStyle.font_size_for_text(flo.text, unit.max_hp)
	)
	if flo.text.begins_with("+"):
		flo.add_theme_color_override("font_color", Color("7DAF5A"))
	elif flo.text != "":
		flo.add_theme_color_override("font_color", col_pink)
	name_l.visible = not arena
	hp_l.visible = true
	bar.visible = true
	st.visible = st.text != ""
	bubble.visible = bubble.text != ""
	flo.visible = flo.text != ""
	var spark: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Spark")
	if spark != null:
		if host.spark_left.has(key):
			var left := float(host.spark_left[key])
			var t := clampf(left / 0.28, 0.0, 1.0)
			spark.visible = true
			spark.modulate = Color(1, 1, 1, t)
			spark.pivot_offset = spark.size * 0.5
			spark.scale = Vector2.ONE * (0.75 + 0.7 * (1.0 - t))
		else:
			spark.visible = false
	var flashing: bool = host.flash_left.has(key)
	var is_hit: bool = str(host.flash_kind.get(key, "skill")) == "hit"
	## 像素风无描边：名单卡换底毡色块；竞技场棋盘不套卡片壳，只切脚下椭圆圈
	var state := "occupied"
	if is_hit and flashing:
		state = "hit"
	elif highlight.has(key) or flashing:
		state = "selected"
	if UnitCard.is_arena(panel):
		UnitCard.set_arena_ring(
			panel, "hit" if state == "hit" else ("selected" if state == "selected" else "")
		)
		UnitCard.apply_arena_scale(panel)
	else:
		panel.add_theme_stylebox_override("panel", UiArt.wood_pad_state_style(state))
	panel.self_modulate = Color(1, 1, 1, 1)


static func clear_card_fx(host, panel: PanelContainer) -> void:
	var key := str(panel.get_meta("battle_key", ""))
	if key != "":
		host.hp_states.erase(key)
		host.rigs.erase(key)
	reset_hp_card(panel)
	var sprite: TextureRect = panel.get_node("VBoxContainer/Sprite")
	host.reset_sprite(sprite)
	var spark: TextureRect = panel.get_node_or_null("VBoxContainer/Sprite/Spark")
	if spark != null:
		spark.visible = false
	var decal: Control = panel.find_child("Decal", true, false)
	if decal != null:
		apply_decal_node(decal, "")


static func hp_state_for(host, key: String, unit: Combatant, cfg: Dictionary) -> Dictionary:
	## 取本格的血条反馈状态：首次出现 / 换棋子 / 换最大生命 → 直接以当前血量为准（不动画）；
	## 掉血 → 起拖尾 + 闪白 + 数字跳动；回血 → 残影直接归位 + 数字跳动。
	var denom := float(maxi(unit.max_hp, 1))
	var st: Variant = host.hp_states.get(key, null)
	var dict: Dictionary = st if typeof(st) == TYPE_DICTIONARY else {}
	var fresh := (
		dict.is_empty()
		or str(dict.get("unit_id", "")) != unit.unit_id
		or int(dict.get("max_hp", 0)) != maxi(unit.max_hp, 1)
	)
	if fresh:
		dict = {
			"unit_id": unit.unit_id,
			"max_hp": maxi(unit.max_hp, 1),
			"hp": unit.hp,
			"trail": float(unit.hp) / denom,
			"target": float(unit.hp) / denom,
			"lag_active": false,
			"lag_age": 0.0,
			"lag_from": 0.0,
			"lag_delay": 0.0,
			"lag_catch": 0.0,
			"flash_total": 1.0,
			"flash_left": 0.0,
			"pop_total": 1.0,
			"pop_left": 0.0,
			"pop_kind": "",
		}
		host.hp_states[key] = dict
		return dict
	var old_hp := int(dict.get("hp", unit.hp))
	if unit.hp < old_hp:
		var old_ratio := float(old_hp) / denom
		dict["lag_from"] = maxf(float(dict.get("trail", old_ratio)), old_ratio)
		dict["lag_age"] = 0.0
		dict["lag_delay"] = float(cfg["damage_lag_sec"])
		dict["lag_catch"] = float(cfg["catchup_sec"])
		dict["lag_active"] = true
		dict["trail"] = float(dict["lag_from"])
		var flash_total := maxf(float(int(cfg["bar_flash_ms"])) / 1000.0, 0.001)
		dict["flash_total"] = flash_total
		dict["flash_left"] = flash_total
		var pop_total := maxf(float(int(cfg["hp_pop_ms"])) / 1000.0, 0.001)
		dict["pop_total"] = pop_total
		dict["pop_left"] = pop_total
		dict["pop_kind"] = "damage"
		dict["hp"] = unit.hp
	elif unit.hp > old_hp:
		dict["hp"] = unit.hp
		dict["lag_active"] = false
		dict["trail"] = float(unit.hp) / denom
		var pop_total := maxf(float(int(cfg["hp_pop_ms"])) / 1000.0, 0.001)
		dict["pop_total"] = pop_total
		dict["pop_left"] = pop_total
		dict["pop_kind"] = "heal"
	return dict


static func apply_hp_pop(hp_l: Label, st: Dictionary, cfg: Dictionary, arena: bool) -> void:
	## Hp 文本短暂放大 + 闪色一次，结束精确回到 1.0 与原色；字号本身仍归 FloatNumberStyle 管。
	var base_color := Color(UiArt.COL_PAPER_HI, 0.95) if arena else Color(UiArt.COL_INK, 0.72)
	var pop_left := float(st.get("pop_left", 0.0))
	if pop_left > 0.0:
		var pop_total := maxf(float(st.get("pop_total", 0.001)), 0.001)
		var t := clampf(1.0 - pop_left / pop_total, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.0)
		hp_l.pivot_offset = hp_l.size * 0.5
		hp_l.scale = Vector2.ONE * lerpf(float(cfg["hp_pop_scale"]), 1.0, eased)
		var pop_color: Color = (
			cfg["hp_pop_damage_color"]
			if str(st.get("pop_kind", "damage")) == "damage"
			else cfg["hp_pop_heal_color"]
		)
		hp_l.add_theme_color_override("font_color", base_color.lerp(pop_color, 1.0 - eased))
		return
	hp_l.pivot_offset = Vector2.ZERO
	hp_l.scale = Vector2.ONE
	hp_l.add_theme_color_override("font_color", base_color)


static func reset_hp_card(panel: Control) -> void:
	## 清空一张卡上的血条反馈残留（残影 / 闪白 / 数字缩放与闪色）：换相位、空格、重画待机卡都走这里。
	if panel == null or not is_instance_valid(panel):
		return
	var hp_l := panel.find_child("Hp", true, false) as Label
	if hp_l != null:
		hp_l.scale = Vector2.ONE
		hp_l.pivot_offset = Vector2.ZERO
		hp_l.add_theme_color_override(
			"font_color",
			(
				Color(UiArt.COL_PAPER_HI, 0.95)
				if UnitCard.is_arena(panel)
				else Color(UiArt.COL_INK, 0.72)
			)
		)
	var bar_fx := HpBarFx.of(panel)
	if bar_fx != null:
		bar_fx.visible = false
		bar_fx.clear_state()


static func hide_card_overlays(panel: PanelContainer) -> void:
	for child_name in ["Star", "Hp", "Status", "Bubble", "Float"]:
		var lab: Label = panel.find_child(child_name, true, false)
		if lab == null:
			continue
		lab.text = ""
		lab.visible = false
	reset_hp_card(panel)
	var decal: Control = panel.find_child("Decal", true, false)
	apply_decal_node(decal, "")
	var bar: ProgressBar = panel.get_node_or_null("VBoxContainer/Bar")
	if bar != null:
		bar.value = 0
		bar.visible = false


static func apply_decal_node(node: Control, decal_id: String) -> void:
	if node == null:
		return
	var tex_node := node as TextureRect
	if tex_node == null:
		## 旧 Label 占位：清空文字并隐藏，避免「水洼」字再冒出来
		if node is Label:
			(node as Label).text = ""
		node.visible = false
		return
	if decal_id == "" or not DecalArt.has_art(decal_id):
		tex_node.texture = null
		tex_node.visible = false
		return
	tex_node.texture = DecalArt.texture_for(decal_id)
	tex_node.visible = true
