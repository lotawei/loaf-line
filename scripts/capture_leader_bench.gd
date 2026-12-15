extends SceneTree

## 交付截图：1170×2532 + iOS 安全区（刘海 / 底部横条）
## 1) 带队人屏（标题/三张卡文本/返回/出发全在安全区内）；
## 2) 备战席局部（有棋子 / 空窝）：上阵屏与商店屏。
## 用法：godot --path . -s scripts/capture_leader_bench.gd -- --out=DIR

const APP_SHELL := preload("res://view/app_shell.tscn")
const RUN_DEMO := preload("res://view/run_demo.tscn")
const VIEWPORT := Vector2i(1170, 2532)
const IOS_WINDOW := Vector2i(1179, 2556)
const IOS_SAFE_AREA := Rect2i(0, 177, 1179, 2277)
const FIELD_UNITS := [
	"otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"
]
const BENCH_UNITS := ["hamster_cheek", "otter_towel"]

var _out := "/Users/work/loaf-line-artifacts/leader-bench"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
	DirAccess.make_dir_recursive_absolute(_out)
	var insets: Dictionary = DisplayLayout.safe_insets(IOS_WINDOW, IOS_SAFE_AREA)
	print("ios insets = ", insets)
	var sv := SubViewport.new()
	sv.size = VIEWPORT
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.handle_input_locally = true
	root.add_child(sv)
	await process_frame

	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(shell)
	await process_frame
	shell._show_leader()
	shell._leader_screen.apply_safe_insets(insets)
	await _settle()
	await _save(sv, "leader_safe_1170x2532.png")
	shell.queue_free()
	await process_frame

	var demo: Control = RUN_DEMO.instantiate()
	demo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sv.add_child(demo)
	await process_frame
	var run: RunLoop = demo._run
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	for i in FIELD_UNITS.size():
		run.debug("add_bench", {"unit_id": FIELD_UNITS[i], "star": 1 + (i % 2)})
	run.auto_place_best()
	for i in BENCH_UNITS.size():
		run.debug("add_bench", {"unit_id": BENCH_UNITS[i], "star": 2 + (i % 2)})
	demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _settle()
	await _crop_bench(sv, demo._shop_sheet.bench_row, "bench_shop_crop.png")
	run.go_to_lineup()
	demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _settle()
	await _save(sv, "lineup_safe_1170x2532.png")
	await _crop_bench(sv, demo._bench_block, "bench_lineup_crop.png")
	quit(0)


func _settle() -> void:
	for _i in 10:
		await process_frame


func _save(sv: SubViewport, name: String) -> void:
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s" % [_out, name]
	img.save_png(path)
	print("saved ", path, " size=", img.get_width(), "x", img.get_height())


func _crop_bench(sv: SubViewport, bench_block: Control, name: String) -> void:
	var img: Image = sv.get_texture().get_image()
	var r := bench_block.get_global_rect().grow(26.0)
	var x0 := clampi(int(floor(r.position.x)), 0, VIEWPORT.x - 1)
	var y0 := clampi(int(floor(r.position.y)), 0, VIEWPORT.y - 1)
	var x1 := clampi(int(ceil(r.end.x)), x0 + 1, VIEWPORT.x)
	var y1 := clampi(int(ceil(r.end.y)), y0 + 1, VIEWPORT.y)
	var crop := img.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
	var path := "%s/%s" % [_out, name]
	crop.save_png(path)
	print("saved ", path, " size=", crop.get_width(), "x", crop.get_height())
