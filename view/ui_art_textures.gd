class_name UiArtTextures
extends RefCounted

## 扁平矢量 UI 贴图生成（纸底 / 场景底 / 柔影 / 星花）——从 UiArt 原样拆出：
## 全 static 纯函数、入参只有数值/字符串、不碰节点树、不反向引用 UiArt。
## 贴图缓存与场景底路径在这里；颜色真值在 UiPalette（这里保留 const 别名），UiArt 留同名 static 薄委托。

const COL_PAPER := UiPalette.COL_PAPER  ## 主纸底
const COL_SHADOW := UiPalette.COL_SHADOW  ## 投影色（柔和投影的底色，靠 alpha 衰减）
const COL_YELLOW := UiPalette.COL_YELLOW  ## 金币 / 星
const COL_PAPER_HI := UiPalette.COL_PAPER_HI  ## 卡面最高光（卡面主色）

const SCENE_BG_PATH := "res://art/ui/forest_bg.jpg"

static var _paper_tex: Texture2D
static var _scene_bg_tex: Texture2D
static var _shadow_tex: Texture2D
static var _spark_tex: Texture2D


## —— 背景：素纸（缺场景底图时的兜底） ——
static func paper_tile() -> Texture2D:
	if _paper_tex != null:
		return _paper_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(COL_PAPER)
	_paper_tex = ImageTexture.create_from_image(img)
	return _paper_tex


static func scene_background_texture() -> Texture2D:
	if _scene_bg_tex != null:
		return _scene_bg_tex
	if ResourceLoader.exists(SCENE_BG_PATH):
		_scene_bg_tex = load(SCENE_BG_PATH) as Texture2D
	if _scene_bg_tex == null:
		return paper_tile()
	return _scene_bg_tex


## —— 脚下 / 草墩柔和投影：径向平滑衰减的椭圆（无点阵、无硬边）。贴图配色 #241811，alpha 峰值 0.42 ——
static func soft_shadow() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var w := 64
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var dy := (float(y) + 0.5) / float(h) * 2.0 - 1.0
			var d := sqrt(dx * dx + dy * dy)
			var t := clampf((1.0 - d) / 0.38, 0.0, 1.0)
			var falloff := t * t * (3.0 - 2.0 * t)
			img.set_pixel(x, y, Color(COL_SHADOW, falloff * 0.42))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


static func pedestal() -> Texture2D:
	return soft_shadow()


## —— 命中星花：平滑四角星（外圈暖黄、芯亮纸色），解析抗锯齿 ——
static func hit_spark() -> Texture2D:
	if _spark_tex != null:
		return _spark_tex
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var step := 2.0 / float(n)
	for y in n:
		for x in n:
			var px := (float(x) + 0.5) * step - 1.0
			var py := (float(y) + 0.5) * step - 1.0
			var d := _spark_sdf(Vector2(px, py))
			var cov := clampf(0.5 - d / (step * 2.2), 0.0, 1.0)
			if cov <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var core := clampf(0.5 + (d + 0.17) / (step * 2.2), 0.0, 1.0)
			var col := COL_YELLOW.lerp(COL_PAPER_HI, core)
			img.set_pixel(x, y, Color(col, cov))
	img.generate_mipmaps()
	_spark_tex = ImageTexture.create_from_image(img)
	return _spark_tex


static func _spark_sdf(p: Vector2) -> float:
	## 四角星 = 一横一竖两枚细菱形取并集。
	var ax := absf(p.x)
	var ay := absf(p.y)
	var arm := 0.86
	var thin := 0.20
	var d1 := (ax / arm + ay / thin - 1.0) * thin
	var d2 := (ax / thin + ay / arm - 1.0) * thin
	return minf(d1, d2)
