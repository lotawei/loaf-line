extends SceneTree

## 脚下椭圆的**像素级**验收：把「旧的一圈描边」和「新的多层光池」用同一个量尺各画一遍，
## 然后沿椭圆长轴 / 短轴从中心往外逐像素采样——这一次**不剔除椭圆区域**，
## 采样点就落在椭圆身上，所以「有没有一圈亮线」是被直接量出来的，而不是靠肉眼挑地方。
##
## 旧做法（对照）：三遍 draw_polyline 描同一个椭圆（0.26 + 0.55 + 1.0 遍 × alpha 0.34），
## 它的长轴剖面必然在椭圆线上凸起一次 → 单调性检查会当场抓住它。这条对照就是量尺的校准。
## 新做法：多层椭圆填充，各层剖面单调递减、最外层外缘归零。
##
## 判据（任一不满足即 exit(1)）：
##   1) 长轴上从中心往外的像素值单调不回升（允许 ±2 / 255 量化噪声）；
##   2) 椭圆最外缘 alpha ≤ 0.04；
##   3) 长轴切 8 段环带，相邻环带均值单调递减（有亮线就一定会回升）；
##   4) 中心亮度 ≥ 旧描边峰值像素的 90%（同一个量尺上的相同单位）。
## 运行：Godot --path . -s scripts/measure_ground_pool.gd
## 注意：必须有真实渲染后端（不能 --headless），否则拿不到视口像素。
## 用 SubViewport 离屏渲染：尺寸不受窗口管理器裁剪影响，量尺是固定的。

const OUT := "/Users/work/loaf-line-artifacts/star-tiers"
const CANVAS := 320
const NOISE := 2.0 / 255.0
const BANDS := 8
## 旧档位数据（改动前 data/vfx/star_aura.json 里的 3★ ground_ring）
const LEGACY_RX := 36.0
const LEGACY_RY := 9.0
const LEGACY_OFFSET_Y := 48.0
const LEGACY_ALPHA := 0.34
const LEGACY_WIDTH := 3.0
const LEGACY_SEGMENTS := 36

var _fails: Array[String] = []
var _vp: SubViewport = null


## 旧实现原样搬过来（只保留描边那三遍），当对照与量尺校准用。
class LegacyRing:
	extends Control
	var color := Color.html("#FFC46A")

	func _draw() -> void:
		var origin := size * 0.5 + Vector2(0.0, LEGACY_OFFSET_Y)
		var ring := PackedVector2Array()
		for i in LEGACY_SEGMENTS + 1:
			var angle := TAU * float(i) / float(LEGACY_SEGMENTS)
			ring.append(origin + Vector2(cos(angle) * LEGACY_RX, sin(angle) * LEGACY_RY))
		draw_polyline(ring, Color(color, LEGACY_ALPHA * 0.26), LEGACY_WIDTH * 2.8, true)
		draw_polyline(ring, Color(color, LEGACY_ALPHA * 0.55), LEGACY_WIDTH * 1.5, true)
		draw_polyline(ring, Color(color, LEGACY_ALPHA * 1.0), LEGACY_WIDTH * 0.8, true)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size = Vector2i(400, 400)
	_vp = SubViewport.new()
	_vp.size = Vector2i(CANVAS, CANVAS)
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.disable_3d = true
	root.add_child(_vp)
	var bg := ColorRect.new()
	bg.name = "BG"
	bg.color = Color.BLACK
	bg.size = Vector2(CANVAS, CANVAS)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(bg)

	var ground: Dictionary = StarAura.spec_for(3)["ground"]
	var spec: Dictionary = StarAura.spec_for(3).duplicate(true)
	## 只留脚下光池：外光 / 轮廓光 / 粒子全关，量到的每一个像素都只属于椭圆
	spec["glow"]["alpha"] = 0.0
	spec["glow"]["rim_alpha"] = 0.0
	spec["glow"]["soft_layers"] = []
	spec["motes"]["count"] = 0

	var aura := StarAura.new()
	aura.size = Vector2(CANVAS, CANVAS)
	## 和正式卡片一样走加色混合（_reuse_or_create 里就是这么设的），量出来的数才是线上那套
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	aura.material = mat
	_vp.add_child(aura)
	StarAura.apply(aura, 3, spec)
	## 冻在呼吸最亮那一帧：pulse = 1，测的是这一档的真实上限
	aura.set_process(false)
	aura._age = float(spec["glow"]["pulse_sec"]) * 0.25
	aura.queue_redraw()

	var legacy := LegacyRing.new()
	legacy.size = Vector2(CANVAS, CANVAS)
	legacy.material = mat
	legacy.visible = false
	_vp.add_child(legacy)

	await _shot()
	var pool: Image = await _capture()
	aura.visible = false
	legacy.visible = true
	await _shot()
	var ring: Image = await _capture()
	pool.save_png("%s/10-ground-pool-only.png" % OUT)
	ring.save_png("%s/11-ground-ring-legacy.png" % OUT)
	print(
		(
			"saved 10-ground-pool-only.png / 11-ground-ring-legacy.png (%dx%d)"
			% [pool.get_width(), pool.get_height()]
		)
	)

	var cx := float(CANVAS) * 0.5
	var cy_pool := float(CANVAS) * 0.5 + float(ground["offset_y"])
	var rx := float(ground["radius_x"])
	var ry := float(ground["radius_y"])
	print(
		(
			"pool geometry center=(%.1f, %.1f) rx=%.1f ry=%.1f ratio=%.3f"
			% [cx, cy_pool, rx, ry, ry / rx]
		)
	)
	print("layers=%s" % [ground["layers"]])

	var legacy_peak := _measure_legacy(ring, cx, float(CANVAS) * 0.5 + LEGACY_OFFSET_Y, LEGACY_RX)
	_measure_long_axis(pool, cx, cy_pool, rx)
	_measure_short_axis(pool, cx, cy_pool, ry)
	_measure_bands(pool, cx, cy_pool, rx)
	_measure_center(pool, cx, cy_pool, legacy_peak)

	if _fails.is_empty():
		print("GROUND POOL OK: 长轴单调不回升、最外缘 alpha ≤0.04、无环形亮带、中心不比旧描边暗")
		quit(0)
	else:
		for line in _fails:
			print("FAIL: ", line)
		quit(1)


