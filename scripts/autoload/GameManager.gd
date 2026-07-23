extends Node

enum Phase { PREP, COMBAT, GAME_OVER }
enum GameMode { CAMPAIGN, ENDLESS }

const WAVE_INTERVAL := 10.0
const BETWEEN_WAVE_INTERVAL := 0.0
const CAMPAIGN_WAVE_COUNT := 15
const EARLY_WAVE_BONUS_CAP := 20
const WAVE_STIPEND_RATE := 0.05
const WAVE_STIPEND_CAP := 25

var phase: Phase = Phase.PREP
var game_mode: GameMode = GameMode.CAMPAIGN
var gold: int = Data.STARTING_GOLD
var current_wave: int = 0
var marked_wolf: Node2D = null
var sheep: Node2D = null
var towers: Array[Node2D] = []
var wolves: Array[Node2D] = []
var sheep_grabbed: bool = false
var wolf_carrying_sheep: Node2D = null
var spawner_ref: WolfSpawner = null
var wave_seconds_left: float = WAVE_INTERVAL
var range_mult: float = 1.0
var current_event: WaveEvents.Kind = WaveEvents.Kind.NONE
var current_events: Array = []
var current_effect: Dictionary = {}
var towers_movable: bool = false
var wolves_phase_towers: bool = false
var towers_attackable: bool = false
var wolf_evasion_chance: float = 0.0
var wolf_wander: bool = false
var sheep_relay: bool = false
var spawn_portals: int = 0
var scatter_spawn: bool = false
var wolf_hp_mult: float = 1.0
var wolf_speed_mult: float = 1.0
var wolf_damage_taken_mult: float = 1.0
var gold_reward_mult: float = 1.0
var tower_aspd_mult: float = 1.0
var wolf_regen_per_sec: float = 0.0
var tower_damage_from_wolves_mult: float = 1.0
var spawn_count_mult: float = 1.0
var bg_path: String = "res://assets/sprites/grass_bg.png"
var event_waves_left: int = 0
var event_duration_total: int = 0
var is_paused: bool = false
var _intermission: bool = true

signal gold_changed(amount: int)
signal wave_changed(wave: int)
signal phase_changed(new_phase: Phase)
signal wolf_marked(wolf: Node2D)
signal sheep_grabbed_update(grabbed: bool)
signal game_over(won: bool)
signal wave_countdown_changed(seconds_left: int)
signal wave_event_changed(label: String)
signal intermission_changed(active: bool)
signal wave_modifiers_changed(effect: Dictionary)
signal pause_changed(paused: bool)
signal event_period_changed(kind: WaveEvents.Kind, waves_left: int, duration: int)


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	current_effect = WaveEvents.default_effect()
	bg_path = str(current_effect.get("bg_path", bg_path))


func _process(delta: float) -> void:
	if phase == Phase.GAME_OVER or is_paused:
		return
	if not _intermission:
		return
	wave_seconds_left -= delta
	wave_countdown_changed.emit(maxi(int(ceil(wave_seconds_left)), 0))
	if wave_seconds_left <= 0.0:
		start_next_wave()


func begin_match() -> void:
	get_tree().paused = false
	is_paused = false
	phase = Phase.PREP
	gold = Data.STARTING_GOLD
	current_wave = 0
	marked_wolf = null
	sheep_grabbed = false
	wolf_carrying_sheep = null
	wolves.clear()
	towers.clear()
	event_waves_left = 0
	event_duration_total = 0
	_reset_modifiers_state()
	_intermission = true
	wave_seconds_left = WAVE_INTERVAL
	gold_changed.emit(gold)
	wave_changed.emit(current_wave)
	phase_changed.emit(phase)
	wave_countdown_changed.emit(int(ceil(wave_seconds_left)))
	intermission_changed.emit(true)
	wave_event_changed.emit("")
	wave_modifiers_changed.emit(current_effect)
	pause_changed.emit(false)
	event_period_changed.emit(current_event, event_waves_left, event_duration_total)


