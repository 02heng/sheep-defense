extends StaticBody2D
class_name Fence

@export var pen_top_left: Vector2 = Vector2(952, 463)
@export var pen_bottom_right: Vector2 = Vector2(1248, 662)
@export var fence_thickness: float = 8.0
@export var gap_y_start: float = 520.0
@export var gap_y_end: float = 580.0

var _fence_tex: Texture2D

func _ready():
	add_to_group("obstacle")
	add_to_group("fence")
	if ResourceLoader.exists("res://assets/sprites/fence.png"):
		_fence_tex = load("res://assets/sprites/fence.png")
	_build_rectangular_fence()
	_draw_fence_visuals()

func _build_rectangular_fence():
	var tl := pen_top_left
	var br := pen_bottom_right

	# Top wall: horizontal
	_add_wall(tl, Vector2(br.x, tl.y))

	# Right wall: vertical
	_add_wall(Vector2(br.x, tl.y), br)

	# Bottom wall: horizontal
	_add_wall(Vector2(tl.x, br.y), br)

	# Left wall: vertical, with gap
	if gap_y_start > tl.y:
		_add_wall(tl, Vector2(tl.x, gap_y_start))
	if gap_y_end < br.y:
		_add_wall(Vector2(tl.x, gap_y_end), Vector2(tl.x, br.y))

	call_deferred("_register_as_obstacles")


func get_pen_exit_position() -> Vector2:
	return get_pen_gap_position()


func get_pen_gap_position() -> Vector2:
	return Vector2(pen_top_left.x - 28.0, (gap_y_start + gap_y_end) * 0.5)


func contains_point(world_pos: Vector2) -> bool:
	return world_pos.x >= pen_top_left.x \
		and world_pos.x <= pen_bottom_right.x \
		and world_pos.y >= pen_top_left.y \
		and world_pos.y <= pen_bottom_right.y

func _add_wall(from: Vector2, to: Vector2):
	var mid := (from + to) / 2.0
	var length := from.distance_to(to)
	var is_vertical: bool = abs(from.x - to.x) < 1.0

	var seg := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(length, fence_thickness)
	seg.shape = rect
	seg.global_position = mid
	if is_vertical:
		seg.rotation = PI / 2.0

	add_child(seg)


func _draw_fence_visuals() -> void:
	var tl := pen_top_left
	var br := pen_bottom_right
	var segments: Array[Array] = [
		[tl, Vector2(br.x, tl.y)],
		[Vector2(br.x, tl.y), br],
		[Vector2(tl.x, br.y), br],
	]
	if gap_y_start > tl.y:
		segments.append([tl, Vector2(tl.x, gap_y_start)])
	if gap_y_end < br.y:
		segments.append([Vector2(tl.x, gap_y_end), Vector2(tl.x, br.y)])

	for seg in segments:
		_add_visual_segment(seg[0], seg[1])


func _add_visual_segment(from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = fence_thickness + 2.0
	line.default_color = Data.FENCE_COLOR
	line.antialiased = true
	line.z_index = -5
	add_child(line)

	if _fence_tex:
		var step := 40.0
		var dir := (to - from).normalized()
		var length := from.distance_to(to)
		var count := int(length / step)
		for i in range(count + 1):
			var post := Sprite2D.new()
			post.texture = _fence_tex
			post.global_position = from + dir * step * i
			post.z_index = -4
			post.scale = Vector2(0.32, 0.32)
			if abs(dir.x) > 0.5:
				post.rotation = PI / 2.0
			add_child(post)


func _register_as_obstacles():
	var pathfinder := get_tree().get_first_node_in_group("pathfinder")
	if not pathfinder or not pathfinder is WolfPathfinder:
		return

	for seg in get_children():
		if not seg is CollisionShape2D:
			continue
		var shape_rect := seg.shape as RectangleShape2D
		var half_len := shape_rect.size.x / 2.0
		var center: Vector2 = seg.global_position
		var is_vertical: bool = abs(seg.rotation - PI / 2.0) < 0.01

		if is_vertical:
			pathfinder.register_wall_segment(
				center + Vector2(0, -half_len),
				center + Vector2(0, half_len)
			)
		else:
			pathfinder.register_wall_segment(
				center + Vector2(-half_len, 0),
				center + Vector2(half_len, 0)
			)

	pathfinder.open_pen_gap(pen_top_left.x, gap_y_start, gap_y_end)
