extends Node2D
class_name DamageNumber

## Only burn-kill execute (斩) feedback is shown — no floating damage amounts.

const EXECUTE_ZHAN_PATH := "res://assets/sprites/ui/execute_zhan.png"

static var _execute_tex: Texture2D


static func spawn(parent: Node, world_pos: Vector2, amount: float, style: Variant = "normal") -> void:
	if parent == null:
		return
	var style_key := "normal"
	if typeof(style) == TYPE_BOOL:
		style_key = "critical" if style else "normal"
	else:
		style_key = str(style)
	# Suppress all non-execute floating text.
	if style_key != "execute":
		return
	var node := DamageNumber.new()
	parent.add_child(node)
	node.global_position = world_pos + Vector2(randf_range(-8, 8), -18)
	node._play_execute()


static func _execute_zhan_tex() -> Texture2D:
	if _execute_tex != null:
		return _execute_tex
	if ResourceLoader.exists(EXECUTE_ZHAN_PATH):
		_execute_tex = load(EXECUTE_ZHAN_PATH)
	return _execute_tex


func _play_execute() -> void:
	z_index = 30
	var root := Node2D.new()
	add_child(root)

	var tex := _execute_zhan_tex()
	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = true
		spr.scale = Vector2(1.05, 1.05)
		root.add_child(spr)
	else:
		# Fallback if asset missing — still no damage number.
		var zhan := Label.new()
		zhan.text = "斩"
		zhan.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var sys := SystemFont.new()
		sys.font_names = PackedStringArray(["Microsoft YaHei UI", "微软雅黑", "SimHei"])
		sys.font_weight = 900
		zhan.add_theme_font_override("font", sys)
		zhan.add_theme_font_size_override("font_size", 22)
		zhan.add_theme_color_override("font_color", Color(0.95, 0.12, 0.1))
		zhan.add_theme_color_override("font_outline_color", Color(1, 1, 1, 1))
		zhan.add_theme_constant_override("outline_size", 4)
		zhan.position = Vector2(-14, -16)
		root.add_child(zhan)

	_animate_pop(root, -40.0, 1.18)


func _animate_pop(target: CanvasItem, rise: float, pop_scale: float) -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position", global_position + Vector2(randf_range(-6, 6), rise), 0.75)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if target is Node2D:
		tween.tween_property(target, "scale", Vector2(pop_scale, pop_scale), 0.12)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif target is Control:
		tween.tween_property(target, "scale", Vector2(pop_scale, pop_scale), 0.12)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "modulate:a", 0.0, 0.5).set_delay(0.22)
	tween.chain().tween_callback(queue_free)
