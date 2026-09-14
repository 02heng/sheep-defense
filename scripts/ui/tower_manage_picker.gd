extends Node2D
class_name TowerManagePicker

const PICKER_RADIUS := 100.0
const HIT_RADIUS := 46.0
const SPRITE_SCALE := 0.45

var _tower: TowerBase = null
var _active: bool = false
var _options: Array[Dictionary] = []
var _hover_id: String = ""
var _sell_refund: int = 0


func _ready() -> void:
	visible = false
	z_index = 16


func show_for(tower: TowerBase) -> void:
	hide_picker()
	if not is_instance_valid(tower):
		return
	_tower = tower
	global_position = tower.global_position
	_rebuild_options()
	_active = _options.size() > 0
	visible = _active
	queue_redraw()


func hide_picker() -> void:
	_active = false
	_tower = null
	_options.clear()
	_hover_id = ""
	_sell_refund = 0
	for child in get_children():
		child.queue_free()
	visible = false
	queue_redraw()


func is_active() -> bool:
	return _active


func get_tower() -> TowerBase:
	return _tower


func is_outside_picker(world_pos: Vector2) -> bool:
	if not _active:
		return true
	return world_pos.distance_to(global_position) > PICKER_RADIUS + HIT_RADIUS + 20.0


func pick_action_at(world_pos: Vector2) -> String:
	if not _active:
		return ""
	var best_id := ""
	var best_dist := HIT_RADIUS + 1.0
	for option in _options:
		var option_world: Vector2 = global_position + option["offset"]
		var dist := world_pos.distance_to(option_world)
		if dist <= HIT_RADIUS and dist < best_dist:
			best_dist = dist
			best_id = option["id"]
	return best_id


func update_hover(world_pos: Vector2) -> void:
	if not _active:
		_hover_id = ""
		return
	var picked := pick_action_at(world_pos)
	_hover_id = picked
	queue_redraw()


func _rebuild_options() -> void:
	for child in get_children():
		child.queue_free()
	_options.clear()
	_hover_id = ""

	var actions: Array[Dictionary] = []
	var line := _resolve_line(_tower)

	if Data.uses_evolution_tree(line):
		# Keep picker usable even if the tower lost base_line somehow.
		if _tower.base_line.is_empty():
			_tower.base_line = line
		for opt in Data.get_evolution_options(_tower):
			actions.append(_make_action(opt["id"], int(opt["cost"]), str(opt.get("sprite_path", ""))))
	else:
		var tower_type := _tower.tower_type
		if not Data.TOWERS.has(tower_type):
			tower_type = line if Data.TOWERS.has(line) else "arrow"
		var type_cfg: Dictionary = Data.TOWERS[tower_type]
		if _tower.upgrade_path == "":
			actions.append(_make_action("attribute", Data.ATTRIBUTE_UPGRADE_COST, Data.get_upgrade_sprite_path(tower_type, "attribute")))
			var elems: Dictionary = type_cfg.get("element_upgrades", {})
			for elem_key in elems.keys():
				var cfg: Dictionary = elems[elem_key]
				actions.append(_make_action("element:%s" % elem_key, int(cfg.get("cost", 0)), Data.get_upgrade_sprite_path(tower_type, str(elem_key))))
		elif _tower.upgrade_path == "attribute" and _tower.tower_level < 4:
			actions.append(_make_action("attribute", Data.ATTRIBUTE_UPGRADE_COST, Data.get_upgrade_sprite_path(tower_type, "attribute")))
		elif _tower.upgrade_path != "":
			var elems2: Dictionary = type_cfg.get("element_upgrades", {})
			if elems2.has(_tower.upgrade_path):
				var elem_cfg: Dictionary = elems2[_tower.upgrade_path]
				var levels: Array = elem_cfg.get("levels", [])
				if _tower.element_level < levels.size():
					actions.append(_make_action(
						"element:%s" % _tower.upgrade_path,
						int(elem_cfg.get("cost", 0)),
						Data.get_upgrade_sprite_path(tower_type, _tower.upgrade_path)
					))

	if GameManager.phase != GameManager.Phase.GAME_OVER:
		_sell_refund = _tower.get_sell_refund() if _tower.has_method("get_sell_refund") else int(_tower.get_base_cost() * 0.5)
		actions.append(_make_action("sell", _sell_refund, Data.get_sell_icon_path(), true))

	for i in actions.size():
		var offset := _option_offset(i, actions.size())
		actions[i]["offset"] = offset
		_add_option_node(actions[i], offset)
	_options = actions


