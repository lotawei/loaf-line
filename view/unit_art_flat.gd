class_name UnitArtFlat
extends RefCounted

## pen.dev 扁平矢量棋子（art/units_flat/）的唯一读入口。
## 合成图 512×512 = 256 单位空间 @2x（脚底基线 y=248），按 unit id 取；拆件见 parts.json。
## 存在性一律走 ResourceLoader（导出包只剩 .ctex，FileAccess.file_exists 会误判成没有）。
## 矢量图必须线性 + mipmap 平滑缩放：像素风的 NEAREST 会把矢量边缘切出锯齿。

const ROOT := "res://art/units_flat"
const UNITS_DIR := "units"
const PARTS_DIR := "parts"
const PARTS_JSON := "parts.json"
const SIZE := 512
const UNIT_SPACE := 256.0
## 256 空间里脚底基线 y=248：合成图底边到基线还留 8 单位（3.125%），立绘框底往下补这么多，
## 脚底才正好踩在草墩锚点上（不再假设像素图 64 框里脚在 60 的老尺寸）。
const BASELINE_Y := 248.0
const FOOT_PAD_RATIO := (UNIT_SPACE - BASELINE_Y) / UNIT_SPACE
## ≥128px 宽当矢量图平滑缩放；再小的是像素图标，保持 NEAREST
const FLAT_MIN_WIDTH := 128
const FILTER_FLAT := CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
const FILTER_PIXEL := CanvasItem.TEXTURE_FILTER_NEAREST

static var _textures: Dictionary = {}
static var _part_textures: Dictionary = {}
static var _parts_doc: Dictionary = {}


static func composite_path(unit_id: String) -> String:
	return "%s/%s/%s.png" % [ROOT, UNITS_DIR, unit_id]


static func part_path(unit_id: String, part: String) -> String:
	return "%s/%s/%s/%s.png" % [ROOT, PARTS_DIR, unit_id, part]


static func has_art(unit_id: String) -> bool:
	return unit_id != "" and ResourceLoader.exists(composite_path(unit_id))


static func has_part(unit_id: String, part: String) -> bool:
	return part != "" and ResourceLoader.exists(part_path(unit_id, part))


static func load_composite(unit_id: String) -> Texture2D:
	## 512 合成图（带 mipmap 的 ImageTexture；取不到图时退回原贴图，仍然线性过滤）。
	if not has_art(unit_id):
		return null
	if _textures.has(unit_id):
		return _textures[unit_id]
	var tex := _with_mipmaps(load(composite_path(unit_id)) as Texture2D)
	if tex != null:
		_textures[unit_id] = tex
	return tex


static func load_part(unit_id: String, part: String) -> Texture2D:
	## 拆件 @2x 贴图：按 (unit_id, part) 缓存 + 运行时生成 mipmap（跨单位/跨重画共享同一张 Texture2D）。
	if not has_part(unit_id, part):
		return null
	var key := "%s/%s" % [unit_id, part]
	if _part_textures.has(key):
		return _part_textures[key]
	var tex := _with_mipmaps(load(part_path(unit_id, part)) as Texture2D)
	if tex != null:
		_part_textures[key] = tex
	return tex


static func _with_mipmaps(raw: Texture2D) -> Texture2D:
	## 导出包里的 .ctex 默认不带 mipmap：运行时从图里生成一层，缩到 80px 也不闪不糊。
	if raw == null:
		return null
	var img := raw.get_image()
	if img == null:
		return raw
	if not img.has_mipmaps():
		img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	return tex if tex != null else raw


static func filter_for(tex: Texture2D) -> int:
	## 矢量合成图（≥128 宽）平滑缩放；像素图标保持 NEAREST。
	if tex != null and tex.get_width() >= FLAT_MIN_WIDTH:
		return FILTER_FLAT
	return FILTER_PIXEL


static func sync_filter(node: CanvasItem) -> void:
	## 贴图换了以后把过滤方式同步到贴图本身：矢量→线性 mipmap，像素→NEAREST。
	if node == null or not is_instance_valid(node):
		return
	var tex: Texture2D = null
	if node is TextureRect:
		tex = (node as TextureRect).texture
	elif node is Button:
		tex = (node as Button).icon
	node.texture_filter = filter_for(tex)


static func parts_doc() -> Dictionary:
	## parts.json：z 序、每部件 rect（256 空间）、pivot、optional/fx 标记。JSON 走 include_filter(*.json) 进包。
	if not _parts_doc.is_empty():
		return _parts_doc
	var path := "%s/%s" % [ROOT, PARTS_JSON]
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	_parts_doc = parsed as Dictionary
	return _parts_doc


static func unit_meta(unit_id: String) -> Dictionary:
	var units: Dictionary = parts_doc().get("units", {})
	return units.get(unit_id, {})


static func pivot_feet(unit_id: String) -> Vector2:
	## 256 空间脚底枢轴（parts.json pivot_feet）：合成图画布不总是以主体为中心
	## （柯基 / 水獭的尾巴把内容推右了 12 单位），棋子落位必须用这只自己的枢轴对草垫中轴。
	if not has_art(unit_id):
		return Vector2(UNIT_SPACE * 0.5, BASELINE_Y)
	var p: Variant = unit_meta(unit_id).get("pivot_feet", null)
	if p is Array and (p as Array).size() >= 2:
		return Vector2(float(p[0]), float(p[1]))
	return Vector2(UNIT_SPACE * 0.5, BASELINE_Y)


static func ground_bottom(unit_id: String) -> float:
	## 256 空间里实际有像素的最低点（parts.json bbox = [left, top, right, bottom]）：
	## 脚底基线 y=248 是名义线，躺姿（负鼠）等实际像素只到 238，画出来会悬空；落位按真实底边补。
	if not has_art(unit_id):
		return BASELINE_Y
	var b: Variant = unit_meta(unit_id).get("bbox", null)
	if b is Array and (b as Array).size() >= 4:
		return clampf(float(b[3]), 0.0, UNIT_SPACE)
	return BASELINE_Y
