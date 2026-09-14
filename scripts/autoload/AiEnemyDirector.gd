extends Node

## Phase B (wave 100+, endless): DeepSeek plays the enemy commander.
## Each wave it may override the squad composition (within a power budget),
## inject path tactics (flanking waypoints per wolf group), and pick / merge /
## GENERATE events. Generated events are sandboxed GDScript validated by
## AiEventFactory and persisted into the AiEventLibrary for reuse.
## Everything degrades gracefully: no key / timeout / bad JSON -> vanilla wave.

signal director_announced(text: String)

const ACTIVATION_WAVE := 100
const PIPELINE_DEPTH := 5
const WARMUP_TRIGGER_WAVE := ACTIVATION_WAVE - PIPELINE_DEPTH  ## wave 95 → queue 100–104
const MODEL := "deepseek-v4-pro"
const REQUEST_TIMEOUT_SEC := 30.0
const WAIT_BUDGET_SEC := 1.2
const PLAN_MAX_AGE_WAVES := 6
const SQUAD_BUDGET_HEADROOM := 1.3
const WOLF_COSTS := {"scout": 1.0, "warrior": 2.0, "tank": 4.0, "boss": 8.0}
const MAX_TACTIC_GROUPS := 4
const MAX_WAYPOINTS := 3
const PLAY_MIN := Vector2(40.0, 40.0)
const PLAY_MAX := Vector2(1240.0, 680.0)

var last_reason: String = ""
var library: AiEventLibrary = null
var active_custom_event: AiEventBase = null
var active_custom_event_id: String = ""

var _client: AiDeepSeekClient
var _ctx: AiEventContext
## wave -> director plan JSON (squad / tactics / event).
var _plans: Dictionary = {}
## Waves waiting for HTTP (sorted ascending); one in-flight at a time.
var _pending_waves: Array[int] = []
var _request_wave: int = -1
var _sheep_grab_count: int = 0


func _ready() -> void:
	_client = AiDeepSeekClient.new()
	_client.name = "DeepSeekClient"
	_client.model = MODEL
	_client.request_timeout_sec = REQUEST_TIMEOUT_SEC
	add_child(_client)
	_client.completed.connect(_on_response)
	_ctx = AiEventContext.new()
	library = AiEventLibrary.new()
	library.load_all()
	GameManager.sheep_grabbed_update.connect(_on_sheep_grabbed)


func _process(delta: float) -> void:
	if active_custom_event == null:
		return
	if GameManager.phase != GameManager.Phase.COMBAT or GameManager.is_paused:
		return
	active_custom_event.on_tick(_ctx, delta)


func is_active(wave: int) -> bool:
	return wave >= ACTIVATION_WAVE and GameManager.game_mode == GameManager.GameMode.ENDLESS


func announce(text: String) -> void:
	director_announced.emit(text)


## Reset per-match state (called from GameManager.begin_match()).
func on_match_started() -> void:
	end_custom_event()
	_plans.clear()
	_pending_waves.clear()
	_request_wave = -1
	_sheep_grab_count = 0
	last_reason = ""


# ------------------------------------------------------------- plan lifecycle

## Queue `count` consecutive waves starting at `start_wave` (e.g. 100, 5 → 100–104).
func warmup_plans(start_wave: int, count: int) -> void:
	if count <= 0 or start_wave < ACTIVATION_WAVE:
		return
	if GameManager.game_mode != GameManager.GameMode.ENDLESS:
		return
	for i in count:
		_enqueue_wave(start_wave + i)
	_kick_prefetch()


## Keep the next `PIPELINE_DEPTH` waves queued or ready ahead of `anchor_wave`.
func ensure_pipeline(anchor_wave: int) -> void:
	if anchor_wave < ACTIVATION_WAVE:
		return
	if GameManager.game_mode != GameManager.GameMode.ENDLESS:
		return
	for i in PIPELINE_DEPTH:
		_enqueue_wave(anchor_wave + i)
	_kick_prefetch()


func prefetch_plan_for_wave(wave: int) -> void:
	_enqueue_wave(wave)
	_kick_prefetch()


