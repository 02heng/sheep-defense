extends TowerBase
class_name CannonTower


func fire():
	SFX.shoot()
	VFXManager.spawn(get_tree().current_scene, global_position, "muzzle_flash", 0.85 if not is_apex else 1.1)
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
		"poison":
			cannonball.create_cloud = true
			var p := Data.TOWERS["cannon"]["element_upgrades"]["poison"]
			cannonball.cloud_damage = p["cloud_damage"] * apex_mult
			cannonball.cloud_duration = p["cloud_duration"]
			cannonball.cloud_radius = p["cloud_radius"]
			cannonball.impact_vfx = "poison_cloud"
		"shock":
			var shock_cfg: Dictionary = Data.TOWERS["cannon"]["element_upgrades"]["shock"]
			var chance := float(shock_cfg.get("stun_chance", 0.28)) * (1.15 if is_apex else 1.0)
			cannonball.stun_chance = minf(chance, 0.35)
			cannonball.stun_duration = float(shock_cfg.get("stun_duration", 0.45)) * apex_mult
			cannonball.impact_vfx = "shock"


func _create_cannonball() -> Node2D:
	var ball := Area2D.new()
	ball.add_to_group("projectile")
	ball.collision_layer = 0
	ball.collision_mask = 2
	var spr := Sprite2D.new()
	var proj_path := Data.get_projectile_path_for_tower(self)
	if proj_path != "" and ResourceLoader.exists(proj_path):
		spr.texture = load(proj_path)
		spr.scale = Vector2(0.65, 0.65)
		if attack_mode == "grenade":
			spr.scale = Vector2(0.7, 0.7)
		elif attack_mode == "gas":
			spr.scale = Vector2(0.75, 0.75)
		elif stat_path == "damage":
			spr.scale = Vector2(0.85, 0.85)
		elif stat_path == "speed":
			spr.scale = Vector2(0.55, 0.55)
		if is_apex:
			spr.scale *= 1.2
	elif ResourceLoader.exists("res://assets/sprites/cannonball.png"):
		spr.texture = load("res://assets/sprites/cannonball.png")
		if is_apex:
			spr.scale = Vector2(1.2, 1.2)
	ball.add_child(spr)
	var col := CollisionShape2D.new()
	col.shape = CircleShape2D.new()
	col.shape.radius = 6
	ball.add_child(col)
	ball.set_script(load("res://scripts/towers/cannonball.gd"))
	ball.body_entered.connect(ball._on_body_entered)
	return ball
