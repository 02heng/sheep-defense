extends Node2D
class_name WolfSpawner

signal wolf_spawned(wolf: Wolf)

var pathfinder: WolfPathfinder = null
var wolf_types_for_wave: Array[String] = []
var wave_index: int = 0
var wolves_to_spawn: int = 0
var wolves_spawned: int = 0
var spawn_interval: float = 1.0
## AI director tactics: [{"count": int, "waypoints": Array[Vector2]}] assigned
## to wolves in spawn order; wolves beyond all groups get default behavior.
var tactic_groups: Array = []
var _timer: float = 0.0
var _active: bool = false
var _tactic_group_idx: int = 0
var _tactic_group_left: int = 0

const WOLF_SCENE := preload("res://scenes/enemies/wolf.tscn")

func start_wave(wave_data: Dictionary):
	wave_index = GameManager.current_wave
	wolves_spawned = 0
	wolves_to_spawn = 0
	wolf_types_for_wave.clear()
	set_tactic_groups([])
	for spawn_group in wave_data["spawns"]:
		var count: int = spawn_group[1]
		for i in count:
			wolf_types_for_wave.append(spawn_group[0])
		wolves_to_spawn += count
	wolf_types_for_wave.shuffle()
	spawn_interval = max(0.4, 3.0 / max(wolves_to_spawn, 1))
	_timer = 0.0
	_active = true

func _process(delta):
	if not _active:
		return
	_timer += delta
	if _timer >= spawn_interval and wolves_spawned < wolves_to_spawn:
		_timer = 0.0
		_spawn_wolf()

func _spawn_wolf():
	var wolf_type := wolf_types_for_wave[wolves_spawned]
	var wolf: Wolf = WOLF_SCENE.instantiate()
	wolf.wolf_type = wolf_type
	wolf.spawn_wave = wave_index
	if GameManager.scatter_spawn:
		wolf.global_position = _random_edge_spawn()
	else:
		wolf.global_position = global_position
	get_tree().current_scene.add_child(wolf)
	wolf_spawned.emit(wolf)
	_apply_tactics_to(wolf)
	wolves_spawned += 1


func set_tactic_groups(groups: Array) -> void:
	tactic_groups = groups
	_tactic_group_idx = 0
	_tactic_group_left = int(groups[0].get("count", 0)) if groups.size() > 0 else 0


func _apply_tactics_to(wolf: Wolf) -> void:
	while _tactic_group_idx < tactic_groups.size() and _tactic_group_left <= 0:
		_tactic_group_idx += 1
		if _tactic_group_idx < tactic_groups.size():
			_tactic_group_left = int(tactic_groups[_tactic_group_idx].get("count", 0))
	if _tactic_group_idx >= tactic_groups.size():
		return
	_tactic_group_left -= 1
	var waypoints: Array = tactic_groups[_tactic_group_idx].get("waypoints", [])
	if not waypoints.is_empty():
		wolf.set_tactic_waypoints(waypoints)


func _random_edge_spawn() -> Vector2:
	## Spawn along map edges (viewport-sized playfield ~1280x720).
	var margin := 40.0
	var w := 1280.0
	var h := 720.0
	var side := randi() % 4
	match side:
		0:
			return Vector2(randf_range(margin, w - margin), margin)
		1:
			return Vector2(randf_range(margin, w - margin), h - margin)
		2:
			return Vector2(margin, randf_range(margin, h - margin))
		_:
			return Vector2(w - margin, randf_range(margin, h - margin))

func all_spawned() -> bool:
	return wolves_spawned >= wolves_to_spawn
