extends RefCounted

## In-game self test for the wave-100 AI director stack.
## Invoke from godot-mcp runtime exec:
##   return load("res://tests/ai_runtime_check.gd").run_all()

const GOOD_SRC := """extends AiEventBase

var timer := 0.0

func on_wave_start(ctx):
	ctx.scale_effect("wolf_speed_mult", 1.2)
	ctx.announce("月蚀狼嚎！")

func on_tick(ctx, delta):
	timer += delta
	if timer > 5.0:
		timer = 0.0
		ctx.spawn_wolves("scout", 2)

func on_wolf_spawned(ctx, wolf):
	ctx.buff_wolf(wolf, 1.1, 0.0)
"""

const BAD_SAMPLES := {
	"file_access": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar f = FileAccess.open(\"user://x\", FileAccess.WRITE)\n",
	"os_call": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tOS.execute(\"cmd\", [])\n",
	"scene_tree": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar n = ctx.get_tree()\n",
	"infinite_loop": "extends AiEventBase\nfunc on_tick(ctx, delta):\n\twhile true:\n\t\tpass\n",
	"wrong_base": "extends Node\nfunc on_wave_start(ctx):\n\tpass\n",
	"syntax_error": "extends AiEventBase\nfunc on_wave_start(ctx)\n\tthis is not gdscript\n",
	"free_call": "extends AiEventBase\nfunc on_wolf_spawned(ctx, wolf):\n\twolf.queue_free()\n",
	"http": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar h = HTTPRequest.new()\n",
	"load_res": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar r = load(\"res://project.godot\")\n",
}


static func run_all() -> String:
	var results: PackedStringArray = []

	# 1. Factory accepts a legit event and dry-runs it.
	var good: Dictionary = AiEventFactory.build(GOOD_SRC)
	if bool(good.get("ok", false)):
		results.append("ok accept legit event")
	else:
		results.append("FAIL legit event rejected: %s" % str(good.get("error")))

	# 2. Factory rejects malicious / broken samples.
	for key in BAD_SAMPLES:
		var res: Dictionary = AiEventFactory.build(BAD_SAMPLES[key])
		if bool(res.get("ok", false)):
			results.append("FAIL %s was ACCEPTED" % key)
		else:
			results.append("ok reject %s (%s)" % [key, str(res.get("error"))])

	# 3. Library round-trip: save -> reload from disk -> instantiate.
	if bool(good.get("ok", false)):
		var lib := AiEventLibrary.new()
		lib.load_all()
		lib.save_event("selftest_event", "自检事件", "自动化测试用", 100, GOOD_SRC, good["script"])
		var lib2 := AiEventLibrary.new()
		lib2.load_all()
		var inst := lib2.instantiate("selftest_event")
		results.append("ok library round-trip" if inst != null else "FAIL library round-trip")
		# 4. Live hook smoke test on the real game (non-dry context).
		if inst != null:
			var ctx := AiEventContext.new()
			ctx.begin_wave()
			inst.on_wave_start(ctx)
			inst.on_tick(ctx, 0.016)
			inst.on_wave_end(ctx)
			results.append("ok live hooks executed")

	# 5. Director / autoload presence.
	var tree := Engine.get_main_loop() as SceneTree
	var director := tree.root.get_node_or_null("AiEnemyDirector")
	results.append("ok AiEnemyDirector autoload present" if director != null else "FAIL AiEnemyDirector autoload missing")
	if director != null:
		results.append("library entries enabled: %d" % director.library.enabled_count())

	return "\n".join(results)
