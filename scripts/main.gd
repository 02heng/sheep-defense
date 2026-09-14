extends Node2D

@onready var sheep_node: Sheep = $Sheep
@onready var cave_node: Marker2D = $Cave
@onready var cave_detector: Area2D = $CaveDetector
@onready var spawner: WolfSpawner = $WolfSpawner
@onready var pathfinder: WolfPathfinder = $WolfPathfinder
@onready var fence: Fence = $Fence
@onready var hud: GameHUD = $UI/HUD
@onready var tower_container: Node2D = $Towers
@onready var tower_picker: TowerPicker = $TowerPicker
@onready var tower_manage_picker: TowerManagePicker = $TowerManagePicker
@onready var grass_bg: Sprite2D = $GrassBg

var selected_tower: TowerBase = null
var _placement_validate_cooldown: float = 0.0
var _relocating_tower: TowerBase = null
var _portal_root: Node2D = null
const WOLF_PICK_RADIUS := 42.0
const TOWER_PICK_RADIUS := 28.0
const DEFAULT_BG := "res://assets/sprites/grass_bg.png"
## No towers inside this radius of the wolf cave / spawn point.
const SPAWN_KEEP_OUT_RADIUS := 140.0

const PORTAL_ANCHORS := [
	[Vector2(280, 180), Vector2(900, 200)],
	[Vector2(320, 520), Vector2(980, 480)],
	[Vector2(500, 140), Vector2(700, 560)],
]

func _ready():
	GameManager.begin_match()
	GameManager.sheep = sheep_node
	GameManager.spawner_ref = spawner
	cave_node.add_to_group("cave")
	cave_detector.body_entered.connect(_on_cave_detector_body_entered)
	spawner.pathfinder = pathfinder
	spawner.wolf_spawned.connect(_on_wolf_spawned)
	GameManager.phase_changed.connect(_on_phase_changed)
	GameManager.wave_changed.connect(_on_wave_changed)
	GameManager.wolf_marked.connect(_on_wolf_marked)
	GameManager.wave_modifiers_changed.connect(_on_wave_modifiers_changed)
	_portal_root = Node2D.new()
	_portal_root.name = "Portals"
	add_child(_portal_root)
	_apply_background(DEFAULT_BG)
	if has_node("UI"):
		$UI.process_mode = Node.PROCESS_MODE_ALWAYS
	if hud:
		hud.process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if _relocating_tower and is_instance_valid(_relocating_tower):
		_relocating_tower.drag_to(_viewport_to_world(get_viewport().get_mouse_position()))
	if not tower_picker.is_active():
		return
	_placement_validate_cooldown -= delta
	if _placement_validate_cooldown <= 0.0:
		_placement_validate_cooldown = 0.08
		_refresh_tower_picker_validity()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var world_pos := _event_to_world_pos(event)
		if tower_manage_picker.is_active():
			tower_manage_picker.update_hover(world_pos)
		elif tower_picker.is_active() and not tower_picker.is_position_locked():
			tower_picker.update_preview(world_pos)
		_update_cursor(world_pos)
	if event is InputEventMouseButton and event.pressed:
		var click_pos := _event_to_world_pos(event)
		if event.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click(click_pos)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_handle_right_click(click_pos)
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if tower_picker.is_active() or tower_manage_picker.is_active():
			_cancel_build_flow()
		else:
			GameManager.toggle_pause()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode == KEY_P:
		GameManager.toggle_pause()
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		var wolf := _get_wolf_at(_viewport_to_world(get_viewport().get_mouse_position()))
		if wolf:
			_mark_wolf(wolf)
		get_viewport().set_input_as_handled()


