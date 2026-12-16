class_name SkillVfxTells
extends RefCounted

## 3★ 机制告诉：范围池 / 二段弧 / 邻格连线 / 护盾层叠。
## 只读事件里的 side/slot 与调用方给的星级；不改 sim 数值。
## 返回反馈指令数组（kind=vfx_tell / target_glow），由 battle_feed / playback 播放。

const STAR3 := 3

## skill_id → 告诉规格
## kind: dual_arc | row_pool | adj_link | shield_stack
## dual_arc 不另播一层：由 override_vfx() 把主特效换成 dual_slash，避免与湿毛巾底弧叠三刀。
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


## 3★ 时若该技能用「换主特效」表达机制（如二段弧），返回覆盖 id；否则空串。
static func override_vfx(skill_id: String, star: int) -> String:
	if star < STAR3:
		return ""
	var key := skill_id.strip_edges()
	if not TELLS.has(key):
		return ""
	var spec: Dictionary = TELLS[key]
	if str(spec.get("kind", "")) != "dual_arc":
		return ""
	var vfx_id := str(spec.get("vfx", "")).strip_edges()
	return vfx_id if VfxLibrary.has_vfx(vfx_id) else ""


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
			## 主特效已由 override_vfx 换成 dual_slash；这里只给目标一闪提示二段。
			cmds.append({"kind": "target_glow", "side": side, "slot": slot, "frames": 2})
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


static func _other_side(side: int) -> int:
	return 1 if side == 0 else 0
