extends GutTest

## 24 只池内技能的「元素家族 + 签名」配方矩阵（docs/design/skill-vfx-matrix.md）：
## 数据契约（data/skills vfx → data/vfx/skill_<skill_id>.json → VfxLibrary 注册）、
## 7 个元素家族每种 ≥2、每份配方 ≥2 种不同 kind、锚点/色盘/时长/峰值 alpha 在限、
## 暂停冻结（同 progress 重画一致）、3★ 比 1★ 更强。

const ROSTER_PATH := "res://data/roster/pool_24.json"
const SKILL_DIR := "res://data/skills"
const VFX_DIR := "res://data/vfx"
const ELEMENT_FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun"]
const ALL_FAMILIES := ["fire", "ice", "water", "smoke", "mist", "poison", "stun", "mixed"]
## 出手者→敌方前排的定向技能：除命中点层外，还要有一层挂在出手者（谁在施法）
const DIRECTED_SKILLS := ["wet_towel", "yawn", "chorus_distract"]
const ANCHORS := ["hit", "start"]
const MIN_TOTAL_MS := 550
## Phase 2 加了余韵层尾段，总时长放宽到和 VfxRecipe.MAX_TOTAL_MS 同一条 1200ms 硬上限
const MAX_TOTAL_MS := 1200
const MIN_KINDS := 2
## 调试页格子（`view/debug/debug_vfx_lab.gd`：168×220、棋子中心在格内 (84,56)）：
## 中心到左右边 84px，要留 ≥12px 边 → 横向包络硬上限 75px（比 84-12=72 还宽 3px 余量）。
## 上下留白：格顶在中心上方 56px、格底在下方 164px，放宽到 130/150 只挡「飞出页面」的配方。
const CELL_HALF_FRAME := 75.0
const CELL_TOP_ROOM := 130.0
const CELL_BOTTOM_ROOM := 150.0
## 火家族早显：flame/ember 层必须 0ms 起跑、200ms 时仍够亮、明显可见撑够 350ms。
const FIRE_EARLY_MS := 200.0
const FIRE_EARLY_ALPHA := 0.45
const FIRE_VISIBLE_ALPHA := 0.30
const FIRE_HOLD_MS := 350.0


func _roster() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROSTER_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	return (parsed as Dictionary).get("units", [])


func _raw_recipe(vfx_id: String) -> Dictionary:
	var path := "%s/%s.json" % [VFX_DIR, vfx_id]
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func _entries() -> Array:
	var out: Array = []
	var catalog := UnitCatalog.new()
	catalog.load_all()
	for raw_id in _roster():
		var unit_id := str(raw_id)
		var unit: Dictionary = catalog.get_unit(unit_id)
		var skill_id := str(unit.get("skill_id", ""))
		var skill: Dictionary = catalog.get_skill(skill_id)
		var vfx_id := str(skill.get("vfx", ""))
		(
			out
			. append(
				{
					"unit_id": unit_id,
					"skill_id": skill_id,
					"vfx_id": vfx_id,
					"raw": _raw_recipe(vfx_id),
					"recipe": VfxRecipe.load_recipe(vfx_id),
				}
			)
		)
	return out


func _skill_recipe_ids() -> Array:
	var ids: Array = []
	var dir := DirAccess.open(VFX_DIR)
	if dir == null:
		return ids
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if (
			not dir.current_is_dir()
			and file_name.begins_with("skill_")
			and file_name.ends_with(".json")
		):
			ids.append(file_name.trim_suffix(".json"))
		file_name = dir.get_next()
	dir.list_dir_end()
	ids.sort()
	return ids


func _is_hex(value: Variant) -> bool:
	var text := str(value).strip_edges()
	return text.begins_with("#") and Color.html_is_valid(text)


func _max_radius(effect: VfxEffect) -> float:
	var best := 0.0
	for layer in effect.layers():
		best = maxf(best, maxf(layer._radius_to, layer._spread_px))
	return best


