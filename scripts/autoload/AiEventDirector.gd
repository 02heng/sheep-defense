extends Node

## Phase A: DeepSeek picks wave events from the existing pool based on towers.
## HTTP transport + key loading live in the shared AiDeepSeekClient.

const MODEL := "deepseek-v4-flash"
const REQUEST_TIMEOUT_SEC := 4.0
const WAIT_BUDGET_SEC := 2.5

var last_reason: String = ""
var last_source: String = "random"

var _client: AiDeepSeekClient
var _pending_wave: int = -1
var _pending_kinds: Array[WaveEvents.Kind] = []
var _pending_ready: bool = false


func _ready() -> void:
	_client = AiDeepSeekClient.new()
	_client.name = "DeepSeekClient"
	_client.model = MODEL
	_client.request_timeout_sec = REQUEST_TIMEOUT_SEC
	add_child(_client)
	_client.completed.connect(_on_response)


func is_requesting() -> bool:
	return _client.is_requesting()


func has_ready_pick(for_wave: int) -> bool:
	return _pending_ready and _pending_wave == for_wave and not _pending_kinds.is_empty()


func take_pick(for_wave: int) -> Array[WaveEvents.Kind]:
	if not has_ready_pick(for_wave):
		var empty: Array[WaveEvents.Kind] = []
		return empty
	var out: Array[WaveEvents.Kind] = _pending_kinds.duplicate()
	_clear_pending()
	last_source = "ai"
	return out


func take_or_fallback(for_wave: int) -> Array[WaveEvents.Kind]:
	var ai: Array[WaveEvents.Kind] = take_pick(for_wave)
	if not ai.is_empty():
		return ai
	if is_requesting() or last_source == "ai":
		last_source = "fallback"
	else:
		last_source = "random"
	last_reason = ""
	return WaveEvents.pick_kinds_for_wave(for_wave)


func prefetch_for_wave(wave: int) -> void:
	if wave <= 10:
		return
	if is_requesting() and _pending_wave == wave:
		return
	if has_ready_pick(wave):
		return
	var cap := WaveEvents.max_active_events(wave)
	if cap <= 0:
		return
	_pending_wave = wave
	_pending_ready = false
	_pending_kinds.clear()
	last_reason = ""
	if not _client.request_chat(_system_prompt(), _user_prompt(wave, cap), 0.6, 220):
		if AiDeepSeekClient.load_api_key().is_empty():
			push_warning("AiEventDirector: no deepseekAPI key; using random events")


func wait_for_pick(for_wave: int, budget_sec: float = WAIT_BUDGET_SEC) -> void:
	if has_ready_pick(for_wave):
		return
	if not is_requesting() or _pending_wave != for_wave:
		return
	var left := budget_sec
	while left > 0.0 and is_requesting() and not has_ready_pick(for_wave):
		await get_tree().create_timer(0.1).timeout
		left -= 0.1


func _system_prompt() -> String:
	var s := "You are the wave-event director for Sheep Defense. "
	s += "Pick counterplay events from the allowed ID list only. "
	s += "Reply with only a JSON object with keys kinds and reason. "
	s += "kinds is a string array of event IDs. reason is short Chinese text under 40 characters. "
	s += "No markdown. kinds length must be between 1 and the given cap."
	return s


func _user_prompt(wave: int, cap: int) -> String:
	var catalog: PackedStringArray = []
	for k in WaveEvents.ACTIVE_POOL:
		catalog.append("%s: %s" % [WaveEvents.kind_key(k), WaveEvents.name_for(k)])
	var gold := 0
	var gm := get_node_or_null("/root/GameManager")
	if gm != null:
		gold = int(gm.get("gold"))
	var parts: PackedStringArray = []
	parts.append("Wave %d. Max events this period: %d." % [wave, cap])
	parts.append("Player towers:")
	parts.append(_tower_summary())
	parts.append("Gold: %d" % gold)
	parts.append("Allowed event IDs:")
	parts.append("\n".join(catalog))
	parts.append("Choose events that challenge the current defense.")
	return "\n".join(parts)


func _tower_summary() -> String:
	var counts: Dictionary = {}
	var tree := get_tree()
	if tree == null:
		return "(no towers placed yet)"
	for t in tree.get_nodes_in_group("tower"):
		if t == null or not is_instance_valid(t):
			continue
		if t.get("deployed") == false:
			continue
		var line := str(t.get("base_line"))
		if line.is_empty():
			line = str(t.get("tower_type"))
		var mode := str(t.get("attack_mode"))
		var elem := str(t.get("element_key"))
		var apex_tag := ""
		if bool(t.get("is_apex")):
			apex_tag = "|apex"
		var key := "%s|%s|%s%s" % [line, mode, elem, apex_tag]
		counts[key] = int(counts.get(key, 0)) + 1
	if counts.is_empty():
		return "(no towers placed yet)"
	var lines: PackedStringArray = []
	for k in counts.keys():
		lines.append("- %s x%d" % [str(k), int(counts[k])])
	return "\n".join(lines)


func _on_response(content: String, ok: bool) -> void:
	if not ok:
		return
	var parsed: Array[WaveEvents.Kind] = _parse_kinds_payload(content)
	if parsed.is_empty():
		push_warning("AiEventDirector: could not parse kinds from model")
		return
	var cap := WaveEvents.max_active_events(_pending_wave)
	var clean: Array[WaveEvents.Kind] = []
	for k in parsed:
		if k == WaveEvents.Kind.NONE:
			continue
		if k in clean:
			continue
		clean.append(k)
		if clean.size() >= cap:
			break
	if clean.is_empty():
		return
	_pending_kinds = clean
	_pending_ready = true
	last_source = "ai"


func _parse_kinds_payload(content: String) -> Array[WaveEvents.Kind]:
	var out: Array[WaveEvents.Kind] = []
	var data: Variant = AiDeepSeekClient.extract_json_object(content)
	if typeof(data) != TYPE_DICTIONARY:
		return out
	last_reason = str(data.get("reason", "")).strip_edges()
	var kinds_val: Variant = data.get("kinds", [])
	if typeof(kinds_val) != TYPE_ARRAY:
		return out
	for item in kinds_val:
		var kind := WaveEvents.kind_from_name(str(item))
		if kind != WaveEvents.Kind.NONE:
			out.append(kind)
	return out


func _clear_pending() -> void:
	_pending_ready = false
	_pending_kinds.clear()
	_pending_wave = -1
