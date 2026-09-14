extends RefCounted

## Reproduce tower selection errors.
## return load("res://tests/tower_select_probe.gd").run()

static func run() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := tree.current_scene
	var lines: PackedStringArray = []
	if scene == null:
		return "FAIL no scene"

	var picker: TowerManagePicker = scene.get_node_or_null("TowerManagePicker") as TowerManagePicker
	if picker == null:
		return "FAIL no picker"

	var cases: Array = [
		{"type": "arrow", "path": "res://scenes/towers/arrow_tower.tscn"},
		{"type": "cannon", "path": "res://scenes/towers/cannon_tower.tscn"},
		{"type": "shock", "path": "res://scenes/towers/shock_tower.tscn"},
	]

	var i := 0
	for c in cases:
		var path: String = c["path"]
		var ttype: String = c["type"]
		if not ResourceLoader.exists(path):
			lines.append("MISS %s" % path)
			continue
		var tower: TowerBase = load(path).instantiate()
		scene.add_child(tower)
		tower.setup(ttype)
		tower.global_position = Vector2(500 + i * 100, 400)
		tower.deploy()
		i += 1
		GameManager.register_tower(tower)

		# Path A: manage picker (click existing tower)
		picker.show_for(tower)
		lines.append("select %s line=%s type=%s active=%s opts=%d" % [
			ttype, tower.base_line, tower.tower_type, str(picker.is_active()), picker._options.size()])

		# Path B: evolution options integrity
		var opts := Data.get_evolution_options(tower)
		for o in opts:
			var sp := str(o.get("sprite_path", ""))
			if sp != "" and not ResourceLoader.exists(sp):
				lines.append("  WARN missing sprite %s id=%s" % [sp, str(o.get("id"))])

		# Path C: simulate evolved tower select (stat path) — common crash source
		if ttype == "arrow":
			var evo := tower.apply_evolution("stat:speed")
			lines.append("  evo speed ok=%s type=%s" % [str(evo.get("ok")), tower.tower_type])
			picker.show_for(tower)
			lines.append("  select evolved active=%s opts=%d type=%s line=%s" % [
				str(picker.is_active()), picker._options.size(), tower.tower_type, tower.base_line])

	# Placement picker path (choose tower type from wheel)
	var place: TowerPicker = scene.get_node_or_null("TowerPicker") as TowerPicker
	if place:
		place.begin_preview(Vector2(700, 500))
		place.lock_position()
		for ttype2 in ["arrow", "cannon", "shock"]:
			var can_buy := GameManager.gold >= int(Data.TOWERS[ttype2]["cost"])
			lines.append("place_pick %s can_buy=%s" % [ttype2, str(can_buy)])
		place.hide_picker()

	picker.hide_picker()
	lines.append("DONE")
	return "\n".join(lines)
