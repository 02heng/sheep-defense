extends RefCounted

## Force endless endgame combat-prep and assert invariants.
## return load("res://tests/ai_prep_check.gd").run()

static func run() -> String:
	var gm = Engine.get_main_loop().root.get_node("/root/GameManager")
	gm.game_mode = gm.GameMode.ENDLESS
	# Stabilize: wipe wolves, mark wave 99 fully spawned & clear.
	gm.current_wave = 99
	gm.event_waves_left = 1
	gm._starting_wave = false
	gm._combat_prep = false
	gm._wave_clock_armed = false
	for w in gm.wolves.duplicate():
		if is_instance_valid(w):
			w.queue_free()
	gm.wolves.clear()
	if gm.spawner_ref:
		gm.spawner_ref._active = false
		gm.spawner_ref.wolves_to_spawn = 0
		gm.spawner_ref.wolves_spawned = 0
		gm.spawner_ref.wolf_types_for_wave.clear()
	gm.check_wave_complete()
	var result := {
		"wave": gm.current_wave,
		"prep": gm.is_combat_prep(),
		"movable": gm.towers_movable,
		"sec": snappedf(gm.wave_seconds_left, 0.1),
		"armed": gm._wave_clock_armed,
		"can_skip": gm.try_early_start_wave(),
		"still_prep_after_skip": gm.is_combat_prep(),
	}
	return JSON.stringify(result)