func has_ready_plan(wave: int = -1) -> bool:
	if wave >= ACTIVATION_WAVE:
		return _plans.has(wave) and not (_plans[wave] as Dictionary).is_empty()
	if wave < 0:
		return not _plans.is_empty()
	return false


func plans_ready_waves() -> Array[int]:
	var out: Array[int] = []
	for w in _plans.keys():
		out.append(int(w))
	out.sort()
	return out


## Short bounded wait at wave start; endless prep uses a longer budget from GameManager.
func wait_for_plan(wave: int = -1, budget_sec: float = WAIT_BUDGET_SEC) -> void:
	if wave >= ACTIVATION_WAVE and has_ready_plan(wave):
		return
	if wave < 0 and not _plans.is_empty():
		return
	if not _client.is_requesting() and _pending_waves.is_empty() and wave >= ACTIVATION_WAVE:
		ensure_pipeline(wave)
	var left := budget_sec
	while left > 0.0:
		if wave >= ACTIVATION_WAVE and has_ready_plan(wave):
			return
		if not _client.is_requesting() and _pending_waves.is_empty():
			return
		await get_tree().create_timer(0.1).timeout
		left -= 0.1


func take_plan(wave: int) -> Dictionary:
	_prune_stale_plans(wave)
	if not _plans.has(wave):
		return {}
	var out: Dictionary = _plans[wave]
	_plans.erase(wave)
	if is_active(wave):
		ensure_pipeline(wave + 1)
	return out


func _enqueue_wave(wave: int) -> void:
	if wave < ACTIVATION_WAVE:
		return
	if GameManager.game_mode != GameManager.GameMode.ENDLESS:
		return
	if _plans.has(wave):
		return
	if wave == _request_wave:
		return
	if wave in _pending_waves:
		return
	_pending_waves.append(wave)
	_pending_waves.sort()


func _kick_prefetch() -> void:
	if _client.is_requesting():
		return
	_pending_waves.sort()
	var idx := 0
	while idx < _pending_waves.size():
		var wave := _pending_waves[idx]
		if _plans.has(wave):
			_pending_waves.remove_at(idx)
			continue
		_request_wave = wave
		if _client.request_chat(_system_prompt(), _build_snapshot(wave), 0.7, 1600):
			_pending_waves.remove_at(idx)
			return
		_request_wave = -1
		return


func _prune_stale_plans(anchor_wave: int) -> void:
	var stale: Array[int] = []
	for w in _plans.keys():
		var wave := int(w)
		if wave < anchor_wave - 1 or wave > anchor_wave + PLAN_MAX_AGE_WAVES + PIPELINE_DEPTH:
			stale.append(wave)
	for wave in stale:
		_plans.erase(wave)


func _on_response(content: String, ok: bool) -> void:
	var wave := _request_wave
	_request_wave = -1
	if ok:
		var data: Variant = AiDeepSeekClient.extract_json_object(content)
		if typeof(data) != TYPE_DICTIONARY:
			push_warning("AiEnemyDirector: could not parse plan JSON (wave %d)" % wave)
		elif wave >= ACTIVATION_WAVE:
			_plans[wave] = data
			last_reason = str((data as Dictionary).get("reason", "")).strip_edges()
	else:
		push_warning("AiEnemyDirector: plan request failed for wave %d" % wave)
	_kick_prefetch()


# ---------------------------------------------------------------- squad block

## Replace config["spawns"] with the AI squad, clamped to a power budget.
func apply_squad(plan: Dictionary, config: Dictionary) -> void:
	var squad: Variant = plan.get("squad")
	if typeof(squad) != TYPE_DICTIONARY:
		return
	var raw: Variant = (squad as Dictionary).get("spawns", [])
	if typeof(raw) != TYPE_ARRAY or (raw as Array).is_empty():
		return
	var budget := _squad_budget(GameManager.current_wave)
	var spawns: Array = []
	var used := 0.0
	var total := 0
	for item in (raw as Array):
		if typeof(item) != TYPE_ARRAY or (item as Array).size() < 2:
			continue
		var type := str(item[0]).strip_edges().to_lower()
		if not Data.WOLVES.has(type):
			continue
		var count := int(item[1])
		if count <= 0:
			continue
		var unit: float = float(WOLF_COSTS.get(type, 2.0))
		count = mini(count, int(floor((budget - used) / unit)))
		count = mini(count, Data.MAX_WOLVES_PER_WAVE - total)
		if count <= 0:
			continue
		spawns.append([type, count])
		used += unit * float(count)
		total += count
	if spawns.is_empty():
		return
	config["spawns"] = spawns


