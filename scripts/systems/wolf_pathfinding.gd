extends Node
class_name WolfPathfinder

const AGENT_RADIUS := 14.0
const TOWER_OBSTACLE_RADIUS := 16.0
const MIN_WOLF_PASSAGE := 28.0
const WALL_PADDING_CELLS := 2
const SPAWN_POSITION := Vector2(100, 360)

var astar: AStar2D
var grid_cell_size: int = 32
var grid_width: int = 40
var grid_height: int = 23


func _ready():
	add_to_group("pathfinder")
	_build_grid()


func _build_grid() -> void:
	astar = AStar2D.new()
	for x in grid_width:
		for y in grid_height:
			var id := _cell_id(x, y)
			astar.add_point(id, grid_to_world(Vector2i(x, y)))
	for x in grid_width:
		for y in grid_height:
			var id := _cell_id(x, y)
			if x > 0:
				astar.connect_points(id, _cell_id(x - 1, y))
			if y > 0:
				astar.connect_points(id, _cell_id(x, y - 1))


func _cell_id(x: int, y: int) -> int:
	return x + y * grid_width


func world_to_grid(pos: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(pos.x / grid_cell_size), 0, grid_width - 1),
		clampi(int(pos.y / grid_cell_size), 0, grid_height - 1)
	)


func grid_to_world(gpos: Vector2i) -> Vector2:
	return Vector2(
		gpos.x * grid_cell_size + grid_cell_size * 0.5,
		gpos.y * grid_cell_size + grid_cell_size * 0.5
	)


func get_block_radius(tower_radius: float = TOWER_OBSTACLE_RADIUS) -> float:
	return tower_radius + AGENT_RADIUS


func get_min_tower_center_distance(tower_radius: float = TOWER_OBSTACLE_RADIUS) -> float:
	return get_block_radius(tower_radius) * 2.0 + MIN_WOLF_PASSAGE


func is_spacing_valid(pos: Vector2, tower_radius: float = TOWER_OBSTACLE_RADIUS) -> bool:
	var min_dist := get_min_tower_center_distance(tower_radius)
	for tower in GameManager.towers:
		if is_instance_valid(tower):
			if pos.distance_to(tower.global_position) < min_dist:
				return false
	return true


func would_block_path(pos: Vector2, tower_radius: float = TOWER_OBSTACLE_RADIUS) -> bool:
	return not has_viable_path_after_obstacle(pos, tower_radius)


func has_viable_path_after_obstacle(pos: Vector2, tower_radius: float = TOWER_OBSTACLE_RADIUS) -> bool:
	var blocked := _collect_blocked_cell_ids(pos, tower_radius)
	var saved: Dictionary = {}
	for id in blocked:
		saved[id] = astar.is_point_disabled(id)
		astar.set_point_disabled(id, true)
	var ok := _has_spawn_to_sheep_path()
	for id in saved:
		astar.set_point_disabled(id, saved[id])
	return ok


func _collect_blocked_cell_ids(pos: Vector2, radius: float) -> Array[int]:
	var ids: Array[int] = []
	var block_radius := get_block_radius(radius)
	var center := world_to_grid(pos)
	var r := maxi(1, int(ceil(block_radius / float(grid_cell_size))))
	for x in range(center.x - r, center.x + r + 1):
		for y in range(center.y - r, center.y + r + 1):
			if x < 0 or x >= grid_width or y < 0 or y >= grid_height:
				continue
			var cell_center := grid_to_world(Vector2i(x, y))
			if pos.distance_to(cell_center) <= block_radius:
				ids.append(_cell_id(x, y))
	return ids


func _has_spawn_to_sheep_path() -> bool:
	var sheep_pos := Vector2(1124, 563)
	if GameManager.sheep and is_instance_valid(GameManager.sheep):
		sheep_pos = GameManager.sheep.global_position
	var path := find_nav_path(SPAWN_POSITION, sheep_pos)
	return path.size() >= 2


