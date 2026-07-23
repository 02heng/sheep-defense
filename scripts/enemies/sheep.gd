extends Area2D
class_name Sheep

var initial_position: Vector2
var home_parent: Node = null

@onready var sprite: Sprite2D = $Sprite2D

func _ready():
	add_to_group("sheep")
	home_parent = get_parent()
	initial_position = global_position
	GameManager.sheep = self
	GameManager.sheep_grabbed_update.connect(_on_sheep_grabbed)
	if sprite:
		sprite.scale = Vector2(0.55, 0.55)


func take_damage(_amount: float) -> void:
	pass


func on_carried() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)


func attach_to_carrier(carrier: Node2D) -> void:
	## Called deferred from wolf.grab_sheep to avoid physics flush errors.
	if carrier == null or not is_instance_valid(carrier):
		return
	if get_parent() == carrier:
		position = Vector2(0, -20)
		on_carried()
		return
	reparent(carrier)
	position = Vector2(0, -20)
	on_carried()


func return_to_pen() -> void:
	if not is_inside_tree():
		return
	var target_parent: Node = home_parent if home_parent and is_instance_valid(home_parent) else get_tree().current_scene
	if get_parent() != target_parent:
		reparent(target_parent)
	global_position = initial_position
	call_deferred("restore_after_carry")


func restore_after_carry() -> void:
	if not is_inside_tree():
		return
	set_deferred("monitoring", true)
	set_deferred("monitorable", true)
	visible = true
	if sprite:
		sprite.modulate = Color.WHITE


func reset_position() -> void:
	return_to_pen()


func _on_sheep_grabbed(grabbed: bool) -> void:
	if grabbed:
		var tween := create_tween()
		tween.set_loops(4)
		tween.tween_property(sprite, "modulate", Color(1.0, 0.6, 0.6), 0.2)
		tween.tween_property(sprite, "modulate", Color.WHITE, 0.2)
	else:
		if sprite:
			sprite.modulate = Color.WHITE