func _effect(vfx_id: String, star: int) -> VfxEffect:
	var effect := VfxEffect.new()
	effect.setup(vfx_id, Vector2(30, 120), Vector2(150, 140), Vector2(150, 140), star)
	return effect


func test_pool_24_units_all_point_to_their_own_skill_recipe_file() -> void:
	VfxRecipe.clear_cache()
	var entries := _entries()
	assert_eq(entries.size(), 24, "池内 24 只都要被读到")
	var seen := {}
	for entry in entries:
		var unit_id := str(entry["unit_id"])
		var skill_id := str(entry["skill_id"])
		var vfx_id := str(entry["vfx_id"])
		var raw: Dictionary = entry["raw"]
		assert_eq(vfx_id, "skill_%s" % skill_id, "%s 的 vfx 应指向自己的独立配方" % unit_id)
		assert_true(
			VfxLibrary.has_vfx(vfx_id), "%s 的 vfx=%s 必须在 VfxLibrary.IDS" % [unit_id, vfx_id]
		)
		assert_true(VfxRecipe.has_recipe(vfx_id), "%s 缺 data/vfx/%s.json" % [unit_id, vfx_id])
		assert_false((entry["recipe"] as Dictionary).is_empty(), "%s 配方要能加载并 normalize" % vfx_id)
		assert_false(seen.has(vfx_id), "%s 复用了别只的技能配方" % unit_id)
		seen[vfx_id] = true
		assert_eq(str(raw.get("skill_id", "")), skill_id, "%s 配方的 skill_id 要对上" % vfx_id)
		assert_eq(str(raw.get("unit_id", "")), unit_id, "%s 配方的 unit_id 要对上" % vfx_id)
	assert_eq(seen.size(), 24, "24 个配方 id 互不重复")


func test_recipe_files_are_24_unique_and_declare_family() -> void:
	var ids := _skill_recipe_ids()
	assert_eq(ids.size(), 24, "data/vfx 下应有 24 份 skill_<skill_id>.json")
	var counts := {}
	for vfx_id in ids:
		var raw := _raw_recipe(str(vfx_id))
		assert_false(raw.is_empty(), "%s.json 要能解析" % vfx_id)
		assert_eq(str(raw.get("id", "")), str(vfx_id), "%s 的 id 必须与文件名一致" % vfx_id)
		var family := str(raw.get("family", ""))
		assert_true(ALL_FAMILIES.has(family), "%s 的 family=%s 不在家族表里" % [vfx_id, family])
		counts[family] = int(counts.get(family, 0)) + 1
	for family in ELEMENT_FAMILIES:
		assert_gte(int(counts.get(family, 0)), 2, "元素家族 %s 至少被 2 个技能使用" % family)
	assert_eq(int(counts.get("mixed", 0)), 4, "非元素/混合 4 只")


func test_every_recipe_composes_at_least_two_distinct_kinds() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var recipe: Dictionary = entry["recipe"]
		var kinds := {}
		for layer in recipe.get("layers", []):
			var kind := str((layer as Dictionary).get("kind", ""))
			assert_true(VfxRecipe.KINDS.has(kind), "%s 含未注册 kind %s" % [vfx_id, kind])
			kinds[kind] = true
		assert_gte(kinds.size(), MIN_KINDS, "%s 至少 2 种不同形态，不能只是换色同一种光" % vfx_id)
		assert_gte((recipe.get("layers", []) as Array).size(), 3, "%s 至少 3 层才有层次" % vfx_id)