func register_obstacle(pos: Vector2, radius: float) -> void:
	var block_radius := get_block_radius(radius)
	var center := world_to_grid(pos)
	var r := maxi(1, int(ceil(block_radius / grid_cell_size)))
	for x in range(center.x - r, center.x + r + 1):
		for y in range(center.y - r, center.y + r + 1):
			if x < 0 or x >= grid_width or y < 0 or y >= grid_height:
				continue
			var cell_center := grid_to_world(Vector2i(x, y))
			if pos.distance_to(cell_center) <= block_radius:
				astar.set_point_disabled(_cell_id(x, y), true)


func register_wall_segment(from: Vector2, to: Vector2, padding_cells: int = WALL_PADDING_CELLS) -> void:
	var from_grid: Vector2i = world_to_grid(from)
	var to_grid: Vector2i = world_to_grid(to)
	var dx: int = absi(to_grid.x - from_grid.x)
	var dy: int = absi(to_grid.y - from_grid.y)
	var steps: int = maxi(dx, dy)
	if steps == 0:
		_disable_cell_block(from_grid.x, from_grid.y, padding_cells)
		return
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		var gx: int = from_grid.x + roundi((to_grid.x - from_grid.x) * t)
		var gy: int = from_grid.y + roundi((to_grid.y - from_grid.y) * t)
		_disable_cell_block(gx, gy, padding_cells)


func _disable_cell_block(gx: int, gy: int, padding_cells: int) -> void:
	for ox in range(-padding_cells, padding_cells + 1):
		for oy in range(-padding_cells, padding_cells + 1):
			_disable_cell(gx + ox, gy + oy)


func _disable_cell(gx: int, gy: int) -> void:
	if gx >= 0 and gx < grid_width and gy >= 0 and gy < grid_height:
		astar.set_point_disabled(_cell_id(gx, gy), true)


func open_pen_gap(fence_x: float, gap_y_start: float, gap_y_end: float) -> void:
	var gx := clampi(int(fence_x / grid_cell_size), 0, grid_width - 1)
	var gy_start := clampi(int(gap_y_start / grid_cell_size), 0, grid_height - 1)
	var gy_end := clampi(int(gap_y_end / grid_cell_size), 0, grid_height - 1)
	for gy in range(gy_start, gy_end + 1):
		for dx in range(-2, 3):
			var cell_x: int = gx + dx
			if cell_x >= 0 and cell_x < grid_width:
				astar.set_point_disabled(_cell_id(cell_x, gy), false)


func _find_nearest_enabled_id(grid: Vector2i, max_radius: int = 10) -> int:
	var clamped := Vector2i(
		clampi(grid.x, 0, grid_width - 1),
		clampi(grid.y, 0, grid_height - 1)
	)
	var start_id := _cell_id(clamped.x, clamped.y)
	if not astar.is_point_disabled(start_id):
		return start_id
	var best_id := start_id
	var best_dist := 9999
	for dx in range(-max_radius, max_radius + 1):
		for dy in range(-max_radius, max_radius + 1):
			var gx := clamped.x + dx
			var gy := clamped.y + dy
			if gx < 0 or gx >= grid_width or gy < 0 or gy >= grid_height:
				continue
			var point_id := _cell_id(gx, gy)
			if astar.is_point_disabled(point_id):
				continue
			var dist := absi(dx) + absi(dy)
			if dist < best_dist:
				best_dist = dist
				best_id = point_id
	return best_id


func find_nav_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var from_id := _find_nearest_enabled_id(world_to_grid(from))
	var to_id := _find_nearest_enabled_id(world_to_grid(to))
	if astar.is_point_disabled(from_id) or astar.is_point_disabled(to_id):
		return PackedVector2Array()
	var path := astar.get_point_path(from_id, to_id)
	if path.size() >= 2:
		path[0] = from
		path[path.size() - 1] = to
	return path


func clear_all_disabled() -> void:
	for x in grid_width:
		for y in grid_height:
			astar.set_point_disabled(_cell_id(x, y), false)


func refresh_obstacles(ignore_towers: bool = false) -> void:
	clear_all_disabled()
	var fence := get_tree().get_first_node_in_group("fence")
	if fence and fence.has_method("_register_as_obstacles"):
		fence._register_as_obstacles()
	if ignore_towers:
		return
	for tower in GameManager.towers:
		if is_instance_valid(tower):
			register_obstacle(tower.global_position, TOWER_OBSTACLE_RADIUS)
