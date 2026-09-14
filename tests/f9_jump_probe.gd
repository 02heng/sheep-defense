extends RefCounted

## Verify F9 debug jump lands in combat prep, not a frozen wave-99 fight.
## return load("res://tests/f9_jump_probe.gd").run()

static func run() -> String:
	var gm = Engine.get_main_loop().root.get_node("/root/GameManager")
	var lines: PackedStringArray = []

	gm.debug_jump_to_wave(99)
	lines.append("wave=%d prep=%s armed=%s movable=%s sec=%.1f wolves=%d starting=%s mode=%d" % [
		gm.current_wave,
		str(gm.is_combat_prep()),
		str(gm._wave_clock_armed),
		str(gm.towers_movable),
		gm.wave_seconds_left,
		gm.wolves.size(),
		str(gm._starting_wave),
		gm.game_mode,
	])
	var ok: bool = bool(gm.is_combat_prep()) \
		and bool(gm._wave_clock_armed) \
		and int(gm.current_wave) == 99 \
		and float(gm.wave_seconds_left) > 20.0 \
		and gm.wolves.is_empty() \
		and not bool(gm._starting_wave)
	lines.append("PASS" if ok else "FAIL")
	return "\n".join(lines)
