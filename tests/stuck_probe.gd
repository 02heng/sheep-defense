extends RefCounted


static func run() -> String:
	var L: PackedStringArray = []
	L.append(Time.get_datetime_string_from_system())
	L.append("wave=%d left=%d" % [GameManager.current_wave, GameManager.event_waves_left])
	L.append(str(GameManager.current_effect.get("label", "")))
	var f = Engine.get_main_loop().get_first_node_in_group("fence")
	var s = GameManager.sheep
	if s:
		L.append("sheep=%s" % str(s.global_position))
	if f == null:
		L.append("NO FENCE")
		return "\n".join(L)
	L.append("pen=%s..%s" % [str(f.pen_top_left), str(f.pen_bottom_right)])
	L.append("gaps=%s" % str(f.gaps))
	var inside := 0
	var outside := 0
	var zero := 0
	var pile := 0
	var left_top := 0
	for w in GameManager.wolves:
		if w == null or not is_instance_valid(w):
			continue
		if f.contains_point(w.global_position):
			inside += 1
		else:
			outside += 1
		if w.velocity.length() < 2.0:
			zero += 1
		if w.global_position.distance_to(Vector2(1084, 536)) < 60:
			pile += 1
		if w.global_position.x < 420 and w.global_position.y < 300:
			left_top += 1
			L.append("TL %s %s pos=%s vel=%.1f tgt=%s nav=%d inside=%s" % [
				w.name, w.wolf_type, str(w.global_position), w.velocity.length(),
				str(w._target_position), w._nav_path.size(), str(f.contains_point(w.global_position))])
	L.append("wolves=%d in=%d out=%d zero_vel=%d pile60=%d left_top=%d" % [
		GameManager.wolves.size(), inside, outside, zero, pile, left_top])
	var sample = null
	for w in GameManager.wolves:
		if w and is_instance_valid(w) and w.global_position.distance_to(Vector2(1084, 536)) < 40:
			sample = w
			break
	if sample:
		var gap: Vector2 = f.get_nearest_gap_position(sample.global_position)
		var commit: Vector2 = f.get_gap_commit_position(sample.global_position)
		L.append("sample %s pos=%s inside=%s vel=%.1f" % [
			sample.wolf_type, str(sample.global_position),
			str(f.contains_point(sample.global_position)), sample.velocity.length()])
		L.append("tgt=%s gap=%s commit=%s nav=%d" % [
			str(sample._target_position), str(gap), str(commit), sample._nav_path.size()])
	return "\n".join(L)
