class_name VfxRecipeQuery
extends RefCounted

## 特效配方的校验与查询块：结构校验、时长/命中偏移、余韵/主击层查询。
## 由 `VfxRecipe` 原样迁出（函数体与拆分前逐字节一致），全 static 纯函数、
## 入参只有字典/数值/字符串，不碰节点、不反向引用 `VfxRecipe`；可前向依赖叶子 helper `VfxRecipeNorm`。
## `KINDS`/`BLENDS`/`EASES`/`RESIDUE_KINDS` 真值在这里，`VfxRecipe` 留 const 别名保持外部读法不变。

const LAYER_LIFE_MIN_MS := VfxRecipeNorm.LAYER_LIFE_MIN_MS
const LAYER_LIFE_MAX_MS := VfxRecipeNorm.LAYER_LIFE_MAX_MS
const MAX_IMPACT_OFFSET_Y := VfxRecipeNorm.MAX_IMPACT_OFFSET_Y
const BLEND_ADD := VfxRecipeNorm.BLEND_ADD
const BLEND_MIX := "mix"
const BLENDS := [BLEND_ADD, BLEND_MIX]
const EASES := ["linear", "out_quad", "out_cubic", "in_out_quad"]
## 层的画法：刀身 / 命中闪光 / 残留 / 星芒射线 / 上浮颗粒 / 弧段（护盾半环）
## + 软光池 / 连线 / 诅咒标记
## + 语义图元：音符 / 云团 / 水滴 / 十字 / 折线 / 穹顶 / 厚楔（战斗大类可辨）
## + 元素系：火舌 / 火星 / 冰晶 / 霜环 / 水波 / 水花 / 烟团 / 毒雾 / 气泡 / 眩晕 / 薄雾
const KINDS := [
	"blade",
	"flash",
	"residue",
	"burst",
	"mote",
	"ring",
	"pool",
	"link",
	"mark",
	"note",
	"cloud",
	"droplet",
	"plus",
	"bolt",
	"dome",
	"wedge",
	"flame",
	"ember",
	"shard",
	"frost_ring",
	"ripple",
	"splash",
	"smoke",
	"miasma",
	"bubble",
	"dizzy",
	"mist",
]
## 余韵层：主击层落定后仍留在命中点 / 地面上的形态（水波 / 水洼 / 残烟 / 毒池 / 星圈 /
## 霜环 / 余烬 / 标记 / 残影）。每个技能至少一层，且结束时间要晚于主击层（见 skill-cast Phase 2）。
const RESIDUE_KINDS := [
	"pool",
	"ripple",
	"smoke",
	"mist",
	"bubble",
	"dizzy",
	"ring",
	"frost_ring",
	"mark",
	"ember",
	"residue",
]


## 结构校验：层数、层的种类、时长区间、错拍非负、混合模式与颜色认得出。
static func is_valid_recipe(raw: Dictionary) -> bool:
	var layers: Variant = raw.get("layers", [])
	if typeof(layers) != TYPE_ARRAY:
		return false
	var list: Array = layers
	if list.is_empty():
		return false
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var layer: Dictionary = entry
		if not KINDS.has(str(layer.get("kind", ""))):
			return false
		if not BLENDS.has(str(layer.get("blend", BLEND_ADD))):
			return false
		if not EASES.has(str(layer.get("ease", "out_quad"))):
			return false
		var life := int(layer.get("life_ms", 0))
		if life < LAYER_LIFE_MIN_MS or life > LAYER_LIFE_MAX_MS:
			return false
		if int(layer.get("start_ms", 0)) < 0:
			return false
		if layer.has("color") and not VfxRecipeNorm._is_color(layer["color"]):
			return false
	return true


## 总时长至少覆盖最后一层的结束时间，配方写短了也不截断画面。
static func total_ms(recipe: Dictionary) -> int:
	var total := int(recipe.get("total_ms", 0))
	for layer in recipe.get("layers", []):
		total = maxi(total, int(layer.get("start_ms", 0)) + int(layer.get("life_ms", 0)))
	return total


## 命中圆心的下移量：光圈要避开角色脸部，但必须和光束终点同一点。
## 表现层只认这一个数——圆心与光束终点各挪一次，绝不允许只挪一边。
static func impact_offset_y(recipe: Dictionary) -> float:
	var impact: Variant = recipe.get("impact", {})
	if typeof(impact) != TYPE_DICTIONARY:
		return 0.0
	return clampf(float(impact.get("offset_y", 0.0)), -MAX_IMPACT_OFFSET_Y, MAX_IMPACT_OFFSET_Y)


static func end_ms(layer: Dictionary) -> int:
	return int(layer.get("start_ms", 0)) + int(layer.get("life_ms", 0))


## 该层是不是余韵层：只认 kind 闭集，数据驱动。
static func is_residue_layer(layer: Dictionary) -> bool:
	return RESIDUE_KINDS.has(str(layer.get("kind", "")))


static func residue_layers(recipe: Dictionary) -> Array:
	var out: Array = []
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and is_residue_layer(entry):
			out.append(entry)
	return out


## 余韵层最晚结束时间（ms）；没有余韵层返回 0。
static func residue_end_ms(recipe: Dictionary) -> int:
	var best := 0
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and is_residue_layer(entry):
			best = maxi(best, end_ms(entry))
	return best


## 主击层（非余韵 kind）最晚结束时间（ms）；全是余韵 kind 时返回 0。
static func main_end_ms(recipe: Dictionary) -> int:
	var best := 0
	for entry in recipe.get("layers", []):
		if typeof(entry) == TYPE_DICTIONARY and not is_residue_layer(entry):
			best = maxi(best, end_ms(entry))
	return best


## 主击层结束后余韵还留多久（ms）；<= 0 表示余韵被主击层压住。
static func residue_tail_ms(recipe: Dictionary) -> int:
	return residue_end_ms(recipe) - main_end_ms(recipe)
