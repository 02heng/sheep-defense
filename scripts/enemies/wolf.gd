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
## Sticky exit: once near the lip, only push outward — never rebuild inward lanes.
var _exit_pushing_out: bool = false
var _pen_exit_path: PackedVector2Array = PackedVector2Array()
var _pen_exit_idx: int = 0
var _pen_exit_gap_key: String = ""
var _pen_exit_gap: Dictionary = {}
var _stuck_timer: int = 0
var _last_position: Vector2 = Vector2.ZERO
var _health_bar: HealthBar = null
var _siege_timer: float = 0.0
var _wander_timer: float = 0.0
var _wander_offset: Vector2 = Vector2.ZERO
var _portal_cd: float = 0.0
var _burn_dps: float = 0.0
var _burn_time_left: float = 0.0
var _burn_tick_acc: float = 0.0
var _lightning_stacks: int = 0
var _poison_cloud_style: bool = false
## AI director tactics: waypoints visited (in order) before resuming the hunt,
## plus an optional one-shot goal override (cleared on arrival).
var waypoint_queue: Array[Vector2] = []
var _nav_goal_override_active: bool = false
var _nav_goal_override: Vector2 = Vector2.ZERO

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
	## Keep collision compact so large sprites still fit fence gaps / tower lanes.
	## Visual size can grow; physics radius stays nearly constant.
	if collision_shape and collision_shape.shape is CircleShape2D:
		var circle := collision_shape.shape as CircleShape2D
		circle.radius = clampf(6.5 + visual_scale * 2.0, 7.0, 8.5)

func _physics_process(delta):
	if state == WolfState.DEAD:
		return
	_portal_cd = maxf(_portal_cd - delta, 0.0)
	_tick_burn(delta)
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
	if _follow_tactic_waypoints():
		return
	if _follow_goal_override():
		return
	var sheep_pos := GameManager.sheep.global_position
	var fence := _get_fence()
	if fence and fence.contains_point(sheep_pos) and not fence.contains_point(global_position):
		# Outside pen while sheep is inside: approach gap, then commit through it.
		_pen_gap_reached = false
		var gap := fence.get_nearest_gap_position(global_position)
		var commit := fence.get_gap_commit_position(global_position)
		if global_position.distance_to(gap) < 56.0:
			# Prefer the interior commit point until we are actually inside.
			_target_position = commit
		else:
			_target_position = gap
	elif fence and fence.contains_point(global_position):
		_pen_gap_reached = true
		_target_position = sheep_pos
	else:
		_pen_gap_reached = false
		_target_position = sheep_pos
	_maybe_use_portal_goal()
	_apply_wander_offset()
	_apply_navigation()

func _move_toward_cave():
	var cave := get_tree().get_first_node_in_group("cave")
	if not cave:
		return

	var fence := _get_fence()
	# Still inside: follow fixed exit corridor (or finish outward push).
	if fence and fence.contains_point(global_position):
		if _exit_pushing_out:
			_push_out_of_pen(fence)
			return
		_ensure_pen_exit_path(fence)
		_follow_pen_exit_path()
		return

	# Outside pen while carrying: never retarget gap (that caused outside orbiting).
	_has_exited_pen = true
	_exit_pushing_out = false
	_clear_pen_exit_path()
	_target_position = cave.global_position
	_apply_navigation()


func _get_fence() -> Fence:
	var node := get_tree().get_first_node_in_group("fence")
	return node as Fence if node is Fence else null


func _ensure_pen_exit_path(fence: Fence) -> void:
	if _exit_pushing_out:
		return
	var gap := fence.pick_exit_gap(global_position)
	var key := _pen_exit_gap_key_for(gap)
	if not _pen_exit_path.is_empty() and key == _pen_exit_gap_key:
		return
	_pen_exit_gap = gap
	_pen_exit_path = fence.build_exit_path(global_position, gap)
	_pen_exit_idx = 0
	_pen_exit_gap_key = key
	_nav_path.clear()
	_nav_recalc_timer = 0


func _pen_exit_gap_key_for(gap: Dictionary) -> String:
	if gap.is_empty():
		return ""
	return "%s_%s_%s" % [gap.get("side", ""), gap.get("a", 0), gap.get("b", 0)]


func _follow_pen_exit_path() -> void:
	if _stunned:
		velocity = Vector2.ZERO
		return
	if _pen_exit_path.is_empty():
		var fence_empty := _get_fence()
		if fence_empty:
			_push_out_of_pen(fence_empty)
		else:
			velocity = Vector2.ZERO
		return
	const REACH := 14.0
	# Last two waypoints are outside / clear — entering them locks outward push.
	var outward_from := maxi(_pen_exit_path.size() - 2, 0)
	while _pen_exit_idx < _pen_exit_path.size():
		var wp := _pen_exit_path[_pen_exit_idx]
		var dir := wp - global_position
		if dir.length() < REACH:
			if _pen_exit_idx >= outward_from:
				_exit_pushing_out = true
			_pen_exit_idx += 1
			continue
		velocity = dir.normalized() * speed
		_track_stuck_progress_pen_exit()
		return

	# Path finished — force clear of the pen instead of rebuilding inward lanes
	# (that rebuild is what caused wolves to orbit the gap).
	var fence := _get_fence()
	if fence:
		_push_out_of_pen(fence)
	else:
		_has_exited_pen = true
		_clear_pen_exit_path()


