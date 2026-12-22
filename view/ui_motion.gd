class_name UiMotion
extends RefCounted

## 首页 / 图鉴动效参数与纯函数（队列 `ui-motion-pass`）。
## 参数唯一来源：`data/ui/motion.json`（对齐 docs/design/ui-redesign/design_tokens.json → motion），
## view 只读、不写死数字；本类不依赖节点树，纯静态函数方便 headless 单测。
## 约定：动画只改 transform / opacity；初始（稳态）值必须等于未开动效的画面，golden 才能在暂停态零差异。
## `enabled = false` 时各动画组件的 `_process` 直接早退（截图/测试可关）。

const DATA_PATH := "data/ui/motion.json"
const DEFAULT_MAX_CONCURRENT := 8

static var enabled: bool = true
static var _params: Dictionary = {}
static var _loaded := false


static func reset_cache() -> void:
	_params = {}
	_loaded = false


static func params() -> Dictionary:
	if not _loaded:
		_params = GameAssets.json(DATA_PATH)
		_loaded = true
	return _params


static func section(key: String) -> Dictionary:
	var raw: Variant = params().get(key, {})
	if typeof(raw) == TYPE_DICTIONARY:
		return raw as Dictionary
	return {}


static func max_concurrent() -> int:
	return maxi(int(params().get("max_concurrent", DEFAULT_MAX_CONCURRENT)), 1)


static func _num(cfg: Dictionary, key: String, fallback: float) -> float:
	var raw: Variant = cfg.get(key, fallback)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return float(raw)
	return fallback