func test_every_layer_has_palette_and_sane_anchor() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var skill_id := str(entry["skill_id"])
		var anchors := {}
		for layer in entry["raw"].get("layers", []) as Array:
			var def: Dictionary = layer
			var label := "%s 的 %s 层" % [vfx_id, str(def.get("kind", "?"))]
			assert_true(_is_hex(def.get("color", "")), "%s 缺 color 色盘" % label)
			assert_true(_is_hex(def.get("core_color", "")), "%s 缺 core_color 色盘" % label)
			var anchor := str(def.get("anchor", ""))
			assert_true(ANCHORS.has(anchor), "%s anchor=%s 只能是 hit/start" % [label, anchor])
			assert_true(
				str(def.get("blend", "")) in VfxRecipe.BLENDS, "%s blend 只能是 add/mix" % label
			)
			anchors[anchor] = true
		if DIRECTED_SKILLS.has(skill_id):
			assert_true(anchors.has("start"), "%s 是定向技能，要有一层挂在出手者" % vfx_id)
			assert_true(anchors.has("hit"), "%s 是定向技能，命中点必须有层" % vfx_id)
		else:
			assert_true(
				anchors.has("hit") and not anchors.has("start"), "%s 自身技能全部锚在 hit（自己身上）" % vfx_id
			)


func test_every_recipe_bounds_total_ms_and_peak_alpha() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var recipe: Dictionary = entry["recipe"]
		var total := int(recipe.get("total_ms", 0))
		assert_between(total, MIN_TOTAL_MS, MAX_TOTAL_MS, "%s 总时长要在 550~1200ms" % vfx_id)
		for layer in recipe.get("layers", []):
			var def: Dictionary = layer
			var label := "%s 的 %s 层" % [vfx_id, str(def.get("kind", "?"))]
			assert_gte(int(def.get("start_ms", -1)), 0, "%s 错拍不能为负" % label)
			assert_between(
				int(def.get("life_ms", 0)),
				VfxRecipe.LAYER_LIFE_MIN_MS,
				VfxRecipe.LAYER_LIFE_MAX_MS,
				"%s 时长越界" % label
			)
			assert_lte(VfxRecipe.end_ms(def), total, "%s 超出总时长" % label)
			assert_lte(
				float(def.get("alpha_from", 0.0)),
				VfxRecipe.MAX_PEAK_ALPHA + 0.0001,
				"%s 峰值超过 MAX_PEAK_ALPHA" % label
			)


func test_impact_block_is_light_and_never_takes_over_hit_feedback() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var impact: Dictionary = (entry["recipe"] as Dictionary).get("impact", {})
		assert_eq(int(impact.get("hitstop_ms", 0)), 0, "%s 技能特效不许顿帧" % vfx_id)
		assert_gte(float(impact.get("squash", 1.0)), 0.99, "%s 不许压扁卡片" % vfx_id)
		assert_almost_eq(float(impact.get("shake_px", 0.0)), 0.0, 0.0001, "%s 不许震屏" % vfx_id)
		assert_false(VfxRecipe.owns_hit_feedback(vfx_id), "%s 不接管受击反馈通道" % vfx_id)


func test_pause_freezes_progress_and_same_progress_redraws_identically() -> void:
	VfxRecipe.clear_cache()
	var effect := _effect("skill_wet_towel", 2)
	add_child_autofree(effect)
	effect.set_process(false)
	var first := effect.layers()[0]
	first.set_progress(0.42)
	var before := first.progress
	for _i in 3:
		await get_tree().process_frame
	assert_eq(first.progress, before, "关掉 process（暂停）后进度必须冻住")
	var a: Dictionary = first._shape_params()
	first.set_progress(0.42)
	var b: Dictionary = first._shape_params()
	assert_eq(a, b, "同一 progress 重画参数完全一致（暂停冻结 / 截图可复现）")
	first.set_progress(-0.01)
	assert_false(first.visible, "还没轮到不画")
	first.set_progress(1.01)
	assert_false(first.visible, "演完不画")
	first.set_progress(0.0)
	assert_true(first.visible, "起点可见")