func _squad_budget(wave: int) -> float:
	var config := Data.get_wave_config(wave)
	var cost := 0.0
	for spawn in config["spawns"]:
		cost += float(WOLF_COSTS.get(str(spawn[0]), 2.0)) * float(spawn[1])
	return maxf(cost * SQUAD_BUDGET_HEADROOM, 12.0)


# -------------------------------------------------------------- tactics block

## Apply spawn pacing + per-group flanking waypoints. Call after start_wave().
func apply_tactics(plan: Dictionary, spawner: WolfSpawner) -> void:
	if spawner == null:
		return
	var squad: Variant = plan.get("squad")
	if typeof(squad) == TYPE_DICTIONARY:
		var interval_mult := clampf(float((squad as Dictionary).get("interval_mult", 1.0)), 0.4, 2.0)
		if absf(interval_mult - 1.0) > 0.01:
			spawner.spawn_interval = maxf(0.15, spawner.spawn_interval * interval_mult)
	var tactics: Variant = plan.get("tactics")
	if typeof(tactics) != TYPE_DICTIONARY:
		return
	var raw_groups: Variant = (tactics as Dictionary).get("groups", [])
	if typeof(raw_groups) != TYPE_ARRAY:
		return
	var total := spawner.wolves_to_spawn
	var groups: Array = []
	var assigned := 0
	for item in (raw_groups as Array):
		if groups.size() >= MAX_TACTIC_GROUPS:
			break
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var g: Dictionary = item
		var pct := clampi(int(g.get("pct", 0)), 0, 100)
		var count := int(floor(float(total) * float(pct) / 100.0))
		count = mini(count, total - assigned)
		if count <= 0:
			continue
		var waypoints := _clamp_waypoints(g.get("waypoints", []))
		if waypoints.is_empty():
			continue
		groups.append({"count": count, "waypoints": waypoints})
		assigned += count
	spawner.set_tactic_groups(groups)


func _clamp_waypoints(raw: Variant) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for p in (raw as Array):
		if out.size() >= MAX_WAYPOINTS:
			break
		if typeof(p) == TYPE_ARRAY and (p as Array).size() >= 2:
			var v := Vector2(float(p[0]), float(p[1]))
			out.append(v.clamp(PLAY_MIN, PLAY_MAX))
	return out


# ---------------------------------------------------------------- event block

func plan_has_event(plan: Dictionary) -> bool:
	var ev: Variant = plan.get("event")
	return typeof(ev) == TYPE_DICTIONARY and not (ev as Dictionary).is_empty()


