class_name DisplayLayout
extends RefCounted

## 正式对战场设计分辨率：约 19.5:9 高竖屏（与概念稿 390×844 同比例）。
## 16:9 设备靠 stretch/aspect=keep 留边，不把布局压回 16:9。

const DESIGN_WIDTH := 720
const DESIGN_HEIGHT := 1560

## 刘海 / 状态栏安全区（设计坐标像素）：仅作 DisplayServer 取不到安全区时的最终兵底。
const SAFE_TOP := 88
## Home Indicator 安全区。
const SAFE_BOTTOM := 64
const SAFE_SIDE := 24

## 单边安全区上限（占比），异常安全区不得把整屏内容挤没。
const MAX_INSET_RATIO := 0.25

const STRETCH_MODE := "canvas_items"
const STRETCH_ASPECT := "keep"


## 纯换算：窗口像素里的真实安全区 → 720×1560 设计坐标的四边内缩。
## canvas_items + keep 下横纵同比例：k = DESIGN_WIDTH / window_size.x。
## 空安全区 / 安全区等于全屏（非刘海）/ 尺寸非法 → 四边全 0，不读全局。
static func safe_insets(window_size: Vector2i, safe_area: Rect2i) -> Dictionary:
	var insets := {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	if window_size.x <= 0 or window_size.y <= 0:
		return insets
	if safe_area.size.x <= 0 or safe_area.size.y <= 0:
		return insets
	if safe_area.position.x <= 0 and safe_area.position.y <= 0 and safe_area.size == window_size:
		return insets
	var k := float(DESIGN_WIDTH) / float(window_size.x)
	var max_side := float(DESIGN_WIDTH) * MAX_INSET_RATIO
	var max_vert := float(DESIGN_HEIGHT) * MAX_INSET_RATIO
	insets["top"] = clampf(float(safe_area.position.y) * k, 0.0, max_vert)
	insets["left"] = clampf(float(safe_area.position.x) * k, 0.0, max_side)
	insets["right"] = clampf(float(window_size.x - safe_area.end.x) * k, 0.0, max_side)
	insets["bottom"] = clampf(float(window_size.y - safe_area.end.y) * k, 0.0, max_vert)
	return insets


## 当前设备真实安全区（设计坐标）。桌面窗口 / 非刘海设备不白白缩边；
## DisplayServer 不可用或返回异常时回退常量，不抛错。
static func current_insets() -> Dictionary:
	if OS.has_feature("pc"):
		return {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
	var window_size := DisplayServer.window_get_size()
	if window_size.x <= 0 or window_size.y <= 0:
		return _fallback_insets()
	var safe_area := DisplayServer.get_display_safe_area()
	if safe_area.size.x <= 0 or safe_area.size.y <= 0:
		return _fallback_insets()
	return safe_insets(window_size, safe_area)


static func _fallback_insets() -> Dictionary:
	return {
		"top": float(SAFE_TOP),
		"bottom": float(SAFE_BOTTOM),
		"left": float(SAFE_SIDE),
		"right": float(SAFE_SIDE),
	}


## 把四边内缩应用到铺满屏幕的容器（锚点满屏 + offset）。
static func apply_insets(control: Control, insets: Dictionary, page_pad := 0.0) -> void:
	## page_pad：内容区四周统一留白（来自 theme.json spacing token），不让面板贴屏幕边。
	if control == null:
		return
	control.offset_left = float(insets.get("left", 0.0)) + page_pad
	control.offset_top = float(insets.get("top", 0.0)) + page_pad
	control.offset_right = -float(insets.get("right", 0.0)) - page_pad
	control.offset_bottom = -float(insets.get("bottom", 0.0)) - page_pad
