extends SceneTree

## 薄壳：调 StageSchema.validate_all()；有错逐条打印并 exit 1，无错打印 ok。
## 用法："$GODOT_BIN" --headless --path . -s scripts/validate_stage_data.gd

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var errors: Array[String] = StageSchema.validate_all()
	if errors.is_empty():
		print("[stage_schema] ok")
		quit(0)
		return
	for err in errors:
		print("[stage_schema] %s" % err)
	print("[stage_schema] %d 个错误" % errors.size())
	quit(1)
