class_name LogicalCanvas
extends Control

## 固定逻辑画布（720×1560，与 DisplayLayout 设计分辨率同源）：
## 永远按逻辑像素排版，再对整个画布做一次等比缩放 scale = min(视口宽/720, 视口高/1560) 并居中。
## 屏幕尺寸/宽高比变化只改画布整体 transform，不改画布内部任何比例与相对位置。

const DESIGN_SIZE := Vector2(720.0, 1560.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	size = DESIGN_SIZE
	pivot_offset = Vector2.ZERO
	_bind_host()
	fit_to_host()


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


func fit_to_host() -> void:
	var host := host_size()
	var k := scale_for(host)
	if k <= 0.0:
		return
	scale = Vector2(k, k)
	size = DESIGN_SIZE
	position = (host - DESIGN_SIZE * k) * 0.5
