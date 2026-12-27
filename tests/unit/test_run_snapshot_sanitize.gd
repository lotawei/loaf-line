extends GutTest

## run-snapshot-sanitize-extract：RunSnapshot 的 11 个 _sanitize_*/_safe_* 纯函数块拆到
## RunSnapshotSanitize 后的契约：薄委托与源码/行数锁、清洗边界样本 sha256 基线、幂等、
## capture→restore 往返一致、脏快照回落、can_resume/resume_phase 基线。

const HOST_SRC := "res://sim/run_snapshot.gd"
const HELPER_SRC := "res://sim/run_snapshot_sanitize.gd"
const HOST_MAX_LINES := 200
const HELPER_MAX_LINES := 190


func _sha(tag: String, data: Variant) -> String:
	var txt := JSON.stringify(data, "", true)
	return "%s %s" % [tag, txt.sha256_text()]


func _catalog() -> UnitCatalog:
	var catalog := UnitCatalog.new()
	catalog.load_all()
	return catalog


func _raw_pieces() -> Array:
	return [
		null,
		123,
		{},
		{"unit_id": "otter_towel", "star": 9, "uid": "12", "bandage": 1, "mood_fed": true},
		{"unit_id": "", "item_id": "park_bench", "star": 3, "uid": 4.9},
		{"unit_id": "corgi_wiggle", "item_id": "old_box", "star": -2, "uid": "x"},
		{"unit_id": "snore_cotton", "star": 2, "uid": 7, "mood_yawned": "yes"},
	]


func _raw_offers() -> Array:
	return [
		null,
		{
			"unit_id": "otter_towel",
			"item_id": "",
			"name": "水獭",
			"star": 5,
			"price": 0,
			"sold": false,
			"frozen": true
		},
		{"unit_id": "", "item_id": "park_bench", "name": "", "star": 2, "price": -3},
		{"unit_id": "", "item_id": "", "price": "x", "sold": false},
		{"unit_id": "corgi_wiggle", "price": "4", "sold": "no"},
	]


func _dirty_snapshot() -> Dictionary:
	return {
		"phase": "2",
		"gold": "12",
		"hearts": -3,
		"wins": "4",
		"round_index": "3",
		"shop": _raw_offers(),
		"bench": _raw_pieces(),
		"field": [{"unit_id": "otter_towel", "star": 9, "uid": "9"}, "bad"],
		"last_battle_won": "true",
		"had_fainted_allies": true,
		"settle_note": 99,
		"shop_event": {"id": "x", "accept_cost": "oops", "nested": {"k": 1}},
		"accepted_effect": 5,
		"battle_event_notice": null,
		"bandage_rules_applied": 1,
		"mood_notes": [1, "a", null],
		"fluff_note": false,
		"prev_adjacent_pairs": [{"a": "1", "b": "2"}, 4],
		"shop_frozen": [true, 1, "x"],
		"carried_frozen_offers": _raw_offers(),
		"shop_item_offers_forced": ["park_bench", 3],
		"pending_battle_flags": {"a": true, "b": 1},
		"glutton_shop_discount": "2",
		"playdead_shop_discount": 1.9,
		"force_snack_next_shop": 1,
		"snack_price_bonus": "x",
		"event_resolved_this_visit": true,
		"leader_id": "warm_pad_keeper",
		"leader_stage_index": 9,
		"rng_seed": "12345",
		"rng_state": "67890",
		"next_piece_uid": "3",
		"stage_id": "nonexistent_stage",
	}


