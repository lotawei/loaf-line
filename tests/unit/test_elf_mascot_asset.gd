extends GutTest

## 看板娘 · 森系精灵（Blender 渲染六层贴图 + AnimationPlayer 动效）契约：
## - `art/ui/elf_lady_{base,hair,head,eyes,lyre,hand}.png` 存在、同画幅 600×880（300×440 设计坐标 2x）；
## - `BossLady` 六个贴图层接线 + 两子层是 Control 非 TextureRect（`BossTail` 在底、`BossEyes` 挂在 `BossHead` 下）；
## - 眼睛层 alpha 包围盒落在脸部区域；
## - `BossAnim`（AnimationPlayer）：`idle` 循环 / `tap` 单次，轨道节点路径全部存在，
##   UiMotion 关闭时复位静止姿态（golden 稳态），播放 idle 会驱动头/琴/手/音符层。

const LAYERS := [
	["base", "res://art/ui/elf_lady_base.png"],
	["hair", "res://art/ui/elf_lady_hair.png"],
	["head", "res://art/ui/elf_lady_head.png"],
	["eyes", "res://art/ui/elf_lady_eyes.png"],
	["lyre", "res://art/ui/elf_lady_lyre.png"],
	["hand", "res://art/ui/elf_lady_hand.png"],
]

const ANIM_LAYERS := ["BossTail", "BossLyre", "BossHead", "BossHand", "BossNotes"]


func before_each() -> void:
	UiMotion.enabled = true


func after_each() -> void:
	UiMotion.enabled = true


func _make_boss() -> BossLady:
	var host := Control.new()
	host.name = "BossHost"
	add_child_autofree(host)
	var boss := BossLady.new()
	boss.size = BossLady.DESIGN_SIZE
	host.add_child(boss)
	boss.set_process(false)
	return boss


func test_elf_textures_exist_and_share_frame_size() -> void:
	for entry in LAYERS:
		var path: String = entry[1]
		assert_true(FileAccess.file_exists(path), "缺少看板娘贴图：%s" % path)
		var tex: Texture2D = load(path) as Texture2D
		assert_not_null(tex, "%s 应可 load 为 Texture2D" % path)
		if tex != null:
			assert_eq(tex.get_size(), Vector2(600, 880), "%s 画幅 = 600×880（300×440 的 2x）" % path)
	assert_not_null(BossLady.BASE_TEX, "BossLady.BASE_TEX 接线")
	assert_not_null(BossLady.HAIR_TEX, "BossLady.HAIR_TEX 接线")
	assert_not_null(BossLady.HEAD_TEX, "BossLady.HEAD_TEX 接线")
	assert_not_null(BossLady.EYES_TEX, "BossLady.EYES_TEX 接线")
	assert_not_null(BossLady.LYRE_TEX, "BossLady.LYRE_TEX 接线")
	assert_not_null(BossLady.HAND_TEX, "BossLady.HAND_TEX 接线")


func test_boss_lady_layers_are_controls_not_texturerect() -> void:
	var boss := _make_boss()
	UiMotion.enabled = false
	assert_eq(boss.get_child_count(), 6, "BossLady = 后发/琴/头/手/音符五层 + AnimationPlayer")
	for layer_name in ANIM_LAYERS:
		var node := boss.find_child(layer_name, true, false) as Control
		assert_not_null(node, "分层：%s" % layer_name)
		if node != null:
			assert_false(node is TextureRect, "%s 不是 TextureRect（Control 自绘贴图层）" % layer_name)
	var eyes := boss.eyes_layer()
	var hair := boss.tail_layer()
	assert_not_null(eyes, "眼睛层 BossEyes 存在")
	assert_not_null(hair, "后发层 BossTail 存在")
	assert_false(eyes is TextureRect, "眼睛层不是 TextureRect（Control 自绘）")
	assert_false(hair is TextureRect, "后发层不是 TextureRect（Control 自绘）")
	assert_true(hair.show_behind_parent, "后发层画在本体之后（show_behind_parent）")
	assert_eq(eyes.get_parent(), boss.find_child("BossHead", true, false), "眼睛挂在头部层下（头动眼跟随）")


