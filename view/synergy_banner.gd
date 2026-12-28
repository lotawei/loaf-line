class_name SynergyBanner
extends RefCounted

## 羁绊顶条首次凑成横幅：公告 / 队列 / 摆位 / 倒计时淡出（从 view/synergy_bar.gd 原样迁出，
## 行为 / 文案 key / 节点名 / 配色 / 字号 / 淡出 modulate 逐字不变）。
## 全 static：host 为 SynergyBar 实例，动态读写 host._analysis / host._prev_active / host._announced /
## host._banner_queue / host._banner_left / host._banner_id / host._banner_wrap / host._banner_row /
## host._banner_label / host._phase 并调 host._bar_rect；
## 本文件不反向引用 SynergyBar（避免 class_name 双向引用）。

const BANNER_HOLD_SEC := 3.0
const BANNER_FADE_SEC := 0.45
const BANNER_HEIGHT := 64.0


static func announce(host) -> void:
	for entry in host._analysis.get("all", []):
		var e: Dictionary = entry
		var hid := str(e.get("id", ""))
		var first_need := int(e.get("first_need", 2))
		var active_tier := int(e.get("active_tier", 0))
		var prev := int(host._prev_active.get(hid, 0))
		if active_tier >= first_need and prev < first_need and not host._announced.has(hid):
			host._announced[hid] = true
			enqueue(host, e)
		host._prev_active[hid] = active_tier


static func enqueue(host, entry: Dictionary) -> void:
	var tier_count := int(entry.get("active_tier", 0))
	var desc := ""
	for row in entry.get("tiers", []):
		if (
			typeof(row) == TYPE_DICTIONARY
			and int((row as Dictionary).get("count", 0)) == tier_count
		):
			desc = str((row as Dictionary).get("desc", ""))
			break
	var text := I18n.t(
		"synergy.banner", {"name": str(entry.get("name", "")), "count": tier_count, "desc": desc}
	)
	host._banner_queue.append({"id": str(entry.get("id", "")), "text": text})
	if host._banner_left <= 0.0:
		show_next(host)


static func show_next(host) -> void:
	if host._banner_queue.is_empty():
		host._banner_left = 0.0
		host._banner_id = ""
		host._banner_wrap.visible = false
		host._banner_wrap.modulate = Color(1.0, 1.0, 1.0, 1.0)
		return
	var item: Dictionary = host._banner_queue.pop_front()
	host._banner_id = str(item.get("id", ""))
	host._banner_left = BANNER_HOLD_SEC
	host._banner_label.text = str(item.get("text", ""))
	# 左侧小圆标随羁绊换色：清掉旧标重建
	for child in host._banner_row.get_children():
		host._banner_row.remove_child(child)
		if child != host._banner_label:
			child.queue_free()
	host._banner_row.add_child(HabitBadge.make_dot(host._banner_id, 24.0, false))
	host._banner_row.add_child(host._banner_label)
	host._banner_wrap.modulate = Color(1.0, 1.0, 1.0, 1.0)
	host._banner_wrap.visible = true
	place(host)


static func place(host) -> void:
	var show_bar: bool = host._phase == RunLoop.Phase.SHOP or host._phase == RunLoop.Phase.LINEUP
	var top := 104.0
	if show_bar:
		var rect: Rect2 = host._bar_rect()
		top = rect.position.y + rect.size.y + 6.0
	elif host._phase == RunLoop.Phase.BATTLE:
		## 战斗相位顶部 98~138 已让给「双方羁绊」简洁条（view/battle_synergy_strip.gd），
		## 首次凑成横幅下移到条下沿 +6，避免两条叠在同一带里。
		top = (
			RunDemoLayout.BATTLE_SYNERGY_RECT.position.y
			+ RunDemoLayout.BATTLE_SYNERGY_RECT.size.y
			+ 6.0
		)
	host._banner_wrap.position = Vector2(12.0, top)
	host._banner_wrap.size = Vector2(696.0, BANNER_HEIGHT)


static func tick(host, delta: float) -> void:
	if host._banner_left <= 0.0:
		return
	host._banner_left -= delta
	if host._banner_left <= 0.0:
		show_next(host)
		return
	var alpha := clampf(host._banner_left / BANNER_FADE_SEC, 0.0, 1.0)
	host._banner_wrap.modulate = Color(1.0, 1.0, 1.0, alpha)


static func apply_phase_layout(host, phase: int, show_bar: bool) -> void:
	var banner_ok := show_bar or phase == RunLoop.Phase.BATTLE
	if not banner_ok:
		host._banner_wrap.visible = false
		host._banner_queue.clear()
		host._banner_left = 0.0
		host._banner_id = ""
	elif host._banner_left > 0.0:
		host._banner_wrap.visible = true
		place(host)


static func is_active(host) -> bool:
	return host._banner_left > 0.0 and host._banner_wrap != null and host._banner_wrap.visible


static func banner_text(host) -> String:
	return host._banner_label.text if is_active(host) else ""


static func pending_count(host) -> int:
	return host._banner_queue.size()


static func reset_announcements(host) -> void:
	## 测试 / 新一局用：清掉「已提示过」记录（正常一局只提示每条羁绊一次）。
	host._announced.clear()
	host._prev_active.clear()
