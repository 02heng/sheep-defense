extends TowerBase
class_name ArrowTower


func fire():
	match attack_mode:
		"thorn":
			_fire_thorn()
		"catapult":
			_fire_catapult()
		_:
			_fire_arrow()


func _fire_arrow() -> void:
	SFX.shoot()
	VFXManager.spawn(get_tree().current_scene, global_position, "muzzle_flash", 0.7)
	var arrow := _create_arrow()
	arrow.global_position = global_position
	arrow.target = current_target
	arrow.damage = damage
	arrow.speed = projectile_speed
	_apply_element_to_projectile(arrow)
	get_tree().current_scene.add_child(arrow)


func _fire_thorn() -> void:
	var parent := get_tree().current_scene
	VFXManager.spawn(parent, global_position, "thorn_burst", 0.9)
	var hit_any := false
	for body in detection_area.get_overlapping_bodies():
		if not body is Wolf or body.state == Wolf.WolfState.DEAD:
			continue
		if body.try_evade():
			continue
		hit_any = true
		body.take_damage(damage)
		if thorn_slow_amount > 0.0:
			body.slow(thorn_slow_amount, thorn_slow_duration)
		_apply_element_direct(body)
		if is_apex:
			VFXManager.spawn(parent, body.global_position, "apex_arrow_bloom", 0.7)
	if not hit_any and is_instance_valid(current_target) and current_target is Wolf:
		if not (current_target as Wolf).try_evade():
			current_target.take_damage(damage)
			if thorn_slow_amount > 0.0:
				current_target.slow(thorn_slow_amount, thorn_slow_duration)


func _fire_catapult() -> void:
	if not is_instance_valid(current_target):
		return
	VFXManager.spawn(get_tree().current_scene, global_position, "muzzle_flash", 0.85)
	var rock := _create_rock()
	rock.global_position = global_position
	rock.target = current_target
	rock.damage = damage
	rock.speed = maxf(projectile_speed * 0.75, 180.0)
	rock.splash_radius = splash_radius if splash_radius > 0.0 else 55.0
	rock.impact_vfx = "catapult_dust" if not is_apex else "apex_arrow_bloom"
	_apply_element_to_projectile(rock)
	get_tree().current_scene.add_child(rock)


func _apply_element_to_projectile(proj: Node) -> void:
	if element_key == "":
		return
	match element_key:
		"fire":
			var cfg = Data.TOWERS["arrow"]["element_upgrades"]["fire"]
			proj.dot_damage = cfg["dot_damage"] * (1.5 if is_apex else 1.0)
			proj.dot_duration = cfg["dot_duration"]
			proj._effect_type = "fire_hit"
		"ice":
			var cfg_i = Data.TOWERS["arrow"]["element_upgrades"]["ice"]
			proj.slow_amount = cfg_i["slow_amount"]
			proj.slow_duration = cfg_i["slow_duration"] * (1.4 if is_apex else 1.0)
			proj.freeze_chance = minf(float(cfg_i.get("freeze_chance", 0.12)) * (1.15 if is_apex else 1.0), 0.15)
			proj.freeze_duration = float(cfg_i.get("freeze_duration", 1.0)) * (1.2 if is_apex else 1.0)
			proj._effect_type = "ice_hit"
		"lightning":
			var cfg_l = Data.TOWERS["arrow"]["element_upgrades"]["lightning"]
			proj.chain_count = cfg_l["chain_count"] + (1 if is_apex else 0)
			proj.chain_range = cfg_l["chain_range"]
			proj._effect_type = "lightning"