func _push_out_of_pen(fence: Fence) -> void:
	_exit_pushing_out = true
	var gap: Dictionary = _pen_exit_gap
	if gap.is_empty():
		gap = fence.pick_exit_gap(global_position)
		_pen_exit_gap = gap
	var outside := fence.get_outside_for_gap(gap)
	var clear := outside + (outside - fence.get_gap_lip(gap)).normalized() * 40.0
	var to_clear := clear - global_position
	if fence.contains_point(global_position):
		# Soft push first; if still jammed on the lip, snap past the fence.
		if to_clear.length_squared() > 1.0:
			velocity = to_clear.normalized() * speed
		_stuck_timer += 1
		if _stuck_timer > 12 or global_position.distance_to(fence.get_gap_lip(gap)) < 18.0:
			global_position = clear
			velocity = Vector2.ZERO
			_has_exited_pen = true
			_exit_pushing_out = false
			_stuck_timer = 0
			_clear_pen_exit_path()
		return
	_has_exited_pen = true
	_exit_pushing_out = false
	_stuck_timer = 0
	_clear_pen_exit_path()
	velocity = Vector2.ZERO


func _clear_pen_exit_path() -> void:
	_pen_exit_path = PackedVector2Array()
	_pen_exit_idx = 0
	_pen_exit_gap_key = ""
	_pen_exit_gap = {}


func _track_stuck_progress_pen_exit() -> void:
	if global_position.distance_squared_to(_last_position) < 4.0:
		_stuck_timer += 1
	else:
		_stuck_timer = 0
	_last_position = global_position
	if _stuck_timer > 20:
		_stuck_timer = 0
		var fence := _get_fence()
		if fence:
			# Don't rebuild inward — eject through the locked gap.
			_push_out_of_pen(fence)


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
			_nav_recalc_timer = 45
			if _nav_index >= _nav_path.size() - 1:
				need_recalc = true

	if need_recalc:
		_nav_path = _pathfinder.find_nav_path(global_position, _target_position)
		_nav_recalc_timer = 45
		_nav_index = 0
		_last_target = _target_position

	if _nav_path.size() < 2:
		# No A* route — slide toward _target_position chosen by _move_toward_*.
		var fallback := _target_position
		var fence := _get_fence()
		if fence and not fence.contains_point(global_position):
			if state == WolfState.SEEKING_SHEEP:
				fallback = fence.get_nearest_gap_position(global_position)
			# Carrying outside: keep cave goal — do not pull back to gap.
		var escape := (fallback - global_position)
		if escape.length_squared() > 1.0:
			velocity = escape.normalized() * speed
		else:
			velocity = Vector2.ZERO
		_nav_recalc_timer = 0
		_track_stuck_progress()
		return

	while _nav_index < _nav_path.size() - 1:
		var next_point: Vector2 = _nav_path[_nav_index + 1]
		var dir: Vector2 = next_point - global_position
		if dir.length() < 10.0:
			_nav_index += 1
		else:
			velocity = dir.normalized() * speed
			_track_stuck_progress()
			return

	# Reached last waypoint — keep pressing the active goal (sheep / exit / cave).
	var last_point: Vector2 = _nav_path[_nav_path.size() - 1]
	var to_last := last_point - global_position
	if to_last.length() > 6.0:
		velocity = to_last.normalized() * speed
	else:
		var to_goal := _target_position - global_position
		if to_goal.length() > 8.0:
			velocity = to_goal.normalized() * speed
		else:
			velocity = Vector2.ZERO
		_nav_path.clear()
		_nav_recalc_timer = 0
	_track_stuck_progress()


func _track_stuck_progress() -> void:
	if global_position.distance_squared_to(_last_position) < 4.0:
		_stuck_timer += 1
	else:
		_stuck_timer = 0
	_last_position = global_position
	if _stuck_timer > 18:
		_stuck_timer = 0
		_nav_path.clear()
		_nav_recalc_timer = 0
		_pen_gap_reached = false
		var fence := _get_fence()
		# Carrying + outside: keep exit committed — nudge toward cave, never clear exit flag.
		if state == WolfState.CARRYING_SHEEP:
			if fence and fence.contains_point(global_position):
				_push_out_of_pen(fence)
				return
			_has_exited_pen = true
			_exit_pushing_out = false
			var cave := get_tree().get_first_node_in_group("cave")
			if cave:
				var to_cave := cave.global_position - global_position
				if to_cave.length_squared() > 1.0:
					global_position += to_cave.normalized() * 16.0
			return
		_has_exited_pen = false
		_exit_pushing_out = false
		if fence and fence.contains_point(global_position):
			var to_goal := _target_position - global_position
			if to_goal.length_squared() > 1.0:
				global_position += to_goal.normalized() * 12.0
				return
		if fence:
			var gap_pos := fence.get_nearest_gap_position(global_position)
			var along := (gap_pos - global_position)
			if along.length_squared() > 1.0:
				var side := Vector2(-along.y, along.x).normalized()
				if randf() < 0.5:
					side = -side
				global_position += side * 12.0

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


