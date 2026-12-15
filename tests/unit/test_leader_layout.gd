extends GutTest

## 带队人页：三张卡在「标题与底部按钮之间」垂直居中，底部按钮固定贴底。

const APP_SHELL := preload("res://view/app_shell.tscn")


func _leader_layout() -> Dictionary:
	var shell: Control = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	shell._show_leader()
	for _i in 3:
		await get_tree().process_frame
	var list := shell.find_child("LeaderCardList", true, false) as Control
	var bottom := shell.find_child("BtnLeaderBack", true, false) as Control
	var top_spacer := shell.find_child("LeaderTopSpacer", true, false) as Control
	var bottom_spacer := shell.find_child("LeaderBottomSpacer", true, false) as Control
	assert_not_null(list)
	assert_not_null(bottom)
	assert_not_null(top_spacer)
	assert_not_null(bottom_spacer)
	return {
		"shell": shell,
		"list": list,
		"bottom": bottom,
		"top_spacer": top_spacer,
		"bottom_spacer": bottom_spacer,
	}


func test_leader_cards_are_vertically_centered() -> void:
	var lay: Dictionary = await _leader_layout()
	if not lay.has("list"):
		return
	var list_rect: Rect2 = (lay["list"] as Control).get_global_rect()
	var top_spacer: Control = lay["top_spacer"]
	var bottom_spacer: Control = lay["bottom_spacer"]
	assert_gt(list_rect.size.y, 0.0, "三张卡都应在列表里")
	assert_almost_eq(top_spacer.size.y, bottom_spacer.size.y, 1.0, "卡片块上下弹性留白应等权（垂直居中）")
	assert_almost_eq(
		list_rect.position.y - top_spacer.get_global_rect().end.y,
		bottom_spacer.get_global_rect().position.y - list_rect.end.y,
		1.0,
		"卡片块与标题/底栏的留白一致"
	)


func test_leader_bottom_buttons_stay_at_bottom() -> void:
	var lay: Dictionary = await _leader_layout()
	if not lay.has("bottom"):
		return
	var shell: Control = lay["shell"]
	var bottom_rect: Rect2 = (lay["bottom"] as Control).get_global_rect()
	var shell_rect := shell.get_global_rect()
	assert_almost_eq(shell_rect.end.y - bottom_rect.end.y, 28.0, 8.0, "底部按钮固定在页面底部留白处")
	assert_gt(
		bottom_rect.position.y,
		(lay["list"] as Control).get_global_rect().end.y,
		"底部按钮在卡片块下方而不是跟着卡片上移"
	)
