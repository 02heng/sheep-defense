extends Node2D
class_name TowerBase

signal turret_clicked(tower: TowerBase)

var tower_type: String = ""
var base_line: String = ""
var tier: int = 0
var stat_path: String = ""
var attack_mode: String = "arrow"
var element_key: String = ""
var is_apex: bool = false
var spec_level: int = 0
var tower_level: int = 1
var upgrade_path: String = ""  # legacy for cannon/shock
var element_level: int = 0
var deployed: bool = false
var can_place: bool = false
var invested_gold: int = 0
var splash_radius: float = 0.0
var thorn_slow_amount: float = 0.0
var thorn_slow_duration: float = 0.0
var max_hp: float = 80.0
var hp: float = 80.0
var _health_bar: HealthBar = null
var _dragging: bool = false
var _outline_sprites: Array[Sprite2D] = []
var _ground_pad: Polygon2D = null

var damage: float
var attack_speed: float
var attack_range: float
var projectile_speed: float

var current_target: Node2D = null
var range_indicator: Node2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var attack_timer: Timer = $AttackTimer
@onready var collision_body: StaticBody2D = $CollisionBody
@onready var collision_shape: CollisionShape2D = $CollisionBody/CollisionShape2D

const TOWER_VISUAL_SCALE := 0.64
const TOWER_BRIGHTEN := Color(1.18, 1.14, 1.08, 1.0)

func _ready():
	add_to_group("tower")
	z_index = 4
	setup_collision()
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	attack_timer.timeout.connect(_on_attack_timer_timeout)
	GameManager.wolf_marked.connect(_on_marked_wolf_changed)
	if has_node("ClickArea"):
		var click_area: Area2D = $ClickArea
		click_area.input_pickable = false
	call_deferred("_ensure_popout_visuals")

func setup(t_type: String):
	tower_type = t_type
	base_line = t_type
	tier = 0
	stat_path = ""
	element_key = ""
	is_apex = false
	spec_level = 0
	invested_gold = 0
	var cfg = Data.TOWERS[t_type]
	attack_mode = "arrow" if t_type == "arrow" else ("pulse" if t_type == "shock" else "cannon")
	_apply_sprite_for_type(t_type, cfg.get("color", Color.WHITE))
	for stat in cfg["stats"]:
		set(stat, cfg["stats"][stat])
	if cfg["stats"].has("splash_radius"):
		splash_radius = cfg["stats"]["splash_radius"]
	_refresh_combat_shapes()
	collision_shape.disabled = true
	if collision_shape.shape is CircleShape2D:
		(collision_shape.shape as CircleShape2D).radius = 12.0


func _apply_sprite_for_type(type_id: String, fallback_color: Color = Color.WHITE) -> void:
	var path := Data.get_tower_sprite_path(type_id)
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		sprite.modulate = fallback_color.lerp(Color.WHITE, 0.85)
		sprite.scale = Vector2(TOWER_VISUAL_SCALE, TOWER_VISUAL_SCALE)
	elif sprite.texture:
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(TOWER_VISUAL_SCALE, TOWER_VISUAL_SCALE)
	else:
		sprite.modulate = fallback_color
	_finish_visual_popout()


func _refresh_combat_shapes() -> void:
	var effective_range := attack_range * GameManager.range_mult
	detection_area.get_node("CollisionShape2D").shape.radius = effective_range
	detection_area.collision_mask = 2
	if attack_speed > 0.01:
		var aspd := attack_speed * maxf(GameManager.tower_aspd_mult, 0.2)
		attack_timer.wait_time = 1.0 / aspd