func _reset_modifiers_state() -> void:
	current_effect = WaveEvents.default_effect()
	range_mult = 1.0
	current_event = WaveEvents.Kind.NONE
	current_events = []
	towers_movable = false
	wolves_phase_towers = false
	towers_attackable = false
	wolf_evasion_chance = 0.0
	wolf_wander = false
	sheep_relay = false
	spawn_portals = 0
	scatter_spawn = false
	wolf_hp_mult = 1.0
	wolf_speed_mult = 1.0
	wolf_damage_taken_mult = 1.0
	gold_reward_mult = 1.0
	tower_aspd_mult = 1.0
	wolf_regen_per_sec = 0.0
	tower_damage_from_wolves_mult = 1.0
	spawn_count_mult = 1.0
	bg_path = str(current_effect.get("bg_path", "res://assets/sprites/grass_bg.png"))


func clear_wave_modifiers() -> void:
	_reset_modifiers_state()
	_refresh_all_tower_ranges()
	_refresh_all_tower_aspd()
	wave_event_changed.emit("")
	wave_modifiers_changed.emit(current_effect)


func _apply_effect_dict(applied: Dictionary) -> void:
	current_effect = applied
	current_event = applied.get("kind", WaveEvents.Kind.NONE) as WaveEvents.Kind
	current_events = applied.get("kinds", [])
	range_mult = float(applied.get("range_mult", 1.0))
	towers_movable = bool(applied.get("towers_movable", false))
	wolves_phase_towers = bool(applied.get("wolves_phase_towers", false))
	towers_attackable = bool(applied.get("towers_attackable", false))
	wolf_evasion_chance = float(applied.get("wolf_evasion_chance", 0.0))
	wolf_wander = bool(applied.get("wolf_wander", false))
	sheep_relay = bool(applied.get("sheep_relay", false))
	spawn_portals = int(applied.get("spawn_portals", 0))
	scatter_spawn = bool(applied.get("scatter_spawn", false))
	wolf_hp_mult = float(applied.get("wolf_hp_mult", 1.0))
	wolf_speed_mult = float(applied.get("wolf_speed_mult", 1.0))
	wolf_damage_taken_mult = float(applied.get("wolf_damage_taken_mult", 1.0))
	gold_reward_mult = float(applied.get("gold_reward_mult", 1.0))
	tower_aspd_mult = float(applied.get("tower_aspd_mult", 1.0))
	wolf_regen_per_sec = float(applied.get("wolf_regen_per_sec", 0.0))
	tower_damage_from_wolves_mult = float(applied.get("tower_damage_from_wolves_mult", 1.0))
	spawn_count_mult = float(applied.get("spawn_count_mult", 1.0))
	bg_path = str(applied.get("bg_path", WaveEvents.BG_PATHS[WaveEvents.Kind.NONE]))
	_refresh_all_tower_ranges()
	_refresh_all_tower_aspd()
	wave_event_changed.emit(str(applied.get("label", "")))
	wave_modifiers_changed.emit(applied)
	event_period_changed.emit(current_event, event_waves_left, event_duration_total)


func _refresh_all_tower_aspd() -> void:
	for tower in towers:
		if is_instance_valid(tower) and tower.has_method("_refresh_combat_shapes"):
			tower._refresh_combat_shapes()


func toggle_pause() -> bool:
	if phase == Phase.GAME_OVER:
		return is_paused
	is_paused = not is_paused
	get_tree().paused = is_paused
	pause_changed.emit(is_paused)
	return is_paused


func set_paused(paused: bool) -> void:
	if phase == Phase.GAME_OVER:
		return
	if is_paused == paused:
		return
	is_paused = paused
	get_tree().paused = is_paused
	pause_changed.emit(is_paused)


func event_info_text() -> Dictionary:
	return {
		"title": str(current_effect.get("label", WaveEvents.EVENT_NAMES.get(current_event, "平静"))),
		"description": str(current_effect.get("description", WaveEvents.description_for(current_event))),
		"waves_left": event_waves_left,
		"duration": event_duration_total,
	}


func _refresh_all_tower_ranges() -> void:
	for tower in towers:
		if is_instance_valid(tower) and tower.has_method("_refresh_combat_shapes"):
			tower._refresh_combat_shapes()
			if tower.range_indicator:
				tower.show_range_indicator()