func test_source_contract_and_line_locks() -> void:
	var host_src := FileAccess.get_file_as_string(HOST_SRC)
	var helper_src := FileAccess.get_file_as_string(HELPER_SRC)
	assert_true(helper_src.contains("class_name RunSnapshotSanitize"))
	assert_lte(host_src.split("\n").size(), HOST_MAX_LINES, "sim/run_snapshot.gd 行数 ≤200")
	assert_lte(
		helper_src.split("\n").size(), HELPER_MAX_LINES, "sim/run_snapshot_sanitize.gd 行数 ≤190"
	)
	for fn in [
		"static func _sanitize_piece(",
		"static func _sanitize_pieces(",
		"static func _sanitize_field(",
		"static func _sanitize_offers(",
		"static func _sanitize_pairs(",
		"static func _sanitize_string_array(",
		"static func _sanitize_bool_array(",
		"static func _sanitize_dict(",
		"static func _sanitize_bool_dict(",
		"static func _safe_bool(",
		"static func _safe_int(",
	]:
		assert_true(helper_src.contains(fn), "helper 缺少 %s" % fn)
		assert_true(host_src.contains(fn), "host 应保留同名薄委托 %s" % fn)
	for kept in [
		"static func capture(",
		"static func can_resume(",
		"static func resume_phase(",
		"static func restore(",
		"static func _restore_stage(",
		"static func _max_piece_uid(",
	]:
		assert_true(host_src.contains(kept), "host 应保留 %s" % kept)
	for delegate in [
		"return San._sanitize_piece(p)",
		"return San._sanitize_pieces(raw)",
		"return San._sanitize_field(raw)",
		"return San._sanitize_offers(raw)",
		"return San._sanitize_pairs(raw)",
		"return San._sanitize_string_array(raw)",
		"return San._sanitize_bool_array(raw)",
		"return San._sanitize_dict(raw)",
		"return San._sanitize_bool_dict(raw)",
		"return San._safe_bool(value)",
		"return San._safe_int(value, fallback)",
	]:
		assert_true(host_src.contains(delegate), "host 薄委托应转调 helper：%s" % delegate)
	for raw in helper_src.split("\n"):
		var code := str(raw).strip_edges()
		if code.begins_with("#") or code.begins_with("static func") or code.begins_with("const "):
			continue
		assert_false(code.begins_with("func "), "helper 函数必须全 static：%s" % code)
		assert_false(code.contains("RunSnapshot."), "helper 代码不反向引用 RunSnapshot：%s" % code)
		assert_false(code.contains(": RunSnapshot"), "helper 参数/返回不写 RunSnapshot 类型：%s" % code)
	for raw2 in host_src.split("\n"):
		var code2 := str(raw2).strip_edges()
		if code2.begins_with("#"):
			continue
		assert_false(
			code2.contains("static func _sanitize_piece(") and code2.contains("{"),
			"host 不应再保留 _sanitize_piece 实现体"
		)


func test_thin_delegates_match_helper() -> void:
	assert_eq(RunSnapshot._sanitize_piece({}), RunSnapshotSanitize._sanitize_piece({}))
	assert_eq(
		RunSnapshot._sanitize_piece({"unit_id": "a", "star": "3", "uid": 5, "item_id": "i"}),
		RunSnapshotSanitize._sanitize_piece({"unit_id": "a", "star": "3", "uid": 5, "item_id": "i"})
	)
	assert_eq(
		RunSnapshot._sanitize_pieces(_raw_pieces()),
		RunSnapshotSanitize._sanitize_pieces(_raw_pieces())
	)
	assert_eq(
		RunSnapshot._sanitize_field([{"unit_id": "otter_towel", "star": 9}]),
		RunSnapshotSanitize._sanitize_field([{"unit_id": "otter_towel", "star": 9}])
	)
	assert_eq(
		RunSnapshot._sanitize_offers(_raw_offers()),
		RunSnapshotSanitize._sanitize_offers(_raw_offers())
	)
	assert_eq(
		RunSnapshot._sanitize_pairs([{"a": "1", "b": 2}]),
		RunSnapshotSanitize._sanitize_pairs([{"a": "1", "b": 2}])
	)
	assert_eq(
		RunSnapshot._sanitize_string_array([1, "a"]),
		RunSnapshotSanitize._sanitize_string_array([1, "a"])
	)
	assert_eq(
		RunSnapshot._sanitize_bool_array([true, 1]),
		RunSnapshotSanitize._sanitize_bool_array([true, 1])
	)
	assert_eq(RunSnapshot._sanitize_dict({"a": 1}), RunSnapshotSanitize._sanitize_dict({"a": 1}))
	assert_eq(
		RunSnapshot._sanitize_bool_dict({"a": true, "b": 1}),
		RunSnapshotSanitize._sanitize_bool_dict({"a": true, "b": 1})
	)
	assert_eq(RunSnapshot._safe_bool(1), RunSnapshotSanitize._safe_bool(1))
	assert_eq(RunSnapshot._safe_int("42", -1), RunSnapshotSanitize._safe_int("42", -1))


