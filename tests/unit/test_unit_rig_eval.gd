extends GutTest

## view/unit_rig_eval.gd（UnitRigEval：从 view/unit_rig_anim.gd 拆出的关键帧求值纯函数块）直测 +
## UnitRigAnim 同名薄委托 / 常量别名契约。24 只 × 5 态 × 8 时刻 evaluate 基线锁定求值数学不变。
## 基线 = tests/fixtures/unit_rig_eval_baseline.json：结构串 sha256 精确比 + 浮点个数/和/平方和容差比（跨平台 ULP 差不断言）。

const EVAL_SCRIPT := preload("res://view/unit_rig_eval.gd")
const ANIM_PATH := "res://view/unit_rig_anim.gd"
const EVAL_PATH := "res://view/unit_rig_eval.gd"
const STATES := ["idle", "attack", "skill", "hit", "faint"]
const TIMES := [0.0, 60.0, 120.0, 200.0, 340.0, 500.0, 800.0, 1200.0]
const BASELINE_PATH := "res://tests/fixtures/unit_rig_eval_baseline.json"
const MOVED := [
	"ease_value",
	"time_in_state",
	"eval_compiled",
	"is_rest_local",
	"resolve_part",
	"local_xform",
	"sample_track",
	"eval_float",
	"eval_vec2",
]


func _script_method_names(script: Script) -> Array:
	var names: Array = []
	for m in script.get_script_method_list():
		names.append(str(m.get("name", "")))
	return names


func _eval_floats(v: Variant, acc: Array) -> void:
	match typeof(v):
		TYPE_DICTIONARY:
			for k in (v as Dictionary).keys():
				_eval_floats((v as Dictionary)[k], acc)
		TYPE_ARRAY:
			for item in v as Array:
				_eval_floats(item, acc)
		TYPE_FLOAT:
			acc.append(float(v))
		TYPE_VECTOR2:
			acc.append((v as Vector2).x)
			acc.append((v as Vector2).y)
		TYPE_TRANSFORM2D:
			var tt: Transform2D = v
			acc.append(tt.x.x)
			acc.append(tt.x.y)
			acc.append(tt.y.x)
			acc.append(tt.y.y)
			acc.append(tt.origin.x)
			acc.append(tt.origin.y)


func _eval_struct(v: Variant) -> String:
	var out := ""
	match typeof(v):
		TYPE_DICTIONARY:
			var keys: Array = (v as Dictionary).keys()
			keys.sort()
			out = "{"
			for k in keys:
				out += "%s=%s," % [str(k), _eval_struct((v as Dictionary)[k])]
			out += "}"
		TYPE_ARRAY:
			out = "["
			for item in v as Array:
				out += _eval_struct(item) + ","
			out += "]"
		TYPE_BOOL:
			out = "true" if bool(v) else "false"
		TYPE_FLOAT, TYPE_VECTOR2, TYPE_TRANSFORM2D:
			out = "#"
		_:
			out = str(v)
	return out


