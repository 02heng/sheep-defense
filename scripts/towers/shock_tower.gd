extends TowerBase
class_name ShockTower

var stun_chance: float = 0.0
var stun_duration: float = 0.0
var slow_amount: float = 0.0
var slow_duration: float = 0.0
var dot_damage: float = 0.0
var dot_duration: float = 0.0
var chain_count: int = 0
var chain_range: float = 0.0


func _on_attack_timer_timeout():
	if not deployed:
		return
	if _has_wolves_in_range():
		fire()


func _has_wolves_in_range() -> bool:
	for body in detection_area.get_overlapping_bodies():
		if body.is_in_group("wolf"):
			return true
	return false


func _on_evolved() -> void:
	_sync_element_stats()


func fire():
	match attack_mode:
		"chain":
			_fire_chain()
		"stasis":
			_fire_stasis()
		_:
			_fire_pulse()


func _fire_pulse() -> void:
	SFX.shoot()
	var scale := attack_range / 140.0
	if is_apex:
		scale *= 1.25
	VFXManager.spawn(get_tree().current_scene, global_position, "shock_wave", scale)
	for body in detection_area.get_overlapping_bodies():
		if not body is Wolf or body.state == Wolf.WolfState.DEAD:
			continue
		if body.try_evade():
			continue
		body.take_damage(damage)
		_apply_element(body)


func _fire_stasis() -> void:
	SFX.shoot()
	VFXManager.spawn(get_tree().current_scene, global_position, "ice_hit", attack_range / 100.0)
	_spawn_orbit_shards()
	var slow_a := thorn_slow_amount if thorn_slow_amount > 0.0 else 0.55
	var slow_d := thorn_slow_duration if thorn_slow_duration > 0.0 else 1.6
	if is_apex:
		slow_a = minf(slow_a + 0.1, 0.8)
		slow_d *= 1.3
	for body in detection_area.get_overlapping_bodies():
		if not body is Wolf or body.state == Wolf.WolfState.DEAD:
			continue
		if body.try_evade():
			continue
		body.take_damage(damage)
		body.slow(slow_a, slow_d)
		_apply_element(body)


func _spawn_orbit_shards() -> void:
	var path := Data.get_projectile_path_for_tower(self)
	if path == "" or not ResourceLoader.exists(path):
		return
	var parent := get_tree().current_scene
	var tex: Texture2D = load(path)
	for i in 6:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.scale = Vector2(0.45, 0.45)
		spr.z_index = 8
		parent.add_child(spr)
		var angle := TAU * float(i) / 6.0
		var start := global_position
		var end := global_position + Vector2(cos(angle), sin(angle)) * minf(attack_range * 0.55, 90.0)
		spr.global_position = start
		var tween := spr.create_tween()
		tween.set_parallel(true)
		tween.tween_property(spr, "global_position", end, 0.28)
		tween.tween_property(spr, "modulate:a", 0.0, 0.28).set_delay(0.08)
		tween.chain().tween_callback(spr.queue_free)