func apply_evolution(option_id: String) -> Dictionary:
	var resolved: Dictionary = Data.resolve_evolution(self, option_id)
	if not resolved.get("ok", false):
		return {"ok": false, "reason": "Cannot evolve"}
	var cost: int = resolved["cost"]
	if not GameManager.spend_gold(cost):
		return {"ok": false, "reason": "Not enough gold!"}
	invested_gold += cost
	tower_type = resolved["new_type"]
	tier = resolved["tier"]
	stat_path = resolved["stat_path"]
	attack_mode = resolved["attack_mode"]
	element_key = resolved["element_key"]
	is_apex = resolved["apex"]
	spec_level = int(resolved.get("spec_level", spec_level))
	tower_level = tier + 1 + maxi(spec_level - 1, 0)
	_apply_def_stat_mods(tower_type)
	# Spec path: stack panel-only multipliers; never element uplift.
	if spec_level > 0:
		damage *= pow(Data.SPEC_DAMAGE_MULT, float(spec_level))
		attack_speed *= pow(Data.SPEC_ASPD_MULT, float(spec_level))
		attack_speed = maxf(attack_speed, 0.25)
		if attack_timer:
			attack_timer.wait_time = 1.0 / maxf(attack_speed * GameManager.tower_aspd_mult, 0.05)
	else:
		# Combat overhaul: uplift when taking element / morph / apex branches.
		if element_key != "":
			damage *= Data.damage_uplift_for_element(element_key)
		elif attack_mode in ["thorn", "catapult", "grenade", "gas", "chain"]:
			damage *= Data.DAMAGE_UPLIFT_NON_CC
		elif attack_mode == "stasis":
			damage *= Data.DAMAGE_UPLIFT_CC
		if is_apex:
			damage *= 1.35
			if attack_mode == "arrow":
				projectile_speed *= 1.1
	_refresh_tower_visual()
	_refresh_combat_shapes()
	if range_indicator:
		show_range_indicator()
	if has_method("_on_evolved"):
		call("_on_evolved")
	return {"ok": true, "label": resolved.get("label", tower_type)}


func _refresh_tower_visual() -> void:
	var path := Data.get_tower_texture_path_for_tower(self)
	var is_morph := attack_mode in ["thorn", "catapult", "grenade", "gas", "chain", "stasis"]
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(TOWER_VISUAL_SCALE, TOWER_VISUAL_SCALE)
	else:
		var fallback_path := Data.get_tower_sprite_path(Data.get_visual_type_for_tower(self))
		if ResourceLoader.exists(fallback_path):
			sprite.texture = load(fallback_path)
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(TOWER_VISUAL_SCALE, TOWER_VISUAL_SCALE)
	# Fallback tint only when combo/element art missing and we still have an element.
	var has_combo_art := element_key != "" and (
		path.contains("_%s.png" % element_key) or path.contains("upgrade_%s" % element_key)
	)
	if element_key != "" and not has_combo_art:
		match element_key:
			"fire", "burn", "explosive":
				sprite.modulate = Color(1.25, 0.75, 0.55)
			"ice", "slow":
				sprite.modulate = Color(0.7, 0.9, 1.25)
			"lightning", "shock", "stun":
				sprite.modulate = Color(1.15, 1.15, 0.65)
			"poison":
				sprite.modulate = Color(0.7, 1.2, 0.7)
			_:
				sprite.modulate = Color(1.1, 1.05, 0.95)
	elif is_morph and element_key == "":
		sprite.modulate = Color.WHITE
	if is_apex:
		sprite.modulate = sprite.modulate * Color(1.12, 1.08, 0.9)
	_finish_visual_popout()


func _finish_visual_popout() -> void:
	if sprite == null:
		return
	sprite.modulate = sprite.modulate * TOWER_BRIGHTEN
	_sync_popout_sprites()


