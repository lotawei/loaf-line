class_name RunDemoGestures
extends RefCounted

## run_demo 布阵「先点再点」解析：只产出意图，不改规则、不碰节点。


static func resolve_field_press(
	selected_bench: int, selected_field: int, slot: int, occupied: bool
) -> Dictionary:
	if selected_bench >= 0:
		return {"op": "place_bench", "bench": selected_bench, "slot": slot}
	if selected_field >= 0:
		if selected_field == slot:
			return {"op": "clear"}
		if occupied:
			return {"op": "swap", "from": selected_field, "to": slot}
		return {"op": "move", "from": selected_field, "to": slot}
	if occupied:
		return {"op": "select_field", "slot": slot}
	return {"op": "none"}


static func resolve_bench_piece_press(index: int) -> Dictionary:
	return {"op": "select_bench", "bench": index}


static func resolve_bench_empty_press(selected_field: int) -> Dictionary:
	if selected_field < 0:
		return {"op": "none"}
	return {"op": "recall", "slot": selected_field}


static func preferred_row_hint(catalog: UnitCatalog, unit_id: String) -> String:
	var def := catalog.get_unit(unit_id)
	match str(def.get("preferred_row", "")):
		"front":
			return I18n.t("enum.row.front")
		"mid":
			return I18n.t("enum.row.mid")
		"back":
			return I18n.t("enum.row.back")
		_:
			return ""