func test_star3_is_stronger_than_star1_for_every_skill_recipe() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		var one := _effect(vfx_id, 1)
		var two := _effect(vfx_id, 2)
		var three := _effect(vfx_id, 3)
		assert_lt(one.life_sec(), two.life_sec(), "%s 2★ 应比 1★ 久" % vfx_id)
		assert_lt(two.life_sec(), three.life_sec(), "%s 3★ 应比 2★ 久" % vfx_id)
		assert_gt(three.layers().size(), two.layers().size(), "%s 3★ 多一层余韵" % vfx_id)
		assert_gt(_max_radius(three), _max_radius(one), "%s 3★ 尺寸乘区应大于 1★" % vfx_id)
		for effect in [one, two, three]:
			assert_lte(
				VfxRecipe.total_ms(effect.recipe),
				VfxRecipe.MAX_TOTAL_MS,
				"%s 星级缩放后总时长也不能超上限" % vfx_id
			)
			for layer in effect.layers():
				assert_lte(
					layer.peak_alpha(),
					VfxRecipe.MAX_PEAK_ALPHA + 0.001,
					"%s 的 %s 层 3★ 不许糊白" % [vfx_id, layer.name]
				)
			effect.free()


## 每层横向包络（相对棋子中心）：偏移 + 漂移 + 散布 + 外扩半径 × 各 kind 的横向系数。
## 系数按 `view/vfx_shapes.gd` / `view/vfx_layer.gd` 的绘制公式取「最远点落在哪」：
## 例：mist 的 blob 中心偏到 (0.35+0.35hk)·span、半宽 (0.55+0.25hk)·span → 1.2·radius；
## smoke 的瓣偏 (0.42+0.22hk)·R、半宽 (0.5+0.24hk)·R → 1.0·radius。是预算包络，不是像素级裁切。
static func _layer_half_width(def: Dictionary) -> float:
	var kind := str(def.get("kind", ""))
	var offset: Vector2 = def.get("offset", Vector2.ZERO)
	var r := maxf(float(def.get("radius_from", 4.0)), float(def.get("radius_to", 20.0)))
	var s := float(def.get("spread_px", 16.0))
	var d := absf(float(def.get("drift_x", 0.0)))
	var rise := float(def.get("rise_px", 36.0))
	var edge := absf(offset.x)
	match kind:
		"mist":
			return edge + d + s + r * 1.2
		"smoke":
			return edge + d + s + r
		"miasma":
			return edge + d + s * 0.72 + r * 1.4
		"cloud":
			return edge + r * 1.1
		"flash":
			return edge + r * (1.5 if float(def.get("ring_alpha", 0.0)) > 0.0 else 1.0)
		"ripple", "pool", "dome", "wedge", "frost_ring", "ring":
			return edge + r
		"bubble":
			return edge + s + r * 1.2
		"ember":
			return edge + s * 1.35 + r * 2.2
		"mote", "note", "plus":
			return edge + s + r
		"droplet":
			return edge + s * 0.87 + r * 0.7
		"splash":
			return edge + s * 0.9 + r * 1.6
		"shard":
			return edge + s * 0.8 + r * 1.5
		"flame":
			## 单瓣：舌底半宽 0.5R；两瓣：外瓣中心再外移 0.78R、半宽 0.4R；再加顶端偏斜 0.16·rise
			var tongues := 0.5 if int(def.get("lobes", 3)) <= 1 else 1.18
			return edge + r * tongues + s * 0.28 + rise * 0.16
		"dizzy":
			return edge + s + r * 1.18
		"mark":
			return edge + r * 0.72
		"bolt":
			return edge + r * 1.18
		_:
			return edge + r