func _viewport_to_world(viewport_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * viewport_pos


func _event_to_world_pos(event: InputEventMouse) -> Vector2:
	return _viewport_to_world(event.position)


func _handle_left_click(pos: Vector2) -> void:
	if _is_over_interactive_ui():
		return

	if _relocating_tower and is_instance_valid(_relocating_tower):
		var check := _validate_tower_placement(pos, _relocating_tower)
		_relocating_tower.end_drag(check.valid)
		if check.valid:
			_relocating_tower.global_position = pos
			pathfinder.refresh_obstacles(GameManager.wolves_phase_towers)
			hud.show_hint("炮塔已移动")
		else:
			hud.show_hint(check.reason)
		_relocating_tower = null
		return

	var marker := _get_rebuild_marker_at(pos)
	if marker:
		if marker.try_rebuild():
			_rebuild_from_marker(marker)
			hud.show_hint("炮塔已重建")
		else:
			hud.show_hint("金币不足，无法重建")
		return

	if tower_picker.is_active():
		if tower_picker.is_position_locked():
			var picked := tower_picker.pick_type_at(pos)
			if picked != "":
				var place_pos := tower_picker.get_placement_pos()
				var check := _validate_tower_placement(place_pos)
				if not check.valid:
					hud.show_hint(check.reason)
					return
				tower_picker.hide_picker()
				_deselect_tower()
				_place_tower_at(picked, place_pos)
			return
		tower_picker.update_preview(pos)
		tower_picker.lock_position()
		_refresh_tower_picker_validity()
		_placement_validate_cooldown = 0.0
		return

	if tower_manage_picker.is_active():
		var action := tower_manage_picker.pick_action_at(pos)
		if action != "":
			_execute_tower_action(action)
		elif tower_manage_picker.is_outside_picker(pos):
			_deselect_tower()
		return

	var wolf := _get_wolf_at(pos)
	var tower := _get_tower_at(pos)
	if wolf and tower:
		if pos.distance_squared_to(wolf.global_position) <= pos.distance_squared_to(tower.global_position):
			if _mark_wolf(wolf):
				return
		else:
			_select_or_relocate_tower(tower)
			return
	elif wolf:
		if _mark_wolf(wolf):
			return
	elif tower:
		_select_or_relocate_tower(tower)
		return

	if _can_build():
		_deselect_tower()
		tower_picker.begin_preview(pos)
		_refresh_tower_picker_validity()
		_placement_validate_cooldown = 0.0
		return

	_deselect_tower()


func _can_build() -> bool:
	return GameManager.phase != GameManager.Phase.GAME_OVER


func _can_sell_tower() -> bool:
	return GameManager.phase != GameManager.Phase.GAME_OVER


func _select_tower(tower: TowerBase) -> void:
	_deselect_tower()
	selected_tower = tower
	tower.show_range_indicator()
	tower_manage_picker.show_for(tower)


func _deselect_tower() -> void:
	if selected_tower and is_instance_valid(selected_tower):
		selected_tower.hide_range_indicator()
	selected_tower = null
	tower_manage_picker.hide_picker()


func _execute_tower_action(action_id: String) -> void:
	if not selected_tower or not is_instance_valid(selected_tower):
		return
	if action_id == "sell":
		_on_tower_sell_requested(selected_tower)
		return
	if Data.uses_evolution_tree(selected_tower.base_line):
		var result: Dictionary = selected_tower.apply_evolution(action_id)
		if result.get("ok", false):
			if selected_tower.has_method("show_range_indicator"):
				selected_tower.show_range_indicator()
			tower_manage_picker.show_for(selected_tower)
			hud.show_hint("已进化为 %s" % str(result.get("label", selected_tower.tower_type)))
		else:
			hud.show_hint(str(result.get("reason", "升级失败")))
		return
	match action_id:
		"attribute":
			if GameManager.spend_gold(Data.ATTRIBUTE_UPGRADE_COST):
				selected_tower.upgrade_attribute()
				if selected_tower.has_method("show_range_indicator"):
					selected_tower.show_range_indicator()
				tower_manage_picker.show_for(selected_tower)
				hud.show_hint("属性已升级")
			else:
				hud.show_hint("金币不足！")
		_:
			if action_id.begins_with("element:"):
				var key := action_id.substr(8)
				var cost: int = Data.TOWERS[selected_tower.tower_type]["element_upgrades"][key]["cost"]
				if GameManager.spend_gold(cost):
					selected_tower.upgrade_element(key)
					tower_manage_picker.show_for(selected_tower)
					hud.show_hint("元素升级完成")
				else:
					hud.show_hint("金币不足！")


func _handle_right_click(pos: Vector2) -> void:
	if tower_picker.is_active() and tower_picker.is_position_locked():
		tower_picker.unlock_position()
		tower_picker.update_preview(pos)
		_refresh_tower_picker_validity()
		_placement_validate_cooldown = 0.0
		hud.show_hint("已取消选位，移动鼠标重新选择")
		return
	_cancel_build_flow()


func _cancel_build_flow() -> void:
	tower_picker.hide_picker()
	_deselect_tower()


func _is_over_interactive_ui() -> bool:
	var control := get_viewport().gui_get_hovered_control()
	while control:
		if control is Button:
			return true
		if control.name == "UpgradePanel" and control.visible:
			return true
		if control.name == "GameOverPanel" and control.visible:
			return true
		if control.name == "PausePanel" and control.visible:
			return true
		if control.name == "EventInfoPanel" and control.visible:
			return true
		control = control.get_parent()
	return false


func _update_cursor(world_pos: Vector2) -> void:
	# UI buttons use Control.mouse_default_cursor_shape; leave them alone.
	if _is_over_interactive_ui():
		return
	var hand := false
	if _relocating_tower and is_instance_valid(_relocating_tower):
		hand = true
	elif tower_manage_picker.is_active() and tower_manage_picker.pick_action_at(world_pos) != "":
		hand = true
	elif tower_picker.is_active() and tower_picker.is_position_locked() and tower_picker.pick_type_at(world_pos) != "":
		hand = true
	elif _get_rebuild_marker_at(world_pos) != null:
		hand = true
	elif _get_tower_at(world_pos) != null:
		hand = true
	DisplayServer.cursor_set_shape(
		DisplayServer.CURSOR_POINTING_HAND if hand else DisplayServer.CURSOR_ARROW
	)


func _get_tower_at(pos: Vector2) -> TowerBase:
	var best: TowerBase = null
	var best_dist := TOWER_PICK_RADIUS * TOWER_PICK_RADIUS
	for node in get_tree().get_nodes_in_group("tower"):
		if not node is TowerBase:
			continue
		var tower := node as TowerBase
		if not tower.deployed:
			continue
		var dist := pos.distance_squared_to(tower.global_position)
		if dist < best_dist:
			best_dist = dist
			best = tower
	return best

func _on_phase_changed(phase: GameManager.Phase):
	if phase == GameManager.Phase.GAME_OVER:
		_cancel_build_flow()
		get_tree().paused = true

func _on_wave_changed(_wave: int):
	# Spawner + events are owned by GameManager.start_next_wave().
	pass


func _on_wave_modifiers_changed(effect: Dictionary) -> void:
	_apply_background(str(effect.get("bg_path", DEFAULT_BG)))
	_apply_phase_mode(bool(effect.get("wolves_phase_towers", false)))
	_clear_portals()
	var portal_count := int(effect.get("spawn_portals", 0))
	if portal_count > 0:
		_spawn_portals(portal_count)


func _apply_background(path: String) -> void:
	if grass_bg == null:
		return
	# Endless wave 100+ locks to one fixed endgame background (no per-event art).
	var endgame := GameManager.game_mode == GameManager.GameMode.ENDLESS \
		and (GameManager.current_wave >= GameManager.ENDLESS_PREP_START_WAVE or GameManager.is_combat_prep())
	var use_path := GameManager.ENDLESS_PREP_BG if endgame else path
	if not ResourceLoader.exists(use_path):
		use_path = DEFAULT_BG
	if ResourceLoader.exists(use_path):
		grass_bg.texture = load(use_path)
	grass_bg.modulate = Color.WHITE if endgame else _bg_tint_for_event(GameManager.current_event)


func _bg_tint_for_event(kind: WaveEvents.Kind) -> Color:
	match kind:
		WaveEvents.Kind.RUSH:
			return Color(1.15, 0.85, 0.8)
		WaveEvents.Kind.ALPHA:
			return Color(0.75, 0.8, 0.95)
		WaveEvents.Kind.FOG:
			return Color(0.85, 0.9, 0.88)
		WaveEvents.Kind.RELOCATE:
			return Color(0.85, 1.05, 1.1)
		WaveEvents.Kind.PHASE:
			return Color(0.9, 0.95, 1.15)
		WaveEvents.Kind.SHORT_RANGE:
			return Color(0.9, 0.85, 0.8)
		WaveEvents.Kind.SIEGE:
			return Color(1.1, 0.75, 0.65)
		WaveEvents.Kind.EVASION:
			return Color(0.95, 1.1, 0.9)
		WaveEvents.Kind.WANDER:
			return Color(1.0, 1.05, 0.85)
		WaveEvents.Kind.RELAY:
			return Color(1.05, 0.95, 1.1)
		WaveEvents.Kind.PORTAL:
			return Color(0.95, 0.85, 1.15)
		WaveEvents.Kind.SCATTER:
			return Color(0.95, 1.05, 0.9)
		WaveEvents.Kind.BLOOD_MOON:
			return Color(1.25, 0.7, 0.7)
		WaveEvents.Kind.IRONHIDE:
			return Color(0.85, 0.88, 0.95)
		WaveEvents.Kind.SWARM:
			return Color(1.05, 0.95, 0.8)
		WaveEvents.Kind.GREED:
			return Color(1.15, 1.05, 0.7)
		WaveEvents.Kind.FATIGUE:
			return Color(0.9, 0.88, 0.82)
		WaveEvents.Kind.REGEN:
			return Color(0.8, 1.1, 0.85)
		WaveEvents.Kind.HUNTER:
			return Color(1.1, 0.85, 0.7)
		WaveEvents.Kind.ECLIPSE:
			return Color(0.65, 0.7, 0.85)
		WaveEvents.Kind.FRENZY:
			return Color(1.2, 0.9, 0.75)
		_:
			return Color.WHITE


func _apply_phase_mode(enabled: bool) -> void:
	for tower in GameManager.towers:
		if is_instance_valid(tower) and tower is TowerBase:
			(tower as TowerBase).set_phase_passable(enabled)
	pathfinder.refresh_obstacles(enabled)


func _clear_portals() -> void:
	if _portal_root == null:
		return
	for child in _portal_root.get_children():
		child.queue_free()


func _spawn_portals(count: int) -> void:
	_clear_portals()
	var n := mini(count, PORTAL_ANCHORS.size())
	var order := PORTAL_ANCHORS.duplicate()
	order.shuffle()
	for i in n:
		var portal_scr = load("res://scripts/systems/portal_pair.gd")
		if portal_scr == null:
			continue
		var pair = portal_scr.new()
		pair.add_to_group("portal_pair")
		_portal_root.add_child(pair)
		var a: Vector2 = order[i][0] + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		var b: Vector2 = order[i][1] + Vector2(randf_range(-20, 20), randf_range(-20, 20))
		pair.setup(a, b)


func _select_or_relocate_tower(tower: TowerBase) -> void:
	if GameManager.towers_movable:
		_deselect_tower()
		_relocating_tower = tower
		tower.begin_drag()
		hud.show_hint("拖动炮塔，再点击放置")
		return
	_select_tower(tower)


func _get_rebuild_marker_at(pos: Vector2) -> RebuildMarker:
	var best: RebuildMarker = null
	var best_d := 36.0 * 36.0
	for node in get_tree().get_nodes_in_group("rebuild_marker"):
		if not node is RebuildMarker:
			continue
		var m := node as RebuildMarker
		var d := pos.distance_squared_to(m.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best


func _rebuild_from_marker(marker: RebuildMarker) -> void:
	var snap: Dictionary = marker.snapshot
	var line := str(snap.get("base_line", "arrow"))
	if not Data.TOWERS.has(line):
		line = "arrow"
	var scene = load(Data.TOWERS[line]["scene"])
	var tower: TowerBase = scene.instantiate()
	tower_container.add_child(tower)
	tower.setup(line)
	tower.global_position = snap.get("position", marker.global_position)
	tower.tower_type = str(snap.get("tower_type", line))
	tower.base_line = line
	tower.tier = int(snap.get("tier", 0))
	tower.stat_path = str(snap.get("stat_path", ""))
	tower.attack_mode = str(snap.get("attack_mode", tower.attack_mode))
	tower.element_key = str(snap.get("element_key", ""))
	tower.is_apex = bool(snap.get("is_apex", false))
	tower.spec_level = int(snap.get("spec_level", 0))
	tower.invested_gold = int(snap.get("invested_gold", 0))
	tower._apply_def_stat_mods(tower.tower_type)
	if tower.spec_level > 0:
		tower.damage *= pow(Data.SPEC_DAMAGE_MULT, float(tower.spec_level))
		tower.attack_speed *= pow(Data.SPEC_ASPD_MULT, float(tower.spec_level))
		tower.attack_speed = maxf(tower.attack_speed, 0.25)
	tower._refresh_tower_visual()
	tower.deploy()
	tower.turret_clicked.connect(_on_tower_clicked)
	marker.queue_free()


func _check_physics_placement(pos: Vector2) -> bool:
	var test_shape := CircleShape2D.new()
	test_shape.radius = 12.0
	var params := PhysicsShapeQueryParameters2D.new()
	params.shape = test_shape
	params.transform = Transform2D(0.0, pos)
	params.collision_mask = 1
	return get_world_2d().direct_space_state.intersect_shape(params, 8).is_empty()


func _validate_tower_placement(pos: Vector2, ignore_tower: TowerBase = null) -> Dictionary:
	if _is_in_spawn_keepout(pos):
		return {"valid": false, "reason": "出生点附近不能建造，请远离洞穴"}
	if fence and fence.is_in_build_keepout(pos):
		return {"valid": false, "reason": "羊圈周围不能建造，请离开围栏区域"}
	if not _check_physics_placement(pos):
		return {"valid": false, "reason": "此处不能建造，请移到开阔草地（远离围栏）"}
	if not _is_spacing_valid_excluding(pos, ignore_tower):
		return {"valid": false, "reason": "塔之间距离太近，需留出狼通过的通道"}
	if pathfinder.would_block_path(pos):
		return {"valid": false, "reason": "此处建造会堵死狼的通路，无法放置"}
	return {"valid": true, "reason": ""}


func _is_in_spawn_keepout(pos: Vector2) -> bool:
	var spawn_pos := spawner.global_position if spawner else (cave_node.global_position if cave_node else Vector2(100, 360))
	return pos.distance_to(spawn_pos) < SPAWN_KEEP_OUT_RADIUS


func _is_spacing_valid_excluding(pos: Vector2, ignore_tower: TowerBase) -> bool:
	var min_dist := pathfinder.get_min_tower_center_distance()
	for tower in GameManager.towers:
		if not is_instance_valid(tower):
			continue
		if ignore_tower and tower == ignore_tower:
			continue
		if pos.distance_to(tower.global_position) < min_dist:
			return false
	return true


func _refresh_tower_picker_validity() -> void:
	if not tower_picker.is_active():
		return
	var check := _validate_tower_placement(tower_picker.get_placement_pos())
	tower_picker.set_placement_valid(check.valid, check.reason)


func _place_tower_at(tower_type: String, pos: Vector2) -> void:
	if not _can_build():
		return
	var check := _validate_tower_placement(pos)
	if not check.valid:
		hud.show_hint(check.reason)
		return
	var tower_scene = load(Data.TOWERS[tower_type]["scene"])
	var tower: TowerBase = tower_scene.instantiate()
	add_child(tower)
	tower.setup(tower_type)
	tower.global_position = pos
	tower.check_placement_validity()
	if not tower.can_place:
		tower.queue_free()
		hud.show_hint("此处不能建造，请移到开阔草地（远离围栏）")
		return
	if not GameManager.spend_gold(Data.TOWERS[tower_type]["cost"]):
		tower.queue_free()
		hud.show_hint("金币不足！")
		return
	tower.deploy()
	tower.reparent(tower_container)
	tower.turret_clicked.connect(_on_tower_clicked)
	hud.show_hint("炮塔已放置")

func _on_tower_clicked(tower: TowerBase):
	_select_tower(tower)

func _on_tower_sell_requested(tower: TowerBase) -> void:
	if not _can_sell_tower():
		hud.show_hint("无法卖出炮塔")
		return
	if not is_instance_valid(tower):
		return
	var refund := tower.get_sell_refund() if tower.has_method("get_sell_refund") else int(tower.get_base_cost() * 0.5)
	GameManager.add_gold(refund)
	GameManager.unregister_tower(tower)
	if selected_tower == tower:
		_deselect_tower()
	else:
		tower.hide_range_indicator()
	tower.queue_free()
	hud.show_hint("已卖出，返还 %d 金币" % refund)

func _get_wolf_at(pos: Vector2) -> Wolf:
	var best: Wolf = null
	var best_dist := WOLF_PICK_RADIUS * WOLF_PICK_RADIUS
	for node in get_tree().get_nodes_in_group("wolf"):
		if not node is Wolf:
			continue
		var wolf := node as Wolf
		if wolf.state == Wolf.WolfState.DEAD:
			continue
		var dist := pos.distance_squared_to(wolf.global_position)
		if dist < best_dist:
			best_dist = dist
			best = wolf
	return best


func _mark_wolf(wolf: Wolf) -> bool:
	if not wolf:
		return false
	_deselect_tower()
	var was_marked := GameManager.marked_wolf == wolf
	GameManager.mark_wolf(wolf)
	if was_marked:
		hud.show_hint("已取消标记")
	else:
		hud.show_hint("已标记目标，范围内炮塔优先攻击")
	return true

func _on_wolf_spawned(wolf: Wolf):
	wolf.set_pathfinder(pathfinder)

func _on_cave_detector_body_entered(body: Node2D):
	if not GameManager.sheep_grabbed:
		return
	if body.is_in_group("wolf") and body is Wolf and body.state == Wolf.WolfState.CARRYING_SHEEP:
		GameManager.end_game(false)

func _on_wolf_marked(wolf: Node2D):
	for w in get_tree().get_nodes_in_group("wolf"):
		if w.has_node("MarkIndicator"):
			w.get_node("MarkIndicator").queue_free()
		if w is Wolf:
			(w as Wolf).is_marked = false
	if not is_instance_valid(wolf) or not wolf is Wolf:
		return
	wolf.is_marked = true
	var marker := Polygon2D.new()
	marker.name = "MarkIndicator"
	marker.color = Color(1.0, 0.85, 0.0, 0.85)
	marker.z_index = 10
	var pts: PackedVector2Array = []
	for i in range(3):
		var angle := TAU * float(i) / 3.0 - PI / 2.0
		pts.append(Vector2(cos(angle), sin(angle)) * 14.0)
	marker.polygon = pts
	marker.position = Vector2(0, -36)
	wolf.add_child(marker)
