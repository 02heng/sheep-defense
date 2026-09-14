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
var _trail_vfx: String = "cannon_trail"
var _trail_scale: float = 0.45
var _trail_timer: float = 0.0
var apply_poison_pct: bool = false
var apply_burn: bool = false
var apply_lightning_stack: bool = false
var burn_tier: int = 0
var damage_style: String = "normal"
const TRAIL_INTERVAL := 0.05
const IMPACT_SCALE_MULT := 0.95
const IMPACT_SCALE_MIN := 0.75


func _physics_process(delta):
	if not is_instance_valid(target):
		queue_free()
		return
	var dir := (target.global_position - global_position).normalized()
	global_position += dir * speed * delta
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		var policy := VFXManager.trail_policy()
		_trail_timer = TRAIL_INTERVAL * float(policy.get("interval_mult", 1.0))
		if bool(policy.get("enabled", true)):
			_spawn_trail(float(policy.get("scale_mult", 1.0)))


func _spawn_trail(scale_mult: float = 1.0) -> void:
	var parent := get_tree().current_scene
	if parent == null or _trail_vfx == "":
		return
	VFXManager.spawn(parent, global_position, _trail_vfx, _trail_scale * scale_mult)


func _on_body_entered(_body: Node2D):
	_explode()
	queue_free()


func _impact_scale() -> float:
	return maxf(splash_radius / 60.0 * IMPACT_SCALE_MULT, IMPACT_SCALE_MIN)


func _explode():
	var hit_pos := global_position
	var parent := get_tree().current_scene
	var blast := _impact_scale()
	if impact_vfx != "":
		VFXManager.spawn(parent, hit_pos, impact_vfx, blast)
	elif stun_duration > 0:
		VFXManager.spawn(parent, hit_pos, "shock", blast)
	elif create_cloud:
		VFXManager.spawn(parent, hit_pos, "poison_cloud", blast)
	else:
		VFXManager.spawn(parent, hit_pos, "explosion", blast)
	var splash_r2 := splash_radius * splash_radius
	for wolf in get_tree().get_nodes_in_group("wolf"):
		if not wolf is Wolf or wolf.state == Wolf.WolfState.DEAD:
			continue
		if wolf.global_position.distance_squared_to(hit_pos) > splash_r2:
			continue
		if wolf.try_evade():
			continue
		var w := wolf as Wolf
		if apply_poison_pct:
			w.apply_poison_percent_hit()
		else:
			w.take_damage(damage, damage_style)
		if apply_burn:
			w.apply_burn_hit(
				dot_damage if dot_damage > 0.0 else Data.BURN_DOT_DPS,
				dot_duration if dot_duration > 0.0 else Data.burn_dot_duration_for_tier(burn_tier),
				burn_tier
			)
		if apply_lightning_stack:
			w.apply_lightning_stack(stun_duration if stun_duration > 0.0 else Data.LIGHTNING_STUN_DURATION)
		elif stun_duration > 0.0 and stun_chance > 0.0:
			# Legacy non-stack stun (should be rare after overhaul)
			if randf() < stun_chance:
				w.stun(stun_duration)
		elif freeze_chance > 0.0 and randf() < freeze_chance:
			w.freeze(freeze_duration if freeze_duration > 0.0 else 1.0)
		elif slow_amount > 0.0:
			w.slow(slow_amount, slow_duration)
	if create_cloud:
		_place_cloud(hit_pos)


func _place_cloud(pos: Vector2) -> void:
	# body_entered runs during physics flush — defer scene changes so Area2D
	# monitoring is not toggled mid-query. Lambda (not self) so this survives queue_free().
	var parent := get_tree().current_scene
	if parent == null:
		return
	var radius := cloud_radius
	var duration := cloud_duration
	(func() -> void:
		if not is_instance_valid(parent):
			return
		var cloud := Area2D.new()
		cloud.collision_layer = 0
		cloud.collision_mask = 2  # detect wolves on layer 2
		var col := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = radius
		col.shape = shape
		cloud.add_child(col)
		parent.add_child(cloud)
		cloud.global_position = pos

		var timer := Timer.new()
		timer.wait_time = 0.5
		timer.one_shot = false
		var elapsed := 0.0
		timer.timeout.connect(func():
			elapsed += 0.5
			if elapsed > duration or not is_instance_valid(cloud):
				if is_instance_valid(cloud):
					cloud.queue_free()
				return
			for body in cloud.get_overlapping_bodies():
				if body is Wolf and body.state != Wolf.WolfState.DEAD:
					(body as Wolf).apply_poison_percent_hit()
		)
		cloud.add_child(timer)
		timer.start()
	).call_deferred()