## 每层向上 / 向下能画到多远（相对棋子中心）：同样只是防「飞出页面」的粗包络。
static func _layer_top_reach(def: Dictionary) -> float:
	var kind := str(def.get("kind", ""))
	var offset: Vector2 = def.get("offset", Vector2.ZERO)
	var r := maxf(float(def.get("radius_from", 4.0)), float(def.get("radius_to", 20.0)))
	var rise := float(def.get("rise_px", 36.0))
	var flatten := float(def.get("flatten", 0.45))
	match kind:
		"ripple", "frost_ring":
			return -offset.y + r * flatten * 1.2
		"mist":
			return -offset.y + r * flatten * 1.6 + rise
		"cloud":
			return -offset.y + r * 1.27 + 18.0
		"flame":
			return -offset.y + rise * 0.88
		"dizzy":
			return -offset.y + rise + r * 1.18
		"smoke":
			return -offset.y + rise + 6.0 + r
		"miasma":
			return -offset.y + rise + r * 1.4
		"ember", "mote", "note", "splash", "bubble":
			return -offset.y + rise + r * 1.2
		_:
			return -offset.y + r * 1.2


static func _layer_bottom_reach(def: Dictionary) -> float:
	var kind := str(def.get("kind", ""))
	var offset: Vector2 = def.get("offset", Vector2.ZERO)
	var r := maxf(float(def.get("radius_from", 4.0)), float(def.get("radius_to", 20.0)))
	var rise := float(def.get("rise_px", 36.0))
	var flatten := float(def.get("flatten", 0.45))
	match kind:
		"ripple", "frost_ring":
			return offset.y + r * flatten * 1.2
		"mist":
			return offset.y + r * flatten * 1.6
		"miasma":
			return offset.y + r * flatten * 1.8 + 2.0
		"cloud":
			return offset.y + r * 1.27
		"pool", "smoke":
			return offset.y + r * 1.4
		"flame":
			return offset.y + r * 0.3 + rise * 0.12
		_:
			return offset.y + r * 1.2


## 线性 alpha 从 alpha_from 掉到 alpha_to：这一层亮过 threshold 的持续时间（ms）。
static func _visible_hold_ms(def: Dictionary, threshold: float) -> float:
	var a_from := float(def.get("alpha_from", 0.0))
	var a_to := float(def.get("alpha_to", 0.0))
	var life := float(def.get("life_ms", 0.0))
	if a_from <= threshold:
		return 0.0
	if a_to >= threshold:
		return life
	return life * clampf((a_from - threshold) / (a_from - a_to), 0.0, 1.0)


## 某一时刻这一层还剩多少 alpha（错拍已算；0ms 起跑的层 t=ms/life）。
static func _alpha_at(def: Dictionary, ms: float) -> float:
	var life := maxf(float(def.get("life_ms", 1.0)), 1.0)
	var t := clampf(ms / life, 0.0, 1.0)
	return lerpf(float(def.get("alpha_from", 1.0)), float(def.get("alpha_to", 0.0)), t)


static func _layers_of_kind(recipe: Dictionary, kind: String) -> Array:
	var out: Array = []
	for layer in recipe.get("layers", []):
		if str((layer as Dictionary).get("kind", "")) == kind:
			out.append(layer)
	return out


## 调试页格子边界：24 份技能配方里所有挂在受击者身上的层，横向包络必须装进 168 宽格子并
## 留出 ≥12px 边（定向技能锚在出手者的层故意在棋子左侧 96px，不按受击格中心算）。
func test_every_recipe_layer_fits_debug_lab_cell() -> void:
	VfxRecipe.clear_cache()
	for entry in _entries():
		var vfx_id := str(entry["vfx_id"])
		for layer in (entry["recipe"] as Dictionary).get("layers", []):
			var def: Dictionary = layer
			if str(def.get("anchor", "hit")) != "hit":
				continue
			var label := "%s 的 %s 层" % [vfx_id, str(def.get("kind", "?"))]
			assert_lte(
				_layer_half_width(def),
				CELL_HALF_FRAME,
				"%s 横向包络超限：调试页格子宽 168、中心到边 84，要留 ≥12px 边" % label
			)
			assert_lte(_layer_top_reach(def), CELL_TOP_ROOM, "%s 向上冲出页面太多（格顶在中心上方 56px）" % label)
			assert_lte(
				_layer_bottom_reach(def), CELL_BOTTOM_ROOM, "%s 向下冲出页面太多（格底在中心下方 164px）" % label
			)


