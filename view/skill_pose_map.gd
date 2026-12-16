class_name SkillPoseMap
extends RefCounted

## 池内技能出手时的姿态 / 贴花映射：纯 view 表，不改 sim。
## 返回 {pose?, decal?, frames}；未知技能返回空字典（安全跳过）。

const DEFAULT_FRAMES := 3

## skill_id → {pose, decal, frames}
const MAP := {
	"yawn": {"pose": "yawn", "decal": "yawn_cloud", "frames": 3},
	"share_treat": {"pose": "share_fish", "frames": 2},
	"tail_guard": {"pose": "tail_guard", "frames": 3},
	"chorus_distract": {"pose": "sing", "decal": "notes", "frames": 3},
	"wet_towel": {"pose": "swing_towel", "frames": 2},
	"play_dead": {"pose": "belly_up", "frames": 3},
	"blend_in": {"pose": "hide", "frames": 3},
	"lay_flat": {"pose": "belly_up", "frames": 3},
	"curse_envy": {"pose": "sing", "decal": "curse_mark", "frames": 3},
	"sacrifice_shield": {"pose": "tail_guard", "frames": 3},
	"head_in_sand": {"pose": "hide", "decal": "sand", "frames": 3},
	"learned_helplessness": {"pose": "yawn", "decal": "yawn_cloud", "frames": 2},
	"fool_immunity": {"pose": "share_fish", "frames": 2},
	"over_work": {"pose": "swing_towel", "frames": 2},
	"link_water": {"pose": "share_fish", "frames": 2},
	"karma_debt": {"pose": "sing", "decal": "curse_mark", "frames": 2},
	"fortune": {"pose": "share_fish", "frames": 2},
	"enlighten": {"pose": "tail_guard", "frames": 2},
	"blur_counter": {"pose": "hide", "frames": 2},
	"hoard_charge": {"pose": "share_fish", "frames": 2},
	"misstep_swing": {"pose": "swing_towel", "frames": 2},
	"last_man": {"pose": "swing_towel", "frames": 2},
	"extra_step": {"pose": "swing_towel", "frames": 2},
	"still_counter": {"pose": "hide", "frames": 2},
}


static func entry_for(skill_id: String) -> Dictionary:
	var key := skill_id.strip_edges()
	if not MAP.has(key):
		return {}
	return MAP[key]


static func append_cmds(cmds: Array, ev: Dictionary, skill_id: String) -> void:
	var entry := entry_for(skill_id)
	if entry.is_empty():
		return
	var side := int(ev.get("side", 0))
	var slot := int(ev.get("slot", 0))
	var frames := int(entry.get("frames", DEFAULT_FRAMES))
	if entry.has("decal"):
		cmds.append({"kind": "decal", "decal": str(entry["decal"]), "side": side, "slot": slot})
	if entry.has("pose"):
		(
			cmds
			. append(
				{
					"kind": "pose",
					"side": side,
					"slot": slot,
					"pose": str(entry["pose"]),
					"frames": frames,
				}
			)
		)
