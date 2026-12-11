class_name ItemArt
extends RefCounted

## 饰品 / 零食占位图标：按 item id 映射 64×64 程序化小图，只用暖垫 16 色 + 描边 #3B2A28。
## 商店货架与备战席里的纯饰品没有棋子立绘，用这里的图标补上，不再空白。
## 不按角色名分支；数据里若写了 icon 字段，则按 icon 取图，否则按 item id。
## 这是程序化占位，不是美术定稿；正式图标以后由美术替换。

const INK := Color("3B2A28")
const SIZE := 64
const IDS := ["dried_fish", "old_box"]

static var _cache: Dictionary = {}


static func icon_id_for_item(item_id: String) -> String:
	var key := item_id.strip_edges()
	if key == "":
		return ""
	var items := ItemCatalog.new()
	items.load_all()
	var icon := str(items.get_item(key).get("icon", "")).strip_edges()
	return icon if icon != "" else key


static func has_art(item_id: String) -> bool:
	return IDS.has(icon_id_for_item(item_id))


static func texture_for(item_id: String) -> Texture2D:
	var img := image_for(item_id)
	if img == null:
		return null
	return ImageTexture.create_from_image(img)


static func image_for(item_id: String) -> Image:
	var key := icon_id_for_item(item_id)
	if not IDS.has(key):
		return null
	if not _cache.has(key):
		var img := _load_prototype(key)
		if img == null:
			match key:
				"dried_fish":
					img = _draw_dried_fish()
				"old_box":
					img = _draw_old_box()
				_:
					return null
			_outline(img)
		_cache[key] = img
	return (_cache[key] as Image).duplicate()


static func _load_prototype(key: String) -> Image:
	## 优先用原型目录拷进 art/items 的正式向图标；缺文件时退回程序占位。
	var path := "res://art/items/%s_64.png" % key
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	return tex.get_image()


static func _blank() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	img.set_pixel(x, y, c)


static func _fill_ellipse(
	img: Image, cx: float, cy: float, rx: float, ry: float, fill: Color
) -> void:
	for y in SIZE:
		for x in SIZE:
			var nx := (float(x) + 0.5 - cx) / rx
			var ny := (float(y) + 0.5 - cy) / ry
			if nx * nx + ny * ny <= 1.0:
				_put(img, x, y, fill)


static func _fill_poly(img: Image, pts: Array, fill: Color) -> void:
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(p as Vector2)
	for y in SIZE:
		for x in SIZE:
			if Geometry2D.is_point_in_polygon(Vector2(float(x) + 0.5, float(y) + 0.5), poly):
				_put(img, x, y, fill)


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, fill: Color) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			_put(img, x, y, fill)


## 剪影外圈补 1 像素 #3B2A28 描边（只描透明邻居，不改内部）。
static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a >= 0.5:
				continue
			var touch := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + (d as Vector2i).x
				var ny: int = y + (d as Vector2i).y
				if nx < 0 or ny < 0 or nx >= SIZE or ny >= SIZE:
					continue
				if src.get_pixel(nx, ny).a >= 0.5:
					touch = true
					break
			if touch:
				img.set_pixel(x, y, INK)


static func _draw_dried_fish() -> Image:
	var img := _blank()
	var body := Color("EE8640")
	var belly := Color("F6C7B0")
	var shade := Color("B5784E")
	var hi := Color("FFF3DC")
	## 尾巴（左）
	_fill_poly(img, [Vector2(20, 33), Vector2(6, 18), Vector2(10, 33), Vector2(6, 48)], body)
	## 背鳍 / 腹鳍
	_fill_poly(img, [Vector2(28, 22), Vector2(36, 12), Vector2(42, 22)], shade)
	_fill_poly(img, [Vector2(30, 44), Vector2(36, 52), Vector2(41, 44)], shade)
	## 身体
	_fill_ellipse(img, 37.0, 33.0, 20.0, 13.0, body)
	## 肚皮（下缘浅色）
	_fill_ellipse(img, 38.0, 38.0, 15.0, 6.0, belly)
	## 左上高光
	_fill_ellipse(img, 34.0, 26.0, 7.0, 2.5, hi)
	## 鱼干上的两道烤纹
	for y in range(26, 40):
		_put(img, 27, y, shade)
		_put(img, 32, y, shade)
	## 眼睛
	_rect(img, 47, 29, 49, 31, INK)
	_put(img, 47, 29, hi)
	return img


static func _draw_old_box() -> Image:
	var img := _blank()
	var card := Color("C4A06A")
	var light := Color("E8B889")
	var dark := Color("B5784E")
	var deep := Color("6A4338")
	var inside := Color("6A4338")
	## 箱体正面
	_rect(img, 12, 28, 51, 56, card)
	## 右侧暗面
	_rect(img, 44, 28, 51, 56, dark)
	## 箱口内侧
	_fill_poly(img, [Vector2(12, 28), Vector2(22, 20), Vector2(52, 20), Vector2(51, 28)], inside)
	## 后翻盖
	_fill_poly(img, [Vector2(22, 20), Vector2(26, 9), Vector2(50, 9), Vector2(52, 20)], light)
	## 左翻盖
	_fill_poly(img, [Vector2(12, 28), Vector2(3, 15), Vector2(14, 11), Vector2(22, 20)], card)
	## 右翻盖
	_fill_poly(img, [Vector2(51, 28), Vector2(61, 17), Vector2(54, 11), Vector2(52, 20)], dark)
	## 正面封箱胶带
	_rect(img, 29, 28, 34, 56, light)
	## 旧痕
	_rect(img, 17, 40, 22, 41, deep)
	_rect(img, 39, 47, 42, 48, deep)
	return img
