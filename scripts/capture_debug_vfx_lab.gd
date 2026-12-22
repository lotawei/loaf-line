extends SceneTree

## 技能特效调试页真渲染截图（不能 --headless，720×1560 1:1）：
##   lab_full.png        整页排版（暂停且清掉特效，便于检查 4×6 网格 / 文字 / 按钮）
##   lab_peak_all.png    24 只同时播到 180ms 峰值
##   lab_peak_water.png  家族筛选「水」5 只 180ms 峰值
##   lab_peak_fire.png   家族筛选「火」3 只 180ms 峰值
## 用法：godot --path . -s scripts/capture_debug_vfx_lab.gd -- [--out=DIR]
## 默认输出 /Users/work/loaf-line-artifacts/debug-vfx-page/。

const CaptureWindow := preload("res://scripts/capture_window.gd")
const DEBUG_LAB := preload("res://view/debug/debug_vfx_lab.tscn")
const OUT_DEFAULT := "/Users/work/loaf-line-artifacts/debug-vfx-page"
const PEAK_MS := 180.0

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
	## 抓帧等待期间特效不会偷偷往前走，按钮也保持「暂停」的默认字面。
	lab.set_process(false)
	## 1) 整页：清掉特效看排版 / 文案 / 按钮
	lab._drop_all_effects()
	await _shot("lab_full")
	## 2) 24 只同时峰值 + 两个家族筛选峰值
	await _shot_peak(lab, "all", "lab_peak_all")
	await _shot_peak(lab, "water", "lab_peak_water")
	await _shot_peak(lab, "fire", "lab_peak_fire")
	lab.free()
	await process_frame
	quit(0)


func _shot_peak(lab: Control, family: String, file_name: String) -> void:
	lab.set_family(family)
	lab.set_star(2)
	lab.replay_all()
	lab.step_ms(PEAK_MS)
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
