extends CharacterBody2D
class_name Wolf

enum WolfState { SEEKING_SHEEP, CARRYING_SHEEP, DEAD }

var state: WolfState = WolfState.SEEKING_SHEEP
var wolf_type: String = "scout"
var spawn_wave: int = 1
var hp: float = 20.0
var max_hp: float = 20.0
var speed: float = 120.0
var gold_yield: int = 10
var is_marked: bool = false
var _spawned: bool = false
var _grabbed_sheep: bool = false
var _pathfinder: WolfPathfinder = null
var _nav_path: PackedVector2Array = []
var _nav_index: int = 0
var _stunned: bool = false
var _target_position: Vector2 = Vector2.ZERO
var _base_speed: float = 120.0
var _nav_recalc_timer: int = 0
var _last_target: Vector2 = Vector2.ZERO
var _has_exited_pen: bool = false
var _pen_gap_reached: bool = false
var _stuck_timer: int = 0
var _last_position: Vector2 = Vector2.ZERO
var _health_bar: HealthBar = null
var _siege_timer: float = 0.0
var _wander_timer: float = 0.0
var _wander_offset: Vector2 = Vector2.ZERO
var _portal_cd: float = 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var detection_area: Area2D = $DetectionArea

var _visual_scale: float = 0.55

func _ready():
	add_to_group("wolf")
	GameManager.register_wolf(self)
	setup_stats()
	_base_speed = speed
	detection_area.area_entered.connect(_on_detection_area_area_entered)

func setup_stats():
	var cfg = Data.WOLVES[wolf_type]
	for stat in cfg["stats"]:
		set(stat, cfg["stats"][stat])
	var hp_mult := Data.get_wolf_hp_multiplier(spawn_wave)
	var gold_mult := Data.get_wolf_gold_multiplier(spawn_wave)
	hp *= hp_mult * GameManager.wolf_hp_mult
	max_hp = hp
	speed *= GameManager.wolf_speed_mult
	gold_yield = maxi(1, int(round(float(gold_yield) * gold_mult * GameManager.gold_reward_mult)))
	_visual_scale = float(cfg.get("visual_scale", 0.55))
	WolfAnimations.apply_to(animated_sprite, wolf_type)
	animated_sprite.scale = Vector2(_visual_scale, _visual_scale)
	if animated_sprite.sprite_frames == null:
		animated_sprite.modulate = cfg.get("color", Color.WHITE)
	else:
		animated_sprite.modulate = Color.WHITE
	_apply_body_radius(_visual_scale)
	_update_animation()
	_ensure_health_bar()


func _ensure_health_bar() -> void:
	# Guard against duplicate bars (hot-reload / double setup_stats).
	for child in get_children():
		if child is HealthBar and child != _health_bar:
			child.queue_free()
	if _health_bar == null or not is_instance_valid(_health_bar):
		_health_bar = HealthBar.new()
		_health_bar.name = "HealthBar"
		add_child(_health_bar)
	_health_bar.set_ratio(1.0)
	_health_bar.visible = false


func _update_animation() -> void:
	if state == WolfState.DEAD or not animated_sprite.sprite_frames:
		return
	var moving := velocity.length() > 8.0
	var anim: String = "carry" if state == WolfState.CARRYING_SHEEP else ("walk" if moving else "idle")
	if not animated_sprite.sprite_frames.has_animation(anim):
		anim = "idle" if animated_sprite.sprite_frames.has_animation("idle") else "walk"
	if animated_sprite.animation != anim:
		animated_sprite.play(anim)
	elif not moving and anim == "idle":
		animated_sprite.stop()
	if moving and absf(velocity.x) > 1.0:
		animated_sprite.flip_h = velocity.x < 0.0


func _apply_body_radius(visual_scale: float) -> void:
	if collision_shape and collision_shape.shape is CircleShape2D:
		var circle := collision_shape.shape as CircleShape2D
		circle.radius = maxf(8.0, 14.0 * visual_scale)

func _physics_process(delta):
	if state == WolfState.DEAD:
		return
	_portal_cd = maxf(_portal_cd - delta, 0.0)
	if GameManager.wolf_regen_per_sec > 0.0 and hp < max_hp:
		hp = minf(max_hp, hp + GameManager.wolf_regen_per_sec * delta)
		if _health_bar:
			_health_bar.set_ratio(hp / maxf(max_hp, 1.0))
	match state:
		WolfState.SEEKING_SHEEP:
			var sieging := false
			if GameManager.towers_attackable:
				sieging = _try_siege_towers(delta)
			if not sieging:
				_move_toward_sheep()
		WolfState.CARRYING_SHEEP:
			_move_toward_cave()

	move_and_slide()
	_update_animation()