## Build the effect dict for a new event period out of the AI decision.
## Modes: existing (pick pool kinds) / library (reuse stored AI event) /
## params (parameterized effect) / code (brand-new sandboxed GDScript event).
func apply_event(plan: Dictionary, config: Dictionary, spawner: Node) -> Dictionary:
	end_custom_event()
	var ev: Dictionary = plan.get("event")
	var mode := str(ev.get("mode", "existing")).strip_edges().to_lower()
	var kinds := _parse_kinds(ev.get("kinds", []))
	var applied := WaveEvents.apply_many(kinds, config, spawner)
	var ev_name := str(ev.get("name", "")).strip_edges().left(24)
	var ev_desc := str(ev.get("description", "")).strip_edges().left(160)

	match mode:
		"params":
			_merge_params(applied, ev.get("params", {}))
		"library":
			var lib_id := AiEventLibrary.sanitize_id(str(ev.get("id", "")))
			var inst := library.instantiate(lib_id)
			if inst != null:
				_activate_custom(inst, lib_id)
				var entry := library.get_entry(lib_id)
				if ev_name.is_empty():
					ev_name = str(entry.get("name", lib_id))
				if ev_desc.is_empty():
					ev_desc = str(entry.get("description", ""))
			else:
				library.record_failure(lib_id)
		"code":
			var source := str(ev.get("code", ""))
			var built := AiEventFactory.build(source)
			if built.get("ok", false):
				var id := _new_event_id(ev_name)
				var script: GDScript = built["script"]
				library.save_event(id, ev_name, ev_desc, GameManager.current_wave, source, script)
				_activate_custom(script.new() as AiEventBase, id)
				print("AiEnemyDirector: new AI event '%s' (%s) added to library" % [ev_name, id])
			else:
				push_warning("AiEnemyDirector: generated event rejected (%s); falling back to params" % str(built.get("error", "")))
				_merge_params(applied, ev.get("params", {}))
		_:
			pass  # "existing": kinds already folded above.

	_decorate_effect(applied, ev_name, ev_desc)
	if not last_reason.is_empty():
		announce("AI军师：%s" % last_reason)
	return applied


## Called by GameManager after wave modifiers are applied each wave.
func on_wave_started(_wave: int) -> void:
	_ensure_spawner_hook()
	if active_custom_event == null:
		return
	_ctx.begin_wave()
	active_custom_event.on_wave_start(_ctx)


func end_custom_event() -> void:
	if active_custom_event == null:
		return
	active_custom_event.on_wave_end(_ctx)
	active_custom_event = null
	active_custom_event_id = ""


func _activate_custom(inst: AiEventBase, id: String) -> void:
	if inst == null:
		return
	active_custom_event = inst
	active_custom_event_id = id
	_ensure_spawner_hook()


func _ensure_spawner_hook() -> void:
	var sp := GameManager.spawner_ref
	if sp != null and is_instance_valid(sp) and not sp.wolf_spawned.is_connected(_on_wolf_spawned):
		sp.wolf_spawned.connect(_on_wolf_spawned)


func _on_wolf_spawned(wolf: Wolf) -> void:
	if active_custom_event == null or wolf == null or not is_instance_valid(wolf):
		return
	active_custom_event.on_wolf_spawned(_ctx, wolf)


func _parse_kinds(raw: Variant) -> Array[WaveEvents.Kind]:
	var out: Array[WaveEvents.Kind] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	var cap := WaveEvents.max_active_events(GameManager.current_wave)
	for item in (raw as Array):
		if out.size() >= cap:
			break
		var kind := WaveEvents.kind_from_name(str(item))
		if kind != WaveEvents.Kind.NONE and kind not in out:
			out.append(kind)
	return out


## Merge whitelisted numeric/bool effect fields into the applied dict (clamped).
func _merge_params(applied: Dictionary, raw: Variant) -> void:
	if typeof(raw) != TYPE_DICTIONARY:
		return
	for field in (raw as Dictionary):
		var key := str(field)
		if AiEventContext.EFFECT_LIMITS.has(key):
			var lim: Array = AiEventContext.EFFECT_LIMITS[key]
			applied[key] = clampf(float(raw[field]), float(lim[0]), float(lim[1]))
		elif key in AiEventContext.BOOL_EFFECTS:
			applied[key] = bool(raw[field])


func _decorate_effect(applied: Dictionary, ev_name: String, ev_desc: String) -> void:
	var label := str(applied.get("label", ""))
	if not ev_name.is_empty():
		label = ev_name if label == WaveEvents.EVENT_NAMES[WaveEvents.Kind.NONE] else "%s + %s" % [ev_name, label]
	applied["label"] = "AI·%s" % label
	var desc := str(applied.get("description", ""))
	if not ev_desc.is_empty():
		desc = ev_desc if desc == WaveEvents.EVENT_DESCRIPTIONS[WaveEvents.Kind.NONE] else "%s\n%s" % [ev_desc, desc]
	if not last_reason.is_empty():
		desc = "%s\n(AI军师: %s)" % [desc, last_reason]
	applied["description"] = desc


