extends Node2D
class_name DamageNumber


static func spawn(parent: Node, world_pos: Vector2, amount: float, critical: bool = false) -> void:
	if parent == null:
		return
	var node := DamageNumber.new()
	parent.add_child(node)
	node.global_position = world_pos + Vector2(randf_range(-8, 8), -12)
	node._play(amount, critical)


func _play(amount: float, critical: bool) -> void:
	z_index = 30
	var label := Label.new()
	label.text = str(int(round(amount)))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 18 if critical else 14)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2) if critical else Color(1, 1, 1))
	label.position = Vector2(-16, -8)
	add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", global_position + Vector2(0, -36), 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.15)
	tween.chain().tween_callback(queue_free)
