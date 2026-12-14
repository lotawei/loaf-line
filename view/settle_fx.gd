class_name SettleFx
extends RefCounted

## 结算入场表现：卡片弹入 + 标题弹性放大 + 星芒外飞。
## 从 run_demo 里抽出来，避免主 UI 脚本继续膨胀。

const STAR_COUNT := 8
const STAR_SIZE := 52.0
const STAR_TRAVEL := 150.0


static func play(parent: Control, card: Control, title: Label, won: bool) -> void:
	if card == null:
		return
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2(0.86, 0.86)
	card.modulate = Color(1, 1, 1, 0)
	var tw := parent.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(
		Tween.EASE_OUT
	)
	tw.tween_property(card, "modulate:a", 1.0, 0.18)
	if title != null:
		title.pivot_offset = title.size * 0.5
		title.scale = Vector2(0.6, 0.6)
		var tw2 := parent.create_tween()
		(
			tw2
			. tween_property(title, "scale", Vector2.ONE, 0.5)
			. set_delay(0.08)
			. set_trans(Tween.TRANS_ELASTIC)
			. set_ease(Tween.EASE_OUT)
		)
	if not won:
		return
	for i in STAR_COUNT:
		_spawn_star(parent, card, i)


static func _spawn_star(parent: Control, card: Control, index: int) -> void:
	var star := TextureRect.new()
	star.texture = UiArt.hit_spark()
	star.size = Vector2(STAR_SIZE, STAR_SIZE)
	star.custom_minimum_size = star.size
	star.pivot_offset = star.size * 0.5
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var center := card.get_global_rect().get_center() - parent.global_position
	star.position = center - star.size * 0.5
	star.scale = Vector2(0.35, 0.35)
	parent.add_child(star)
	var angle := TAU * float(index) / float(STAR_COUNT) + 0.25
	var dist := STAR_TRAVEL + 46.0 * float(index % 2)
	var target := star.position + Vector2(cos(angle), sin(angle)) * dist
	var tw := parent.create_tween().set_parallel(true)
	tw.tween_property(star, "position", target, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)
	tw.tween_property(star, "scale", Vector2.ONE * 1.15, 0.42)
	tw.tween_property(star, "modulate:a", 0.0, 0.6).set_delay(0.18)
	tw.chain().tween_callback(star.queue_free)