static func _pair(cfg: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var raw: Variant = cfg.get(key, null)
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 2:
		var arr := raw as Array
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


static func _triple(cfg: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var raw: Variant = cfg.get(key, null)
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 3:
		var arr := raw as Array
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


## 毫秒 → 秒（时长下限 1ms，避免除零）。
static func duration_s(cfg: Dictionary, key: String, fallback_ms: float) -> float:
	return maxf(_num(cfg, key, fallback_ms), 1.0) / 1000.0


# ---- easing（t ∈ [0,1] → [0,1]，两端精确回到 0 / 1） ----


static func ease_in_out(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func ease_out_back(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	var k: float = 1.70158
	var c3 := c - 1.0
	return 1.0 + (k + 1.0) * c3 * c3 * c3 + k * c3 * c3


## 阻尼弹簧：0 起、末端过冲到 ~1.08、c(1) 精确 = 1。
static func spring(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	if c >= 1.0:
		return 1.0
	return 1.0 - exp(-6.0 * c) * cos(9.5 * c)


## 三次贝塞尔缓动（x 轴二分反解，y 输出可超出 [0,1] 由控制点决定）。
static func cubic_bezier(t: float, x1: float, y1: float, x2: float, y2: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	var lo := 0.0
	var hi := 1.0
	var s := x
	for _i in 24:
		s = 0.5 * (lo + hi)
		var bx := _bezier_axis(s, x1, x2)
		if bx < x:
			lo = s
		else:
			hi = s
	return _bezier_axis(s, y1, y2)


static func _bezier_axis(s: float, p1: float, p2: float) -> float:
	var inv := 1.0 - s
	return 3.0 * inv * inv * s * p1 + 3.0 * inv * s * s * p2 + s * s * s


static func snap_curve(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("carousel_25d")
	var raw: Variant = c.get("bezier", null)
	var x1 := 0.22
	var y1 := 1.0
	var x2 := 0.36
	var y2 := 1.0
	if typeof(raw) == TYPE_ARRAY and (raw as Array).size() >= 4:
		var arr := raw as Array
		x1 = float(arr[0])
		y1 = float(arr[1])
		x2 = float(arr[2])
		y2 = float(arr[3])
	return cubic_bezier(t, x1, y1, x2, y2)


# ---- 老板娘 ----


## 呼吸相位 phase ∈ [0,1) → scaleY（1 → 1.03 → 1，余弦往复）。
static func breath_scale(phase: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("boss_idle")
	var pair := _pair(c, "scale_y", Vector2(1.0, 1.03))
	return lerpf(pair.x, pair.y, 0.5 - 0.5 * cos(TAU * phase))


## 点击 squash：0→0.94、中段→1.06、末段→1.0（分段过冲，末值精确 1.0）。
static func tap_squash(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("boss_tap")
	var tri := _triple(c, "squash_y", Vector3(0.94, 1.06, 1.0))
	var p := clampf(t, 0.0, 1.0)
	if p >= 1.0:
		return tri.z
	var half := 0.5
	if p <= half:
		return lerpf(tri.x, tri.y, ease_out_back(p / half))
	return lerpf(tri.y, tri.z, ease_in_out((p - half) / half))


## 眨眼 t ∈ [0,1] → 眼睛纵向比例（1 睁开，中点闭合到 closed_scale_y）。
static func blink_eye_scale(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("boss_blink")
	var closed := _num(c, "closed_scale_y", 0.08)
	var p := clampf(t, 0.0, 1.0)
	return lerpf(1.0, closed, sin(PI * p))


## 点老板娘后尾巴摆：t ∈ [0,1] → 角度（度），0 起 0 止、衰减震荡。
static func tail_wag_deg(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("boss_tap")
	var amp := _num(c, "tail_wag_deg", 7.0)
	var cycles := _num(c, "tail_cycles", 2.0)
	var p := clampf(t, 0.0, 1.0)
	return amp * sin(p * TAU * cycles) * (1.0 - p)


# ---- 气泡 / tab / 切页 ----


static func bubble_scale(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("bubble_pop")
	var pair := _pair(c, "scale", Vector2(0.86, 1.0))
	return lerpf(pair.x, pair.y, ease_out_back(clampf(t, 0.0, 1.0)))


static func bubble_fade(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("bubble_pop")
	var pair := _pair(c, "fade", Vector2(0.0, 1.0))
	return lerpf(pair.x, pair.y, clampf(t, 0.0, 1.0))


## 气泡轮流周期（秒）：motion.json → bubble_rotate.period_ms（3 句轮流 6s）。
static func bubble_rotate_period_s(cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("bubble_rotate")
	return duration_s(c, "period_ms", 6000.0)


## tab 选中上跳偏移：0 → jump_px（spring 过冲）→ 0 收尾。
static func tab_jump_offset(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("tab_select")
	var jump := _num(c, "jump_px", -6.0)
	var p := clampf(t, 0.0, 1.0)
	if p >= 1.0:
		return 0.0
	return jump * spring(p) * (1.0 - p)


static func tab_pill_scale_x(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("tab_select")
	var pair := _pair(c, "pill_scale_x", Vector2(0.2, 1.0))
	if clampf(t, 0.0, 1.0) >= 1.0:
		return 1.0
	return lerpf(pair.x, pair.y, spring(t))


## 切页上浮：t ∈ [0,1] → y 偏移（rise_px → 0）。
static func page_rise_offset(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("page_transition")
	var rise := _num(c, "rise_px", 12.0)
	return rise * (1.0 - ease_in_out(clampf(t, 0.0, 1.0)))


# ---- 2.5D 轮播 ----


static func drag_px_per_slot(cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("carousel_25d")
	return maxf(_num(c, "drag_px_per_slot", 120.0), 1.0)


## 拖动像素 → 跨过的格数（四舍五入；向右拖为负格）。
static func drag_step(delta_px: float, cfg: Dictionary = {}) -> int:
	return int(round(delta_px / drag_px_per_slot(cfg)))


## 松手后剩余吸附偏移：把拖动量扣掉整格后落回 [-半格, 半格]。
static func snap_remainder(delta_px: float, cfg: Dictionary = {}) -> float:
	var per := drag_px_per_slot(cfg)
	var step := drag_step(delta_px, cfg)
	return delta_px - float(step) * per


## 侧卡 2.5D 变换（distance_slots: -1 左 / +1 右 / 0 中 / 之外取极值）。
static func carousel_side_transform(distance_slots: float, cfg: Dictionary = {}) -> Dictionary:
	var c: Dictionary = cfg if not cfg.is_empty() else section("carousel_25d")
	var rot := _num(c, "side_rotate_deg", 8.0)
	var sc := _num(c, "side_scale", 0.86)
	var op := _num(c, "side_opacity", 0.55)
	var d := clampf(absf(distance_slots), 0.0, 1.0)
	var sign_dir := -1.0 if distance_slots < 0.0 else 1.0
	return {
		"rotate_deg": sign_dir * rot * d,
		"scale": lerpf(1.0, sc, d),
		"opacity": lerpf(1.0, op, d),
	}


# ---- 金币弹起 / 数字滚动（队列 ui-motion-coin） ----


## 金币弹起弧线：t ∈ [0,1] → y 偏移（0 → -bounce_px → 0，向上为负；端点精确为 0）。
static func coin_lift_px(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("coin_pop")
	var bounce := _num(c, "bounce_px", 18.0)
	var p := clampf(t, 0.0, 1.0)
	return -bounce * 4.0 * p * (1.0 - p)


## 金币旋转：t ∈ [0,1] → 0..spin_deg（ease_in_out，端点精确 0 / 360）。
static func coin_spin_deg(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("coin_pop")
	var spin := _num(c, "spin_deg", 360.0)
	return spin * ease_in_out(clampf(t, 0.0, 1.0))


## 纸卡交错入场（profile-motion）：第 index 张卡的延迟（秒）= stagger_ms * index。
static func card_enter_delay_s(index: int, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("card_enter")
	return float(maxi(index, 0)) * _num(c, "stagger_ms", 70.0) / 1000.0


## 纸卡上浮：t ∈ [0,1] → y 偏移（rise_px → 0，ease_in_out）。
static func card_enter_offset(t: float, cfg: Dictionary = {}) -> float:
	var c: Dictionary = cfg if not cfg.is_empty() else section("card_enter")
	var rise := _num(c, "rise_px", 18.0)
	return rise * (1.0 - ease_in_out(clampf(t, 0.0, 1.0)))


## 数字滚动：t ∈ [0,1] → from..to 的整数（ease_in_out，端点精确等于 from / to）。
static func count_value(t: float, from_value: int, to_value: int) -> int:
	var p := clampf(t, 0.0, 1.0)
	if p <= 0.0:
		return from_value
	if p >= 1.0:
		return to_value
	return int(round(lerpf(float(from_value), float(to_value), ease_in_out(p))))