func _new_event_id(ev_name: String) -> String:
	var base := AiEventLibrary.sanitize_id(ev_name)
	if base.is_empty():
		base = "event"
	return "ai_%s_%d_%03d" % [base, int(Time.get_unix_time_from_system()), randi() % 1000]


# ------------------------------------------------------------------- prompts

func _system_prompt() -> String:
	var s := "You are the ENEMY commander AI for the tower-defense game Sheep Defense (wave 100+ endless mode). "
	s += "Wolves spawn at the cave and try to grab the sheep from its pen, then carry it back to the cave. "
	s += "You decide the wave squad, path tactics and the wave event to break the player's defense. "
	s += "Reply with ONLY one JSON object, no markdown, using this schema:\n"
	s += "{\n"
	s += " \"reason\": \"中文, <=40字, 给玩家看的宣战词\",\n"
	s += " \"squad\": {\"spawns\": [[\"scout\",20],[\"tank\",4]], \"interval_mult\": 0.8},\n"
	s += " \"tactics\": {\"groups\": [{\"pct\": 40, \"waypoints\": [[200,80],[640,120]]}]},\n"
	s += " \"event\": {\"mode\": \"existing|library|params|code\", \"kinds\": [\"RUSH\"], \"id\": \"lib_id\", \"name\": \"中文名\", \"description\": \"中文描述\", \"params\": {\"wolf_speed_mult\": 1.3}, \"code\": \"...\"}\n"
	s += "}\n"
	s += "All blocks are optional; omit what you do not want to change. "
	s += "squad.spawns must stay within the power budget given by the user (costs: scout 1, warrior 2, tank 4, boss 8). "
	s += "tactics groups split spawned wolves by pct; waypoints are map coordinates (map is 1280x720, x right, y down) the group visits before hunting the sheep — use them to flank around towers. "
	s += "event.mode existing: pick 1-3 kinds from the allowed ID list. "
	s += "event.mode library: reuse a stored AI event by id. "
	s += "event.mode params: define a new parameterized event via params (allowed keys with ranges are listed by the user); also give name/description in Chinese. "
	s += "event.mode code: write a BRAND-NEW GDScript event. Rules for code:\n"
	s += "- first line exactly: extends AiEventBase\n"
	s += "- only override: func on_wave_start(ctx), func on_tick(ctx, delta), func on_wolf_spawned(ctx, wolf), func on_wave_end(ctx)\n"
	s += "- interact ONLY via ctx methods: wave(), gold(), wolf_count(), alive_wolves(), sheep_position(), cave_position(), rand_range(a,b), "
	s += "set_effect(name,value), scale_effect(name,mult), spawn_wolves(type,count), set_wolf_waypoints(wolf,points), buff_wolf(wolf,speed_mult,heal), announce(text), play_vfx(name,pos)\n"
	s += "- wolf hook: use wolf.wolf_type (not wolf.type) and wolf.global_position (not wolf.position); guard if wolf == null\n"
	s += "- vfx names: explosion, shock, shock_wave, lightning, ice_hit, fire_hit, poison_cloud, arrow_trail\n"
	s += "- FORBIDDEN (script is rejected if present): while loops, await, load/preload, get_node/get_tree, OS/FileAccess/DirAccess, signals/connect, "
	s += "class_name, functions starting with underscore, queue_free/free, Engine/Input/servers, instantiate\n"
	s += "- member vars are allowed (var timer := 0.0); keep under 60 lines; JSON-escape newlines as \\n in the code string. "
	s += "Prefer library reuse when a stored event fits; create code events to surprise the player with new mechanics."
	return s