func test_sanitize_baselines() -> void:
	assert_eq(str(RunSnapshotSanitize.MAX_STAR), str(RunLoop.MAX_STAR), "MAX_STAR 与 RunLoop 对齐")
	assert_eq(
		_sha("sanitize_piece", RunSnapshotSanitize._sanitize_piece({})),
		"sanitize_piece 166bdc8dd16cabad3dca76f5e2940c01b305387fc4226e71f2de2e7b5fc3d354"
	)
	assert_eq(
		_sha(
			"sanitize_piece_full",
			RunSnapshotSanitize._sanitize_piece(
				{
					"unit_id": "a",
					"star": "3",
					"uid": 5,
					"item_id": "i",
					"bandage": true,
					"mood_fed": 1,
					"mood_yawned": true
				}
			)
		),
		"sanitize_piece_full 260eb04ceb62ed8f4570d818ed2938460525fa6f03559dc854f110b0f3dc2690"
	)
	assert_eq(
		_sha("sanitize_pieces", RunSnapshotSanitize._sanitize_pieces(_raw_pieces())),
		"sanitize_pieces 6f7a8027af4642cbee09d9e6165e0b5fdb738590d5583c68235fb41e32e28f91"
	)
	assert_eq(
		_sha("sanitize_offers", RunSnapshotSanitize._sanitize_offers(_raw_offers())),
		"sanitize_offers 8479bc34ba5a0cfbd46456c1474b58cf0fb8b34e5851b94df0decc992d99d111"
	)
	assert_eq(
		_sha(
			"sanitize_field",
			RunSnapshotSanitize._sanitize_field(
				[
					null,
					{"unit_id": ""},
					{"unit_id": "otter_towel", "star": "3", "uid": 1},
					7,
					{"unit_id": "corgi_wiggle", "uid": 2}
				]
			)
		),
		"sanitize_field a8ba7fb49251176570712330b289c33f4a9040c008aaa08c4a4e0cc820174302"
	)
	assert_eq(
		_sha(
			"sanitize_pairs",
			RunSnapshotSanitize._sanitize_pairs(
				[null, {"a": "1", "b": 2.9}, {}, {"a": true, "b": "x"}]
			)
		),
		"sanitize_pairs b1f50c868d29413fbf5504b1fa16a1d84edf6cf6663e09e3b22f7afdbe66de61"
	)
	var safe_bool_cases: Array = []
	for v in [true, false, 1, 0, "true", "", null, []]:
		safe_bool_cases.append(RunSnapshotSanitize._safe_bool(v))
	assert_eq(
		_sha("safe_bool", safe_bool_cases),
		"safe_bool 5da7b8f20fd087702b1992f554b70263d83e953180dad6a004339bd067d2f099"
	)
	var safe_int_cases: Array = []
	for pair in [
		[3, -1],
		[2.9, -1],
		["42", -1],
		[" 42", -1],
		["abc", -7],
		[true, -1],
		[null, -1],
		[[], -1],
		["-5", 0]
	]:
		safe_int_cases.append(RunSnapshotSanitize._safe_int(pair[0], pair[1]))
	assert_eq(
		_sha("safe_int", safe_int_cases),
		"safe_int b3d426f9883d4ee4468fcbc994d4fe2a69c29b4aed9549d38fbe785777263f21"
	)
	assert_eq(
		_sha(
			"sanitize_bool_dict",
			RunSnapshotSanitize._sanitize_bool_dict({"a": true, 1: 1, "b": "yes", "c": false})
		),
		"sanitize_bool_dict 455691dee7bcca9095b4b30bf40b9c2a6e4162f174f5a46ad30ccb8df8436c76"
	)


func test_sanitize_idempotent() -> void:
	var pieces := RunSnapshotSanitize._sanitize_pieces(_raw_pieces())
	assert_eq(RunSnapshotSanitize._sanitize_pieces(pieces), pieces, "pieces 清洗幂等")
	var offers := RunSnapshotSanitize._sanitize_offers(_raw_offers())
	assert_eq(RunSnapshotSanitize._sanitize_offers(offers), offers, "offers 清洗幂等")
	var field := RunSnapshotSanitize._sanitize_field(
		[{"unit_id": "otter_towel", "star": 9, "uid": "9"}, null]
	)
	assert_eq(RunSnapshotSanitize._sanitize_field(field), field, "field 清洗幂等且保留 5 格")
	assert_eq(field.size(), Board.SLOT_COUNT)
	var flags := RunSnapshotSanitize._sanitize_bool_dict({"a": true, "b": 1})
	assert_eq(RunSnapshotSanitize._sanitize_bool_dict(flags), flags, "bool_dict 清洗幂等")
	assert_eq(RunSnapshotSanitize._sanitize_offers("bad"), [], "非数组回落空")
	assert_eq(RunSnapshotSanitize._sanitize_pairs(5), [], "非数组回落空")
	assert_eq(
		RunSnapshotSanitize._sanitize_field({}), [null, null, null, null, null], "非数组 field 满 5 空位"
	)