func add_gold(amount: int):
	gold += amount
	gold_changed.emit(gold)


func spend_gold(amount: int) -> bool:
	if gold >= amount:
		gold -= amount
		gold_changed.emit(gold)
		return true
	return false


func register_tower(tower: Node2D):
	towers.append(tower)


func unregister_tower(tower: Node2D) -> void:
	towers.erase(tower)


func register_wolf(wolf: Node2D):
	wolves.append(wolf)


func unregister_wolf(wolf: Node2D):
	wolves.erase(wolf)
	if wolf == marked_wolf:
		marked_wolf = null
		wolf_marked.emit(null)
	if _wolf_is_carrying_sheep(wolf):
		# Relay handled in wolf die path before unregister when active.
		if not sheep_relay:
			release_sheep()


func _wolf_is_carrying_sheep(wolf: Node2D) -> bool:
	if wolf == wolf_carrying_sheep:
		return true
	if sheep and is_instance_valid(sheep) and sheep.get_parent() == wolf:
		return true
	return false


func release_sheep() -> void:
	var was_grabbed := sheep_grabbed
	sheep_grabbed = false
	wolf_carrying_sheep = null
	if was_grabbed:
		sheep_grabbed_update.emit(false)
	if sheep and is_instance_valid(sheep) and sheep is Sheep:
		(sheep as Sheep).return_to_pen()


func try_relay_sheep(from_wolf: Node2D, radius: float = 200.0) -> bool:
	if not sheep_relay:
		return false
	if not sheep_grabbed:
		return false
	var best: Node2D = null
	var best_d := radius * radius
	for wolf in wolves:
		if not is_instance_valid(wolf) or wolf == from_wolf:
			continue
		if wolf is Wolf and (wolf as Wolf).state == Wolf.WolfState.DEAD:
			continue
		var d := from_wolf.global_position.distance_squared_to(wolf.global_position)
		if d < best_d:
			best_d = d
			best = wolf
	if best == null:
		return false
	# Clear carrier flags without returning sheep to pen, then attach to new wolf.
	sheep_grabbed = false
	wolf_carrying_sheep = null
	if sheep and is_instance_valid(sheep) and sheep is Sheep:
		# Temporarily detach so new grab can attach.
		var s := sheep as Sheep
		if s.get_parent() == from_wolf:
			var scene := get_tree().current_scene
			from_wolf.remove_child(s)
			scene.add_child(s)
			s.global_position = from_wolf.global_position
	if best is Wolf:
		(best as Wolf).call_deferred("grab_sheep")
	return true


func grab_sheep(wolf: Node2D) -> void:
	sheep_grabbed = true
	wolf_carrying_sheep = wolf
	sheep_grabbed_update.emit(true)
	SFX.alert()


func mark_wolf(wolf: Node2D) -> void:
	if not is_instance_valid(wolf):
		clear_marked_wolf()
		return
	if marked_wolf == wolf:
		clear_marked_wolf()
		return
	if marked_wolf and is_instance_valid(marked_wolf):
		marked_wolf.set_meta("marked", false)
	marked_wolf = wolf
	wolf.set_meta("marked", true)
	wolf_marked.emit(wolf)


func clear_marked_wolf() -> void:
	if marked_wolf and is_instance_valid(marked_wolf):
		marked_wolf.set_meta("marked", false)
	marked_wolf = null
	wolf_marked.emit(null)


func wolf_reached_cave(_wolf: Node2D):
	if _wolf == wolf_carrying_sheep and sheep_grabbed:
		end_game(false)


func end_game(won: bool):
	set_paused(false)
	phase = Phase.GAME_OVER
	_intermission = false
	phase_changed.emit(phase)
	game_over.emit(won)
	intermission_changed.emit(false)


func restart_game() -> void:
	is_paused = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func try_early_start_wave() -> int:
	if not _intermission or phase == Phase.GAME_OVER:
		return 0
	var bonus := mini(EARLY_WAVE_BONUS_CAP, maxi(0, int(ceil(wave_seconds_left))))
	if bonus > 0:
		add_gold(bonus)
	start_next_wave()
	return bonus