## 火家族早显：flame / ember 层 0ms 起跑、前 200ms 就亮，总时长内明显可见至少 350ms。
func test_fire_family_flame_and_ember_show_early_and_hold() -> void:
	VfxRecipe.clear_cache()
	var seen := 0
	for entry in _entries():
		if str((entry["raw"] as Dictionary).get("family", "")) != "fire":
			continue
		var vfx_id := str(entry["vfx_id"])
		for layer in (entry["recipe"] as Dictionary).get("layers", []):
			var def: Dictionary = layer
			var kind := str(def.get("kind", ""))
			if kind != "flame" and kind != "ember":
				continue
			seen += 1
			var label := "%s 的 %s 层" % [vfx_id, kind]
			assert_eq(int(def.get("start_ms", -1)), 0, "%s 必须 0ms 起跑（前 200ms 就可见）" % label)
			assert_gte(_alpha_at(def, FIRE_EARLY_MS), FIRE_EARLY_ALPHA, "%s 在 200ms 时已经淡了" % label)
			assert_gte(
				_visible_hold_ms(def, FIRE_VISIBLE_ALPHA), FIRE_HOLD_MS, "%s 明显可见时长不足 350ms" % label
			)
	assert_gte(seen, 6, "火家族 3 只至少有 6 层 flame/ember")


