extends Node

## Attach to tree; writes timing result to user://ai_event_timing_result.txt
## Usage from MCP:
##   var n = load("res://tests/ai_event_deepseek_timing_runner.gd").new(); get_tree().root.add_child(n)

const OUT_PATH := "user://ai_event_timing_result.txt"


func _ready() -> void:
	name = "DeepSeekTimingRunner"
	set_meta("done", false)
	_run()


func _run() -> void:
	var lines: PackedStringArray = []
	_write("RUNNING")

	if AiDeepSeekClient.load_api_key().is_empty():
		_finish("FAIL no deepseekAPI key")
		return

	var director = get_tree().root.get_node_or_null("AiEnemyDirector")
	if director == null:
		_finish("FAIL no AiEnemyDirector")
		return

	GameManager.game_mode = GameManager.GameMode.ENDLESS
	GameManager.current_wave = 100
	GameManager.gold = 500

	var client := AiDeepSeekClient.new()
	client.name = "TimingDeepSeekClient"
	client.model = "deepseek-v4-pro"
	client.request_timeout_sec = 30.0
	add_child(client)
	await get_tree().process_frame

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
		_finish("FAIL request_chat did not start\n" + "\n".join(lines))
		return

	while not bool(box["done"]) and (Time.get_ticks_msec() - t0) < 35000:
		await get_tree().create_timer(0.05).timeout

	var elapsed_ms := Time.get_ticks_msec() - t0
	lines.append("http_elapsed_ms=%d (%.2fs)" % [elapsed_ms, float(elapsed_ms) / 1000.0])
	lines.append("http_ok=%s" % str(box["ok"]))

	if not bool(box["done"]):
		_finish("FAIL timeout\n" + "\n".join(lines))
		return
	if not bool(box["ok"]):
		_finish("FAIL empty/error response\n" + "\n".join(lines))
		return

	var content := str(box["content"])
	lines.append("response_chars=%d" % content.length())

	var data: Variant = AiDeepSeekClient.extract_json_object(content)
	if typeof(data) != TYPE_DICTIONARY:
		lines.append("FAIL JSON parse")
		lines.append("head=%s" % content.substr(0, 200))
		_finish("\n".join(lines))
		return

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

	if source.find("\\n") >= 0 and source.find("\n") < 0:
		source = source.replace("\\n", "\n").replace("\\t", "\t").replace("\\\"", "\"")

	var t_build0 := Time.get_ticks_msec()
	var built: Dictionary = AiEventFactory.build(source)
	var build_ms := Time.get_ticks_msec() - t_build0
	lines.append("factory_ok=%s build_ms=%d" % [str(built.get("ok", false)), build_ms])
	if not bool(built.get("ok", false)):
		lines.append("factory_error=%s" % str(built.get("error", "")))
		lines.append("PARTIAL (API ok, sandbox reject) TOTAL≈%.2fs" % (float(elapsed_ms) / 1000.0))
		_finish("\n".join(lines))
		return

	var id := "ai_timing_%d" % int(Time.get_unix_time_from_system())
	director.library.save_event(id, ev_name, ev_desc, 105, source, built["script"])
	lines.append("saved_id=%s library_enabled=%d" % [id, director.library.enabled_count()])
	lines.append("TOTAL_wall_ms=%d (%.2fs)" % [elapsed_ms + build_ms, float(elapsed_ms + build_ms) / 1000.0])
	lines.append("PASS")
	_finish("\n".join(lines))


func _write(text: String) -> void:
	var f := FileAccess.open(OUT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(text)


func _finish(text: String) -> void:
	_write(text)
	set_meta("done", true)
	set_meta("out", text)
	print("DeepSeekTimingRunner:\n", text)
