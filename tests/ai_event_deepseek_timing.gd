extends RefCounted

## Time a DeepSeek (deepseek-v4-pro) request that MUST return event.mode=code,
## then validate/build/save the generated script.
## return await load("res://tests/ai_event_deepseek_timing.gd").run()

static func run() -> String:
	var lines: PackedStringArray = []
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "FAIL no tree"

	if AiDeepSeekClient.load_api_key().is_empty():
		return "FAIL no deepseekAPI key"

	var director = tree.root.get_node_or_null("AiEnemyDirector")
	if director == null:
		return "FAIL no AiEnemyDirector"

	GameManager.game_mode = GameManager.GameMode.ENDLESS
	GameManager.current_wave = 100
	GameManager.gold = 500

	var client := AiDeepSeekClient.new()
	client.name = "TimingDeepSeekClient"
	client.model = "deepseek-v4-pro"
	client.request_timeout_sec = 30.0
	tree.root.add_child(client)

	var system := str(director._system_prompt())
	var user := str(director._build_snapshot(105))
	user += "\nIMPORTANT FOR THIS TEST: you MUST set event.mode to \"code\" and include a complete, valid sandboxed GDScript in event.code. Do not use existing/library/params."

	var box := {"done": false, "ok": false, "content": ""}
	client.completed.connect(func(c: String, o: bool):
		box["content"] = c
		box["ok"] = o
		box["done"] = true
	)

	lines.append("ok request model=deepseek-v4-pro max_tokens=1600 timeout=30s")
	var t0 := Time.get_ticks_msec()
	if not client.request_chat(system, user, 0.7, 1600):
		client.queue_free()
		return "FAIL request_chat did not start\n" + "\n".join(lines)

	while not bool(box["done"]) and (Time.get_ticks_msec() - t0) < 35000:
		await tree.create_timer(0.05).timeout

	var elapsed_ms := Time.get_ticks_msec() - t0
	lines.append("http_elapsed_ms=%d (%.2fs)" % [elapsed_ms, float(elapsed_ms) / 1000.0])
	lines.append("http_ok=%s" % str(box["ok"]))

	if not bool(box["done"]):
		client.queue_free()
		lines.append("FAIL timeout")
		return "\n".join(lines)

	if not bool(box["ok"]):
		client.queue_free()
		lines.append("FAIL empty/error response")
		return "\n".join(lines)

	var content := str(box["content"])
	lines.append("response_chars=%d" % content.length())

	var data: Variant = AiDeepSeekClient.extract_json_object(content)
	if typeof(data) != TYPE_DICTIONARY:
		client.queue_free()
		lines.append("FAIL JSON parse")
		lines.append("head=%s" % content.substr(0, 200))
		return "\n".join(lines)

	var plan: Dictionary = data
	var ev: Variant = plan.get("event", {})
	var mode := ""
	var source := ""
	var ev_name := "测时事件"
	var ev_desc := ""
	if typeof(ev) == TYPE_DICTIONARY:
		mode = str(ev.get("mode", ""))
		source = str(ev.get("code", ""))
		ev_name = str(ev.get("name", ev_name)).strip_edges().left(24)
		ev_desc = str(ev.get("description", "")).strip_edges().left(160)
	lines.append("event.mode=%s" % mode)
	lines.append("code_chars=%d" % source.length())
	lines.append("name=%s" % ev_name)
	lines.append("reason=%s" % str(plan.get("reason", "")).left(40))

	var t_build0 := Time.get_ticks_msec()
	var built: Dictionary = AiEventFactory.build(source)
	var build_ms := Time.get_ticks_msec() - t_build0
	lines.append("factory_ok=%s build_ms=%d" % [str(built.get("ok", false)), build_ms])
	if not bool(built.get("ok", false)):
		lines.append("factory_error=%s" % str(built.get("error", "")))
		client.queue_free()
		lines.append("PARTIAL (API ok, sandbox reject) TOTAL≈%.2fs" % (float(elapsed_ms) / 1000.0))
		return "\n".join(lines)

	var id := "ai_timing_%d" % int(Time.get_unix_time_from_system())
	director.library.save_event(id, ev_name, ev_desc, 105, source, built["script"])
	lines.append("saved_id=%s library_enabled=%d" % [id, director.library.enabled_count()])
	lines.append("TOTAL_wall_ms=%d (%.2fs)" % [elapsed_ms + build_ms, float(elapsed_ms + build_ms) / 1000.0])
	lines.append("PASS")
	client.queue_free()
	return "\n".join(lines)
