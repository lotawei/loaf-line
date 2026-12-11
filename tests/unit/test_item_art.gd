extends GutTest

## 饰品 / 零食占位图标：按 item id 取图（暖垫 16 + 描边 #3B2A28），不按角色分支。
## 商店货架与备战席里的纯饰品之前取的是棋子立绘（unit_id 为空），显示为空白。
## 这些图标是程序化占位，正式图标以后由美术替换。

const RUN_DEMO := preload("res://view/run_demo.tscn")

const PALETTE := [
	"3B2A28",
	"6A4338",
	"B5784E",
	"E8B889",
	"FFF3DC",
	"F6C7B0",
	"F29AA8",
	"C85A6A",
	"F5D15A",
	"7DAF5A",
	"3F6F3A",
	"7EC8C4",
	"3A7A8C",
	"EE8640",
	"C4A06A",
	"9A8378",
]


func _demo() -> Node:
	var demo: Node = RUN_DEMO.instantiate()
	add_child(demo)
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	return demo


func _live_buttons(row: Container) -> Array:
	var out: Array = []
	for c in row.get_children():
		if c is Button and not c.is_queued_for_deletion():
			out.append(c)
	return out


func _palette_colors() -> Array:
	var out: Array = []
	for hex in PALETTE:
		out.append(Color(str(hex)))
	return out


func _in_palette(c: Color, palette: Array) -> bool:
	for p in palette:
		var pc: Color = p
		if absf(c.r - pc.r) < 0.02 and absf(c.g - pc.g) < 0.02 and absf(c.b - pc.b) < 0.02:
			return true
	return false


func test_item_ids_have_placeholder_art() -> void:
	var items := ItemCatalog.new()
	items.load_all()
	assert_gt(items.all_ids().size(), 0)
	for item_id in items.all_ids():
		assert_true(ItemArt.has_art(item_id), "%s 应有占位图标" % item_id)
		var tex := ItemArt.texture_for(item_id)
		assert_not_null(tex, "%s 应能生成贴图" % item_id)
		if tex != null:
			assert_eq(tex.get_width(), 64, "%s 图标应为 64×64" % item_id)
			assert_eq(tex.get_height(), 64, "%s 图标应为 64×64" % item_id)


func test_unknown_item_has_no_art_but_does_not_crash() -> void:
	assert_false(ItemArt.has_art("not_an_item"))
	assert_null(ItemArt.texture_for("not_an_item"))
	assert_null(ItemArt.texture_for(""))


func test_item_art_uses_warm16_and_ink_stroke() -> void:
	var palette := _palette_colors()
	var ink := Color("3B2A28")
	for item_id in ["dried_fish", "old_box"]:
		var img := ItemArt.image_for(item_id)
		assert_not_null(img, "%s 应有图像" % item_id)
		if img == null:
			continue
		var found_ink := false
		var opaque := 0
		var off_palette := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				opaque += 1
				if not _in_palette(c, palette):
					off_palette += 1
				if (
					c.is_equal_approx(ink)
					or (
						absf(c.r - ink.r) < 0.02
						and absf(c.g - ink.g) < 0.02
						and absf(c.b - ink.b) < 0.02
					)
				):
					found_ink = true
		assert_gt(opaque, 400, "%s 图标不应几乎是空的" % item_id)
		assert_eq(off_palette, 0, "%s 图标只能用暖垫 16 色" % item_id)
		assert_true(found_ink, "%s 图标必须带 #3B2A28 描边" % item_id)


func test_item_art_differs_between_fish_and_box() -> void:
	var fish := ItemArt.image_for("dried_fish")
	var box := ItemArt.image_for("old_box")
	assert_not_null(fish)
	assert_not_null(box)
	if fish == null or box == null:
		return
	assert_ne(fish.get_data(), box.get_data(), "小鱼干与旧纸箱的图标应能区分")


