class_name ItemArt
extends RefCounted

## 饰品 / 零食占位图标：按 item id 映射 64×64 程序化小图，只用暖垫 16 色 + 描边 #3B2A28。
## 商店货架与备战席里的纯饰品没有棋子立绘，用这里的图标补上，不再空白。
## 不按角色名分支；数据里若写了 icon 字段，则按 icon 取图，否则按 item id。
## 这是程序化占位，不是美术定稿；正式图标以后由美术替换。
## 像素原语与 12 件绘制在 view/item_art_draw.gd（ItemArtDraw），这里留同名薄委托。

const INK := Color("3B2A28")
const SIZE := 64
const IDS := [
	"dried_fish",
	"old_box",
	"yarn_ball",
	"warm_pad",
	"mini_boots",
	"bandage",
	"bell_collar",
	"small_quilt",
	"lemon_slice",
	"bow",
	"park_bench",
	"morning_fan",
]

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
				"yarn_ball":
					img = _draw_yarn_ball()
				"warm_pad":
					img = _draw_warm_pad()
				"mini_boots":
					img = _draw_mini_boots()
				"bandage":
					img = _draw_bandage()
				"bell_collar":
					img = _draw_bell_collar()
				"small_quilt":
					img = _draw_small_quilt()
				"lemon_slice":
					img = _draw_lemon_slice()
				"bow":
					img = _draw_bow()
				"park_bench":
					img = _draw_park_bench()
				"morning_fan":
					img = _draw_morning_fan()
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
	return ItemArtDraw._blank()


static func _put(img: Image, x: int, y: int, c: Color) -> void:
	ItemArtDraw._put(img, x, y, c)


static func _fill_ellipse(
	img: Image, cx: float, cy: float, rx: float, ry: float, fill: Color
) -> void:
	ItemArtDraw._fill_ellipse(img, cx, cy, rx, ry, fill)


static func _fill_poly(img: Image, pts: Array, fill: Color) -> void:
	ItemArtDraw._fill_poly(img, pts, fill)


static func _rect(img: Image, x0: int, y0: int, x1: int, y1: int, fill: Color) -> void:
	ItemArtDraw._rect(img, x0, y0, x1, y1, fill)


static func _outline(img: Image) -> void:
	ItemArtDraw._outline(img)


static func _draw_dried_fish() -> Image:
	return ItemArtDraw._draw_dried_fish()


static func _draw_old_box() -> Image:
	return ItemArtDraw._draw_old_box()


static func _draw_yarn_ball() -> Image:
	return ItemArtDraw._draw_yarn_ball()


static func _draw_warm_pad() -> Image:
	return ItemArtDraw._draw_warm_pad()


static func _draw_mini_boots() -> Image:
	return ItemArtDraw._draw_mini_boots()


static func _draw_bandage() -> Image:
	return ItemArtDraw._draw_bandage()


static func _draw_bell_collar() -> Image:
	return ItemArtDraw._draw_bell_collar()


static func _draw_small_quilt() -> Image:
	return ItemArtDraw._draw_small_quilt()


static func _draw_lemon_slice() -> Image:
	return ItemArtDraw._draw_lemon_slice()


static func _draw_bow() -> Image:
	return ItemArtDraw._draw_bow()


static func _draw_park_bench() -> Image:
	return ItemArtDraw._draw_park_bench()


static func _draw_morning_fan() -> Image:
	return ItemArtDraw._draw_morning_fan()