func start_next_wave():
	_intermission = false
	intermission_changed.emit(false)
	current_wave += 1
	if phase != Phase.COMBAT:
		phase = Phase.COMBAT
		phase_changed.emit(phase)
	wave_changed.emit(current_wave)
	var config := Data.get_wave_config(current_wave)
	if spawner_ref:
		spawner_ref.start_wave(config)
	# Event/BG periods last 5–10 waves; only roll a new stack when remaining hits 0.
	if event_waves_left <= 0:
		var kinds := WaveEvents.pick_kinds_for_wave(current_wave)
		if current_wave <= 10:
			event_duration_total = 0
			event_waves_left = 0
			var calm := WaveEvents.apply_many([], config, spawner_ref)
			_apply_effect_dict(calm)
		else:
			event_duration_total = WaveEvents.roll_duration()
			event_waves_left = event_duration_total
			var applied := WaveEvents.apply_many(kinds, config, spawner_ref)
			_apply_effect_dict(applied)
			_apply_spawn_count_mult()
	else:
		_reapply_spawn_hooks(config)
		_apply_spawn_count_mult()
	if event_waves_left > 0:
		event_waves_left = maxi(event_waves_left - 1, 0)
	event_period_changed.emit(current_event, event_waves_left, event_duration_total)


func _apply_spawn_count_mult() -> void:
	if spawner_ref == null or spawn_count_mult <= 1.01:
		return
	var extra := int(floor(float(spawner_ref.wolf_types_for_wave.size()) * (spawn_count_mult - 1.0)))
	if extra <= 0:
		return
	var base: Array[String] = spawner_ref.wolf_types_for_wave.duplicate()
	for i in extra:
		if base.is_empty():
			break
		spawner_ref.wolf_types_for_wave.append(base[i % base.size()])
	spawner_ref.wolves_to_spawn = spawner_ref.wolf_types_for_wave.size()
	# Respect global wave cap via Data if available.
	if Data.has_method("_clamp_wave_spawns"):
		pass
	var cap: int = Data.MAX_WOLVES_PER_WAVE
	if spawner_ref.wolves_to_spawn > cap:
		spawner_ref.wolf_types_for_wave.resize(cap)
		spawner_ref.wolves_to_spawn = cap


func _reapply_spawn_hooks(_config: Dictionary) -> void:
	if spawner_ref == null:
		return
	if bool(current_effect.get("force_alpha", false)) or current_event == WaveEvents.Kind.ALPHA:
		if spawner_ref.wolf_types_for_wave.size() > 0:
			spawner_ref.wolf_types_for_wave[0] = "boss"
	var interval_mult := float(current_effect.get("spawn_interval_mult", 1.0))
	if interval_mult < 0.99:
		spawner_ref.spawn_interval = maxf(0.15, spawner_ref.spawn_interval * interval_mult)


func is_intermission() -> bool:
	return _intermission


func is_wave_clear() -> bool:
	if current_wave <= 0:
		return true
	if spawner_ref == null:
		return wolves.is_empty()
	return spawner_ref.all_spawned() and wolves.is_empty()


func check_wave_complete():
	if phase == Phase.GAME_OVER:
		return
	if current_wave <= 0:
		return
	if not is_wave_clear():
		return
	var stipend := mini(WAVE_STIPEND_CAP, int(floor(float(gold) * WAVE_STIPEND_RATE)))
	if stipend > 0:
		add_gold(stipend)
	if game_mode == GameMode.CAMPAIGN and current_wave >= CAMPAIGN_WAVE_COUNT:
		clear_wave_modifiers()
		event_waves_left = 0
		event_duration_total = 0
		end_game(true)
		return
	# Do not clear event/BG between waves — period continues until waves_left expires.
	_intermission = true
	wave_seconds_left = BETWEEN_WAVE_INTERVAL
	wave_countdown_changed.emit(int(ceil(wave_seconds_left)))
	intermission_changed.emit(true)


func wave_label_text() -> String:
	if current_wave <= 0:
		return "波次: -"
	if game_mode == GameMode.CAMPAIGN:
		return "波次 %d/%d" % [current_wave, CAMPAIGN_WAVE_COUNT]
	return "无尽 第 %d 波" % current_wave
