extends Node2D
class_name TowerPicker

const TOWER_TYPES: Array[String] = ["arrow", "cannon", "shock"]
const PICKER_RADIUS := 92.0
const HIT_RADIUS := 52.0
const SPRITE_SCALE := 0.48
const PLACEMENT_DOT_RADIUS := 9.0
const FOOTPRINT_RADIUS := 16.0

var _center: Vector2 = Vector2.ZERO
var _active: bool = false
var _position_locked: bool = false
var _placement_valid: bool = true
var _invalid_reason: String = ""
var _option_nodes: Array[Node2D] = []


func _ready() -> void:
	visible = false
	_build_option_sprites()


func _build_option_sprites() -> void:
	for tower_type in TOWER_TYPES:
		var option := Node2D.new()
		option.name = tower_type
		var sprite := Sprite2D.new()
		var tex_path := "res://assets/sprites/tower_%s.png" % tower_type
		if ResourceLoader.exists(tex_path):
			sprite.texture = load(tex_path)
		else:
			sprite.modulate = Data.TOWERS[tower_type]["color"]
		sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
		option.add_child(sprite)
		option.visible = false
		add_child(option)
		_option_nodes.append(option)


func begin_preview(world_pos: Vector2) -> void:
	_center = world_pos
	global_position = world_pos
	_active = true
	_position_locked = false
	_placement_valid = true
	_invalid_reason = ""
	visible = true
	_set_options_visible(false)
	queue_redraw()


func lock_position() -> void:
	if not _active:
		return
	_position_locked = true
	_set_options_visible(true)
	_update_option_tints()
	queue_redraw()


func unlock_position() -> void:
	if not _active:
		return
	_position_locked = false
	_set_options_visible(false)
	queue_redraw()


func update_preview(world_pos: Vector2) -> void:
	if not _active or _position_locked:
		return
	_center = world_pos
	global_position = world_pos
	queue_redraw()


func set_placement_valid(valid: bool, reason: String = "") -> void:
	_placement_valid = valid
	_invalid_reason = reason
	_update_option_tints()
	queue_redraw()


func is_placement_valid() -> bool:
	return _placement_valid


func is_position_locked() -> bool:
	return _position_locked


func get_invalid_reason() -> String:
	return _invalid_reason


func hide_picker() -> void:
	_active = false
	_position_locked = false
	visible = false
	_set_options_visible(false)
	queue_redraw()


func is_active() -> bool:
	return _active


func get_placement_pos() -> Vector2:
	return _center


func pick_type_at(world_pos: Vector2) -> String:
	if not _active or not _position_locked:
		return ""
	var best_type := ""
	var best_dist := HIT_RADIUS + 1.0
	for i in TOWER_TYPES.size():
		var option_world := global_position + _option_offset(i)
		var dist := world_pos.distance_to(option_world)
		if dist <= HIT_RADIUS and dist < best_dist:
			best_dist = dist
			best_type = TOWER_TYPES[i]
	return best_type


func _set_options_visible(show_options: bool) -> void:
	for i in _option_nodes.size():
		_option_nodes[i].visible = show_options
		if show_options:
			_option_nodes[i].position = _option_offset(i)


func _option_offset(index: int) -> Vector2:
	var angle := TAU * float(index) / float(TOWER_TYPES.size()) - PI / 2.0
	return Vector2(cos(angle), sin(angle)) * PICKER_RADIUS


func _update_option_tints() -> void:
	if not _position_locked:
		return
	var tint := Color.WHITE if _placement_valid else Color(1.0, 0.55, 0.55, 0.85)
	for option in _option_nodes:
		var sprite := option.get_child(0) as Sprite2D
		if sprite:
			sprite.modulate = tint


func _draw() -> void:
	if not _active:
		return
	var marker_color := Color(0.25, 0.95, 0.35, 0.95) if _placement_valid else Color(1.0, 0.2, 0.2, 0.95)
	draw_circle(Vector2.ZERO, PLACEMENT_DOT_RADIUS + 3.0, Color(1, 1, 1, 0.35))
	draw_circle(Vector2.ZERO, PLACEMENT_DOT_RADIUS, marker_color)
	draw_arc(Vector2.ZERO, FOOTPRINT_RADIUS, 0.0, TAU, 32, Color(marker_color.r, marker_color.g, marker_color.b, 0.45), 2.0)
	if not _position_locked:
		return
	var font := ThemeDB.fallback_font
	var font_size := 15
	for i in TOWER_TYPES.size():
		var offset := _option_offset(i)
		var cost_text := "%dG" % Data.TOWERS[TOWER_TYPES[i]]["cost"]
		var text_size := font.get_string_size(cost_text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		draw_string(
			font,
			offset + Vector2(-text_size.x * 0.5, 34),
			cost_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color(1, 1, 1, 0.95)
		)