## 24×5×8 求值基线：结构/整数/字符串精确比对（结构串 sha256），浮点用容差（个数 / 和 / 平方和）。
## 不再对浮点文本取 sha：Linux CI 与 macOS 的 ULP 差会让 216 万字符的串偶发差 1 个字符。
func test_evaluate_sha256_baseline_24x5x8() -> void:
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASELINE_PATH))
	assert_eq(typeof(base), TYPE_DICTIONARY, "基线 JSON 可解析")
	var recs: Dictionary = base.get("records", {})
	assert_eq(recs.size(), 24 * 5 * 8, "基线 960 条")
	var units: Array = GameAssets.json("res://data/roster/pool_24.json").get("units", [])
	assert_eq(units.size(), 24, "24 只池全员")
	var struct_lines: Array = []
	var evaluated := 0
	for uid in units:
		for st in STATES:
			for t in TIMES:
				var d := UnitRigAnim.evaluate(str(uid), st, t)
				assert_false(d.is_empty(), "%s/%s@%d 有输出" % [str(uid), st, int(t)])
				var key := "%s/%s@%d" % [str(uid), st, int(t)]
				var exp: Array = recs.get(key, [])
				assert_eq(exp.size(), 3, "%s 基线记录存在" % key)
				var fl: Array = []
				_eval_floats(d, fl)
				var s := 0.0
				var ss := 0.0
				for x in fl:
					s += float(x)
					ss += float(x) * float(x)
				assert_eq(fl.size(), int(exp[0]), "%s 浮点个数" % key)
				var exp_s := float(exp[1])
				var exp_ss := float(exp[2])
				assert_almost_eq(s, exp_s, maxf(0.001, absf(exp_s) * 0.00001), "%s 浮点和" % key)
				assert_almost_eq(ss, exp_ss, maxf(0.01, absf(exp_ss) * 0.00001), "%s 浮点平方和" % key)
				struct_lines.append(key + ":" + _eval_struct(d))
				evaluated += 1
	assert_eq(evaluated, 24 * 5 * 8, "24×5×8 次求值")
	assert_eq(
		"\n".join(struct_lines).sha256_text(),
		str(base.get("struct_sha", "")),
		"evaluate 结构串 sha256 与基线逐字节一致"
	)


func test_moved_delegates_forward_and_are_single_source() -> void:
	var anim_text := FileAccess.get_file_as_string(ANIM_PATH)
	var eval_text := FileAccess.get_file_as_string(EVAL_PATH)
	var anim_names := _script_method_names(UnitRigAnim)
	var eval_names := _script_method_names(EVAL_SCRIPT)
	for name in MOVED:
		assert_true(anim_names.has(str(name)), "UnitRigAnim.%s 薄委托仍在" % name)
		assert_true(eval_names.has(str(name)), "UnitRigEval.%s 为迁出实现" % name)
		assert_true(eval_text.find("static func %s(" % name) >= 0, "helper 实现 %s" % name)
		assert_true(
			anim_text.find("return UnitRigEval.%s(" % name) >= 0, "UnitRigAnim.%s 转调 helper" % name
		)
	# 行为同源抽样
	assert_eq(
		UnitRigAnim.eval_float([[0.0, 2.0, "linear"], [100.0, 4.0, "linear"]], 25.0, 0.0),
		UnitRigEval.eval_float([[0.0, 2.0, "linear"], [100.0, 4.0, "linear"]], 25.0, 0.0),
		"eval_float 委托同源"
	)
	var st := {"loop": true, "duration": 400.0}
	assert_eq(
		UnitRigAnim.time_in_state(st, 550.0), UnitRigEval.time_in_state(st, 550.0), "time_in_state"
	)
	var loc := {
		"rot": 0.0, "dx": 0.0, "dy": 0.0, "scale": Vector2.ONE, "alpha": 1.0, "pivot": Vector2.ZERO
	}
	assert_true(UnitRigAnim.is_rest_local(loc, 1.0), "is_rest_local 委托同源")
	assert_eq(UnitRigAnim.local_xform(Vector2(5, 7), loc), Transform2D.IDENTITY, "rest 局部矩阵为单位阵")
	var track := {"rot": [[0.0, 0.0, "linear"], [100.0, 10.0, "linear"]]}
	assert_eq(
		UnitRigAnim.sample_track(track, 50.0, Vector2(1, 2), 1.0),
		UnitRigEval.sample_track(track, 50.0, Vector2(1, 2), 1.0),
		"sample_track 委托同源"
	)
	var comp: Variant = UnitRigAnim.compiled_for("corgi_wiggle")
	assert_eq(comp, UnitRigAnim.compiled_for("corgi_wiggle"), "编译缓存仍由宿主持有")
	var st_dict: Dictionary = (comp as Dictionary)["states"]["attack"]
	assert_eq(
		UnitRigAnim.eval_compiled(comp, st_dict, 42.0),
		UnitRigEval.eval_compiled(comp, st_dict, 42.0),
		"eval_compiled 委托同源"
	)
	var locals := {"root": UnitRigAnim.sample_track({}, 0.0, Vector2.ZERO, 1.0)}
	var resolved := {"root": [Transform2D.IDENTITY, 1.0]}
	assert_eq(
		UnitRigAnim.resolve_part("root", comp, locals, resolved),
		UnitRigEval.resolve_part("root", comp, locals, resolved),
		"resolve_part 委托同源"
	)


