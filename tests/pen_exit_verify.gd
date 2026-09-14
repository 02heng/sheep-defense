extends RefCounted

## Carrying wolf from pen bottom-right corner must exit (not jam at fence).
## return load("res://tests/pen_exit_verify.gd").run_br()


static func run() -> String:
	return _simulate(Vector2(970, 640), "SW")


static func run_br() -> String:
	return _simulate(Vector2(1220, 645), "BR")


static func _simulate(start: Vector2, label: String) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var fence := tree.get_first_node_in_group("fence") as Fence
	var pf := tree.get_first_node_in_group("pathfinder") as WolfPathfinder
	if fence == null or pf == null:
		return "FAIL missing fence/pathfinder"

	pf.refresh_obstacles(false)

	var wolf: Wolf = null
	for w in GameManager.wolves:
		if is_instance_valid(w) and w is Wolf:
			wolf = w as Wolf
			break
	if wolf == null:
		var scene := tree.current_scene
		if scene == null:
			return "FAIL no scene"
		var inst: Wolf = (load("res://scenes/enemies/wolf.tscn") as PackedScene).instantiate() as Wolf
		inst.wolf_type = "warrior"
		inst.set_pathfinder(pf)
		scene.add_child(inst)
		wolf = inst
	if wolf == null:
		return "FAIL no wolf"

	wolf.global_position = start
	wolf.state = wolf.WolfState.CARRYING_SHEEP
	wolf._has_exited_pen = false
	wolf._exit_pushing_out = false
	wolf._clear_pen_exit_path()
	wolf._nav_path.clear()
	wolf._nav_recalc_timer = 0
	wolf._stuck_timer = 0
	wolf.velocity = Vector2.ZERO

	var samples: PackedStringArray = []
	samples.append("%s start=%s inside=%s" % [label, str(start), str(fence.contains_point(start))])
	var exited_at := -1
	for i in 240:
		wolf._move_toward_cave()
		wolf.move_and_slide()
		if i % 40 == 39:
			samples.append("t=%d pos=%s vel=%.1f inside=%s push=%s tgt=%s" % [
				i + 1,
				str(wolf.global_position.round()),
				wolf.velocity.length(),
				str(fence.contains_point(wolf.global_position)),
				str(wolf._exit_pushing_out),
				str(wolf._target_position.round()),
			])
		if not fence.contains_point(wolf.global_position):
			exited_at = i + 1
			samples.append("exited_at=%d pos=%s" % [exited_at, str(wolf.global_position.round())])
			break

	var outside := not fence.contains_point(wolf.global_position)
	samples.append("end=%s outside=%s moved=%.1f" % [
		str(wolf.global_position.round()),
		str(outside),
		start.distance_to(wolf.global_position),
	])
	samples.append("PASS" if outside else "FAIL")
	return "\n".join(samples)
