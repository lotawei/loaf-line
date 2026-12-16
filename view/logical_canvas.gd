class_name LogicalCanvas
extends Control

## 固定逻辑画布（720×1560，与 DisplayLayout 设计分辨率同源）：
## 永远按逻辑像素排版，再对整个画布做一次等比缩放并居中。
## 屏幕尺寸/宽高比/安全区变化只改画布整体 transform，不改画布内部任何比例与相对位置。
##
## 安全区（刘海 / 底部横条）：由 DisplayLayout.safe_insets 给出「设计坐标」的四边内缩，
## 画布整体缩进安全区内并居中（内部仍是完整 720×1560 逻辑坐标）。
## 绝不把内缩摊到画布内部的容器偏移上 —— 那样固定逻辑坐标会被整体推走、底部操作栏直接出屏。

const DESIGN_SIZE := Vector2(720.0, 1560.0)
## 安全区最少要留下多少可用空间（占宿主比例）：异常安全区不得把整屏内容挤没
const MIN_SAFE_RATIO := 0.5

var _insets: Dictionary = {"top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0}
## 画布内「全屏」遮罩：外扩到宿主视口四边，吃掉 letterbox / 安全区外露的缝。
var _host_bleed: Array[Control] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	size = DESIGN_SIZE
	pivot_offset = Vector2.ZERO
	_bind_host()
	fit_to_host()


func register_host_bleed(control: Control) -> void:
	if control == null or _host_bleed.has(control):
		return
	_host_bleed.append(control)
	apply_host_bleed(control)


func apply_host_bleed(control: Control) -> void:
	## 遮罩仍挂在逻辑画布下（跟 HUD 叠层不变），用负 offset 画进宿主 letterbox。
	if control == null or not is_instance_valid(control):
		return
	var host := host_size()
	var k := scale.x
	if host.x <= 0.0 or host.y <= 0.0 or k <= 0.001:
		control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var covered := DESIGN_SIZE * k
	var pos := position
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	control.offset_left = -pos.x / k
	control.offset_top = -pos.y / k
	control.offset_right = (host.x - pos.x - covered.x) / k
	control.offset_bottom = (host.y - pos.y - covered.y) / k


func _refresh_host_bleeds() -> void:
	var i := 0
	while i < _host_bleed.size():
		var control := _host_bleed[i]
		if control == null or not is_instance_valid(control):
			_host_bleed.remove_at(i)
			continue
		apply_host_bleed(control)
		i += 1


func _bind_host() -> void:
	var host := get_parent()
	if host is Control:
		var host_c := host as Control
		if not host_c.resized.is_connected(fit_to_host):
			host_c.resized.connect(fit_to_host)
	if not get_viewport().size_changed.is_connected(fit_to_host):
		get_viewport().size_changed.connect(fit_to_host)


func host_size() -> Vector2:
	var parent := get_parent()
	if parent is Control:
		var parent_c := parent as Control
		if parent_c.size.x > 0.0 and parent_c.size.y > 0.0:
			return parent_c.size
	return get_viewport_rect().size


func scale_for(host: Vector2) -> float:
	if host.x <= 0.0 or host.y <= 0.0:
		return 1.0
	return minf(host.x / DESIGN_SIZE.x, host.y / DESIGN_SIZE.y)


## 喂入安全区内缩（720×1560 设计坐标像素，来自 DisplayLayout.current_insets / safe_insets）。
## 旋转 / 分屏 / 外接屏时重复调用即可，画布内部逻辑坐标不变。
func set_safe_insets(insets: Dictionary) -> void:
	_insets = {
		"top": maxf(float(insets.get("top", 0.0)), 0.0),
		"bottom": maxf(float(insets.get("bottom", 0.0)), 0.0),
		"left": maxf(float(insets.get("left", 0.0)), 0.0),
		"right": maxf(float(insets.get("right", 0.0)), 0.0),
	}
	fit_to_host()


func safe_insets() -> Dictionary:
	return _insets.duplicate()


## 纯换算：宿主矩形 + 设计坐标安全区 → {scale, position}。
## 设计内缩按「无安全区时的画布缩放」换算到宿主像素，再让 720×1560 画布等比缩进安全区并居中。
static func fit_in_safe(host: Vector2, insets: Dictionary) -> Dictionary:
	if host.x <= 0.0 or host.y <= 0.0:
		return {"scale": 1.0, "position": Vector2.ZERO}
	var base := minf(host.x / DESIGN_SIZE.x, host.y / DESIGN_SIZE.y)
	var l := maxf(float(insets.get("left", 0.0)), 0.0) * base
	var t := maxf(float(insets.get("top", 0.0)), 0.0) * base
	var r := maxf(float(insets.get("right", 0.0)), 0.0) * base
	var b := maxf(float(insets.get("bottom", 0.0)), 0.0) * base
	var safe := Rect2(l, t, host.x - l - r, host.y - t - b)
	if safe.size.x < host.x * MIN_SAFE_RATIO or safe.size.y < host.y * MIN_SAFE_RATIO:
		## 异常安全区（过大 / 非数值）：退回全屏，不把内容挤没
		safe = Rect2(Vector2.ZERO, host)
	var k := minf(safe.size.x / DESIGN_SIZE.x, safe.size.y / DESIGN_SIZE.y)
	if k <= 0.0:
		return {"scale": 1.0, "position": Vector2.ZERO}
	return {"scale": k, "position": safe.position + (safe.size - DESIGN_SIZE * k) * 0.5}


func fit_to_host() -> void:
	var host := host_size()
	var fit := fit_in_safe(host, _insets)
	var k := float(fit["scale"])
	if k <= 0.0:
		return
	scale = Vector2(k, k)
	size = DESIGN_SIZE
	position = fit["position"] as Vector2
	_refresh_host_bleeds()
