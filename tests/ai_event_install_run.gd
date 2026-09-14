extends RefCounted

## Install one sandboxed AI event, activate it, and verify it runs.
## return load("res://tests/ai_event_install_run.gd").run()

const EVENT_ID := "dusk_raid"
const EVENT_NAME := "暮色突袭"
const EVENT_DESC := "狼群加速，并周期性增援斥候。"

const EVENT_SRC := """extends AiEventBase

var acc := 0.0
var spawned_extra := 0

func on_wave_start(ctx):
	ctx.scale_effect("wolf_speed_mult", 1.25)
	ctx.announce("暮色突袭：狼群加速！")

func on_tick(ctx, delta):
	acc += delta
	if acc >= 6.0:
		acc = 0.0
		if spawned_extra < 6:
			var n = ctx.spawn_wolves("scout", 2)
			spawned_extra += n

func on_wolf_spawned(ctx, wolf):
	ctx.buff_wolf(wolf, 1.12, 0.0)

func on_wave_end(ctx):
	ctx.announce("暮色退去")
"""


static func run() -> String:
	var lines: PackedStringArray = []
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return "FAIL no tree"

	var built: Dictionary = AiEventFactory.build(EVENT_SRC)
	if not bool(built.get("ok", false)):
		return "FAIL factory: %s" % str(built.get("error"))
	lines.append("ok factory accepted")

	var director = tree.root.get_node_or_null("AiEnemyDirector")
	if director == null:
		return "FAIL no AiEnemyDirector"
	var lib: AiEventLibrary = director.library
	lib.save_event(EVENT_ID, EVENT_NAME, EVENT_DESC, 100, EVENT_SRC, built["script"])
	lines.append("ok saved id=%s enabled=%d" % [EVENT_ID, lib.enabled_count()])

	var lib2 := AiEventLibrary.new()
	lib2.load_all()
	var reloaded := lib2.instantiate(EVENT_ID)
	if reloaded == null:
		return "FAIL reload instantiate\n" + "\n".join(lines)
	lines.append("ok reloaded from disk")
	director.library.load_all()

	GameManager.game_mode = GameManager.GameMode.ENDLESS
	GameManager.current_wave = 100
	GameManager.event_waves_left = 0
	var before_speed: float = GameManager.wolf_speed_mult
	var plan := {
		"reason": "测试入库事件暮色突袭",
		"event": {
			"mode": "library",
			"id": EVENT_ID,
			"name": EVENT_NAME,
			"description": EVENT_DESC,
			"kinds": [],
		},
	}
	var applied: Dictionary = director.apply_event(plan, Data.get_wave_config(100), GameManager.spawner_ref)
	lines.append("ok apply_event label=%s" % str(applied.get("label", "")))
	lines.append("active_id=%s" % str(director.active_custom_event_id))

	director.on_wave_started(100)
	var after_speed: float = GameManager.wolf_speed_mult
	lines.append("speed %.2f -> %.2f" % [before_speed, after_speed])

	var ctx: AiEventContext = director._ctx
	var before_queue := 0
	if GameManager.spawner_ref:
		before_queue = int(GameManager.spawner_ref.wolves_to_spawn)
	for _i in 400:
		if director.active_custom_event:
			director.active_custom_event.on_tick(ctx, 0.05)
	var after_queue := before_queue
	if GameManager.spawner_ref:
		after_queue = int(GameManager.spawner_ref.wolves_to_spawn)
	lines.append("spawn_queue %d -> %d" % [before_queue, after_queue])

	var has_gd := FileAccess.file_exists("user://ai_events/%s.gd" % EVENT_ID)
	var has_manifest := FileAccess.file_exists("user://ai_events/manifest.json")
	lines.append("disk_gd=%s" % str(has_gd))
	lines.append("disk_manifest=%s" % str(has_manifest))
	lines.append("path=%s" % ProjectSettings.globalize_path("user://ai_events/%s.gd" % EVENT_ID))

	var ok := str(director.active_custom_event_id) == EVENT_ID \
		and after_speed > before_speed + 0.01 \
		and has_gd and has_manifest
	lines.append("PASS" if ok else "FAIL")
	return "\n".join(lines)
