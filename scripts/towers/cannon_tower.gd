extends TowerBase
class_name CannonTower


func fire():
	SFX.shoot()
	VFXManager.spawn(get_tree().current_scene, global_position, "muzzle_flash", 1.15 if not is_apex else 1.35)
	var cannonball := _create_cannonball()
	cannonball.global_position = global_position
	cannonball.target = current_target
	cannonball.damage = damage
	cannonball.speed = projectile_speed
	cannonball.splash_radius = splash_radius if splash_radius > 0.0 else 60.0
	_apply_cannon_effects(cannonball)
	get_tree().current_scene.add_child(cannonball)


func _apply_cannon_effects(cannonball: Node) -> void:
	var apex_mult := 1.5 if is_apex else 1.0
	if attack_mode == "grenade":
		cannonball.splash_radius = maxf(cannonball.splash_radius, 95.0) * (1.2 if is_apex else 1.0)
		cannonball.impact_vfx = "explosion"
	elif attack_mode == "gas":
		cannonball.create_cloud = true
		var poison := Data.TOWERS["cannon"]["element_upgrades"]["poison"]
		cannonball.cloud_damage = poison["cloud_damage"] * apex_mult
		cannonball.cloud_duration = poison["cloud_duration"]
		cannonball.cloud_radius = poison["cloud_radius"]
		cannonball.impact_vfx = "poison_cloud"
	match element_key:
		"explosive":
			var bonus: float = Data.TOWERS["cannon"]["element_upgrades"]["explosive"]["splash_bonus"]
			cannonball.splash_radius *= bonus * apex_mult
			cannonball.impact_vfx = "explosion"
			cannonball.damage_style = "fire"
			cannonball._trail_vfx = "fire_hit"
			cannonball._trail_scale = 0.28
		"poison":
			cannonball.create_cloud = true
			var p := Data.TOWERS["cannon"]["element_upgrades"]["poison"]
			cannonball.cloud_damage = p["cloud_damage"] * apex_mult
			cannonball.cloud_duration = p["cloud_duration"]
			cannonball.cloud_radius = p["cloud_radius"]
			cannonball.impact_vfx = "poison_cloud"
			cannonball.apply_poison_pct = true
			cannonball.damage_style = "poison"
			cannonball._trail_vfx = "poison_cloud"
			cannonball._trail_scale = 0.26
		"shock":
			var shock_cfg: Dictionary = Data.TOWERS["cannon"]["element_upgrades"]["shock"]
			cannonball.stun_duration = float(shock_cfg.get("stun_duration", 0.45)) * apex_mult
			cannonball.stun_chance = 0.0
			cannonball.apply_lightning_stack = true
			cannonball.impact_vfx = "shock"
			cannonball.damage_style = "lightning"
			cannonball._trail_vfx = "shock"
			cannonball._trail_scale = 0.28
	if attack_mode == "gas":
		cannonball.apply_poison_pct = true
		cannonball.damage_style = "poison"
		if element_key != "poison":
			cannonball._trail_vfx = "poison_cloud"
			cannonball._trail_scale = 0.26
	elif attack_mode == "grenade" and element_key != "explosive":
		cannonball._trail_vfx = "fire_hit"
		cannonball._trail_scale = 0.28
		cannonball.damage_style = "fire"


func _create_cannonball() -> Node2D:
	var ball := Area2D.new()
	ball.add_to_group("projectile")
	ball.collision_layer = 0
	ball.collision_mask = 2
	var spr := Sprite2D.new()
	spr.z_index = 8
	var proj_path := Data.get_projectile_path_for_tower(self)
	var scale_v := 0.78
	var col_r := 9.0
	if attack_mode == "grenade":
		scale_v = 0.85
		col_r = 10.0
	elif attack_mode == "gas":
		scale_v = 0.82
		col_r = 9.5
	elif stat_path == "damage":
		scale_v = 0.88
		col_r = 10.5
	elif stat_path == "speed":
		scale_v = 0.68
		col_r = 8.0
	elif stat_path == "range":
		scale_v = 0.78
		col_r = 9.0
	if is_apex:
		scale_v *= 1.10
		col_r *= 1.05
	if proj_path != "" and ResourceLoader.exists(proj_path):
		spr.texture = load(proj_path)
		spr.scale = Vector2(scale_v, scale_v)
	elif ResourceLoader.exists("res://assets/sprites/cannonball.png"):
		spr.texture = load("res://assets/sprites/cannonball.png")
		spr.scale = Vector2(scale_v, scale_v)
	ball.add_child(spr)
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = col_r
	ball.add_child(col)
	ball.set_script(load("res://scripts/towers/cannonball.gd"))
	ball._trail_vfx = "cannon_trail"
	ball._trail_scale = 0.32
	ball.body_entered.connect(ball._on_body_entered)
	return ball
