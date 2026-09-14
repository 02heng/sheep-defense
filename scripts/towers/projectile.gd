extends Area2D
class_name Projectile

var target: Node2D
var damage: float = 10.0
var speed: float = 350.0

var dot_damage: float = 0.0
var dot_duration: float = 0.0
var slow_amount: float = 0.0
var slow_duration: float = 0.0
var freeze_chance: float = 0.0
var freeze_duration: float = 0.0
var chain_count: int = 0
var chain_range: float = 0.0
var chained: Array[Node2D] = []
var damage_style: String = "normal"
var apply_burn: bool = false
var apply_poison_pct: bool = false
var apply_lightning_stack: bool = false
var burn_tier: int = 0
var source_stun_duration: float = 0.0

var _trail_timer: float = 0.0
var _effect_type: String = "arrow_trail"
var _hit_vfx: String = ""

func _physics_process(delta):
	if not is_instance_valid(target):
		queue_free()
		return
	var dir := (target.global_position - global_position).normalized()
	global_position += dir * speed * delta
	rotation = dir.angle()
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		var policy := VFXManager.trail_policy()
		_trail_timer = 0.04 * float(policy.get("interval_mult", 1.0))
		if not bool(policy.get("enabled", true)):
			return
		var trail := _effect_type
		if trail in ["arrow_impact_heavy", "apex_arrow_bloom", "fire_hit", "ice_hit", "lightning"]:
			trail = "arrow_trail_fast" if _effect_type == "arrow_trail_fast" else "arrow_trail"
		VFXManager.spawn(
			get_tree().current_scene,
			global_position,
			trail,
			float(policy.get("scale_mult", 1.0))
		)

func _on_body_entered(body: Node2D):
	if not body.is_in_group("wolf") or not body is Wolf:
		return
	_apply_effects(body)
	_spawn_hit_vfx(body.global_position)
	if chain_count > 0:
		_chain_to_nearby(body)
	queue_free()


func _spawn_hit_vfx(hit_pos: Vector2) -> void:
	var parent := get_tree().current_scene
	if _hit_vfx != "":
		VFXManager.spawn(parent, hit_pos, _hit_vfx)
	elif apply_burn or dot_damage > 0:
		VFXManager.spawn(parent, hit_pos, "fire_hit")
	elif slow_amount > 0:
		VFXManager.spawn(parent, hit_pos, "ice_hit")
	elif apply_lightning_stack or chain_count > 0:
		VFXManager.spawn(parent, hit_pos, "lightning")
	else:
		VFXManager.spawn(parent, hit_pos, "arrow_trail", 0.8)

func _apply_effects(wolf: Node2D):
	if wolf is Wolf and (wolf as Wolf).try_evade():
		return
	var w := wolf as Wolf
	if apply_poison_pct:
		w.apply_poison_percent_hit()
	else:
		w.take_damage(damage, damage_style)
	if apply_burn:
		var dps := dot_damage if dot_damage > 0.0 else Data.BURN_DOT_DPS
		var dur := dot_duration if dot_duration > 0.0 else Data.burn_dot_duration_for_tier(burn_tier)
		w.apply_burn_hit(dps, dur, burn_tier)
	elif dot_damage > 0 and not apply_burn:
		# Legacy non-burn DoT fallback
		_apply_dot(w)
	if apply_lightning_stack:
		w.apply_lightning_stack(source_stun_duration if source_stun_duration > 0.0 else Data.LIGHTNING_STUN_DURATION)
	if freeze_chance > 0.0 and randf() < freeze_chance:
		w.freeze(freeze_duration if freeze_duration > 0.0 else 1.0)
	elif slow_amount > 0:
		w.slow(slow_amount, slow_duration)

func _apply_dot(wolf: Node2D):
	VFXManager.spawn(get_tree().current_scene, wolf.global_position, "fire_hit", 0.6)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = false
	var ticks := int(dot_duration)
	var tick_count := 0
	timer.timeout.connect(func():
		tick_count += 1
		if tick_count > ticks or not is_instance_valid(wolf):
			timer.queue_free()
			return
		wolf.take_damage(dot_damage, "fire")
	)
	wolf.add_child(timer)
	timer.start()

func _chain_to_nearby(origin: Node2D):
	chained.append(origin)
	var remaining := chain_count
	for wolf in get_tree().get_nodes_in_group("wolf"):
		if remaining <= 0:
			break
		if wolf in chained or not is_instance_valid(wolf):
			continue
		if wolf.global_position.distance_to(origin.global_position) <= chain_range:
			chained.append(wolf)
			if wolf is Wolf and (wolf as Wolf).try_evade():
				continue
			(wolf as Wolf).take_damage(damage * 0.6, "lightning")
			if apply_lightning_stack:
				(wolf as Wolf).apply_lightning_stack(source_stun_duration if source_stun_duration > 0.0 else Data.LIGHTNING_STUN_DURATION)
			VFXManager.spawn(get_tree().current_scene, wolf.global_position, "lightning", 0.8)
			remaining -= 1