func test_shop_shelf_item_offer_shows_item_icon() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	run.debug("prime_snack_mood")
	run.reroll_shop()
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	demo._refresh_phase()
	await get_tree().process_frame
	var offers: Array = run.shop_offers()
	var buttons := _live_buttons(demo._shop_row)
	assert_eq(buttons.size(), offers.size())
	var item_offers := 0
	for i in offers.size():
		var offer: Dictionary = offers[i]
		var item_id := str(offer.get("item_id", ""))
		if str(offer.get("unit_id", "")) != "" or item_id == "":
			continue
		item_offers += 1
		if i >= buttons.size():
			continue
		var sprite: TextureRect = (buttons[i] as Button).get_node_or_null("CardBox/Sprite")
		assert_not_null(sprite, "货架卡应有 Sprite 节点")
		if sprite != null:
			assert_not_null(sprite.texture, "货架上的 %s 不应是空白" % item_id)
			var expected := ItemArt.texture_for(item_id)
			if sprite.texture != null and expected != null:
				assert_eq(
					sprite.texture.get_image().get_data(),
					expected.get_image().get_data(),
					"货架上的 %s 应显示它自己的图标" % item_id
				)
	assert_gt(item_offers, 0, "前提：刷新后货架上有小鱼干")
	demo.queue_free()


func test_shop_shelf_unit_offer_keeps_unit_sprite() -> void:
	var demo := _demo()
	await get_tree().process_frame
	var run: RunLoop = demo._run
	var offers: Array = run.shop_offers()
	var buttons := _live_buttons(demo._shop_row)
	var unit_offers := 0
	for i in offers.size():
		var unit_id := str((offers[i] as Dictionary).get("unit_id", ""))
		if unit_id == "" or i >= buttons.size():
			continue
		unit_offers += 1
		var sprite: TextureRect = (buttons[i] as Button).get_node_or_null("CardBox/Sprite")
		if sprite != null:
			assert_not_null(sprite.texture, "棋子 %s 的货架立绘不应丢" % unit_id)
	assert_gt(unit_offers, 0)
	demo.queue_free()


func test_bench_loose_items_show_item_icon() -> void:
	var demo := _demo()
	var run: RunLoop = demo._run
	## 两只 1★ 柯基上场各挂饰品；3★ 仓鼠把备战填到 7；第三只柯基挂饰品进备战（跳过合成）→ 8。
	## 第三只柯基上场触发三合一，两件多余饰品回备战 → 备战 7 + 2 = 9（软溢出）。
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1})
	run.place_from_bench(0, Board.Slot.FRONT_LEFT)
	run.place_from_bench(0, Board.Slot.FRONT_RIGHT)
	run.debug("equip_item", {"slot": Board.Slot.FRONT_LEFT, "item_id": "dried_fish"})
	run.debug("equip_item", {"slot": Board.Slot.FRONT_RIGHT, "item_id": "old_box"})
	for _i in RunLoop.BENCH_SLOT_COUNT - 1:
		run.debug("add_bench", {"unit_id": "hamster_cheek", "star": 3})
	run.debug("add_bench", {"unit_id": "corgi_wiggle", "star": 1, "skip_merge": true})
	run.debug("equip_bench_item", {"index": run.bench_count() - 1, "item_id": "dried_fish"})
	run.place_from_bench(run.bench_count() - 1, Board.Slot.BACK_LEFT)
	demo._refresh_phase()
	await get_tree().process_frame
	var loose := 0
	var rows: Array = [demo._shop_bench_row]
	assert_true(run.go_to_lineup())
	demo._refresh_phase()
	await get_tree().process_frame
	rows.append(demo._bench_row)
	for row in rows:
		var buttons := _live_buttons(row)
		loose = 0
		for i in run.bench_count():
			var piece: Dictionary = run.bench_piece(i)
			if str(piece.get("unit_id", "")) != "" or i >= buttons.size():
				continue
			loose += 1
			var item_id := str(piece.get("item_id", ""))
			var btn: Button = buttons[i]
			assert_not_null(btn.icon, "备战席纯饰品 %s 应显示图标" % item_id)
			var expected := ItemArt.texture_for(item_id)
			if btn.icon != null and expected != null:
				assert_eq(
					btn.icon.get_image().get_data(),
					expected.get_image().get_data(),
					"备战席纯饰品 %s 应显示它自己的图标" % item_id
				)
		assert_eq(loose, 2, "前提：备战席有两件纯饰品")
	demo.queue_free()