func _fire_chain() -> void:
	SFX.shoot()
	if not is_instance_valid(current_target) or not current_target is Wolf:
		find_best_target()
	if not is_instance_valid(current_target):
		return
	var count := chain_count if chain_count > 0 else int(Data.get_tower_def("chain_shock").get("chain_count", 3))
	var reach := chain_range if chain_range > 0.0 else float(Data.get_tower_def("chain_shock").get("chain_range", 140.0))
	if is_apex:
		count += 1
	var hit: Array[Node2D] = []
	var cursor: Node2D = current_target
	var prev_pos := global_position
	VFXManager.spawn(get_tree().current_scene, global_position, "lightning", 0.9)
	while cursor and hit.size() < count:
		if cursor in hit:
			break
		hit.append(cursor)
		_spawn_chain_bolt(prev_pos, cursor.global_position)
		if cursor is Wolf and (cursor as Wolf).try_evade():
			prev_pos = cursor.global_position
			var next_skip: Node2D = null
			var best_skip := INF
			for wolf in get_tree().get_nodes_in_group("wolf"):
				if wolf in hit or not wolf is Wolf or wolf.state == Wolf.WolfState.DEAD:
					continue
				var d := cursor.global_position.distance_to(wolf.global_position)
				if d < best_skip and d <= reach:
					best_skip = d
					next_skip = wolf
			cursor = next_skip
			continue
		cursor.take_damage(damage * (1.0 if hit.size() == 1 else 0.65))
		_apply_element(cursor)
		VFXManager.spawn(get_tree().current_scene, cursor.global_position, "lightning", 0.7)
		prev_pos = cursor.global_position
		var next: Node2D = null
		var best := INF
		for wolf in get_tree().get_nodes_in_group("wolf"):
			if wolf in hit or not wolf is Wolf or wolf.state == Wolf.WolfState.DEAD:
				continue
			var dist := cursor.global_position.distance_to(wolf.global_position)
			if dist <= reach and dist < best:
				best = dist
				next = wolf
		cursor = next


func _spawn_chain_bolt(from_pos: Vector2, to_pos: Vector2) -> void:
	var path := "res://assets/sprites/chain_bolt.png"
	if not ResourceLoader.exists(path):
		return
	var spr := Sprite2D.new()
	spr.texture = load(path)
	spr.scale = Vector2(0.5, 0.5)
	spr.z_index = 9
	spr.global_position = from_pos
	spr.rotation = (to_pos - from_pos).angle()
	get_tree().current_scene.add_child(spr)
	var tween := spr.create_tween()
	tween.set_parallel(true)
	tween.tween_property(spr, "global_position", to_pos, 0.12)
	tween.tween_property(spr, "modulate:a", 0.0, 0.12).set_delay(0.05)
	tween.chain().tween_callback(spr.queue_free)


func _apply_element(wolf: Node2D) -> void:
	_sync_element_stats()
	match element_key:
		"stun":
			if stun_duration > 0.0:
				var chance := stun_chance if stun_chance > 0.0 else 1.0
				chance = minf(chance * (1.15 if is_apex else 1.0), 0.35)
				if randf() < chance:
					wolf.stun(stun_duration * (1.3 if is_apex else 1.0))
		"slow":
			if slow_amount > 0:
				wolf.slow(slow_amount, slow_duration * (1.3 if is_apex else 1.0))
		"burn":
			if dot_damage > 0:
				_apply_dot(wolf)


func _sync_element_stats() -> void:
	if element_key == "" or not Data.TOWERS["shock"]["element_upgrades"].has(element_key):
		return
	var cfg: Dictionary = Data.TOWERS["shock"]["element_upgrades"][element_key]
	match element_key:
		"stun":
			stun_chance = float(cfg.get("stun_chance", 0.28))
			stun_duration = float(cfg.get("stun_duration", 0.45))
		"slow":
			slow_amount = cfg["slow_amount"]
			slow_duration = cfg["slow_duration"]
		"burn":
			dot_damage = cfg["dot_damage"]
			dot_duration = cfg["dot_duration"]
	var chain_def := Data.get_tower_def("chain_shock")
	if attack_mode == "chain" and not chain_def.is_empty():
		chain_count = int(chain_def.get("chain_count", 3))
		chain_range = float(chain_def.get("chain_range", 140.0))


func upgrade_element(element_key_in: String):
	super.upgrade_element(element_key_in)
	_sync_element_stats()


func _apply_dot(wolf: Node2D) -> void:
	VFXManager.spawn(get_tree().current_scene, wolf.global_position, "fire_hit", 0.5)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = false
	var ticks := int(dot_duration)
	var counter: Array = [0]
	var dmg := dot_damage * (1.4 if is_apex else 1.0)
	timer.timeout.connect(func():
		counter[0] += 1
		if counter[0] > ticks or not is_instance_valid(wolf):
			timer.queue_free()
			return
		wolf.take_damage(dmg)
	)
	wolf.add_child(timer)
	timer.start()