func test_helper_static_pure_and_no_back_reference() -> void:
	var eval_text := FileAccess.get_file_as_string(EVAL_PATH)
	var anim_text := FileAccess.get_file_as_string(ANIM_PATH)
	assert_true(eval_text.find("class_name UnitRigEval") >= 0, "class_name 是 UnitRigEval")
	assert_true(eval_text.find("UnitRigAnim") < 0, "helper 不反向引用 UnitRigAnim")
	assert_true(eval_text.find("UnitRig.") < 0, "helper 不反向引用 UnitRig")
	assert_true(anim_text.find("UnitRigEval.") >= 0, "UnitRigAnim 单向前向引用 UnitRigEval")
	var lines := eval_text.split("\n")
	var non_static: Array = []
	var static_count := 0
	for ln in lines:
		if ln.begins_with("func "):
			non_static.append(ln)
		if ln.begins_with("static func "):
			static_count += 1
	assert_eq(non_static.size(), 0, "helper 全 static（无实例函数）")
	assert_eq(static_count, MOVED.size(), "helper 9 个 static 函数")
	for bad in ["Node", "Control", "get_tree", "get_node", "add_child", "await"]:
		assert_true(eval_text.find(bad) < 0, "helper 不碰节点树：%s" % bad)
	assert_eq(UnitRigEval.EASE_NAMES.size(), 10, "helper 自带 EASE_NAMES 闭集")
	assert_eq(UnitRigAnim.EASE_NAMES, UnitRigEval.EASE_NAMES, "EASE_NAMES 别名同源")
	assert_eq(UnitRigAnim.EPS, UnitRigEval.EPS, "EPS 别名同源")
	assert_eq(UnitRigEval.EPS, 0.000001, "EPS 真值")


