extends RefCounted


static func run() -> String:
	var L: PackedStringArray = []
	var seek := 0
	var carry := 0
	var dead := 0
	var other := 0
	var grabbing := 0
	var override_n := 0
	var tactic_n := 0
	var tgt_sheep := 0
	var tgt_gapish := 0
	var sheep = GameManager.sheep
	var f = Engine.get_main_loop().get_first_node_in_group("fence")
	for w in GameManager.wolves:
		if w == null or not is_instance_valid(w):
			continue
		match int(w.state):
			0:
				seek += 1
			1:
				carry += 1
			2:
				dead += 1
			_:
				other += 1
		if w.get("_grabbed_sheep"):
			grabbing += 1
		if w.get("_goal_override_active") or (w.get("_goal_override") != null and w.get("_goal_override") is Vector2):
			override_n += 1
		if w.get("_tactic_waypoints") != null and (w._tactic_waypoints as Array).size() > 0:
			tactic_n += 1
		if sheep and w._target_position.distance_to(sheep.global_position) < 20:
			tgt_sheep += 1
		elif f and w._target_position.distance_to(f.get_gap_commit_position(w.global_position)) < 30:
			tgt_gapish += 1
	L.append("seek=%d carry=%d dead=%d other=%d grabbing=%d" % [seek, carry, dead, other, grabbing])
	L.append("override=%d tactic=%d tgt_sheep=%d tgt_gapish=%d" % [override_n, tactic_n, tgt_sheep, tgt_gapish])
	# dump one seeking wolf internals
	for w in GameManager.wolves:
		if w == null or not is_instance_valid(w):
			continue
		if int(w.state) != 0:
			continue
		L.append("seek_wolf type=%s pos=%s vel=%.1f" % [w.wolf_type, str(w.global_position), w.velocity.length()])
		L.append(" tgt=%s sheep=%s" % [str(w._target_position), str(sheep.global_position if sheep else Vector2.ZERO)])
		L.append(" nav_idx=%d nav_len=%d stuck=%d" % [w._nav_index, w._nav_path.size(), w._stuck_timer])
		L.append(" pen_gap_reached=%s has_exited=%s" % [str(w._pen_gap_reached), str(w._has_exited_pen)])
		L.append(" goal_override=%s" % str(w.get("_goal_override")))
		L.append(" tactic=%s" % str(w.get("_tactic_waypoints")))
		L.append(" follow_tactic=%s follow_goal=%s" % [
			str(w.has_method("_follow_tactic_waypoints")),
			str(w.has_method("_follow_goal_override"))])
		# Call the decision pieces
		break
	# collision layers
	var layers := {}
	for w in GameManager.wolves:
		if w == null:
			continue
		var key := "%d/%d" % [w.collision_layer, w.collision_mask]
		layers[key] = int(layers.get(key, 0)) + 1
	L.append("collision=%s" % str(layers))
	return "\n".join(L)
