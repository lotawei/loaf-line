class_name DecalArt
extends RefCounted

## 程序化战场贴花：按 decal id 映射小图，暖垫 16 + 描边 #3B2A28。
## 贴花会留在卡片上，不是一闪就没的爆发特效。不按角色名分支。

const INK := Color("3B2A28")
const SIZE := 28
const IDS := ["puddle", "yawn_cloud", "notes", "curse_mark", "sand"]

static var _cache: Dictionary = {}


static func has_art(decal_id: String) -> bool:
	return IDS.has(decal_id)


static func texture_for(decal_id: String) -> Texture2D:
	var img := image_for(decal_id)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


static func image_for(decal_id: String) -> Image:
	var key := decal_id.strip_edges()
	if not has_art(key):
		return null
	if _cache.has(key):
		return (_cache[key] as Image).duplicate()
	var img: Image
	match key:
		"puddle":
			img = _draw_puddle()
		"yawn_cloud":
			img = _draw_yawn_cloud()
		"notes":
			img = _draw_notes()
		"curse_mark":
			img = _draw_curse_mark()
		"sand":
			img = _draw_sand()
		_:
			return null
	_cache[key] = img
	return img.duplicate()


static func _blank() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	var prev := img.get_pixel(x, y)
	if c.a >= prev.a:
		img.set_pixel(x, y, c)


static func _fill_ellipse(
	img: Image, cx: float, cy: float, rx: float, ry: float, fill: Color, stroke: Color
) -> void:
	var rxi := int(ceil(rx)) + 1
	var ryi := int(ceil(ry)) + 1
	for dy in range(-ryi, ryi + 1):
		for dx in range(-rxi, rxi + 1):
			var nx := float(dx) / maxf(rx, 0.001)
			var ny := float(dy) / maxf(ry, 0.001)
			var d := nx * nx + ny * ny
			if d <= 1.0:
				var edge := d >= 0.72
				_put(img, int(cx) + dx, int(cy) + dy, stroke if edge else fill)


static func _draw_puddle() -> Image:
	var img := _blank()
	var water := Color("5FA8A2")
	var deep := Color("3F7F78")
	_fill_ellipse(img, 14.0, 18.0, 11.0, 6.0, water, INK)
	_fill_ellipse(img, 14.0, 17.0, 7.0, 3.5, deep, Color(INK, 0.55))
	## 两点高光
	_put(img, 10, 16, Color("C8E8E2", 0.9))
	_put(img, 11, 16, Color("C8E8E2", 0.7))
	return img


static func _draw_yawn_cloud() -> Image:
	var img := _blank()
	var puff := Color("F3D58A")
	var puff2 := Color("E8C56A")
	## 侧旁三团哈欠气点
	_fill_ellipse(img, 8.0, 16.0, 5.0, 4.0, puff, INK)
	_fill_ellipse(img, 15.0, 12.0, 6.0, 5.0, puff2, INK)
	_fill_ellipse(img, 21.0, 17.0, 4.5, 3.5, puff, INK)
	return img


static func _draw_notes() -> Image:
	var img := _blank()
	var face := Color("D98324")
	## 两个音符头 + 竖杆（简易几何）
	_fill_ellipse(img, 9.0, 20.0, 3.5, 2.8, face, INK)
	_fill_ellipse(img, 18.0, 17.0, 3.5, 2.8, face, INK)
	for y in range(6, 21):
		_put(img, 12, y, INK)
		_put(img, 13, y, face)
		_put(img, 21, y - 3, INK)
		_put(img, 22, y - 3, face)
	## 横梁
	for x in range(12, 23):
		_put(img, x, 6, INK)
		_put(img, x, 7, face)
	return img


static func _draw_curse_mark() -> Image:
	var img := _blank()
	var face := Color("8B4A6E")
	var core := Color("F2C4D8")
	## 小菱形：填充为主，边缘用墨色点而不是闭合描边环
	_fill_ellipse(img, 14.0, 14.0, 7.0, 9.0, face, INK)
	_fill_ellipse(img, 14.0, 14.0, 3.5, 4.5, core, Color(INK, 0.4))
	return img


static func _draw_sand() -> Image:
	var img := _blank()
	var sand := Color("D4B48A")
	var deep := Color("C4A070")
	_fill_ellipse(img, 14.0, 18.0, 10.0, 5.5, sand, INK)
	_fill_ellipse(img, 14.0, 16.0, 6.0, 3.0, deep, Color(INK, 0.45))
	_put(img, 10, 15, Color("F6E8C8", 0.85))
	_put(img, 18, 17, Color("F6E8C8", 0.7))
	return img