func _move_toward_sheep():
	if not is_instance_valid(GameManager.sheep):
		return
	var sheep_pos := GameManager.sheep.global_position
	var fence := _get_fence()
	if fence and fence.contains_point(sheep_pos) and not fence.contains_point(global_position):
		if not _pen_gap_reached:
			_target_position = fence.get_pen_gap_position()
			if global_position.distance_to(_target_position) < 36.0:
				_pen_gap_reached = true
				_nav_path.clear()
				_nav_recalc_timer = 0
		else:
			_target_position = sheep_pos
	else:
		_target_position = sheep_pos
	_maybe_use_portal_goal()
	_apply_wander_offset()
	_apply_navigation()

func _move_toward_cave():
	var cave := get_tree().get_first_node_in_group("cave")
	if not cave:
		return

	var fence := _get_fence()
	if fence and not _has_exited_pen:
		_target_position = fence.get_pen_gap_position()
		if global_position.distance_to(_target_position) < 32.0:
			_has_exited_pen = true
			_nav_path.clear()
			_nav_recalc_timer = 0
	else:
		_target_position = cave.global_position

	_apply_navigation()


func _get_fence() -> Fence:
	var node := get_tree().get_first_node_in_group("fence")
	return node as Fence if node is Fence else null


func _is_inside_pen() -> bool:
	var fence := _get_fence()
	return fence != null and fence.contains_point(global_position)

func _apply_navigation():
	if not _pathfinder:
		return

	if _stunned:
		velocity = Vector2.ZERO
		return

	var need_recalc: bool = false
	if _nav_path.is_empty():
		need_recalc = true
	elif _target_position.distance_squared_to(_last_target) > 1024.0:
		need_recalc = true
	else:
		_nav_recalc_timer -= 1
		if _nav_recalc_timer <= 0:
			_nav_recalc_timer = 60
			# Check if we made progress - if stuck, recalculate
			if _nav_index >= _nav_path.size() - 1:
				need_recalc = true
	
	if need_recalc:
		_nav_path = _pathfinder.find_nav_path(global_position, _target_position)
		_nav_recalc_timer = 60
		_nav_index = 0
		_last_target = _target_position

	if _nav_path.size() < 2:
		if _is_inside_pen():
			var fence := _get_fence()
			if fence:
				var exit_dir := (fence.get_pen_gap_position() - global_position).normalized()
				velocity = exit_dir * speed
				return
		velocity = Vector2.ZERO
		_nav_recalc_timer = 0
		return

	while _nav_index < _nav_path.size() - 1:
		var next_point: Vector2 = _nav_path[_nav_index + 1]
		var dir: Vector2 = next_point - global_position
		if dir.length() < 8.0:
			_nav_index += 1
		else:
			velocity = dir.normalized() * speed
			return

	var dir := (_target_position - global_position).normalized()
	velocity = dir * speed

	_track_stuck_progress()


func _track_stuck_progress() -> void:
	if global_position.distance_squared_to(_last_position) < 4.0:
		_stuck_timer += 1
	else:
		_stuck_timer = 0
	_last_position = global_position
	if _stuck_timer > 20:
		_stuck_timer = 0
		_nav_path.clear()
		_nav_recalc_timer = 0
		_pen_gap_reached = false
		_has_exited_pen = false

func _apply_wander_offset() -> void:
	if not GameManager.wolf_wander or state == WolfState.CARRYING_SHEEP:
		_wander_offset = Vector2.ZERO
		return
	_wander_timer -= 1.0
	if _wander_timer <= 0.0:
		_wander_timer = 45.0 + randf() * 40.0
		_wander_offset = Vector2(randf_range(-80.0, 80.0), randf_range(-120.0, 120.0))
	_target_position += _wander_offset


func _maybe_use_portal_goal() -> void:
	if GameManager.spawn_portals <= 0 or _portal_cd > 0.0:
		return
	var pairs := get_tree().get_nodes_in_group("portal_pair")
	if pairs.is_empty():
		return
	var best_entrance := Vector2.ZERO
	var best_score := global_position.distance_to(_target_position) - 40.0
	var found := false
	for pair in pairs:
		if not is_instance_valid(pair):
			continue
		var entrance_a: Area2D = pair.get("gate_a") as Area2D
		var entrance_b: Area2D = pair.get("gate_b") as Area2D
		if entrance_a == null or entrance_b == null:
			continue
		for gates in [[entrance_a, entrance_b], [entrance_b, entrance_a]]:
			var entrance: Area2D = gates[0]
			var exit_g: Area2D = gates[1]
			var score := global_position.distance_to(entrance.global_position) + exit_g.global_position.distance_to(_target_position)
			if score < best_score:
				best_score = score
				best_entrance = entrance.global_position
				found = true
	if found:
		_target_position = best_entrance


func get_nav_goal() -> Vector2:
	return _target_position


func notify_teleported() -> void:
	_portal_cd = 1.5
	_nav_path.clear()
	_nav_recalc_timer = 0