func _shot() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw


func _capture() -> Image:
	return _vp.get_texture().get_image()


## 像素值 → alpha（光池颜色 red=255；加色混合在黑底上 red 通道 ∝ alpha，两者同一量尺）
func _alpha_of(img: Image, x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return 0.0
	return img.get_pixel(x, y).r


## 对照：旧描边的长轴剖面一定会在椭圆线上凸起（非单调），峰值就是它最亮的那一圈。
func _measure_legacy(img: Image, cx: float, cy: float, rx: float) -> float:
	print("--- 对照：旧椭圆描边（三遍 draw_polyline）长轴剖面 ---")
	var row := int(round(cy))
	var peak := 0.0
	var series: Array[float] = []
	var prev_rises := 0
	for dx in int(round(rx)) + 4:
		var a := _alpha_of(img, int(round(cx)) + dx, row)
		series.append(a)
		peak = maxf(peak, a)
		if dx > 0 and a > series[dx - 1] + NOISE:
			prev_rises += 1
		if dx % 4 == 0 or dx == int(round(rx)):
			print("dx=%2d alpha=%.4f red=%d" % [dx, a, int(round(a * 255.0))])
	print(
		(
			"旧描边：峰值 alpha=%.4f（red=%d），长轴回升次数=%d（= 亮线，量尺有效）"
			% [peak, int(round(peak * 255.0)), prev_rises]
		)
	)
	if prev_rises == 0:
		_fails.append("量尺失效：旧描边的剖面居然是单调的，说明这套采样抓不到亮线")
	if peak <= 0.0:
		_fails.append("量尺失效：旧描边一个像素都没画出来")
	return peak


func _measure_long_axis(img: Image, cx: float, cy: float, rx: float) -> void:
	print("--- 新光池长轴（y = 椭圆中心）逐像素：dx → alpha ---")
	var row := int(round(cy))
	var reach := int(round(rx)) + 3
	var prev := 1.0
	var series: Array[float] = []
	for dx in reach + 1:
		var a := _alpha_of(img, int(round(cx)) + dx, row)
		series.append(a)
		if dx % 4 == 0 or dx == int(round(rx)):
			print("dx=%2d alpha=%.4f red=%d" % [dx, a, int(round(a * 255.0))])
	for dx in series.size():
		if series[dx] > prev + NOISE:
			_fails.append("长轴在 dx=%d 回升：%.4f > 前一像素 %.4f（就是一条亮线）" % [dx, series[dx], prev])
			break
		prev = series[dx]
	var edge := series[series.size() - 1]
	if edge > 0.04:
		_fails.append("椭圆最外缘 alpha=%.4f > 0.04" % edge)
	print("长轴最外点 dx=%d alpha=%.4f（限值 0.04）" % [series.size() - 1, edge])


func _measure_short_axis(img: Image, cx: float, cy: float, ry: float) -> void:
	print("--- 新光池短轴（x = 椭圆中心）逐像素：dy → alpha ---")
	var col := int(round(cx))
	var reach := int(round(ry)) + 3
	var prev := 1.0
	for dy in reach + 1:
		var a := _alpha_of(img, col, int(round(cy)) + dy)
		if dy % 3 == 0 or dy == int(round(ry)):
			print("dy=%2d alpha=%.4f red=%d" % [dy, a, int(round(a * 255.0))])
		if a > prev + NOISE:
			_fails.append("短轴在 dy=%d 回升：%.4f > 前一像素 %.4f" % [dy, a, prev])
			break
		prev = a


func _measure_bands(img: Image, cx: float, cy: float, rx: float) -> void:
	print("--- 新光池长轴 %d 段环带均值（必须单调递减）---" % [BANDS])
	var row := int(round(cy))
	var means: Array[float] = []
	for band in BANDS:
		var low := rx * float(band) / float(BANDS)
		var high := rx * float(band + 1) / float(BANDS)
		var sum := 0.0
		var count := 0
		var d := low
		while d < high:
			sum += _alpha_of(img, int(round(cx + d)), row)
			count += 1
			d += 1.0
		var mean := sum / float(maxi(count, 1))
		means.append(mean)
		print("band %d [%.1f, %.1f) mean=%.4f" % [band, low, high, mean])
	for i in means.size() - 1:
		if means[i + 1] > means[i] - 1e-6:
			_fails.append(
				"环带 %d→%d 均值回升：%.4f ≥ %.4f（就是一圈环形亮带）" % [i, i + 1, means[i + 1], means[i]]
			)


func _measure_center(img: Image, cx: float, cy: float, legacy_peak: float) -> void:
	var center := _alpha_of(img, int(round(cx)), int(round(cy)))
	print(
		(
			"--- 新光池中心 alpha=%.4f（red=%d）；旧描边峰值 %.4f（red=%d）；下限 %.4f"
			% [
				center,
				int(round(center * 255.0)),
				legacy_peak,
				int(round(legacy_peak * 255.0)),
				legacy_peak * 0.9
			]
		)
	)
	if center < legacy_peak * 0.9:
		_fails.append("光池中心 %.4f 比旧描边峰值 %.4f 暗了 10%% 以上" % [center, legacy_peak])
