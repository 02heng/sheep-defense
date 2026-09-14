extends RefCounted

## Diagnose wolves stuck at the sheep-pen fence.
## return load("res://tests/fence_stuck_diag.gd").run()

static func run() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fence := tree.get_first_node_in_group("fence") as Fence
	var pf := tree.get_first_node_in_group("pathfinder") as WolfPathfinder
	if fence == null or pf == null:
		return "missing fence or pathfinder"

	var lines: PackedStringArray = []
	lines.append("pen %s -> %s" % [str(fence.pen_top_left), str(fence.pen_bottom_right)])
	for g in fence.gaps:
		lines.append("gap %s a=%.0f b=%.0f" % [str(g.get("side")), float(g.get("a")), float(g.get("b"))])
	lines.append("waypoints: %s" % str(fence._gap_waypoints))

	# Probe A* walkability along the left fence line through gap mid + wall lip.
	var left_x := fence.pen_top_left.x
	var probes: Array = []
	for g in fence.gaps:
		if str(g.get("side")) != "left":
			continue
		var a := float(g["a"])
		var b := float(g["b"])
		var mid := (a + b) * 0.5
		# Just inside the physical gap (should be open)
		probes.append({"label": "gap_mid", "pos": Vector2(left_x, mid)})
		# 8px into the wall ABOVE the gap (should be CLOSED — bug if open)
		probes.append({"label": "wall_above_lip", "pos": Vector2(left_x, a - 8.0)})
		# 8px into the wall BELOW the gap
		probes.append({"label": "wall_below_lip", "pos": Vector2(left_x, b + 8.0)})
		# Outside approach
		probes.append({"label": "approach", "pos": Vector2(left_x - 40.0, mid)})
		# Just inside pen past gap
		probes.append({"label": "inside", "pos": Vector2(left_x + 40.0, mid)})

	# SW corner pocket — wall padding used to mark this disabled while wolves
	# can still stand there physically (the "stuck carrying sheep" bug).
	var sw := Vector2(fence.pen_top_left.x + 18.0, fence.pen_bottom_right.y - 22.0)
	probes.append({"label": "sw_corner_inside", "pos": sw})
	var sw_grid := pf.world_to_grid(sw)
	var sw_id := pf._cell_id(sw_grid.x, sw_grid.y)
	lines.append("sw_corner @ %s grid=%s disabled=%s" % [str(sw), str(sw_grid), str(pf.astar.is_point_disabled(sw_id))])
	var exit_gap: Dictionary = fence.get_best_exit_gap(sw, pf)
	var commit := fence.get_commit_for_gap(exit_gap) if not exit_gap.is_empty() else fence.get_gap_commit_position(sw)
	var exit_path := pf.find_nav_path(sw, commit)
	lines.append("sw->commit path_len=%d commit=%s gap=%s" % [
		exit_path.size(),
		str(commit.round()),
		str(exit_gap.get("side", "?")),
	])

	for p in probes:
		var grid := pf.world_to_grid(p["pos"])
		var id := pf._cell_id(grid.x, grid.y)
		var disabled := pf.astar.is_point_disabled(id)
		lines.append("%s @ %s grid=%s disabled=%s" % [p["label"], str(p["pos"]), str(grid), str(disabled)])

	# Path from spawn to sheep
	var sheep_pos := GameManager.sheep.global_position if GameManager.sheep else Vector2(1124, 563)
	var path := pf.find_nav_path(Vector2(100, 360), sheep_pos)
	lines.append("spawn->sheep path_len=%d" % path.size())

	# Sample stuck wolves: near pen, low speed
	var stuck := 0
	var sample: PackedStringArray = []
	for w in GameManager.wolves:
		if not is_instance_valid(w):
			continue
		if w.global_position.x < fence.pen_top_left.x - 120.0:
			continue
		if w.velocity.length() < 15.0:
			stuck += 1
			if sample.size() < 5:
				var gap := fence.get_nearest_gap_position(w.global_position)
				var nav := pf.find_nav_path(w.global_position, w.get_nav_goal() if w.has_method("get_nav_goal") else sheep_pos)
				sample.append("wolf@%s vel=%.1f goal=%s gap=%s path=%d inside=%s" % [
					str(w.global_position.round()),
					w.velocity.length(),
					str(w.get_nav_goal().round()) if w.has_method("get_nav_goal") else "?",
					str(gap.round()),
					nav.size(),
					str(fence.contains_point(w.global_position)),
				])
	lines.append("near_pen_stuck_count=%d" % stuck)
	for s in sample:
		lines.append(s)
	return "\n".join(lines)
