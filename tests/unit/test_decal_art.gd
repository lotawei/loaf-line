extends GutTest

## 战场贴花：按 decal id 映射程序化图形（暖垫 16 + 描边 #3B2A28），不按角色名分支。
## 贴花会留在卡片上，与一次性爆发特效不同。


func test_known_decal_ids_have_art() -> void:
	for decal_id in ["puddle", "yawn_cloud", "notes", "curse_mark", "sand"]:
		assert_true(DecalArt.has_art(decal_id), "%s 应有程序化贴花" % decal_id)
		var tex := DecalArt.texture_for(decal_id)
		assert_not_null(tex, "%s 应能生成贴图" % decal_id)
		assert_gt(tex.get_width(), 8, "%s 贴图太小" % decal_id)
		assert_gt(tex.get_height(), 8, "%s 贴图太小" % decal_id)


func test_unknown_decal_has_no_art_but_does_not_crash() -> void:
	assert_false(DecalArt.has_art("not_a_decal"))
	assert_null(DecalArt.texture_for("not_a_decal"))


func test_battle_fx_keeps_decal_id_not_placeholder_text() -> void:
	var fx := BattleFx.new()
	fx.push_decal("0:1", "puddle")
	fx.push_decal("1:0", "yawn_cloud")
	fx.push_decal("0:2", "notes")
	assert_eq(str(fx.decal_id_of("0:1")), "puddle")
	assert_eq(str(fx.decal_id_of("1:0")), "yawn_cloud")
	assert_eq(str(fx.decal_id_of("0:2")), "notes")
	## 旧文字占位不应再作为贴花内容
	assert_false(str(fx.decal_id_of("0:1")).contains("水洼"))
	assert_false(str(fx.decal_id_of("1:0")).contains("哈欠"))


func test_decal_art_uses_warm_ink_stroke() -> void:
	## 抽查水洼贴图：必须出现暖垫描边色像素，证明不是空图。
	var img := DecalArt.image_for("puddle")
	assert_not_null(img)
	var ink := Color("3B2A28")
	var found_ink := false
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if absf(c.r - ink.r) < 0.08 and absf(c.g - ink.g) < 0.08 and absf(c.b - ink.b) < 0.08:
				found_ink = true
				break
		if found_ink:
			break
	assert_true(found_ink, "贴花必须带 #3B2A28 描边")
