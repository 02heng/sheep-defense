extends RefCounted

## Unit test for multi-wave plan queue (no HTTP).
## return load("res://tests/ai_pipeline_check.gd").run()


static func run() -> String:
	var L: PackedStringArray = []
	var d = Engine.get_main_loop().root.get_node("AiEnemyDirector")
	d.on_match_started()
	GameManager.game_mode = GameManager.GameMode.ENDLESS

	d._plans[100] = {"reason": "w100"}
	d._plans[101] = {"reason": "w101"}

	L.append("has100=%s has101=%s" % [str(d.has_ready_plan(100)), str(d.has_ready_plan(101))])

	d._enqueue_wave(102)
	d._enqueue_wave(103)
	d._enqueue_wave(102)
	d._enqueue_wave(99)
	var pending_ok: bool = d._pending_waves.size() == 2 \
		and int(d._pending_waves[0]) == 102 \
		and int(d._pending_waves[1]) == 103
	L.append("pending=%s dup_ok=%s" % [str(d._pending_waves), str(pending_ok)])

	var took: Dictionary = d._plans[100]
	d._plans.erase(100)
	var take_ok: bool = str(took.get("reason", "")) == "w100" and not d.has_ready_plan(100)
	L.append("manual_take_ok=%s" % str(take_ok))

	d._enqueue_wave(104)
	d._enqueue_wave(105)
	for w in [102, 103, 104, 105]:
		if w not in d._pending_waves:
			pending_ok = false
	L.append("pipeline_pending=%s" % str(d._pending_waves))

	var ok: bool = pending_ok and take_ok and d.has_ready_plan(101)
	L.append("PASS" if ok else "FAIL")
	return "\n".join(L)