func _ensure_popout_visuals() -> void:
	if sprite == null:
		return
	sprite.z_index = 2
	if _ground_pad == null or not is_instance_valid(_ground_pad):
		_ground_pad = Polygon2D.new()
		_ground_pad.name = "GroundPad"
		_ground_pad.z_index = -2
		_ground_pad.color = Color(0.06, 0.08, 0.04, 0.62)
		var pts: PackedVector2Array = []
		for i in 20:
			var a := TAU * float(i) / 20.0
			pts.append(Vector2(cos(a) * 28.0, sin(a) * 17.0 + 8.0))
		_ground_pad.polygon = pts
		add_child(_ground_pad)
		move_child(_ground_pad, 0)
	if _outline_sprites.is_empty():
		var offsets := [
			Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2),
			Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2),
			Vector2(0, 3), Vector2(0, -3),
		]
		for off in offsets:
			var outline := Sprite2D.new()
			outline.name = "Outline"
			outline.z_index = 1
			outline.modulate = Color(0.04, 0.05, 0.03, 0.92)
			outline.position = off
			add_child(outline)
			move_child(outline, mini(1, get_child_count() - 1))
			_outline_sprites.append(outline)


func _sync_popout_sprites() -> void:
	if sprite == null:
		return
	_ensure_popout_visuals()
	for outline in _outline_sprites:
		if not is_instance_valid(outline):
			continue
		outline.texture = sprite.texture
		outline.scale = sprite.scale
		outline.flip_h = sprite.flip_h
		outline.visible = sprite.texture != null
	if _ground_pad:
		_ground_pad.visible = sprite.texture != null


func _apply_def_stat_mods(_type_id: String) -> void:
	var base_cfg: Dictionary = Data.TOWERS[base_line]
	for stat in base_cfg["stats"]:
		set(stat, base_cfg["stats"][stat])
	splash_radius = float(base_cfg["stats"].get("splash_radius", 0.0))
	thorn_slow_amount = 0.0
	thorn_slow_duration = 0.0
	var chain: Array[String] = []
	if stat_path != "":
		chain.append("%s_%s" % [base_line, "power" if stat_path == "damage" else stat_path])
	match attack_mode:
		"thorn":
			chain.append("thorn")
		"catapult":
			chain.append("catapult")
		"grenade":
			chain.append("grenade")
		"gas":
			chain.append("gas_cannon")
		"chain":
			chain.append("chain_shock")
		"stasis":
			chain.append("stasis")
	for key in chain:
		var def: Dictionary = Data.get_tower_def(key)
		if def.is_empty():
			continue
		var mods: Dictionary = def.get("stat_mods", {})
		for m in mods:
			set(m, get(m) + mods[m])
		if def.has("splash_radius"):
			splash_radius = def["splash_radius"]
		if def.has("slow_amount"):
			thorn_slow_amount = def["slow_amount"]
			thorn_slow_duration = def.get("slow_duration", 1.0)
	attack_speed = maxf(attack_speed, 0.25)
	damage = maxf(damage, 1.0)
	attack_range = maxf(attack_range, 60.0)

func setup_collision():
	collision_body.add_to_group("obstacle")

func _process(_delta):
	if not deployed:
		check_placement_validity()

func check_placement_validity():
	if not collision_shape or not collision_shape.shape:
		can_place = true
		_update_preview_tint()
		return
	var fence := get_tree().get_first_node_in_group("fence")
	if fence and fence.has_method("is_in_build_keepout") and fence.is_in_build_keepout(global_position):
		can_place = false
		_update_preview_tint()
		return
	var circle := collision_shape.shape as CircleShape2D
	var test_shape := CircleShape2D.new()
	test_shape.radius = maxf((circle.radius if circle else 20.0) - 4.0, 8.0)
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = test_shape
	params.transform = collision_body.global_transform
	params.collision_mask = 1  # static obstacles only (fence, deployed towers)
	params.exclude = [collision_body.get_rid()]
	var hits := get_world_2d().direct_space_state.intersect_shape(params, 8)
	can_place = hits.is_empty()
	_update_preview_tint()


func _update_preview_tint() -> void:
	if sprite.texture:
		sprite.modulate = Color(0.7, 1.0, 0.7) if can_place else Color(1, 0.45, 0.45)
	else:
		sprite.modulate = Color.GREEN if can_place else Color.RED
	_sync_popout_sprites()

