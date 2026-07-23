extends Area2D
class_name Cannonball

var target: Node2D
var damage: float = 25.0
var speed: float = 250.0
var splash_radius: float = 60.0
var create_cloud: bool = false
var cloud_damage: float = 0.0
var cloud_duration: float = 0.0
var cloud_radius: float = 0.0
var stun_chance: float = 0.0
var stun_duration: float = 0.0
var impact_vfx: String = ""
var slow_amount: float = 0.0
var slow_duration: float = 0.0
var freeze_chance: float = 0.0
var freeze_duration: float = 0.0
var dot_damage: float = 0.0
var dot_duration: float = 0.0
var chain_count: int = 0
var chain_range: float = 0.0
var _effect_type: String = ""

func _physics_process(delta):
	if not is_instance_valid(target):
		queue_free()
		return
	var dir := (target.global_position - global_position).normalized()
	global_position += dir * speed * delta

func _on_body_entered(_body: Node2D):
	_explode()
	queue_free()

func _explode():
	var hit_pos := global_position
	var parent := get_tree().current_scene
	if impact_vfx != "":
		VFXManager.spawn(parent, hit_pos, impact_vfx, splash_radius / 60.0)
	elif stun_duration > 0:
		VFXManager.spawn(parent, hit_pos, "shock", splash_radius / 60.0)
	elif create_cloud:
		VFXManager.spawn(parent, hit_pos, "poison_cloud", splash_radius / 60.0)
	else:
		VFXManager.spawn(parent, hit_pos, "explosion", splash_radius / 60.0)
	for wolf in get_tree().get_nodes_in_group("wolf"):
		if not wolf is Wolf or wolf.state == Wolf.WolfState.DEAD:
			continue
		if wolf.global_position.distance_to(hit_pos) <= splash_radius:
			if wolf.try_evade():
				continue
			wolf.take_damage(damage)
			if stun_duration > 0.0:
				var chance := stun_chance if stun_chance > 0.0 else 1.0
				if randf() < chance:
					wolf.stun(stun_duration)
			elif freeze_chance > 0.0 and randf() < freeze_chance:
				wolf.freeze(freeze_duration if freeze_duration > 0.0 else 1.0)
			elif slow_amount > 0.0:
				wolf.slow(slow_amount, slow_duration)
			if dot_damage > 0.0 and dot_duration > 0.0:
				_apply_dot(wolf)
	if create_cloud:
		_place_cloud(hit_pos)

func _place_cloud(pos: Vector2):
	var cloud := Area2D.new()
	cloud.collision_layer = 0
	cloud.collision_mask = 2  # detect wolves on layer 2
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = cloud_radius
	cloud.add_child(col)
	cloud.global_position = pos
	get_tree().current_scene.add_child(cloud)

	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.one_shot = false
	var elapsed := 0.0
	timer.timeout.connect(func():
		elapsed += 0.5
		if elapsed > cloud_duration or not is_instance_valid(cloud):
			if is_instance_valid(cloud):
				cloud.queue_free()
			return
		for body in cloud.get_overlapping_bodies():
			if body.is_in_group("wolf"):
				body.take_damage(cloud_damage)
	)
	cloud.add_child(timer)
	timer.start()


func _apply_dot(wolf: Node) -> void:
	if not is_instance_valid(wolf):
		return
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = false
	var ticks := int(dot_duration)
	var counter: Array = [0]
	timer.timeout.connect(func():
		counter[0] += 1
		if counter[0] > ticks or not is_instance_valid(wolf):
			timer.queue_free()
			return
		wolf.take_damage(dot_damage)
	)
	wolf.add_child(timer)
	timer.start()
