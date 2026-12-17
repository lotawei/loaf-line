class_name SkillVfxTells
extends RefCounted

## 3★ 机制告诉：范围池 / 二段弧 / 邻格连线 / 护盾层叠。
## 只读事件里的 side/slot 与调用方给的星级；不改 sim 数值。
## 返回反馈指令数组（kind=vfx_tell / target_glow），由 battle_feed / playback 播放。

const STAR3 := 3

## skill_id → 告诉规格
## kind: dual_arc | row_pool | adj_link | shield_stack
## dual_arc 不换主特效：在各自的新元素主特效（湿毛巾=斜向水弧）之外再叠一道 dual_slash 当第二刀，
## 这样 3★ 既保留 1/2★ 的主特效家族，又读得出「来回甩两次」。
const TELLS := {
	"wet_towel": {"kind": "dual_arc", "vfx": "dual_slash"},
	"yawn": {"kind": "row_pool", "vfx": "tell_row_pool", "row": "enemy_front"},
	"chorus_distract": {"kind": "row_pool", "vfx": "tell_row_pool", "row": "enemy_front"},
	"lay_flat": {"kind": "adj_link", "vfx": "tell_adj_link"},
	"share_treat": {"kind": "adj_link", "vfx": "tell_adj_link"},
	"sacrifice_shield": {"kind": "shield_stack", "vfx": "shield_stack"},
	"tail_guard": {"kind": "shield_stack", "vfx": "shield_stack"},
	"link_water": {"kind": "adj_link", "vfx": "link_beam"},
}


static func has_tell(skill_id: String) -> bool:
	return TELLS.has(skill_id.strip_edges())


## 3★ 时若该技能用「换主特效」表达机制（覆盖 id），返回覆盖 id；否则空串。
## 现状：没有任何技能再走「换主特效」——wet_towel 3★ 改为追加第二刀（append_cmds 的 dual_arc），
## 主特效仍是 data/skills 里声明的新元素配方。保留接口给 VfxPlayer 调用。
static func override_vfx(_skill_id: String, _star: int) -> String:
	return ""


static func append_cmds(cmds: Array, ev: Dictionary, skill_id: String, star: int) -> void:
	if star < STAR3:
		return
	var key := skill_id.strip_edges()
	if not TELLS.has(key):
		return
	var spec: Dictionary = TELLS[key]
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	var tell_kind := str(spec.get("kind", ""))
	match tell_kind:
		"dual_arc":
			## 主特效照旧（新元素配方），这里额外叠一道 dual_slash 当第二刀 + 目标闪一下。
			var target := _front_target(side, slot)
			var target_side := int(target[0])
			var target_slot := int(target[1])
			(
				cmds
				. append(
					{
						"kind": "vfx_tell",
						"vfx": str(spec.get("vfx", "dual_slash")),
						"side": side,
						"slot": slot,
						"target_side": target_side,
						"target_slot": target_slot,
						"star": star,
						"tell": "dual_arc",
					}
				)
			)
			(
				cmds
				. append(
					{
						"kind": "target_glow",
						"side": target_side,
						"slot": target_slot,
						"frames": 2,
					}
				)
			)
		"row_pool":
			for cell in _front_row_cells(side):
				(
					cmds
					. append(
						{
							"kind": "target_glow",
							"side": int(cell[0]),
							"slot": int(cell[1]),
							"frames": 3,
						}
					)
				)
			(
				cmds
				. append(
					{
						"kind": "vfx_tell",
						"vfx": str(spec.get("vfx", "tell_row_pool")),
						"side": side,
						"slot": slot,
						"target_side": _other_side(side),
						"target_slot": Board.Slot.FRONT_LEFT,
						"star": star,
						"tell": "row_pool",
					}
				)
			)
		"adj_link":
			for cell in VfxTargeting.preference_order(side, slot, "adjacent_needy"):
				var adj_side := int(cell[0])
				var adj_slot := int(cell[1])
				(
					cmds
					. append(
						{
							"kind": "vfx_tell",
							"vfx": str(spec.get("vfx", "tell_adj_link")),
							"side": side,
							"slot": slot,
							"target_side": adj_side,
							"target_slot": adj_slot,
							"star": star,
							"tell": "adj_link",
						}
					)
				)
				cmds.append(
					{"kind": "target_glow", "side": adj_side, "slot": adj_slot, "frames": 2}
				)
		"shield_stack":
			(
				cmds
				. append(
					{
						"kind": "vfx_tell",
						"vfx": str(spec.get("vfx", "shield_stack")),
						"side": side,
						"slot": slot,
						"target_side": side,
						"target_slot": slot,
						"star": star,
						"tell": "shield_stack",
					}
				)
			)
		_:
			pass


static func _front_row_cells(actor_side: int) -> Array:
	var enemy := _other_side(actor_side)
	return [[enemy, Board.Slot.FRONT_LEFT], [enemy, Board.Slot.FRONT_RIGHT]]


## 二段弧第二刀打哪：按「敌方前排」偏好顺序取首选格（与湿毛巾的 enemy_front 对齐）。
static func _front_target(actor_side: int, actor_slot: int) -> Array:
	var order := VfxTargeting.preference_order(actor_side, actor_slot, "enemy_front")
	if order.is_empty():
		return [_other_side(actor_side), Board.Slot.FRONT_LEFT]
	return order[0]


static func _other_side(side: int) -> int:
	return 1 if side == 0 else 0