## AI director hook: ordered flanking waypoints, then normal hunt resumes.
func set_tactic_waypoints(points: Array) -> void:
	waypoint_queue.clear()
	for p in points:
		if p is Vector2:
			waypoint_queue.append(p)
	if not waypoint_queue.is_empty():
		_nav_path.clear()
		_nav_recalc_timer = 0


## AI director hook: one-shot navigation goal (cleared on arrival).
func set_nav_goal_override(goal: Vector2) -> void:
	_nav_goal_override = goal
	_nav_goal_override_active = true
	_nav_path.clear()
	_nav_recalc_timer = 0


func clear_nav_goal_override() -> void:
	_nav_goal_override_active = false


func _follow_tactic_waypoints() -> bool:
	while not waypoint_queue.is_empty() and global_position.distance_to(waypoint_queue[0]) < 48.0:
		waypoint_queue.pop_front()
		_nav_path.clear()
		_nav_recalc_timer = 0
	if waypoint_queue.is_empty():
		return false
	# Once inside the pen, forget detours — go for the sheep.
	if _is_inside_pen():
		waypoint_queue.clear()
		return false
	_target_position = waypoint_queue[0]
	_apply_navigation()
	return true


func _follow_goal_override() -> bool:
	if not _nav_goal_override_active:
		return false
	if global_position.distance_to(_nav_goal_override) < 40.0 or _is_inside_pen():
		_nav_goal_override_active = false
		return false
	_target_position = _nav_goal_override
	_apply_navigation()
	return true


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

func take_damage(amount: float, style: String = "normal"):
	if not is_instance_valid(self) or state == WolfState.DEAD:
		return
	amount *= GameManager.wolf_damage_taken_mult
	hp -= amount
	flash_red()
	if _health_bar:
		_health_bar.set_ratio(hp / maxf(max_hp, 1.0))
		_health_bar.visible = true
	SFX.hit()
	# 「斩」only when this hit is burn damage AND it finishes the wolf.
	# Applying burn / ticking DoT without a kill must not show it.
	if hp <= 0.0:
		if style == "burn":
			var parent := get_tree().current_scene
			DamageNumber.spawn(parent, global_position, amount, "execute")
		die()


func apply_poison_percent_hit() -> void:
	## 10% of current HP.
	var dmg := maxf(1.0, floorf(hp * Data.POISON_CURRENT_HP_PCT))
	take_damage(dmg, "poison")


func apply_burn_hit(dot_dps: float = -1.0, duration: float = -1.0, source_tier: int = 0) -> void:
	## On-hit: 15% missing HP as burn damage (斩 only if this kills), then refresh DoT.
	var missing := maxf(0.0, max_hp - hp)
	var execute_dmg := maxf(1.0, floorf(missing * Data.BURN_EXECUTE_MISSING_PCT))
	if execute_dmg > 0.0 and missing > 0.0:
		take_damage(execute_dmg, "burn")
		if state == WolfState.DEAD:
			return
	var dps := dot_dps if dot_dps > 0.0 else Data.BURN_DOT_DPS
	var dur := duration if duration > 0.0 else Data.burn_dot_duration_for_tier(source_tier)
	_burn_dps = maxf(_burn_dps, dps)
	_burn_time_left = maxf(_burn_time_left, dur)
	VFXManager.spawn(get_tree().current_scene, global_position, "fire_hit", 0.55)


func apply_lightning_stack(stun_duration: float = -1.0) -> void:
	_lightning_stacks += 1
	if _lightning_stacks >= Data.LIGHTNING_STACKS_TO_STUN:
		_lightning_stacks = 0
		var dur := stun_duration if stun_duration > 0.0 else Data.LIGHTNING_STUN_DURATION
		stun(dur)
	else:
		VFXManager.spawn(get_tree().current_scene, global_position, "lightning", 0.35)


func _tick_burn(delta: float) -> void:
	if _burn_time_left <= 0.0 or _burn_dps <= 0.0:
		return
	_burn_time_left -= delta
	_burn_tick_acc += delta
	while _burn_tick_acc >= 1.0:
		_burn_tick_acc -= 1.0
		take_damage(_burn_dps, "burn")
		if state == WolfState.DEAD:
			return
	if _burn_time_left <= 0.0:
		_burn_dps = 0.0
		_burn_tick_acc = 0.0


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
	_exit_pushing_out = false
	_clear_pen_exit_path()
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
