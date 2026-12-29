extends GutTest

## 首页「图鉴」数据卡读真实已收集数（队列 `home-codex-progress`）：
## 旧实现把 `codex_done` 写死成池子总数（新存档也显示 24 / 24），与图鉴页 Header「已收集 0」矛盾；
## 现：`codex_done` = `CodexCollection.collected_count(meta)`（`meta.seen_units` ∩ pool_24），
## `codex_total` = `CodexCollection.total()`。只读表现层 + 存档 meta，不改 sim 规则、不写存档。

const APP_SHELL := preload("res://view/app_shell.tscn")


func before_each() -> void:
	SaveStore.set_shared(MemorySaveStore.new())
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	GameRouter.scene_switch_enabled = false
	DailyChallenge.override_today("2026-12-29")


func after_each() -> void:
	I18n.reset()
	GameEvents.clear()
	GameRouter.reset_for_tests()
	DailyChallenge.override_today("")
	SaveStore.set_shared(MemorySaveStore.new())


func _settle_home_rollers(shell: Node) -> void:
	for label_name in ["HomeStatValue_codex", "HomeStatValue_wins", "HomeStatValue_deepest"]:
		var label := shell.find_child(label_name, true, false) as Label
		if label == null:
			continue
		var roller := label.find_child("ValueRoller", true, false) as HomeValueRoller
		if roller != null:
			roller.set_process(false)
			roller._process(1.0)


func _write_seen(ids: Array) -> void:
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["seen_units"] = ids
	save.save_meta(meta)


func _shell() -> Node:
	var shell: Node = APP_SHELL.instantiate()
	add_child_autofree(shell)
	await get_tree().process_frame
	_settle_home_rollers(shell)
	return shell


func test_home_data_codex_progress_defaults_to_zero_on_fresh_save() -> void:
	var shell := await _shell()
	var data: Dictionary = AppShellRunWiring.home_data(shell)
	var total := CodexCollection.total()
	assert_eq(total, 24, "图鉴池 24 只")
	assert_eq(int(data.get("codex_total", -1)), total, "分母是池子总数")
	assert_eq(int(data.get("codex_done", -1)), 0, "新存档已收集 0（不是写死的 24）")
	assert_eq(data, shell._home_data(), "壳层薄委托与 helper 同源")
	var label := shell.find_child("HomeStatValue_codex", true, false) as Label
	assert_eq(label.text, "0 / 24", "首页图鉴卡显示真实 0 / 24")


func test_home_data_counts_only_pool_units_once() -> void:
	var pool := CodexCollection.pool_ids()
	assert_gte(pool.size(), 4, "池子够取样")
	_write_seen([pool[0], pool[1], pool[2], pool[0], "not_a_unit", " " + pool[2] + " "])
	var shell := await _shell()
	var data: Dictionary = AppShellRunWiring.home_data(shell)
	assert_eq(int(data.get("codex_done", -1)), 3, "去重 + 只算 pool_24 内的 3 只")
	assert_eq(int(data.get("codex_total", -1)), pool.size())
	var label := shell.find_child("HomeStatValue_codex", true, false) as Label
	assert_eq(label.text, "3 / 24", "见到 3 只 → 3 / 24")


func test_home_codex_label_matches_codex_header_count() -> void:
	var pool := CodexCollection.pool_ids()
	var meta: Dictionary = GameSave.new().load_meta()
	meta["seen_units"] = [pool[0], pool[3], pool[5]]
	var save := GameSave.new()
	save.save_meta(meta)
	var shell := await _shell()
	var label := shell.find_child("HomeStatValue_codex", true, false) as Label
	var expected := I18n.t(
		"collection.subtitle", {"total": pool.size(), "collected": 3, "star3": 0}
	)
	var header := Control.new()
	header.size = Vector2(720, 1560)
	add_child_autofree(header)
	var screen := CollectionScreen.new()
	var root := screen.build(header, {"meta": meta, "on_back": func() -> void: pass})
	root.visible = true
	var subtitle := root.find_child("CollectionSubtitle", true, false) as Label
	assert_eq(subtitle.text, expected, "图鉴页 Header 也读同一份已收集数")
	var count := CodexCollection.collected_count(meta)
	assert_eq(label.text, "%d / %d" % [count, pool.size()], "首页数字与图鉴 Header 同源")
	assert_eq(label.text, "3 / 24")


func test_home_codex_label_full_collection() -> void:
	var pool := CodexCollection.pool_ids()
	var save := GameSave.new()
	var meta: Dictionary = save.load_meta()
	meta["seen_units"] = pool.duplicate()
	save.save_meta(meta)
	var shell := await _shell()
	var label := shell.find_child("HomeStatValue_codex", true, false) as Label
	assert_eq(label.text, "%d / %d" % [pool.size(), pool.size()], "全收集满格")


func test_home_codex_label_refreshes_after_new_seen_units() -> void:
	var pool := CodexCollection.pool_ids()
	var shell := await _shell()
	assert_eq((shell.find_child("HomeStatValue_codex", true, false) as Label).text, "0 / 24")
	_write_seen([pool[0], pool[1]])
	shell._refresh_continue_entries()
	_settle_home_rollers(shell)
	assert_eq(
		(shell.find_child("HomeStatValue_codex", true, false) as Label).text,
		"2 / 24",
		"回首页刷新后读最新 meta.seen_units"
	)
