extends StaticBody2D
class_name Fence

@export var pen_top_left: Vector2 = Vector2(952, 463)
@export var pen_bottom_right: Vector2 = Vector2(1248, 662)
@export var fence_thickness: float = 8.0
## Inflated keep-out around the pen where towers cannot be built.
@export var build_keepout_margin: float = 36.0

## Gap descriptors: side in {left,right,top,bottom}, a/b along that edge in world units.
## a < b. For left/right, a/b are Y; for top/bottom, a/b are X.
## Gaps must stay wide enough for large wolf sprites + collision slide.
## Prefer fewer, wider openings over thin wall stubs between gaps.
var gaps: Array[Dictionary] = [
	{"side": "left", "a": 480.0, "b": 640.0},
	{"side": "top", "a": 980.0, "b": 1220.0},
	{"side": "bottom", "a": 1000.0, "b": 1220.0},
]

var _fence_tex: Texture2D
var _gap_waypoints: Array[Vector2] = []


func _ready():
	add_to_group("obstacle")
	add_to_group("fence")
	if ResourceLoader.exists("res://assets/sprites/fence.png"):
		_fence_tex = load("res://assets/sprites/fence.png")
	_clamp_gaps_to_pen()
	_build_rectangular_fence()
	_draw_fence_visuals()
	_rebuild_gap_waypoints()


func _clamp_gaps_to_pen() -> void:
	var tl := pen_top_left
	var br := pen_bottom_right
	const MIN_GAP := 120.0
	const MIN_WALL_BETWEEN := 48.0
	for g in gaps:
		var side: String = str(g.get("side", "left"))
		var a := float(g.get("a", 0.0))
		var b := float(g.get("b", 0.0))
		if a > b:
			var tmp := a
			a = b
			b = tmp
		var lo: float
		var hi: float
		match side:
			"left", "right":
				lo = tl.y + 8.0
				hi = br.y - 8.0
			_:
				lo = tl.x + 8.0
				hi = br.x - 8.0
		a = clampf(a, lo, hi)
		b = clampf(b, lo, hi)
		if b - a < MIN_GAP:
			var mid := (a + b) * 0.5
			a = mid - MIN_GAP * 0.5
			b = mid + MIN_GAP * 0.5
			a = clampf(a, lo, hi)
			b = clampf(b, lo, hi)
			# Expand into whichever side still has room (do not jump to edge origin).
			var need := MIN_GAP - (b - a)
			if need > 0.0:
				var grow_lo := minf(need, a - lo)
				a -= grow_lo
				need -= grow_lo
			if need > 0.0:
				var grow_hi := minf(need, hi - b)
				b += grow_hi
		g["a"] = a
		g["b"] = b
	_merge_near_gaps(MIN_WALL_BETWEEN)


## Merge same-side gaps whose gap lips are closer than min_wall — a tiny wall
## stub between openings becomes a jam post that wolves cannot path around.
func _merge_near_gaps(min_wall: float) -> void:
	var merged: Array[Dictionary] = []
	var sides := ["left", "right", "top", "bottom"]
	for side in sides:
		var list: Array[Dictionary] = []
		for g in gaps:
			if str(g.get("side", "")) == side:
				list.append(g)
		list.sort_custom(func(x, y): return float(x.get("a", 0.0)) < float(y.get("a", 0.0)))
		var i := 0
		while i < list.size():
			var cur: Dictionary = list[i].duplicate()
			var j := i + 1
			while j < list.size():
				var nxt: Dictionary = list[j]
				# Distance between cur.b and nxt.a is the wall stub length.
				if float(nxt["a"]) - float(cur["b"]) < min_wall:
					cur["b"] = maxf(float(cur["b"]), float(nxt["b"]))
					j += 1
				else:
					break
			merged.append(cur)
			i = j
	gaps = merged


func _build_rectangular_fence():
	var tl := pen_top_left
	var br := pen_bottom_right

	_add_edge_with_gaps("top", tl, Vector2(br.x, tl.y), true)
	_add_edge_with_gaps("right", Vector2(br.x, tl.y), br, false)
	_add_edge_with_gaps("bottom", Vector2(tl.x, br.y), br, true)
	_add_edge_with_gaps("left", tl, Vector2(tl.x, br.y), false)

	call_deferred("_register_as_obstacles")