func _apply_element_direct(wolf: Node) -> void:
	if element_key == "" or not wolf is Wolf:
		return
	match element_key:
		"fire":
			var cfg = Data.TOWERS["arrow"]["element_upgrades"]["fire"]
			_dot_on(wolf, cfg["dot_damage"] * (1.5 if is_apex else 1.0), cfg["dot_duration"])
		"ice":
			var cfg_i = Data.TOWERS["arrow"]["element_upgrades"]["ice"]
			var chance := minf(float(cfg_i.get("freeze_chance", 0.12)) * (1.15 if is_apex else 1.0), 0.15)
			if randf() < chance:
				wolf.freeze(float(cfg_i.get("freeze_duration", 1.0)) * (1.2 if is_apex else 1.0))
			else:
				wolf.slow(cfg_i["slow_amount"], cfg_i["slow_duration"] * (1.4 if is_apex else 1.0))
		"lightning":
			var cfg_l = Data.TOWERS["arrow"]["element_upgrades"]["lightning"]
			var extra := 0
			for other in get_tree().get_nodes_in_group("wolf"):
				if other == wolf or not other is Wolf:
					continue
				if other.global_position.distance_to(wolf.global_position) <= cfg_l["chain_range"]:
					other.take_damage(damage * 0.5)
					VFXManager.spawn(get_tree().current_scene, other.global_position, "lightning", 0.6)
					extra += 1
					if extra >= cfg_l["chain_count"]:
						break


func _dot_on(wolf: Node, dot_damage: float, dot_duration: float) -> void:
	VFXManager.spawn(get_tree().current_scene, wolf.global_position, "fire_hit", 0.5)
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


func _create_arrow() -> Node2D:
	var arrow := Area2D.new()
	arrow.add_to_group("projectile")
	arrow.collision_layer = 0
	arrow.collision_mask = 2
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 4
	arrow.add_child(col)
	var spr := Sprite2D.new()
	var proj_path := _projectile_texture_path()
	if ResourceLoader.exists(proj_path):
		spr.texture = load(proj_path)
		spr.scale = Vector2(0.55, 0.55)
		if is_apex:
			spr.scale *= 1.15
	arrow.add_child(spr)
	arrow.set_script(load("res://scripts/towers/projectile.gd"))
	arrow.body_entered.connect(arrow._on_body_entered)
	arrow._effect_type = "arrow_trail"
	arrow._hit_vfx = Data.get_hit_vfx_for_tower(self)
	if is_apex:
		arrow._effect_type = "arrow_trail_fast"
		if arrow._hit_vfx == "arrow_trail":
			arrow._hit_vfx = "apex_arrow_bloom"
	elif stat_path == "speed":
		arrow._effect_type = "arrow_trail_fast"
	return arrow


func _create_rock() -> Node2D:
	var rock := Area2D.new()
	rock.add_to_group("projectile")
	rock.collision_layer = 0
	rock.collision_mask = 2
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 8
	rock.add_child(col)
	var spr := Sprite2D.new()
	var path := Data.get_projectile_path_for_tower(self)
	if path == "" or not ResourceLoader.exists(path):
		path = "res://assets/sprites/catapult_rock.png"
	if ResourceLoader.exists(path):
		spr.texture = load(path)
		spr.scale = Vector2(0.7, 0.7)
	elif ResourceLoader.exists("res://assets/sprites/cannonball.png"):
		spr.texture = load("res://assets/sprites/cannonball.png")
	rock.add_child(spr)
	rock.set_script(load("res://scripts/towers/cannonball.gd"))
	rock.body_entered.connect(rock._on_body_entered)
	return rock


func _projectile_texture_path() -> String:
	var path := Data.get_projectile_path_for_tower(self)
	if path != "" and ResourceLoader.exists(path):
		return path
	match element_key:
		"fire":
			if ResourceLoader.exists("res://assets/sprites/arrow_fire.png"):
				return "res://assets/sprites/arrow_fire.png"
		"ice":
			if ResourceLoader.exists("res://assets/sprites/arrow_ice.png"):
				return "res://assets/sprites/arrow_ice.png"
		"lightning":
			if ResourceLoader.exists("res://assets/sprites/arrow_lightning.png"):
				return "res://assets/sprites/arrow_lightning.png"
	match stat_path:
		"speed":
			if ResourceLoader.exists("res://assets/sprites/arrow_fast.png"):
				return "res://assets/sprites/arrow_fast.png"
		"damage":
			if ResourceLoader.exists("res://assets/sprites/arrow_heavy.png"):
				return "res://assets/sprites/arrow_heavy.png"
	return "res://assets/sprites/arrow.png"