func test_eyes_layer_sits_on_face_region() -> void:
	var img := BossLady.EYES_TEX.get_image()
	assert_not_null(img, "眼睛层可取 image")
	if img == null:
		return
	var found := false
	var min_x := 600
	var min_y := 880
	var max_x := 0
	var max_y := 0
	for y in range(0, 880, 2):
		for x in range(0, 600, 2):
			if img.get_pixel(x, y).a > 0.1:
				found = true
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	assert_true(found, "眼睛层非空")
	# 设计坐标 /2：眼睛应在头部区域 x 70..170, y 100..200 内
	assert_gte(min_x, 140, "眼睛层不越出脸部左侧")
	assert_lte(max_x, 340, "眼睛层不越出脸部右侧")
	assert_gte(min_y, 200, "眼睛层不越出头部上侧")
	assert_lte(max_y, 400, "眼睛层不越出头部下侧")


func test_animation_player_clips_and_track_paths() -> void:
	var boss := _make_boss()
	var anim := boss.animation_player()
	assert_not_null(anim, "BossLady 带 AnimationPlayer（BossAnim）")
	if anim == null:
		return
	assert_true(anim.has_animation(BossLadyAnim.CLIP_IDLE), "有 idle 片段")
	assert_true(anim.has_animation(BossLadyAnim.CLIP_TAP), "有 tap 片段")
	assert_eq(
		anim.get_animation(BossLadyAnim.CLIP_IDLE).loop_mode, Animation.LOOP_LINEAR, "idle 循环"
	)
	assert_eq(anim.get_animation(BossLadyAnim.CLIP_TAP).loop_mode, Animation.LOOP_NONE, "tap 单次")
	for clip in [BossLadyAnim.CLIP_IDLE, BossLadyAnim.CLIP_TAP]:
		var a := anim.get_animation(clip)
		assert_gt(a.get_track_count(), 0, "%s 有轨道" % clip)
		for i in a.get_track_count():
			var path := a.track_get_path(i)
			var node_name := String(path).split(":")[0]
			assert_not_null(
				boss.get_node_or_null(NodePath(node_name)), "%s 轨道节点存在：%s" % [clip, node_name]
			)
	for i in anim.get_animation(BossLadyAnim.CLIP_IDLE).get_track_count():
		var path := String(anim.get_animation(BossLadyAnim.CLIP_IDLE).track_get_path(i))
		assert_false(
			path.begins_with(".:scale") or path.contains("BossEyes") or path.contains("BossTail"),
			"AnimationPlayer 不碰 root.scale / BossEyes / BossTail（property 归属单一）：%s" % path
		)


func test_idle_animation_drives_layers_and_rest_pose_when_disabled() -> void:
	var boss := _make_boss()
	var anim := boss.animation_player()
	anim.play(BossLadyAnim.CLIP_IDLE)
	anim.seek(1.0, true)
	var head := boss.find_child("BossHead", true, false) as Control
	var lyre := boss.find_child("BossLyre", true, false) as Control
	assert_not_null(head)
	assert_not_null(lyre)
	if head != null:
		assert_gt(absf(head.rotation), 0.01, "idle 1s 头有轻摆（rotation）")
	if lyre != null:
		assert_gt(absf(lyre.position.y), 0.2, "idle 1s 琴有浮沉（position.y）")
	# UiMotion 关闭：停播并复位静止姿态（golden 稳态）
	UiMotion.enabled = false
	boss.step_animation(0.1)
	assert_false(anim.is_playing(), "UiMotion 关闭时 AnimationPlayer 停播")
	if head != null:
		assert_almost_eq(head.rotation, 0.0, 0.0001, "头复位")
		assert_eq(head.position, Vector2.ZERO, "头位置复位")
	if lyre != null:
		assert_eq(lyre.position, Vector2.ZERO, "琴复位")
	var notes := boss.find_child("BossNotes", true, false) as Control
	assert_not_null(notes)
	if notes != null:
		assert_almost_eq(notes.modulate.a, 0.0, 0.0001, "音符隐藏")


func test_tap_plays_pluck_clip_and_disabled_does_not() -> void:
	var boss := _make_boss()
	var anim := boss.animation_player()
	boss.tap()
	assert_eq(anim.current_animation, BossLadyAnim.CLIP_TAP, "点击播 tap 拨弦片段")
	UiMotion.enabled = false
	boss.step_animation(0.05)
	assert_false(anim.is_playing(), "关闭动效后 tap 不被起播/继续")
	var boss2 := _make_boss()
	UiMotion.enabled = false
	boss2.step_animation(0.05)
	boss2.tap()
	assert_false(boss2.animation_player().is_playing(), "UiMotion 关闭时 tap 不启动动画")
