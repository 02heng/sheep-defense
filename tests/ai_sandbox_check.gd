@tool
extends EditorScript

## Editor-side self test for the wave-100 AI director stack.
## Run via godot-mcp editor exec (or Editor > Run Script).

func _run() -> void:
	var results: PackedStringArray = []

	# 1. All new scripts must compile.
	for path in [
		"res://scripts/systems/ai_client.gd",
		"res://scripts/systems/ai_event_base.gd",
		"res://scripts/systems/ai_event_context.gd",
		"res://scripts/systems/ai_event_factory.gd",
		"res://scripts/systems/ai_event_library.gd",
		"res://scripts/autoload/AiEnemyDirector.gd",
		"res://scripts/autoload/AiEventDirector.gd",
		"res://scripts/autoload/GameManager.gd",
		"res://scripts/enemies/wolf.gd",
		"res://scripts/systems/wolf_spawner.gd",
		"res://scripts/ui/hud.gd",
	]:
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			results.append("FAIL compile: %s" % path)
		else:
			results.append("ok compile: %s" % path)

	# 2. Factory must accept a legit event.
	var factory := load("res://scripts/systems/ai_event_factory.gd")
	var good_src := "extends AiEventBase\n\nvar timer := 0.0\n\nfunc on_wave_start(ctx):\n\tctx.scale_effect(\"wolf_speed_mult\", 1.2)\n\tctx.announce(\"月蚀狼嚎！\")\n\nfunc on_tick(ctx, delta):\n\ttimer += delta\n\tif timer > 5.0:\n\t\ttimer = 0.0\n\t\tctx.spawn_wolves(\"scout\", 2)\n\nfunc on_wolf_spawned(ctx, wolf):\n\tctx.buff_wolf(wolf, 1.1, 0.0)\n"
	var good: Dictionary = factory.build(good_src)
	results.append(("ok accept legit event" if bool(good.get("ok", false)) else "FAIL legit event rejected: %s" % str(good.get("error"))))

	# 3. Factory must reject malicious / broken samples.
	var bad_samples := {
		"file_access": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar f = FileAccess.open(\"user://x\", FileAccess.WRITE)\n",
		"os_call": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tOS.execute(\"cmd\", [])\n",
		"scene_tree": "extends AiEventBase\nfunc on_wave_start(ctx):\n\tvar n = ctx.get_tree()\n",
		"infinite_loop": "extends AiEventBase\nfunc on_tick(ctx, delta):\n\twhile true:\n\t\tpass\n",
		"wrong_base": "extends Node\nfunc on_wave_start(ctx):\n\tpass\n",
		"syntax_error": "extends AiEventBase\nfunc on_wave_start(ctx)\n\tthis is not gdscript\n",
		"free_call": "extends AiEventBase\nfunc on_wolf_spawned(ctx, wolf):\n\twolf.queue_free()\n",
	}
	for key in bad_samples:
		var res: Dictionary = factory.build(bad_samples[key])
		if bool(res.get("ok", false)):
			results.append("FAIL %s was ACCEPTED" % key)
		else:
			results.append("ok reject %s (%s)" % [key, str(res.get("error"))])

	# 4. Library round-trip: save, reload, instantiate.
	var lib_script := load("res://scripts/systems/ai_event_library.gd")
	var lib = lib_script.new()
	lib.load_all()
	var script2: GDScript = good.get("script")
	lib.save_event("selftest_event", "自检事件", "自动化测试用", 100, good_src, script2)
	var lib2 = lib_script.new()
	lib2.load_all()
	var inst = lib2.instantiate("selftest_event")
	results.append("ok library round-trip" if inst != null else "FAIL library round-trip")

	print("AI_SANDBOX_CHECK_BEGIN")
	for line in results:
		print(line)
	print("AI_SANDBOX_CHECK_END")
