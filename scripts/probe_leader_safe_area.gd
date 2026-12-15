extends SceneTree

## 探针：带队人页在 1170×2532 + iOS 安全区（top 108.09 / bottom 62.29 设计像素）下，
## 每个标题 / 文本 / 按钮的 global rect 是否落在安全区内。
## 用法：godot --headless --path . -s scripts/probe_leader_safe_area.gd

const APP_SHELL := preload("res://view/app_shell.tscn")
const VIEWPORT := Vector2i(1170, 2532)
const IOS_WINDOW := Vector2i(1179, 2556)
const IOS_SAFE_AREA := Rect2i(0, 177, 1179, 2277)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var insets: Dictionary = DisplayLayout.safe_insets(IOS_WINDOW, IOS_SAFE_AREA)
	print("ios insets(top/bottom/left/right) = ", insets)
	var sv := SubViewport.new()
	sv.size = VIEWPORT
	sv.handle_input_locally = true
	root.add_child(sv)
	await process_frame
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(shell)
	await process_frame
	shell._show_leader()
	shell._leader_screen.apply_safe_insets(insets)
	for _i in 4:
		await process_frame
	var host := Vector2(VIEWPORT)
	var base := minf(host.x / LogicalCanvas.DESIGN_SIZE.x, host.y / LogicalCanvas.DESIGN_SIZE.y)
	var safe := Rect2(
		float(insets.get("left", 0.0)) * base,
		float(insets.get("top", 0.0)) * base,
		host.x - (float(insets.get("left", 0.0)) + float(insets.get("right", 0.0))) * base,
		host.y - (float(insets.get("top", 0.0)) + float(insets.get("bottom", 0.0))) * base
	)
	print(
		(
			"viewport=%s base=%.4f safe_px=%s shell_rect=%s"
			% [str(VIEWPORT), base, str(safe), str(shell.get_global_rect())]
		)
	)
	_report(shell, safe)
	quit(0)


func _report(shell: Control, safe: Rect2) -> void:
	print("-- leader labels / buttons --")
	var root := shell.get_node("LeaderScreen") as Control
	var bad := 0
	for node in _descendants(root):
		if not (node is Label or node is Button):
			continue
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var gr := c.get_global_rect()
		var inside := safe.grow(0.75).encloses(gr)
		if not inside:
			bad += 1
		var text := ""
		if c is Label:
			text = (c as Label).text
		elif c is Button:
			text = (c as Button).text
		print(
			(
				"  %-6s %-26s inside_safe=%-5s rect=%s text=%s"
				% [str(c.get_class()), str(c.name), str(inside), str(gr), text]
			)
		)
	print("-- containers --")
	for nm in [
		"LeaderScreen", "LeaderCardList", "LeaderTopSpacer", "LeaderBottomSpacer", "LeaderTitle"
	]:
		var c := root.find_child(nm, true, false) as Control
		if c != null:
			print("  %-20s rect=%s" % [nm, str(c.get_global_rect())])
	print("OUTSIDE_SAFE=%d" % bad)


func _descendants(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		out.append(child)
		out.append_array(_descendants(child))
	return out
