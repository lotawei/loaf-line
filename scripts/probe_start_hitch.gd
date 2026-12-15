extends SceneTree

## 探针：首次从带队人屏点「出发」→ run_demo 首屏可见的分阶段耗时（真实渲染，windowed 运行）。
## 用法：godot --path . -s scripts/probe_start_hitch.gd [-- --out=DIR]
## 流程按真实用户走：标题页停留 ~1.5s（外壳空闲预热在这里跑完）→ 开始冒险 → 选带队人 → 点「出发」。
## 输出：sync（点按→同步跑完：预建好时只补带队人 + 重画相位，否则实例化 + _ready + 首次相位）、
## 之后每帧墙钟（frame 0 = 新场景第一帧渲染，含草墩/草窝光栅化与首次绘制）。
## 带 --out=DIR 会存首帧/稳定/上阵截图；截图走 get_image() 全窗回读，会让下一帧多 ~0.4s（探针自身开销），
## 量耗时不要带 --out；--lineup=1 另量「去上阵」这一下；--fast=1 不等预热（最坏情况：刚启动就点出发）。

const APP_SHELL := preload("res://view/app_shell.tscn")

var _out := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr("--out=".length())
	root.size = Vector2i(720, 1560)
	var shell: Control = APP_SHELL.instantiate()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shell)
	await process_frame
	# 标题页停留：外壳在这段时间分帧预热（草墩 / 草窝 / 图标 / 立绘 / PCM），等它跑完再走
	# （真实用户从启动到选完带队人点「出发」也要这么久）。--fast=1 时不等，量「手速最快」的最坏情况。
	var fast := OS.get_cmdline_user_args().has("--fast=1")
	var max_title_frame := 0.0
	var last := Time.get_ticks_usec()
	for _i in 400:
		await process_frame
		var now := Time.get_ticks_usec()
		max_title_frame = maxf(max_title_frame, float(now - last) / 1000.0)
		last = now
		var done: Variant = shell.get("prewarm_done")
		if done == null or bool(done) or (fast and _i >= 2):
			break
	shell._show_leader()
	for _i in 20:
		await process_frame
	var ls: LeaderScreen = shell._leader_screen
	ls._select("warm_pad_keeper")
	await process_frame
	print("PROBE title-idle max frame = %.1f ms" % max_title_frame)
	var prepared: bool = shell._run_demo != null and is_instance_valid(shell._run_demo)
	var t0 := Time.get_ticks_usec()
	ls._on_go()
	var t1 := Time.get_ticks_usec()
	print(
		(
			"PROBE sync(click->_ready+refresh) = %.1f ms (prebuilt=%s)"
			% [(t1 - t0) / 1000.0, str(prepared)]
		)
	)
	last = t1
	for i in 14:
		await process_frame
		var now := Time.get_ticks_usec()
		print(
			(
				"PROBE frame %2d: +%.1f ms (since click %.1f ms)"
				% [i, (now - last) / 1000.0, (now - t0) / 1000.0]
			)
		)
		last = now
		if i == 0 and _out != "":
			DirAccess.make_dir_recursive_absolute(_out)
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.save_png("%s/first_frame.png" % _out)
	var demo: Node = shell._run_demo
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
		await RenderingServer.frame_post_draw
		var img2 := root.get_texture().get_image()
		img2.save_png("%s/settled.png" % _out)
	if OS.get_cmdline_user_args().has("--lineup=1"):
		## 商店 → 上阵：标准舞台 10 张草墩在这一下切换（预热里也含），量化「去上阵」这一下。
		if str(demo._run.shop_event().get("state", "")) == "pending":
			demo._run.skip_shop_event()
		demo._refresh_phase()
		await process_frame
		await process_frame
		var tl0 := Time.get_ticks_usec()
		demo._on_go_lineup()
		var tl1 := Time.get_ticks_usec()
		print("PROBE lineup sync = %.1f ms" % ((tl1 - tl0) / 1000.0))
		var tl_last := tl1
		for i in 8:
			await process_frame
			var now := Time.get_ticks_usec()
			print("PROBE lineup frame %d: +%.1f ms" % [i, (now - tl_last) / 1000.0])
			tl_last = now
			if i == 0 and _out != "":
				await RenderingServer.frame_post_draw
				var img3 := root.get_texture().get_image()
				img3.save_png("%s/lineup.png" % _out)
	var snap: Dictionary = demo._run.snapshot()
	print(
		(
			"PROBE state leader=%s bench=%d phase=%d shop_offers=%d"
			% [
				str(snap.get("leader_id", "")),
				demo._run.bench_count(),
				int(snap["phase"]),
				demo._run.shop_offers().size(),
			]
		)
	)
	quit(0)
