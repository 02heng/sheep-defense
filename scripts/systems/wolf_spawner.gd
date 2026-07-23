extends Node2D
class_name WolfSpawner

signal wolf_spawned(wolf: Wolf)

var pathfinder: WolfPathfinder = null
var wolf_types_for_wave: Array[String] = []
var wave_index: int = 0
var wolves_to_spawn: int = 0
var wolves_spawned: int = 0
var spawn_interval: float = 1.0
var _timer: float = 0.0
var _active: bool = false

const WOLF_SCENE := preload("res://scenes/enemies/wolf.tscn")

func start_wave(wave_data: Dictionary):
	wave_index = GameManager.current_wave
	wolves_spawned = 0
	wolves_to_spawn = 0
	wolf_types_for_wave.clear()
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
	wolf.global_position = global_position
	get_tree().current_scene.add_child(wolf)
	wolf_spawned.emit(wolf)
	wolves_spawned += 1

func all_spawned() -> bool:
	return wolves_spawned >= wolves_to_spawn
