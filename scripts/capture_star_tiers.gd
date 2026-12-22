extends SceneTree

## 星级三档验收截图：同一只 3★ 可到的棋子（水獭毛巾）排成 1★ / 2★ / 3★ 三张卡，
## 以及同一套技能配方在 1★ 与 3★ 下的两帧特效对比。全部走真实刷新路径（IdleCardPainter /
## VfxPlayer），不另画一套假图。产物落在 /Users/work/loaf-line-artifacts/star-tiers。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const OUT := "/Users/work/loaf-line-artifacts/star-tiers"
const UNIT := "otter_towel"
const MARGIN := 18


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	CaptureWindow.configure(root, Vector2i(760, 1500))
	await _shots_star_tiers()
	await _shots_skill_tiers()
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


## 诊断：这一档特效最多画几道射线（看 tier 有没有真的生效）。
func _max_rays(effect: VfxEffect) -> int:
	var rays := 0
	for layer in effect.layers():
		rays = maxi(rays, layer._rays)
	return rays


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


func _settle(frames: int = 24) -> void:
	for _i in frames:
		await process_frame


## 一、三档棋子对比：同一只棋子挂 1★ / 2★ / 3★ 各一张，按真实刷新路径重画。
## 三张都摆在后排（同一行），对比图才是一排三个、一眼看出高低。
func _shots_star_tiers() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	var slots := [Board.Slot.BACK_LEFT, Board.Slot.BACK_MIDDLE, Board.Slot.BACK_RIGHT]
	var stars := [1, 2, 3]
	assert(run.go_to_lineup())
	for i in stars.size():
		assert(bool(run.debug("add_bench", {"unit_id": UNIT, "star": int(stars[i])})))
		assert(run.place_from_bench(0, int(slots[i])))
	demo._refresh_phase()
	await _settle(30)

	var panels: Array = []
	for i in slots.size():
		panels.append(demo._player_slots[int(slots[i])])
	for i in stars.size():
		_save(_crop_union([panels[i]], MARGIN), "0%d-star-%d" % [i + 1, int(stars[i])])
	_save(_crop_union(panels, MARGIN), "04-star-tiers-compare")
	_save(_crop_union(panels, MARGIN), "04b-star-tiers-compare-2x", 2)
	demo.queue_free()
	await _settle(2)


## 二、技能强度档：同一套 impact_burst 配方，1★ 与 3★ 各冻在同一时刻。
func _shots_skill_tiers() -> void:
	var demo := await _demo()
	var run: RunLoop = demo._run
	assert(bool(run.debug("add_bench", {"unit_id": UNIT, "star": 1})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_LEFT))
	assert(bool(run.debug("add_bench", {"unit_id": UNIT, "star": 3})))
	assert(run.place_from_bench(0, Board.Slot.FRONT_RIGHT))
	assert(run.go_to_lineup())
	assert(run.begin_battle())
	demo._playing = false
	demo._refresh_phase()
	await _settle(4)
	## 先拍一张「没有技能特效、只有星级光」的战场，用来单独验星级光
	_save(_viewport_image(), "08-battle-star-aura-only")

	var theme: Theme = load("res://view/ui_theme.tres")
	var specs := [
		{"slot": Board.Slot.FRONT_LEFT, "star": 1, "age": 0.055, "label": "1★ 技能"},
		{"slot": Board.Slot.FRONT_RIGHT, "star": 3, "age": 0.095, "label": "3★ 技能"},
	]
	for spec in specs:
		var slot := int(spec["slot"])
		var panel: Control = demo._player_slots[slot]
		## 不传 catalog：走「技能」事件的默认配方 impact_burst（星爆），
		## 这样两档的差别就是纯射线数 / 尺寸 / 时长，不被某只棋子的专属配方盖住。
		var ev := {"type": "skill", "side": Battle.Side.PLAYER, "slot": slot}
		var effect: VfxEffect = demo._vfx.play_event("skill", ev, null, int(spec["star"]))
		## 冻在这一帧：关掉自己的 _process，手动推进到固定 age，再画一次
		effect.set_process(false)
		effect._impact_fired = true
		effect.impact_target = null
		effect._age = float(spec["age"])
		effect._tick_recipe(0.0)
		effect.queue_redraw()
		print(
			(
				"tier star=%d hit=%s from=%s panels=%d rays=%d life=%.3f"
				% [
					int(spec["star"]),
					str(effect.hit_pos),
					str(effect.from_pos),
					effect.layers().size(),
					_max_rays(effect),
					effect.life_sec(),
				]
			)
		)
		var tag := Label.new()
		tag.text = str(spec["label"])
		tag.theme = theme
		tag.add_theme_font_size_override("font_size", 14)
		tag.add_theme_color_override("font_color", Color(0.24, 0.17, 0.16, 0.9))
		demo.add_child(tag)
		tag.global_position = panel.global_position + Vector2(0, -20)
	await _settle(4)

	var left: Control = demo._player_slots[Board.Slot.FRONT_LEFT]
	var right: Control = demo._player_slots[Board.Slot.FRONT_RIGHT]
	_save(_crop_union([left], MARGIN), "05-skill-tier1")
	_save(_crop_union([right], MARGIN), "06-skill-tier3")
	_save(_crop_union([left, right], MARGIN), "07-skill-tiers-compare")
	_save(_crop_union([left, right], MARGIN), "07b-skill-tiers-compare-2x", 2)
	_save(_viewport_image(), "09-battle-skill-tiers")
	demo.queue_free()
	await _settle(2)
