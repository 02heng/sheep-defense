extends Node

## Lightweight SFX player. Uses assets/audio/*.wav when present.

var _players: Array[AudioStreamPlayer] = []
var _muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func set_muted(v: bool) -> void:
	_muted = v


func play(sfx_id: String, pitch: float = 1.0, volume_db: float = -6.0) -> void:
	if _muted:
		return
	var path := "res://assets/audio/%s.wav" % sfx_id
	if not ResourceLoader.exists(path):
		return
	var player := _next_player()
	if player == null:
		return
	player.stream = load(path)
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play()


func play_hit() -> void:
	play("hit", randf_range(0.92, 1.08), -8.0)


func play_shoot() -> void:
	play("shoot", randf_range(0.95, 1.05), -10.0)


func play_build() -> void:
	play("build", 1.0, -6.0)


func play_kill() -> void:
	play("kill", 1.0, -4.0)


func play_alert() -> void:
	play("alert", 1.0, -2.0)


func play_ui() -> void:
	play("ui", 1.2, -12.0)


func _next_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	return _players[0] if _players.size() > 0 else null
