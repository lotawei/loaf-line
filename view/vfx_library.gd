class_name VfxLibrary
extends RefCounted

## vfx_id → 构造函数的表。特效全部程序化（见 vfx_effects.gd），不引外部资源。
## 数据只给 id：data/skills/*.json 的 "vfx" 字段。认不出的 id 一律回退到默认特效，
## 绝不让「数据写错」变成「技能不出手」或运行时报错。

const SLASH_ARC := "slash_arc"
const IMPACT_BURST := "impact_burst"
const HEAL_RISE := "heal_rise"
const SHIELD_PING := "shield_ping"
const YAWN_PUFF := "yawn_puff"
const BELLY_FLOP := "belly_flop"
## 池内技能家族签名（一眼分语义，不只是 size_mult）
const WET_SLASH := "wet_slash"
const DUAL_SLASH := "dual_slash"
const HEAL_SHARE := "heal_share"
const SHIELD_STACK := "shield_stack"
const CHORUS_NOTES := "chorus_notes"
const YAWN_WAVE := "yawn_wave"
const BLEND_HAZE := "blend_haze"
const CURSE_MARK := "curse_mark"
const LINK_BEAM := "link_beam"
const SAND_COVER := "sand_cover"
const SIGH_CLOUD := "sigh_cloud"
const FOOL_AURA := "fool_aura"
const OVERWORK_SPARK := "overwork_spark"
const KARMA_SPARK := "karma_spark"
const FORTUNE_GLOW := "fortune_glow"
const ENLIGHTEN_RIPPLE := "enlighten_ripple"
const BLUR_MIST := "blur_mist"
const HOARD_PULSE := "hoard_pulse"
const MISSTEP_ARC := "misstep_arc"
const GRIT_BURST := "grit_burst"
const COIL_SLASH := "coil_slash"
const STILL_PULSE := "still_pulse"
const LAY_GLOW := "lay_glow"
## 3★ 机制告诉（范围池 / 邻格连线），独立 id，不靠放大同一套
const TELL_ROW_POOL := "tell_row_pool"
const TELL_ADJ_LINK := "tell_adj_link"

const DEFAULT_VFX := IMPACT_BURST
## 事件没指定、技能也没写 vfx 时的兜底：普攻给斩击，命中点给星爆，技能给星爆，装死给翻肚皮
const EVENT_DEFAULTS := {
	"basic_attack": SLASH_ARC,
	"skill": IMPACT_BURST,
	"hit": IMPACT_BURST,
	"play_dead": BELLY_FLOP,
}
const IDS := [
	SLASH_ARC,
	IMPACT_BURST,
	HEAL_RISE,
	SHIELD_PING,
	YAWN_PUFF,
	BELLY_FLOP,
	WET_SLASH,
	DUAL_SLASH,
	HEAL_SHARE,
	SHIELD_STACK,
	CHORUS_NOTES,
	YAWN_WAVE,
	BLEND_HAZE,
	CURSE_MARK,
	LINK_BEAM,
	SAND_COVER,
	SIGH_CLOUD,
	FOOL_AURA,
	OVERWORK_SPARK,
	KARMA_SPARK,
	FORTUNE_GLOW,
	ENLIGHTEN_RIPPLE,
	BLUR_MIST,
	HOARD_PULSE,
	MISSTEP_ARC,
	GRIT_BURST,
	COIL_SLASH,
	STILL_PULSE,
	LAY_GLOW,
	TELL_ROW_POOL,
	TELL_ADJ_LINK,
]


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for vfx_id in IDS:
		out.append(str(vfx_id))
	return out


static func has_vfx(vfx_id: String) -> bool:
	return IDS.has(vfx_id)


## 未知 / 空 id → 默认特效。调用方拿到的永远是表里存在的 id。
static func resolve(vfx_id: String) -> String:
	var wanted := vfx_id.strip_edges()
	if has_vfx(wanted):
		return wanted
	return DEFAULT_VFX


## 事件类型 + 数据里指定的 id 一起决定：数据优先，数据没写才退回事件兜底。
static func resolve_for_event(event_type: String, vfx_id: String = "") -> String:
	if has_vfx(vfx_id.strip_edges()):
		return vfx_id.strip_edges()
	return str(EVENT_DEFAULTS.get(event_type, DEFAULT_VFX))


## 读技能定义里的 vfx 字段；没写或写了表里没有的 id，都返回空串交给回退。
static func vfx_for_skill(def: Dictionary) -> String:
	var vfx_id := str(def.get("vfx", "")).strip_edges()
	return vfx_id if has_vfx(vfx_id) else ""


## 命中反馈的唯一负责人：命中事件解析出的特效只要有配方接管反馈链，就返回它的 id；
## 返回空串表示没人接管，旧路径照旧闪。调用方据此做「只闪一次」的判定。
static func hit_feedback_owner() -> String:
	var vfx_id := resolve_for_event("hit")
	return vfx_id if VfxRecipe.owns_hit_feedback(vfx_id) else ""


static func make(
	vfx_id: String,
	from_global: Vector2,
	to_global: Vector2,
	hit_global: Vector2 = Vector2.INF,
	star: int = 0
) -> VfxEffect:
	var resolved := resolve(vfx_id)
	var effect := VfxEffect.new()
	effect.name = "Vfx_%s" % resolved
	effect.setup(resolved, from_global, to_global, hit_global, star)
	return effect