func _try_siege_towers(delta: float) -> bool:
	_siege_timer -= delta
	var best: TowerBase = null
	var best_d := 48.0 * 48.0
	for tower in GameManager.towers:
		if not is_instance_valid(tower) or not tower is TowerBase:
			continue
		var t := tower as TowerBase
		if not t.deployed:
			continue
		var d := global_position.distance_squared_to(t.global_position)
		if d < best_d:
			best_d = d
			best = t
	if best == null:
		return false
	velocity = Vector2.ZERO
	if _siege_timer <= 0.0:
		_siege_timer = 0.6
		best.take_damage(8.0 * GameManager.tower_damage_from_wolves_mult)
	return true


func try_evade() -> bool:
	if GameManager.wolf_evasion_chance <= 0.0:
		return false
	if randf() < GameManager.wolf_evasion_chance:
		VFXManager.spawn(get_tree().current_scene, global_position, "arrow_trail", 0.5)
		return true
	return false

func set_pathfinder(pf: WolfPathfinder):
	_pathfinder = pf


func stun(duration: float):
	_stunned = true
	velocity = Vector2.ZERO
	VFXManager.spawn(get_tree().current_scene, global_position, "shock", 0.7)
	_start_crowd_control_timer(duration)


func freeze(duration: float):
	## Full stop from ice procs (visual distinct from lightning stun).
	_stunned = true
	velocity = Vector2.ZERO
	VFXManager.spawn(get_tree().current_scene, global_position, "ice_hit", 1.0)
	_start_crowd_control_timer(duration)


func _start_crowd_control_timer(duration: float) -> void:
	var timer := Timer.new()
	timer.wait_time = maxf(duration, 0.05)
	timer.one_shot = true
	timer.timeout.connect(func():
		if is_instance_valid(timer):
			_stunned = false
			timer.queue_free()
	)
	add_child(timer)
	timer.start()


func slow(amount: float, duration: float):
	var orig_speed := _base_speed
	speed = maxf(speed * (1.0 - amount), 10.0)
	VFXManager.spawn(get_tree().current_scene, global_position, "ice_hit", 0.8)
	var timer := Timer.new()
	timer.wait_time = duration
	timer.one_shot = true
	timer.timeout.connect(func():
		if is_instance_valid(timer):
			speed = orig_speed
			timer.queue_free()
	)
	add_child(timer)
	timer.start()

func take_damage(amount: float):
	if not is_instance_valid(self) or state == WolfState.DEAD:
		return
	amount *= GameManager.wolf_damage_taken_mult
	hp -= amount
	flash_red()
	if _health_bar:
		_health_bar.set_ratio(hp / maxf(max_hp, 1.0))
	var parent := get_tree().current_scene
	DamageNumber.spawn(parent, global_position, amount, amount >= 20.0)
	SFX.hit()
	if hp <= 0:
		die()

func flash_red() -> void:
	var t := create_tween()
	t.tween_property(animated_sprite, "modulate", Color.RED, 0.05)
	t.tween_property(animated_sprite, "modulate", Color.WHITE, 0.15)

func die():
	if state == WolfState.DEAD:
		return
	var need_sheep_rescue := state == WolfState.CARRYING_SHEEP or _grabbed_sheep
	state = WolfState.DEAD
	_grabbed_sheep = false
	GameManager.add_gold(gold_yield)
	GameManager.unregister_wolf(self)
	GameManager.check_wave_complete()
	SFX.kill()
	if need_sheep_rescue:
		call_deferred("_finish_die_with_sheep")
	else:
		queue_free()


func _finish_die_with_sheep() -> void:
	if GameManager.sheep_relay and GameManager.try_relay_sheep(self):
		queue_free()
		return
	GameManager.release_sheep()
	queue_free()


func _rescue_carried_sheep() -> void:
	## Kept for callers; always defer to avoid physics query flush errors.
	_grabbed_sheep = false
	call_deferred("_deferred_release_sheep")


func _deferred_release_sheep() -> void:
	GameManager.release_sheep()


func grab_sheep():
	if state != WolfState.SEEKING_SHEEP:
		return
	if GameManager.sheep_grabbed:
		return
	_grabbed_sheep = true
	state = WolfState.CARRYING_SHEEP
	_has_exited_pen = false
	_pen_gap_reached = false
	_nav_path.clear()
	_nav_recalc_timer = 0
	GameManager.grab_sheep(self)
	if GameManager.sheep and GameManager.sheep is Sheep:
		var carried := GameManager.sheep as Sheep
		# Deferred: reparent during area_entered flushes physics queries.
		carried.call_deferred("attach_to_carrier", self)


func drop_sheep():
	_grabbed_sheep = false
	state = WolfState.SEEKING_SHEEP


func _on_detection_area_area_entered(area: Area2D):
	if area.is_in_group("sheep") and state == WolfState.SEEKING_SHEEP:
		call_deferred("grab_sheep")
