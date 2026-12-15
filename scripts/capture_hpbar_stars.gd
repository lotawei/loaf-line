extends SceneTree

## 验收截图：战斗血条伤害反馈（受击瞬间 / 0.5 秒后残影追平）+ 1★/2★/3★ 三档表现并排对比。
## 全部走真实刷新路径（RunLoop / RunDemoBattlePlayback / BattleFx.paint_battle_card / IdleCardPainter），
## 产物落在 /Users/work/loaf-line-artifacts/hpbar-stars/。

const OUT := "/Users/work/loaf-line-artifacts/hpbar-stars"
const UNIT := "otter_towel"
const MARGIN := 20


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(720, 1560)
	await _shots_hp_feedback()
	await _shots_star_tiers()
	quit(0)


func _demo() -> Control:
	var demo: Control = load("res://view/run_demo.tscn").instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _viewport_image() -> Image:
	var tex: ViewportTexture = root.get_texture()
	return tex.get_image()


func _save(image: Image, name: String, scale: int = 1) -> void:
	if image == null:
		push_error("截图失败：%s" % name)
		return
	if scale > 1:
		image.resize(
			image.get_width() * scale, image.get_height() * scale, Image.INTERPOLATE_NEAREST
		)
	var path := "%s/%s.png" % [OUT, name]
	var err := image.save_png(path)
	print("saved ", path, " err=", err, " size=", image.get_width(), "x", image.get_height())


func _settle(frames: int = 12) -> void:
	for _i in frames:
		await process_frame


func _crop_union(panels: Array, pad: int) -> Image:
	var rect := Rect2()
	var first := true
	for panel in panels:
		var r: Rect2 = (panel as Control).get_global_rect()
		rect = r if first else rect.merge(r)
		first = false
	rect = rect.grow(float(pad))
	var img := _viewport_image()
	var clipped := rect.intersection(
		Rect2(Vector2.ZERO, Vector2(img.get_width(), img.get_height()))
	)
	return img.get_region(Rect2i(clipped))


## 一、血条伤害反馈：我方两只 + 敌方一只同时掉血，受击帧拍一张，推进 0.6s（> delay 0.28 + catchup 0.22）再拍一张。
func _shots_hp_feedback() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert(bool(run.debug("add_bench", {"unit_id": UNIT, "star": 3})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert(bool(run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 2})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert(run.go_to_lineup())
	assert(run.begin_battle())
	demo._playing = false
	demo._refresh_phase()
	await _settle(4)
	paused = true
	var battle: Battle = run.battle()
	var p1: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_LEFT)
	var p2: Combatant = battle.get_combatant(Battle.Side.PLAYER, Board.Slot.FRONT_RIGHT)
	var e0: Combatant = battle.get_combatant(Battle.Side.ENEMY, Board.Slot.FRONT_LEFT)
	assert(p1 != null and p2 != null and e0 != null, "战斗单位存在")
	## 先把血量垫到 ~85% 作为基线并清掉状态（无动画），这样受击后右侧还能留出一截
	## 暗色空槽，截图里能一眼分清「前景条 / 延迟残影条 / 空槽」三段。
	p1.hp = int(round(float(p1.max_hp) * 0.86))
	p2.hp = int(round(float(p2.max_hp) * 0.86))
	e0.hp = int(round(float(e0.max_hp) * 0.86))
	demo._fx.clear()
	demo._refresh_battle_cards()
	await _settle(4)
	## 受击：前景条瞬间掉到新值，残影停在受击前血量
	p1.hp = maxi(1, p1.hp - 6)
	p2.hp = maxi(1, p2.hp - 4)
	e0.hp = maxi(1, e0.hp - 2)
	demo._float_text.clear()
	demo._refresh_battle_cards()
	await _settle(4)
	var panels: Array = [
		demo._player_slots[Board.Slot.FRONT_LEFT],
		demo._player_slots[Board.Slot.FRONT_RIGHT],
		demo._enemy_slots[Board.Slot.FRONT_LEFT],
	]
	_report_hp("hit", panels)
	_save(_viewport_image(), "01-battle-hit-frame")
	_save(_crop_union(panels, MARGIN), "02-battle-hit-frame-zoom")
	_save(_crop_union(panels, MARGIN), "02b-battle-hit-frame-zoom-2x", 2)
	demo._fx.advance(0.6, 1.0)
	demo._refresh_battle_cards()
	await _settle(4)
	_report_hp("after-0.6s", panels)
	_save(_viewport_image(), "03-battle-after-0.5s")
	_save(_crop_union(panels, MARGIN), "04-battle-after-0.5s-zoom", 2)
	paused = false
	demo.queue_free()
	await _settle(2)


func _report_hp(tag: String, panels: Array) -> void:
	for panel in panels:
		var hp_l: Label = (panel as PanelContainer).get_node("VBoxContainer/Hp")
		var bar: ProgressBar = (panel as PanelContainer).get_node("VBoxContainer/Bar")
		var bar_fx := HpBarFx.of(panel)
		print(
			(
				"hp[%s] label=%s scale=%.3f color=%s bar=%.2f/%.2f trail=%.3f flash=%.3f"
				% [
					tag,
					hp_l.text,
					hp_l.scale.x,
					hp_l.get_theme_color("font_color").to_html(false),
					bar.value,
					bar.max_value,
					bar_fx.trail_ratio if bar_fx != null else -1.0,
					bar_fx.flash if bar_fx != null else -1.0,
				]
			)
		)


## 二、三档星级并排：同一只 3★ 可到的棋子（水獭毛巾）按 1★ / 2★ / 3★ 摆在后排三格。
func _shots_star_tiers() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	## 棋盘后排的视觉左右：BACK_LEFT(2) 落在右侧 u=0.73，BACK_RIGHT(4) 落在左侧 u=0.27。
	## 这里按「屏幕从左到右 = 1★ / 2★ / 3★」摆，拼图才是一眼递进。
	var slots := [Board.Slot.BACK_RIGHT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_LEFT]
	var stars := [1, 2, 3]
	assert(run.go_to_lineup())
	for i in stars.size():
		assert(bool(run.debug("add_bench", {"unit_id": UNIT, "star": int(stars[i])})))
		assert(run.place_from_bench(0, int(slots[i])))
	demo._refresh_phase()
	paused = true
	await _settle(16)
	var panels: Array = []
	for i in slots.size():
		panels.append(demo._player_slots[int(slots[i])])
	for i in stars.size():
		_save(_crop_union([panels[i]], MARGIN), "05-star-%d" % int(stars[i]))
	_save(_crop_union(panels, MARGIN), "06-star-tiers-compare")
	_save(_crop_union(panels, MARGIN), "06b-star-tiers-compare-2x", 2)
	_save(_viewport_image(), "07-lineup-star-tiers-full")
	paused = false
	demo.queue_free()
	await _settle(2)
