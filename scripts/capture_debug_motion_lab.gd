extends SceneTree

## 分件动作调试页真渲染截图（不能 --headless，720×1560 1:1）：
##   full_idle.png    五态循环 idle 时刻（450ms）
##   full_attack.png  五态循环 idle→attack 中段（900+230ms）
##   full_skill.png   五态循环 idle→attack→skill 中段
##   full_hit.png     五态循环推进到 hit 中段
##   full_faint.png   五态循环进入 faint 末帧 hold
##   mode_attack.png  单态 attack 模式中段
##   mode_skill.png   单态 skill 模式中段
## 用法：godot --path . -s scripts/capture_debug_motion_lab.gd -- [--out=DIR]
## 默认输出 /Users/work/loaf-line-artifacts/debug-motion-page/。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const DEBUG_LAB := preload("res://view/debug/debug_motion_lab.tscn")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/debug-motion-page"
const UNIT_ID := "otter_towel"

var _out_dir := OUT_DEFAULT


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out_dir)
	CaptureWindow.configure(root, Vector2i(720, 1560))
	var lab: Control = DEBUG_LAB.instantiate()
	root.add_child(lab)
	await process_frame
	await process_frame
	## 关掉页面自己的 _process（不点暂停按钮）：时间轴完全由 step_ms 驱动，
	## 抓帧等待期间动作不会偷偷往前走，按钮也保持「暂停」的默认字面。
	lab.set_process(false)
	var attack_ms := _duration(lab, "attack")
	var skill_ms := _duration(lab, "skill")
	var hit_ms := _duration(lab, "hit")
	## 1) 五态循环不同时刻
	await _shot_cycle(lab, 450.0, "full_idle")
	await _shot_cycle(lab, 900.0 + attack_ms * 0.5, "full_attack")
	await _shot_cycle(lab, 900.0 + attack_ms + skill_ms * 0.45, "full_skill")
	await _shot_cycle(lab, 900.0 + attack_ms + skill_ms + hit_ms * 0.5, "full_hit")
	await _shot_cycle(
		lab, 900.0 + attack_ms + skill_ms + hit_ms + _duration(lab, "faint") - 40.0, "full_faint"
	)
	## 2) 单态模式
	lab.set_mode("attack")
	lab.step_ms(attack_ms * 0.5)
	await _shot("mode_attack")
	lab.set_mode("skill")
	lab.step_ms(skill_ms * 0.45)
	await _shot("mode_skill")
	lab.free()
	await process_frame
	quit(0)


func _duration(lab: Control, state: String) -> float:
	var info: Dictionary = lab.cell_info(UNIT_ID)
	var durations: Dictionary = info.get("durations", {})
	return float(durations.get(state, 1.0))


func _shot_cycle(lab: Control, ms: float, file_name: String) -> void:
	lab.set_mode("cycle")
	lab.step_ms(ms)
	await _shot(file_name)


func _shot(file_name: String) -> void:
	for _i in 4:
		await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		push_error("截图失败（需要真渲染，不能 --headless）")
		return
	var path := "%s/%s.png" % [_out_dir, file_name]
	var err := img.save_png(path)
	print("saved ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
