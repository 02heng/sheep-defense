extends RefCounted

## Burn「斩」only on lethal burn damage.
## return load("res://tests/burn_execute_zhan_check.gd").run()

static func run() -> String:
	var scene := (Engine.get_main_loop() as SceneTree).current_scene
	if scene == null:
		return "FAIL no scene"

	var wolf_scene: PackedScene = load("res://scenes/enemies/wolf.tscn")
	var lines: PackedStringArray = []

	var a: Wolf = wolf_scene.instantiate()
	scene.add_child(a)
	a.global_position = Vector2(400, 400)
	a.max_hp = 100.0
	a.hp = 50.0
	var z0 := _count_zhan(scene)
	a.apply_burn_hit(1.0, 2.0, 0)
	var z1 := _count_zhan(scene)
	var hit_ok := z1 == z0 and a.hp > 0.0 and a.state != a.WolfState.DEAD
	lines.append("nonlethal_hit ok=%s hp=%.1f zhan_delta=%d" % [str(hit_ok), a.hp, z1 - z0])

	var b: Wolf = wolf_scene.instantiate()
	scene.add_child(b)
	b.global_position = Vector2(430, 400)
	b.max_hp = 100.0
	b.hp = 2.0
	z0 = _count_zhan(scene)
	b.take_damage(5.0, "burn")
	z1 = _count_zhan(scene)
	var kill_ok := z1 > z0 and b.state == b.WolfState.DEAD
	lines.append("lethal_burn ok=%s zhan_delta=%d" % [str(kill_ok), z1 - z0])

	var c: Wolf = wolf_scene.instantiate()
	scene.add_child(c)
	c.global_position = Vector2(460, 400)
	c.max_hp = 100.0
	c.hp = 2.0
	z0 = _count_zhan(scene)
	c.take_damage(5.0, "normal")
	z1 = _count_zhan(scene)
	var normal_ok := z1 == z0
	lines.append("normal_kill ok=%s zhan_delta=%d" % [str(normal_ok), z1 - z0])

	for w in [a, b, c]:
		if is_instance_valid(w):
			w.queue_free()

	lines.append("PASS" if (hit_ok and kill_ok and normal_ok) else "FAIL")
	return "\n".join(lines)


static func _count_zhan(scene: Node) -> int:
	var n := 0
	for child in scene.get_children():
		if child is DamageNumber:
			n += 1
	return n