func test_capture_restore_roundtrip_baseline() -> void:
	var catalog := _catalog()
	var run := RunLoop.new(catalog)
	run.start_run(7)
	run.apply_leader("warm_pad_keeper")
	if str(run.shop_event().get("state", "")) == "pending":
		run.skip_shop_event()
	run.debug("add_bench", {"unit_id": "otter_towel", "star": 2})
	run.debug("add_bench", {"unit_id": "", "item_id": "park_bench"})
	var bench_n := run.bench_count()
	for i in bench_n:
		run.place_from_bench(run.bench_count() - 1, Board.Slot.FRONT_LEFT + i)
	run.go_to_lineup()
	run.begin_battle()
	for _i in 2:
		run.step_battle()
	var snap: Dictionary = RunSnapshot.capture(run)
	assert_eq(
		_sha("capture", snap),
		"capture ab50bbb50ec82fc9de935ecaee9f0a4029eeec603062403eb8bd941f95a58c15"
	)
	var restored := RunLoop.new(catalog)
	assert_true(RunSnapshot.restore(restored, snap))
	assert_eq(
		_sha("restored_capture", RunSnapshot.capture(restored)),
		"restored_capture 479e8cdc1fe8178d5a55cd3e5853ca92b88b7972ab2088f5f1324f0e89a491b2"
	)
	var again: Dictionary = RunSnapshot.capture(restored)
	assert_eq(
		_sha("capture", RunSnapshot.capture(run)), _sha("capture", snap), "原局 capture 不受 restore 影响"
	)
	assert_eq(int(again.get("phase", -1)), 1)
	assert_eq(int(again.get("gold", -1)), 10)
	assert_eq(int(again.get("next_piece_uid", -1)), 5)


func test_restore_dirty_and_bad_snapshots() -> void:
	var cr: Array = []
	for v in [
		null,
		1,
		{},
		{
			"phase": 0,
			"gold": 1,
			"hearts": 1,
			"wins": 0,
			"round_index": 1,
			"shop": [],
			"bench": [],
			"field": [],
			"leader_id": "warm_pad_keeper"
		},
		{
			"phase": 2,
			"gold": 1,
			"hearts": 1,
			"wins": 0,
			"round_index": 1,
			"shop": [],
			"bench": [],
			"field": [],
			"leader_id": "x"
		},
		{
			"phase": 4,
			"gold": 1,
			"hearts": 1,
			"wins": 0,
			"round_index": 1,
			"shop": [],
			"bench": [],
			"field": [],
			"leader_id": "x"
		},
		{
			"phase": 2,
			"gold": 1,
			"hearts": 1,
			"wins": 0,
			"round_index": 1,
			"shop": {},
			"bench": [],
			"field": [],
			"leader_id": "x"
		},
		{
			"phase": 1,
			"gold": 1,
			"hearts": 1,
			"wins": 0,
			"round_index": 1,
			"shop": [],
			"bench": [],
			"field": [],
			"leader_id": ""
		},
	]:
		cr.append(RunSnapshot.can_resume(v))
	assert_eq(
		_sha("can_resume", cr),
		"can_resume bbb7e8ab7199c647862f309e61e628cfdb61b446796d615989af59e3eb27837d"
	)
	var rp: Array = []
	for p in [0, 1, 2, 3, 4, 5, -1]:
		rp.append(RunSnapshot.resume_phase(p))
	assert_eq(
		_sha("resume_phase", rp),
		"resume_phase 9fe9d77d039297755ae591d17c3eb965b4358bdc5538763e2816ef33cc027e1b"
	)
	var dirty_run := RunLoop.new(_catalog())
	assert_true(RunSnapshot.restore(dirty_run, _dirty_snapshot()), "脏快照可恢复（字段回落默认）")
	var dc: Dictionary = RunSnapshot.capture(dirty_run)
	assert_eq(
		_sha("dirty_capture", dc),
		"dirty_capture bc264b81cafb4f4128b4f31118252164c665df50ad708aa2779f2a1c8743281d"
	)
	assert_eq(int(dc.get("phase", -1)), 1, "战斗相位回落 LINEUP")
	assert_eq(int(dc.get("gold", -1)), 12)
	assert_eq(int(dc.get("hearts", -1)), 0, "负心数夹到 0")
	assert_eq(int(dc.get("wins", -1)), 4)
	assert_eq(int(dc.get("round_index", -1)), 3)
	assert_eq(str(dc.get("stage_id", "")), "stage_1", "非法 stage_id 留默认关")
	assert_eq(int(dc.get("next_piece_uid", -1)), 13)
	assert_false(RunSnapshot.restore(RunLoop.new(_catalog()), {"phase": 0}), "缺关键字段拒绝恢复")
