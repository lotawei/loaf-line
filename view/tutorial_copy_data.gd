class_name TutorialCopyData
extends RefCounted

## 新手引导的数据 / 文案块：读表、内置兜底步骤、步骤合并与索引、文案本地化与 {rounds} 格式化。
## 原样从 view/tutorial_overlay.gd 迁出（行为零变化）。
## 全 static，`host` 为 TutorialOverlay 实例：动态读写 `_demo` / `_steps` / `_step_by_id` /
## `_dim_alpha` / `_bubble_min_width`（不写具体类型以避免 class_name 循环引用，
## 同 view/codex_units_parts.gd / view/synergy_detail_card.gd）。
## tutorial_overlay.gd 保留同名薄委托，调用路径不变。

const DATA_PATH := "res://data/ui/tutorial.json"


static func load_data(host) -> void:
	var data: Dictionary = default_data()
	if GameAssets.exists(DATA_PATH):
		var parsed: Dictionary = GameAssets.json(DATA_PATH)
		if not parsed.is_empty():
			data = parsed
		else:
			push_warning("TutorialOverlay: %s 不是合法 JSON，使用内置引导步骤" % DATA_PATH)
	else:
		push_warning("TutorialOverlay: 缺少 %s，使用内置引导步骤" % DATA_PATH)
	var dim: Variant = data.get("dim_alpha", 0.5)
	if dim is int or dim is float:
		host._dim_alpha = clampf(float(dim), 0.0, 0.9)
	var min_w: Variant = data.get("bubble_min_width", 420.0)
	if min_w is int or min_w is float:
		host._bubble_min_width = maxf(float(min_w), 120.0)
	host._steps.clear()
	host._step_by_id.clear()
	var raw_steps: Variant = data.get("steps", [])
	if not (raw_steps is Array):
		return
	for entry in raw_steps:
		if not (entry is Dictionary):
			continue
		var step: Dictionary = entry
		var id := str(step.get("id", ""))
		if id == "" or host._step_by_id.has(id):
			continue
		host._steps.append(step)
		host._step_by_id[id] = step


static func default_data() -> Dictionary:
	return {
		"dim_alpha": 0.5,
		"bubble_min_width": 420,
		"steps":
		[
			{
				"id": "buy",
				"kicker": "第 1 步 / 共 4 步",
				"text": "点一张货架上的棋子卡，买下它",
				"placement": "above",
			},
			{
				"id": "deploy",
				"kicker": "第 2 步 / 共 4 步",
				"text": "点「一键上阵」，让它上棋盘",
				"placement": "above",
			},
			{
				"id": "battle",
				"kicker": "第 3 步 / 共 4 步",
				"text": "点「开始本回合」开战",
				"placement": "above",
				"stages":
				{
					"event_pending": {"text": "先点「跳过」或「接受」处理事件"},
					"shop_go": {"text": "点「开始本回合」开战"},
				},
			},
			{
				"id": "explain",
				"kicker": "第 4 步 / 共 4 步",
				"text": "赢了挣金币，输了掉 1 心\n撑过 {rounds} 回合就通关！",
				"hint": "点任意处继续",
				"placement": "below",
			},
		],
	}


static func localized_copy(step: Dictionary, copy: Dictionary, stage_key: String) -> Dictionary:
	## 引导步骤文案走数据内容文本覆写：tutorial.<step_id>.kicker|text|hint；
	## battle 分阶段 id 为 tutorial.battle.<stage_key>.<field>（缺译回退步骤基础文本，再回退原文）。
	var out := copy.duplicate()
	var step_id := str(step.get("id", ""))
	if step_id == "":
		return out
	var sub_id := ""
	if step_id == "battle" and stage_key != "":
		sub_id = step_id + "." + stage_key
	for field in ["kicker", "text", "hint"]:
		if not out.has(field):
			continue
		var raw := str(out.get(field, ""))
		if raw == "":
			continue
		var text := raw
		if sub_id != "" and I18n.has_content("tutorial", sub_id, field):
			text = I18n.content_text("tutorial", sub_id, field, raw)
		else:
			text = I18n.content_text("tutorial", step_id, field, raw)
		out[field] = text
	return out


static func format_copy(host, text: String) -> String:
	## 文案占位符 {rounds} = 本关通关所需胜场（关卡 rounds.length），引导不写死回合数。
	if text.find("{rounds}") < 0:
		return text
	var round_cap := 0
	var demo: Node = host._demo
	if demo != null and demo._run != null:
		round_cap = int(demo._run.snapshot().get("wins_to_clear", 0))
	if round_cap <= 0:
		var stage: Dictionary = StageCatalog.new().load_run_stage(StageTables.DEFAULT_STAGE_ID)
		var rounds: Variant = stage.get("rounds", [])
		if typeof(rounds) == TYPE_ARRAY:
			round_cap = (rounds as Array).size()
	return text.replace("{rounds}", str(maxi(round_cap, 1)))


static func index_of(host, step_id: String) -> int:
	var steps: Array = host._steps
	for i in steps.size():
		var step: Dictionary = steps[i]
		if str(step.get("id", "")) == step_id:
			return i
	return -1


static func last_step_id(host) -> String:
	var steps: Array = host._steps
	if steps.is_empty():
		return ""
	return str((steps[steps.size() - 1] as Dictionary).get("id", ""))


static func merged_step(step: Dictionary, override: Dictionary) -> Dictionary:
	var merged: Dictionary = step.duplicate()
	for key in override.keys():
		merged[key] = override[key]
	return merged