func test_ease_boundaries_and_degenerate_sampling() -> void:
	for ez in UnitRigEval.EASE_NAMES:
		assert_almost_eq(UnitRigEval.ease_value(ez, 0.0), 0.0, 0.0001, "%s 起点 0" % ez)
		if ez == "hold":
			assert_eq(UnitRigEval.ease_value(ez, 0.5), 0.0, "hold 恒 0")
			continue
		assert_almost_eq(UnitRigEval.ease_value(ez, 1.0), 1.0, 0.0001, "%s 终点 1" % ez)
		assert_eq(UnitRigEval.ease_value(ez, -2.0), UnitRigEval.ease_value(ez, 0.0), "%s 下界夹取" % ez)
		assert_eq(UnitRigEval.ease_value(ez, 3.0), UnitRigEval.ease_value(ez, 1.0), "%s 上界夹取" % ez)
	assert_eq(UnitRigEval.ease_value("nope", 0.3), 0.3, "未知 ease 回落 linear")
	# 退化采样边界
	assert_eq(UnitRigEval.eval_float([], 10.0, 0.75), 0.75, "eval_float 空轨回落 rest")
	assert_eq(UnitRigEval.eval_vec2([], 10.0, Vector2(2, 3)), Vector2(2, 3), "eval_vec2 空轨回落 rest")
	var keys: Array = [[50.0, 8.0, "linear"], [50.0, 2.0, "hold"]]
	assert_eq(UnitRigEval.eval_float(keys, 10.0, 0.0), 0.0, "首帧之前回落 rest")
	assert_eq(UnitRigEval.eval_float(keys, 50.0, 0.0), 8.0, "命中首帧取首值（零跨度不除零）")
	var vkeys: Array = [[0.0, Vector2(1, 1), "linear"], [100.0, Vector2(3, 5), "linear"]]
	assert_eq(UnitRigEval.eval_vec2(vkeys, 50.0, Vector2.ZERO), Vector2(2, 3), "vec2 中点线性插值")
	assert_eq(UnitRigEval.eval_vec2(vkeys, 9999.0, Vector2.ZERO), Vector2(3, 5), "越过末帧取末值")
	var sampled := UnitRigEval.sample_track({}, 0.0, Vector2(3, 4), 0.5)
	assert_eq(sampled["pivot"], Vector2(3, 4), "空轨保留 pivot")
	assert_eq(sampled["alpha"], 0.5, "空轨 alpha 用 rest_alpha")
	assert_eq(sampled["scale"], Vector2.ONE, "空轨 scale 为 ONE")
	var loop_st := {"loop": true, "duration": 400.0}
	var hold_st := {"loop": false, "duration": 400.0}
	assert_eq(UnitRigEval.time_in_state(loop_st, 550.0), 150.0, "loop 态 fposmod 回绕")
	assert_eq(UnitRigEval.time_in_state(hold_st, 550.0), 400.0, "hold 态夹到 duration")
	assert_eq(
		UnitRigEval.time_in_state({"duration": 0.0}, 5.0), UnitRigEval.EPS, "duration 0 用 EPS 兜底不除零"
	)
	var rest := {"rot": 0.0, "dx": 0.0, "dy": 0.0, "scale": Vector2.ONE, "alpha": 1.0}
	assert_true(UnitRigEval.is_rest_local(rest, 1.0), "静息判定为真")
	var moved: Dictionary = rest.duplicate()
	moved["rot"] = 0.5
	assert_false(UnitRigEval.is_rest_local(moved, 1.0), "旋转非 0 非静息")
	assert_false(UnitRigEval.is_rest_local(rest, 0.5), "alpha 与默认不符非静息")
	assert_eq(UnitRigEval.local_xform(Vector2(4, 6), rest), Transform2D.IDENTITY, "静息局部矩阵恒等")


func test_source_contract_lines_and_host_keeps_compile_validate() -> void:
	var anim_text := FileAccess.get_file_as_string(ANIM_PATH)
	var eval_text := FileAccess.get_file_as_string(EVAL_PATH)
	var anim_lines := anim_text.split("\n").size() - 1
	var eval_lines := eval_text.split("\n").size() - 1
	assert_lte(anim_lines, 400, "view/unit_rig_anim.gd ≤400 行（实得 %d）" % anim_lines)
	assert_lte(eval_lines, 260, "view/unit_rig_eval.gd ≤260 行（实得 %d）" % eval_lines)
	for held in [
		"compiled_for",
		"compile_data",
		"compile_track",
		"is_valid_anim",
		"state_valid",
		"vec2_valid"
	]:
		assert_true(anim_text.find("static func %s(" % held) >= 0, "宿主保留 %s" % held)
		assert_true(eval_text.find("static func %s(" % held) < 0, "helper 不收 %s" % held)
	assert_true(anim_text.find("static var _cache") >= 0, "编译缓存留在宿主")
	assert_true(anim_text.find("back_out") < 0, "ease 数学实现已不在宿主（alias 纯 const）")
	assert_true(eval_text.find("back_out") >= 0, "ease 数学实现在 helper")
	assert_true(anim_text.find("static func evaluate(") >= 0, "evaluate 入口留宿主")
	# 委托体只有一行转调，没有本地实现残留
	var delegate_line := (
		"static func eval_float(keys: Array, t: float, rest: float) -> float:"
		+ "\n	return UnitRigEval.eval_float(keys, t, rest)"
	)
	assert_true(anim_text.find(delegate_line) >= 0, "eval_float 薄委托体为单行转调")