## 弱项精修（v2）的数值锁：这些数就是那 8 项修复的语义，动之前先看 docs/design/skill-vfx-matrix.md §8。
func test_weak_point_polish_locks() -> void:
	VfxRecipe.clear_cache()
	## 1) 负鼠翻车：光池与烟尘落到脚下、中心芯不再发白、星点在身体上方
	var play_dead := VfxRecipe.load_recipe("skill_play_dead")
	var pool: Dictionary = _layers_of_kind(play_dead, "pool")[0]
	assert_gte((pool["offset"] as Vector2).y, 44.0, "翻肚光池要落到脚下，别盖白肚皮")
	assert_lte(float(pool.get("core_alpha", 1.0)), 0.15, "光池中心芯不许发白")
	for smoke in _layers_of_kind(play_dead, "smoke"):
		assert_gte(((smoke as Dictionary)["offset"] as Vector2).y, 44.0, "躺平烟尘要贴地")
	for star in _layers_of_kind(play_dead, "ember"):
		assert_lte(((star as Dictionary)["offset"] as Vector2).y, -8.0, "小星星在上方飘")
	## 2) 鸵鸟埋头：沙雾/沙堆整体压到脚下与身后（留出头/颈轮廓）
	var head_in_sand := VfxRecipe.load_recipe("skill_head_in_sand")
	for layer in head_in_sand.get("layers", []):
		assert_gte(
			((layer as Dictionary)["offset"] as Vector2).y, 40.0, "掩耳盗铃的沙层都要在脚下（头/颈在 y +6~+30）"
		)
	assert_gte(
		((_layers_of_kind(head_in_sand, "cloud")[0] as Dictionary)["offset"] as Vector2).x,
		12.0,
		"沙堆云团要在身后（右侧）"
	)
	## 3) 鼹鼠迷糊：冷色（蓝 > 红）烟/雾 + 绕头一圈迷糊环（ring），雾带压到眼镜下方
	var blur := VfxRecipe.load_recipe("skill_blur_counter")
	assert_eq(_layers_of_kind(blur, "ring").size(), 1, "迷糊环：一圈冷色 arc")
	for kind in ["smoke", "mist", "ring"]:
		var layer: Dictionary = _layers_of_kind(blur, kind)[0]
		var color: Color = layer.get("color", Color.WHITE)
		assert_gt(color.b, color.r, "%s 层要冷色（蓝 > 红），与暖褐鼹鼠拉开" % kind)
		assert_lte(float(layer.get("alpha_from", 1.0)), 0.70, "%s 层不许糊脸" % kind)
	assert_gte(
		((_layers_of_kind(blur, "mist")[0] as Dictionary)["offset"] as Vector2).y,
		12.0,
		"横雾带压在眼镜（y≈-22）下方"
	)
	## 4) 小马失蹄：深棕烟 + 斜向绊倒弧（ring），烟色变深
	var misstep := VfxRecipe.load_recipe("skill_misstep_swing")
	assert_eq(_layers_of_kind(misstep, "ring").size(), 1, "斜向绊倒弧：一道弧段")
	var dust: Color = (_layers_of_kind(misstep, "smoke")[0] as Dictionary).get("color", Color.WHITE)
	assert_lt(dust.get_luminance(), 0.5, "扬尘改成暖深棕，和米色小马拉开明度")
	## 5) 猫头鹰歪头：冰晶改深青蓝 #2E8FA8 轮廓 + 低白闪
	var owl := VfxRecipe.load_recipe("skill_fool_immunity")
	var shard: Dictionary = _layers_of_kind(owl, "shard")[0]
	assert_eq(shard.get("color"), Color("2E8FA8"), "冰晶轮廓色 = #2E8FA8 深青蓝")
	assert_gt((shard.get("core_color", Color.BLACK) as Color).get_luminance(), 0.9, "冰晶保留亮芯")
	var flash: Dictionary = _layers_of_kind(owl, "flash")[0]
	assert_lte(float(flash.get("alpha_from", 1.0)), 0.20, "中心白闪 alpha 降下来，不抢脸")
	## 6) 画蛇添足：毒泡深紫底 + 柠黄高光；池子深紫 / 墨绿双色
	var snake := VfxRecipe.load_recipe("skill_extra_step")
	var bubble: Dictionary = _layers_of_kind(snake, "bubble")[0]
	var bubble_color: Color = bubble.get("color", Color.WHITE)
	assert_gt(bubble_color.b, bubble_color.g, "毒泡底色改深紫（蓝 > 绿）")
	var bubble_core: Color = bubble.get("core_color", Color.WHITE)
	assert_gt(bubble_core.g, bubble_core.b, "毒泡高光改柠黄")
	var pools := _layers_of_kind(snake, "pool")
	assert_eq(pools.size(), 2, "池子要深紫 + 墨绿两层")
	assert_gt(
		(pools[0].get("color", Color.WHITE) as Color).b,
		(pools[0].get("color", Color.WHITE) as Color).g,
		"第一层深紫池"
	)
	assert_gt(
		(pools[1].get("color", Color.WHITE) as Color).g,
		(pools[1].get("color", Color.WHITE) as Color).b,
		"第二层墨绿池"
	)
	## 7) 水獭毛巾：水弧扫到 56% 就收（不压脸），水花/水滴下移，保留一圈涟漪
	var towel := VfxRecipe.load_recipe("skill_wet_towel")
	var blade: Dictionary = _layers_of_kind(towel, "blade")[0]
	assert_lte(float(blade.get("len_to", 1.0)), 0.60, "水弧别扫到脸上（78% → 56%）")
	assert_eq(_layers_of_kind(towel, "ripple").size(), 1, "水花 + 涟漪都保留")
	assert_gte(
		((_layers_of_kind(towel, "splash")[0] as Dictionary)["offset"] as Vector2).y,
		26.0,
		"水花起点下移到胸腹以下"
	)
	## 8) 调试页宽雾：和光同尘的双雾带收窄到格子内（drift/radius/spread）
	var blend := VfxRecipe.load_recipe("skill_blend_in")
	for mist in _layers_of_kind(blend, "mist"):
		assert_lte(absf(float((mist as Dictionary).get("drift_x", 0.0))), 26.0, "雾带横向漂移收窄")
		assert_lte(float((mist as Dictionary).get("radius_to", 0.0)), 36.0, "雾带半径收窄")
