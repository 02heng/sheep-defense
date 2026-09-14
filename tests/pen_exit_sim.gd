extends RefCounted

## Place a carrying wolf in the SW corner and sample movement until exit.
## return load("res://tests/pen_exit_sim.gd").run()

static func run() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fence := tree.get_first_node_in_group("fence") as Fence
	var pf := tree.get_first_node_in_group("pathfinder") as WolfPathfinder
	if fence == null or pf == null:
		return "missing fence/pathfinder"

	pf.refresh_obstacles(false)

	var wolf: Node = null
	for w in GameManager.wolves:
		if is_instance_valid(w):
			wolf = w
			break
	if wolf == null:
		return "no wolf available"

	var start := Vector2(970, 640)
	wolf.global_position = start
	wolf.state = wolf.WolfState.CARRYING_SHEEP
	wolf._has_exited_pen = false
	wolf._exit_pushing_out = false
	wolf._clear_pen_exit_path()
	wolf._nav_path.clear()
	wolf._nav_recalc_timer = 0
	wolf._stuck_timer = 0

	var samples: PackedStringArray = []
	samples.append("start=%s inside=%s" % [str(start), str(fence.contains_point(start))])
	var exited_at := -1
	for i in 200:
		wolf._move_toward_cave()
		wolf.move_and_slide()
		if i % 25 == 24:
			samples.append("t=%d pos=%s vel=%.1f inside=%s target=%s push=%s" % [
				i + 1,
				str(wolf.global_position.round()),
				wolf.velocity.length(),
				str(fence.contains_point(wolf.global_position)),
				str(wolf._target_position.round()),
				str(wolf._exit_pushing_out),
			])
		if not fence.contains_point(wolf.global_position) and wolf.global_position.x < fence.pen_top_left.x - 8.0:
			exited_at = i + 1
			samples.append("exited_at_t=%d pos=%s" % [exited_at, str(wolf.global_position.round())])
			break

	var end_pos: Vector2 = wolf.global_position
	var moved := start.distance_to(end_pos)
	var outside := not fence.contains_point(end_pos)
	samples.append("end=%s moved=%.1f outside=%s" % [str(end_pos.round()), moved, str(outside)])
	samples.append("PASS" if outside or exited_at > 0 else "FAIL")
	return "\n".join(samples)