func deploy():
	deployed = true
	collision_shape.set_deferred("disabled", false)
	attack_timer.start()
	GameManager.register_tower(self)
	max_hp = Data.get_tower_max_hp(self)
	hp = max_hp
	_ensure_tower_health_bar()
	var pathfinder := get_tree().get_first_node_in_group("pathfinder")
	if pathfinder and pathfinder is WolfPathfinder and not GameManager.wolves_phase_towers:
		pathfinder.register_obstacle(global_position, WolfPathfinder.TOWER_OBSTACLE_RADIUS)
	if sprite.texture:
		sprite.modulate = TOWER_BRIGHTEN
	elif Data.TOWERS.has(base_line):
		sprite.modulate = Data.TOWERS[base_line]["color"] * TOWER_BRIGHTEN
	elif Data.TOWERS.has(tower_type):
		sprite.modulate = Data.TOWERS[tower_type]["color"] * TOWER_BRIGHTEN
	else:
		sprite.modulate = TOWER_BRIGHTEN
	_sync_popout_sprites()
	SFX.build()
	_refresh_combat_shapes()


func _ensure_tower_health_bar() -> void:
	if _health_bar == null or not is_instance_valid(_health_bar):
		_health_bar = HealthBar.new()
		_health_bar.name = "HealthBar"
		add_child(_health_bar)
	_health_bar.set_ratio(1.0)
	_health_bar.visible = false


func take_damage(amount: float) -> void:
	if not deployed or amount <= 0.0:
		return
	hp -= amount
	if _health_bar:
		_health_bar.visible = true
		_health_bar.set_ratio(hp / maxf(max_hp, 1.0))
	if hp <= 0.0:
		destroy_permanent()


func destroy_permanent() -> void:
	if not deployed:
		return
	deployed = false
	var snap := {
		"tower_type": tower_type,
		"base_line": base_line,
		"tier": tier,
		"stat_path": stat_path,
		"attack_mode": attack_mode,
		"element_key": element_key,
		"is_apex": is_apex,
		"spec_level": spec_level,
		"invested_gold": invested_gold,
		"position": global_position,
	}
	var cost := int(ceil(float(get_base_cost()) * Data.TOWER_REBUILD_COST_RATE))
	var marker := RebuildMarker.new()
	marker.setup(maxi(cost, 1), snap)
	var parent := get_parent()
	var pos: Vector2 = global_position
	GameManager.unregister_tower(self)
	hide_range_indicator()
	queue_free()
	if parent:
		parent.add_child(marker)
		marker.global_position = pos


func set_phase_passable(passable: bool) -> void:
	if collision_shape:
		collision_shape.set_deferred("disabled", passable)
	if passable and sprite:
		sprite.modulate = Color(1.18, 1.14, 1.08, 0.55)
		for outline in _outline_sprites:
			if is_instance_valid(outline):
				outline.modulate.a = 0.35
	elif sprite and deployed:
		sprite.modulate = TOWER_BRIGHTEN
		for outline in _outline_sprites:
			if is_instance_valid(outline):
				outline.modulate = Color(0.04, 0.05, 0.03, 0.92)
		_sync_popout_sprites()


func begin_drag() -> void:
	if not GameManager.towers_movable or not deployed:
		return
	_dragging = true
	var pathfinder := get_tree().get_first_node_in_group("pathfinder")
	if pathfinder and pathfinder is WolfPathfinder:
		pathfinder.refresh_obstacles(GameManager.wolves_phase_towers)


func drag_to(pos: Vector2) -> void:
	if not _dragging:
		return
	global_position = pos


func end_drag(valid: bool) -> void:
	if not _dragging:
		return
	_dragging = false
	var pathfinder := get_tree().get_first_node_in_group("pathfinder")
	if pathfinder and pathfinder is WolfPathfinder:
		pathfinder.refresh_obstacles(GameManager.wolves_phase_towers)
	if not valid:
		pass


func get_base_cost() -> int:
	var key := base_line if base_line != "" else tower_type
	if Data.TOWERS.has(key):
		return Data.TOWERS[key]["cost"] + invested_gold
	return invested_gold