func _resolve_line(tower: TowerBase) -> String:
	if tower == null:
		return "arrow"
	var line := tower.base_line
	if Data.uses_evolution_tree(line):
		return line
	var ttype := tower.tower_type
	for candidate in ["arrow", "cannon", "shock"]:
		if ttype == candidate or ttype.begins_with(candidate + "_"):
			return candidate
	if Data.TOWERS.has(ttype):
		return ttype
	return "arrow"


func _make_action(id: String, cost: int, sprite_path: String, hover_only_cost: bool = false) -> Dictionary:
	return {
		"id": id,
		"cost": cost,
		"sprite_path": sprite_path,
		"hover_only_cost": hover_only_cost,
	}


func _add_option_node(option: Dictionary, offset: Vector2) -> void:
	var root := Node2D.new()
	root.name = option["id"]
	root.position = offset

	if option["id"] == "sell" and option["sprite_path"] == "":
		var coin := _make_sell_coin_sprite()
		root.add_child(coin)
	else:
		var sprite := Sprite2D.new()
		if option["sprite_path"] != "" and ResourceLoader.exists(option["sprite_path"]):
			sprite.texture = load(option["sprite_path"])
		elif is_instance_valid(_tower):
			var base_path := "res://assets/sprites/tower_%s.png" % _tower.tower_type
			if ResourceLoader.exists(base_path):
				sprite.texture = load(base_path)
			sprite.modulate = _fallback_tint(option["id"])
		sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		root.add_child(sprite)

	add_child(root)


func _make_sell_coin_sprite() -> Node2D:
	var holder := Node2D.new()
	var bg := Polygon2D.new()
	var pts: PackedVector2Array = []
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		pts.append(Vector2(cos(angle), sin(angle)) * 22.0)
	bg.polygon = pts
	bg.color = Color(1.0, 0.82, 0.15, 0.95)
	holder.add_child(bg)
	var inner := Polygon2D.new()
	var inner_pts: PackedVector2Array = []
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		inner_pts.append(Vector2(cos(angle), sin(angle)) * 10.0)
	inner.polygon = inner_pts
	inner.color = Color(0.95, 0.7, 0.1, 0.9)
	holder.add_child(inner)
	return holder


func _fallback_tint(action_id: String) -> Color:
	if action_id == "attribute":
		return Color(1.0, 0.95, 0.7)
	if action_id.begins_with("element:"):
		var key := action_id.substr(8)
		match key:
			"fire", "burn", "explosive":
				return Color(1.0, 0.55, 0.35)
			"ice", "slow":
				return Color(0.55, 0.85, 1.0)
			"lightning", "shock", "stun":
				return Color(1.0, 0.95, 0.45)
			"poison":
				return Color(0.55, 1.0, 0.45)
	return Color.WHITE


func _option_offset(index: int, total: int) -> Vector2:
	var angle := TAU * float(index) / float(maxi(total, 1)) - PI / 2.0
	return Vector2(cos(angle), sin(angle)) * PICKER_RADIUS


func _draw() -> void:
	if not _active:
		return

	var font := ThemeDB.fallback_font
	var font_size := 14

	for option in _options:
		var offset: Vector2 = option["offset"]
		var is_hover: bool = option["id"] == _hover_id
		if is_hover:
			draw_arc(offset, HIT_RADIUS + 4.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.2, 0.85), 2.5)

		if option["id"] == "sell" and is_hover:
			var tip := "卖出 +%dG" % _sell_refund
			var tip_size := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var tip_pos := offset + Vector2(-tip_size.x * 0.5, -HIT_RADIUS - 18.0)
			draw_rect(Rect2(tip_pos + Vector2(-6, -4), tip_size + Vector2(12, 8)), Color(0.05, 0.05, 0.08, 0.88))
			draw_string(font, tip_pos, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.9, 0.35))
			continue

		if not option.get("hover_only_cost", false):
			var cost_text := "%dG" % option["cost"]
			var text_size := font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			draw_string(
				font,
				offset + Vector2(-text_size.x * 0.5, 36),
				cost_text,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				font_size,
				Color(1, 1, 1, 0.95)
			)
