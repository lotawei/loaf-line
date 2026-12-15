extends SceneTree

## 真机 iOS 安全区截图：1170×2532 视口 + 刘海/横条安全区（top 108.1 / bottom 62.3 设计像素），
## 拍 SHOP / LINEUP / BATTLE 三屏到 /Users/work/loaf-line-artifacts/ios-insets/。
## 用法：godot --path . -s scripts/capture_ios_insets.gd -- --out=DIR

const RUN_DEMO := preload("res://view/run_demo.tscn")
const VIEWPORT := Vector2i(1170, 2532)
const IOS_WINDOW := Vector2i(1179, 2556)
const IOS_SAFE_AREA := Rect2i(0, 177, 1179, 2277)
const FIELD_UNITS := ["otter_towel", "corgi_wiggle", "hamster_cheek", "snore_cotton", "sparrow_chorus"]
const BENCH_UNITS := ["hamster_cheek", "otter_towel"]

var _out := "/Users/work/loaf-line-artifacts/ios-insets"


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
	await _shot(sv, "shop")
	run.go_to_lineup()
	demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _shot(sv, "lineup")
	demo._on_fight()
	demo._playing = false
	demo._apply_safe_insets(insets)
	demo._refresh_phase()
	await _shot(sv, "battle")
	quit(0)


func _shot(sv: SubViewport, tag: String) -> void:
	for _i in 10:
		await process_frame
	var img: Image = sv.get_texture().get_image()
	var path := "%s/%s.png" % [_out, tag]
	img.save_png(path)
	print("saved ", path, " size=", img.get_width(), "x", img.get_height())