func get_sell_refund() -> int:
	return int(get_base_cost() * 0.5)


func show_range_indicator() -> void:
	hide_range_indicator()
	var effective_range := attack_range * GameManager.range_mult
	var root := Node2D.new()
	root.name = "RangeIndicator"
	root.z_index = -2
	var fill := Polygon2D.new()
	fill.color = Color(0.35, 0.75, 1.0, 0.12)
	fill.polygon = _circle_points(effective_range, 48)
	root.add_child(fill)
	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = Color(0.45, 0.85, 1.0, 0.75)
	ring.closed = true
	ring.points = _circle_points(effective_range, 48)
	root.add_child(ring)
	add_child(root)
	range_indicator = root


func hide_range_indicator() -> void:
	if range_indicator and is_instance_valid(range_indicator):
		range_indicator.queue_free()
	range_indicator = null


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	for i in range(segments + 1):
		var angle := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	return pts

func _on_detection_area_body_entered(body: Node2D):
	if not deployed:
		return
	if not body.is_in_group("wolf"):
		return
	if GameManager.marked_wolf == body:
		current_target = body
	elif not current_target:
		current_target = body

func _on_detection_area_body_exited(body: Node2D):
	if body == current_target:
		current_target = null
		find_best_target()

func find_best_target():
	if not deployed:
		return
	var marked := GameManager.marked_wolf
	if is_instance_valid(marked) and marked.is_in_group("wolf"):
		for body in detection_area.get_overlapping_bodies():
			if body == marked:
				current_target = marked
				return
	var best: Node2D = null
	var best_dist: float = INF
	for body in detection_area.get_overlapping_bodies():
		if not body.is_in_group("wolf"):
			continue
		if body is Wolf and body.state == Wolf.WolfState.DEAD:
			continue
		var dist := global_position.distance_squared_to(body.global_position)
		if dist < best_dist:
			best_dist = dist
			best = body
	current_target = best


func _on_marked_wolf_changed(_wolf: Node2D) -> void:
	find_best_target()

func _on_attack_timer_timeout():
	if not deployed:
		return
	if not is_instance_valid(current_target):
		find_best_target()
	if current_target:
		fire()

func fire():
	pass

func apply_upgrade_visual(upgrade_key: String) -> void:
	var line := base_line if base_line != "" else tower_type
	var path := Data.get_upgrade_sprite_path(line, upgrade_key)
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2(TOWER_VISUAL_SCALE, TOWER_VISUAL_SCALE)
		_finish_visual_popout()


func upgrade_attribute():
	if upgrade_path != "" and upgrade_path != "attribute":
		return
	upgrade_path = "attribute"
	var upgrades = Data.TOWERS[tower_type]["attribute_upgrades"]
	var idx: int = mini(tower_level - 1, upgrades["damage"].size() - 1)
	if idx >= 0:
		damage += upgrades["damage"][idx]
		if upgrades.has("attack_speed") and idx < upgrades["attack_speed"].size():
			attack_speed += upgrades["attack_speed"][idx]
			attack_timer.wait_time = 1.0 / attack_speed
		if upgrades.has("attack_range") and idx < upgrades["attack_range"].size():
			attack_range += upgrades["attack_range"][idx]
			detection_area.get_node("CollisionShape2D").shape.radius = attack_range
			if range_indicator:
				show_range_indicator()
	tower_level += 1
	apply_upgrade_visual("attribute")

func upgrade_element(element_key: String):
	if upgrade_path != "" and upgrade_path != element_key:
		return
	upgrade_path = element_key
	element_level += 1
	apply_upgrade_visual(element_key)


func _damage_style() -> String:
	match element_key:
		"fire", "burn", "explosive":
			return "fire"
		"ice", "slow":
			return "ice"
		"lightning", "shock", "stun":
			return "lightning"
		"poison":
			return "poison"
		_:
			return "normal"