func _gaps_for_side(side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g in gaps:
		if str(g.get("side", "")) == side:
			out.append(g)
	out.sort_custom(func(x, y): return float(x.get("a", 0.0)) < float(y.get("a", 0.0)))
	return out


func _add_edge_with_gaps(side: String, from: Vector2, to: Vector2, horizontal: bool) -> void:
	var edge_gaps := _gaps_for_side(side)
	if edge_gaps.is_empty():
		_add_wall(from, to)
		return

	if horizontal:
		var y := from.y
		var x0 := minf(from.x, to.x)
		var x1 := maxf(from.x, to.x)
		var cursor := x0
		for g in edge_gaps:
			var ga := float(g["a"])
			var gb := float(g["b"])
			if ga > cursor + 2.0:
				_add_wall(Vector2(cursor, y), Vector2(ga, y))
			cursor = maxf(cursor, gb)
		if cursor < x1 - 2.0:
			_add_wall(Vector2(cursor, y), Vector2(x1, y))
	else:
		var x := from.x
		var y0 := minf(from.y, to.y)
		var y1 := maxf(from.y, to.y)
		var cursor := y0
		for g in edge_gaps:
			var ga := float(g["a"])
			var gb := float(g["b"])
			if ga > cursor + 2.0:
				_add_wall(Vector2(x, cursor), Vector2(x, ga))
			cursor = maxf(cursor, gb)
		if cursor < y1 - 2.0:
			_add_wall(Vector2(x, cursor), Vector2(x, y1))


func _rebuild_gap_waypoints() -> void:
	_gap_waypoints.clear()
	var tl := pen_top_left
	var br := pen_bottom_right
	var outset := 36.0
	for g in gaps:
		var side: String = str(g.get("side", "left"))
		var mid := (float(g["a"]) + float(g["b"])) * 0.5
		match side:
			"left":
				_gap_waypoints.append(Vector2(tl.x - outset, mid))
			"right":
				_gap_waypoints.append(Vector2(br.x + outset, mid))
			"top":
				_gap_waypoints.append(Vector2(mid, tl.y - outset))
			"bottom":
				_gap_waypoints.append(Vector2(mid, br.y + outset))


func get_pen_exit_position() -> Vector2:
	return get_pen_gap_position()


func get_pen_gap_position() -> Vector2:
	if _gap_waypoints.is_empty():
		_rebuild_gap_waypoints()
	if _gap_waypoints.is_empty():
		return Vector2(pen_top_left.x - 28.0, (pen_top_left.y + pen_bottom_right.y) * 0.5)
	return _gap_waypoints[0]


func get_nearest_gap_position(from: Vector2) -> Vector2:
	if _gap_waypoints.is_empty():
		_rebuild_gap_waypoints()
	if _gap_waypoints.is_empty():
		return get_pen_gap_position()
	var best := _gap_waypoints[0]
	var best_d := from.distance_squared_to(best)
	for p in _gap_waypoints:
		var d := from.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best


## A point just inside the pen, past the nearest gap — wolves commit through
## the opening instead of pathing straight at the sheep (which can cut corners
## into solid wall cells).
func get_gap_commit_position(from: Vector2) -> Vector2:
	var gap := get_nearest_gap(from)
	if gap.is_empty():
		return get_nearest_gap_position(from)
	return get_commit_for_gap(gap)


func get_nearest_gap(from: Vector2) -> Dictionary:
	if _gap_waypoints.is_empty():
		_rebuild_gap_waypoints()
	if gaps.is_empty() or _gap_waypoints.is_empty():
		return {}
	var best_i := 0
	var best_d := from.distance_squared_to(_gap_waypoints[0])
	for i in _gap_waypoints.size():
		var d := from.distance_squared_to(_gap_waypoints[i])
		if d < best_d:
			best_d = d
			best_i = i
	if best_i < gaps.size():
		return gaps[best_i]
	return gaps[0]


func get_commit_for_gap(gap: Dictionary) -> Vector2:
	var side: String = str(gap.get("side", "left"))
	var mid := (float(gap["a"]) + float(gap["b"])) * 0.5
	var inset := 40.0
	match side:
		"left":
			return Vector2(pen_top_left.x + inset, mid)
		"right":
			return Vector2(pen_bottom_right.x - inset, mid)
		"top":
			return Vector2(mid, pen_top_left.y + inset)
		"bottom":
			return Vector2(mid, pen_bottom_right.y - inset)
		_:
			return get_nearest_gap_position(Vector2.ZERO)


func get_outside_for_gap(gap: Dictionary) -> Vector2:
	var side: String = str(gap.get("side", "left"))
	var mid := (float(gap["a"]) + float(gap["b"])) * 0.5
	var outset := 36.0
	match side:
		"left":
			return Vector2(pen_top_left.x - outset, mid)
		"right":
			return Vector2(pen_bottom_right.x + outset, mid)
		"top":
			return Vector2(mid, pen_top_left.y - outset)
		"bottom":
			return Vector2(mid, pen_bottom_right.y + outset)
		_:
			return get_nearest_gap_position(Vector2.ZERO)


## Fence-edge center of a gap opening (lip).
func get_gap_lip(gap: Dictionary) -> Vector2:
	var side: String = str(gap.get("side", "left"))
	var mid := (float(gap["a"]) + float(gap["b"])) * 0.5
	match side:
		"left":
			return Vector2(pen_top_left.x, mid)
		"right":
			return Vector2(pen_bottom_right.x, mid)
		"top":
			return Vector2(mid, pen_top_left.y)
		"bottom":
			return Vector2(mid, pen_bottom_right.y)
		_:
			return get_nearest_gap_position(Vector2.ZERO)


const PEN_LANE_INSET := 40.0
const PEN_PATH_MARGIN := 12.0


## Pick the exit gap for carrying wolves — prefer left (cave is west).
func pick_exit_gap(from: Vector2) -> Dictionary:
	if gaps.is_empty():
		return {}
	var best: Dictionary = {}
	var best_score := INF
	for g in gaps:
		var commit := get_commit_for_gap(g)
		var score := from.distance_to(commit)
		var side := str(g.get("side", ""))
		if side == "left":
			score *= 0.35
		elif side == "top":
			score *= 1.15
		elif side == "bottom":
			score *= 1.2
		if score < best_score:
			best_score = score
			best = g
	return best


## Fixed interior lane → commit → lip → outside for pen exit (no A* inside).
func build_exit_path(from: Vector2, gap: Dictionary) -> PackedVector2Array:
	if gap.is_empty():
		return PackedVector2Array()
	var path: Array[Vector2] = []
	var tl := pen_top_left
	var br := pen_bottom_right
	var side := str(gap.get("side", "left"))
	var mid := (float(gap["a"]) + float(gap["b"])) * 0.5
	var gap_lo := float(gap["a"]) + PEN_PATH_MARGIN
	var gap_hi := float(gap["b"]) - PEN_PATH_MARGIN
	var gap_coord := clampf(mid, gap_lo, gap_hi)
	var commit := get_commit_for_gap(gap)
	var lip := get_gap_lip(gap)
	var outside := get_outside_for_gap(gap)
	var outward := outside - lip
	if outward.length_squared() < 1.0:
		outward = Vector2(-1.0, 0.0) if side == "left" else Vector2(1.0, 0.0)
	var clear := outside + outward.normalized() * 32.0

	match side:
		"left":
			var lane_x := tl.x + PEN_LANE_INSET
			if from.x > lane_x + 18.0:
				path.append(Vector2(lane_x, from.y))
			if absf(from.y - gap_coord) > 14.0 or not path.is_empty():
				path.append(Vector2(lane_x, gap_coord))
		"right":
			var lane_x := br.x - PEN_LANE_INSET
			if from.x < lane_x - 18.0:
				path.append(Vector2(lane_x, from.y))
			if absf(from.y - gap_coord) > 14.0 or not path.is_empty():
				path.append(Vector2(lane_x, gap_coord))
		"bottom":
			var lane_y := br.y - PEN_LANE_INSET
			if from.y < lane_y - 18.0:
				path.append(Vector2(from.x, lane_y))
			if absf(from.x - gap_coord) > 14.0 or not path.is_empty():
				path.append(Vector2(gap_coord, lane_y))
		"top":
			var lane_y := tl.y + PEN_LANE_INSET
			if from.y > lane_y + 18.0:
				path.append(Vector2(from.x, lane_y))
			if absf(from.x - gap_coord) > 14.0 or not path.is_empty():
				path.append(Vector2(gap_coord, lane_y))

	path.append(commit)
	path.append(lip)
	path.append(outside)
	path.append(clear)
	return _dedupe_pen_path(path)


func _dedupe_pen_path(points: Array[Vector2]) -> PackedVector2Array:
	var out := PackedVector2Array()
	var prev := Vector2(-99999.0, -99999.0)
	for p in points:
		if out.is_empty() or p.distance_squared_to(prev) > 64.0:
			out.append(p)
			prev = p
	return out


## Prefer the exit gap with the shortest A* path to its interior commit.
func get_best_exit_gap(from: Vector2, pathfinder: WolfPathfinder = null) -> Dictionary:
	if gaps.is_empty():
		return {}
	if pathfinder == null:
		return get_nearest_gap(from)
	var best: Dictionary = {}
	var best_score := INF
	for g in gaps:
		var commit := get_commit_for_gap(g)
		var path: PackedVector2Array = pathfinder.find_nav_path(from, commit)
		var score := 0.0
		if path.size() >= 2:
			for i in range(path.size() - 1):
				score += path[i].distance_to(path[i + 1])
			score += commit.distance_to(get_outside_for_gap(g))
		else:
			score = from.distance_to(commit) * 4.0 + 800.0
		if score < best_score:
			best_score = score
			best = g
	return best


func contains_point(world_pos: Vector2) -> bool:
	return world_pos.x >= pen_top_left.x \
		and world_pos.x <= pen_bottom_right.x \
		and world_pos.y >= pen_top_left.y \
		and world_pos.y <= pen_bottom_right.y


func is_in_build_keepout(world_pos: Vector2) -> bool:
	## Block builds inside the pen and a thin strip on the fence line.
	## Outer field beside the pen is buildable (physics still prevents sitting on walls).
	var m := build_keepout_margin
	return world_pos.x >= pen_top_left.x - m \
		and world_pos.x <= pen_bottom_right.x + m \
		and world_pos.y >= pen_top_left.y - m \
		and world_pos.y <= pen_bottom_right.y + m


func _add_wall(from: Vector2, to: Vector2):
	var mid := (from + to) / 2.0
	var length := from.distance_to(to)
	if length < 2.0:
		return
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
	_draw_edge_visuals("top", tl, Vector2(br.x, tl.y), true)
	_draw_edge_visuals("right", Vector2(br.x, tl.y), br, false)
	_draw_edge_visuals("bottom", Vector2(tl.x, br.y), br, true)
	_draw_edge_visuals("left", tl, Vector2(tl.x, br.y), false)


func _draw_edge_visuals(side: String, from: Vector2, to: Vector2, horizontal: bool) -> void:
	var edge_gaps := _gaps_for_side(side)
	if edge_gaps.is_empty():
		_add_visual_segment(from, to)
		return
	if horizontal:
		var y := from.y
		var x0 := minf(from.x, to.x)
		var x1 := maxf(from.x, to.x)
		var cursor := x0
		for g in edge_gaps:
			var ga := float(g["a"])
			var gb := float(g["b"])
			if ga > cursor + 2.0:
				_add_visual_segment(Vector2(cursor, y), Vector2(ga, y))
			cursor = maxf(cursor, gb)
		if cursor < x1 - 2.0:
			_add_visual_segment(Vector2(cursor, y), Vector2(x1, y))
	else:
		var x := from.x
		var y0 := minf(from.y, to.y)
		var y1 := maxf(from.y, to.y)
		var cursor := y0
		for g in edge_gaps:
			var ga := float(g["a"])
			var gb := float(g["b"])
			if ga > cursor + 2.0:
				_add_visual_segment(Vector2(x, cursor), Vector2(x, ga))
			cursor = maxf(cursor, gb)
		if cursor < y1 - 2.0:
			_add_visual_segment(Vector2(x, cursor), Vector2(x, y1))


func _add_visual_segment(from: Vector2, to: Vector2) -> void:
	if from.distance_to(to) < 2.0:
		return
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
		if shape_rect == null:
			continue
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

	for g in gaps:
		var side: String = str(g.get("side", "left"))
		var a := float(g["a"])
		var b := float(g["b"])
		match side:
			"left":
				pathfinder.open_pen_gap_vertical(pen_top_left.x, a, b)
			"right":
				pathfinder.open_pen_gap_vertical(pen_bottom_right.x, a, b)
			"top":
				pathfinder.open_pen_gap_horizontal(pen_top_left.y, a, b)
			"bottom":
				pathfinder.open_pen_gap_horizontal(pen_bottom_right.y, a, b)
	# Padding seals interior corners; reopen the pen floor after gaps.
	pathfinder.open_pen_interior(pen_top_left, pen_bottom_right)