func _build_snapshot(wave: int) -> String:
	var parts: PackedStringArray = []
	parts.append("Planning for wave %d (endless)." % wave)
	parts.append("Squad power budget: %.0f. Max wolves per wave: %d." % [_squad_budget(wave), Data.MAX_WOLVES_PER_WAVE])
	parts.append("Wolf types: scout(fast,frail) warrior(balanced) tank(slow,tough) boss(elite).")
	parts.append("Player gold: %d. Wolves alive now: %d. Sheep grabbed so far this match: %d." % [
		GameManager.gold, GameManager.wolves.size(), _sheep_grab_count])
	parts.append(_map_summary())
	parts.append("Player towers:")
	parts.append(_tower_summary())
	parts.append("Active event now: %s (waves left %d)." % [
		str(GameManager.current_effect.get("label", "无")), GameManager.event_waves_left])
	parts.append("Allowed existing event IDs: %s." % ", ".join(_kind_catalog()))
	parts.append("Allowed params keys (min~max): %s." % _params_catalog())
	parts.append("Stored AI event library:")
	parts.append(library.summary_for_prompt())
	parts.append("Decide squad, tactics and event to maximize the chance of stealing the sheep.")
	return "\n".join(parts)


func _map_summary() -> String:
	var out := "Map 1280x720."
	var tree := get_tree()
	if tree == null:
		return out
	var cave := tree.get_first_node_in_group("cave")
	if cave:
		out += " Cave/spawn at (%.0f,%.0f)." % [cave.global_position.x, cave.global_position.y]
	if GameManager.sheep and is_instance_valid(GameManager.sheep):
		out += " Sheep at (%.0f,%.0f)." % [GameManager.sheep.global_position.x, GameManager.sheep.global_position.y]
	var fence := tree.get_first_node_in_group("fence")
	if fence is Fence:
		var f := fence as Fence
		out += " Sheep pen rect (%.0f,%.0f)-(%.0f,%.0f)." % [
			f.pen_top_left.x, f.pen_top_left.y, f.pen_bottom_right.x, f.pen_bottom_right.y]
		var gap_strs: PackedStringArray = []
		for g in f.gaps:
			var mid := (float(g["a"]) + float(g["b"])) * 0.5
			match str(g.get("side", "")):
				"left":
					gap_strs.append("(%.0f,%.0f)" % [f.pen_top_left.x, mid])
				"right":
					gap_strs.append("(%.0f,%.0f)" % [f.pen_bottom_right.x, mid])
				"top":
					gap_strs.append("(%.0f,%.0f)" % [mid, f.pen_top_left.y])
				"bottom":
					gap_strs.append("(%.0f,%.0f)" % [mid, f.pen_bottom_right.y])
		out += " Pen gaps at: %s." % ", ".join(gap_strs)
	return out


func _tower_summary() -> String:
	var tree := get_tree()
	if tree == null:
		return "(no towers)"
	var lines: PackedStringArray = []
	for t in tree.get_nodes_in_group("tower"):
		if lines.size() >= 40:
			lines.append("... (more towers)")
			break
		if t == null or not is_instance_valid(t):
			continue
		if t.get("deployed") == false:
			continue
		var line := str(t.get("base_line"))
		if line.is_empty():
			line = str(t.get("tower_type"))
		var elem := str(t.get("element_key"))
		var tag := "%s|%s" % [line, str(t.get("attack_mode"))]
		if not elem.is_empty():
			tag += "|" + elem
		lines.append("- %s @ (%.0f,%.0f)" % [tag, t.global_position.x, t.global_position.y])
	if lines.is_empty():
		return "(no towers placed)"
	return "\n".join(lines)


func _kind_catalog() -> PackedStringArray:
	var out: PackedStringArray = []
	for k in WaveEvents.ACTIVE_POOL:
		out.append(WaveEvents.kind_key(k))
	return out


func _params_catalog() -> String:
	var out: PackedStringArray = []
	for key in AiEventContext.EFFECT_LIMITS:
		var lim: Array = AiEventContext.EFFECT_LIMITS[key]
		out.append("%s(%.2f~%.2f)" % [key, float(lim[0]), float(lim[1])])
	for key in AiEventContext.BOOL_EFFECTS:
		out.append("%s(bool)" % key)
	return ", ".join(out)


func _on_sheep_grabbed(grabbed: bool) -> void:
	if grabbed:
		_sheep_grab_count += 1
