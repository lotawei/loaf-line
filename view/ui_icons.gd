class_name UiIcons
extends RefCounted

## 平滑矢量图标：用解析式有向距离场（SDF）在 64×64 上光栅化，边缘按 1px 解析抗锯齿，
## 生成白色蒙版贴图（alpha 平滑，非 0/255 硬像素），交给 Button 的 icon_color / color 参数着色。
## 全部图标同一套圆头线条（STROKE 半径）与圆角，不依赖字体图标/外部图片；名字固定，缺图不画方框。
## SDF 图元与 31 图标形状在 `view/ui_icon_shapes.gd`（`UiIconShapes`），这里只留缓存/光栅化与薄委托。

const SIZE := 64
const STROKE := UiIconShapes.STROKE
const THIN := UiIconShapes.THIN

static var _cache: Dictionary = {}


static func names() -> Array:
	return [
		"refresh",
		"deploy",
		"sell",
		"go",
		"exit",
		"freeze",
		"pause",
		"speed",
		"log",
		"back",
		"fight",
		"accept",
		"skip",
		"home",
		"coin",
		"interest",
		"menu",
		"settings",
		"plus",
		"power",
		"book_open",
		"store",
		"user_round",
		"swords",
		"rotate_ccw",
		"flame",
		"search",
		"filter",
		"cat",
		"chevron_left",
		"chevron_right",
		"crown",
		"lock",
		"trophy",
		"flag",
	]


static func has_icon(name: String) -> bool:
	return names().has(name)


static func texture(name: String, color: Color = Color.WHITE) -> Texture2D:
	## 命中缓存返回同一张贴图；名字不存在返回 null（按钮退化为纯文字，不画方框）。
	if not has_icon(name):
		push_warning("UiIcons: 未知图标 %s" % name)
		return null
	var key := "%s|%s" % [name, color.to_html(true)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var step := 2.0 / float(SIZE)
	for y in SIZE:
		for x in SIZE:
			var p := Vector2((float(x) + 0.5) * step - 1.0, (float(y) + 0.5) * step - 1.0)
			var d := _shape(name, p)
			var cov := clampf(0.5 - d / step, 0.0, 1.0)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, color.a * cov))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func set_button_icon(btn: Button, icon_name: String) -> void:
	## 平滑矢量图标贴到按钮上（从 UiArt 原样迁入）：图标名缺失时不加图，退化为短文案按钮，不画方框。
	var tex := texture(icon_name)
	if tex == null or btn == null:
		return
	btn.icon = tex
	btn.expand_icon = false
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.add_theme_constant_override("icon_max_width", 20)


## —— 薄委托：实现在 UiIconShapes；31 个图标形状是私有函数，外部经 _shape 取 ——
static func _shape(name: String, p: Vector2) -> float:
	return UiIconShapes.shape(name, p)


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return UiIconShapes._circle(p, c, r)


static func _ring(p: Vector2, c: Vector2, r: float, w: float) -> float:
	return UiIconShapes._ring(p, c, r, w)


static func _seg(p: Vector2, a: Vector2, b: Vector2, w: float) -> float:
	return UiIconShapes._seg(p, a, b, w)


static func _box(p: Vector2, c: Vector2, half: Vector2, r: float) -> float:
	return UiIconShapes._box(p, c, half, r)


static func _arc(p: Vector2, c: Vector2, r: float, a0: float, a1: float, w: float) -> float:
	return UiIconShapes._arc(p, c, r, a0, a1, w)


static func _poly(p: Vector2, pts: Array) -> float:
	return UiIconShapes._poly(p, pts)


static func _union(a: float, b: float) -> float:
	return UiIconShapes._union(a, b)


static func _sub(a: float, b: float) -> float:
	return UiIconShapes._sub(a, b)
