extends RefCounted

## Drives the production code-mode pipeline directly:
## AiEnemyDirector.apply_event (factory -> library -> activate)
## -> GameManager._apply_effect_dict -> AiEnemyDirector.on_wave_started.
## Invoke: return load("res://tests/ai_apply_code_event.gd").run()

const PLAN := {
	"reason": "测试：嗜血月环降临",
	"event": {
		"mode": "code",
		"name": "嗜血月环",
		"description": "狼群持续回血且愈发迅捷，羊圈上空雷光闪烁。",
		"code": "extends AiEventBase\n\nvar pulse := 0.0\n\nfunc on_wave_start(ctx):\n\tctx.scale_effect(\"wolf_speed_mult\", 1.15)\n\tctx.set_effect(\"wolf_regen_per_sec\", 3.0)\n\tctx.announce(\"嗜血月环：狼群回血加速！\")\n\nfunc on_tick(ctx, delta):\n\tpulse += delta\n\tif pulse > 4.0:\n\t\tpulse = 0.0\n\t\tctx.play_vfx(\"lightning\", ctx.sheep_position())\n\nfunc on_wolf_spawned(ctx, wolf):\n\tctx.buff_wolf(wolf, 1.05, 20.0)\n",
	},
}


static func run() -> String:
	var d = (Engine.get_main_loop() as SceneTree).root.get_node("/root/AiEnemyDirector")
	var gm = (Engine.get_main_loop() as SceneTree).root.get_node("/root/GameManager")
	d.last_reason = str(PLAN["reason"])
	var config := Data.get_wave_config(gm.current_wave)
	var applied: Dictionary = d.apply_event(PLAN, config, gm.spawner_ref)
	gm._apply_effect_dict(applied)
	d.on_wave_started(gm.current_wave)
	return JSON.stringify({
		"custom_event": d.active_custom_event_id,
		"label": str(applied.get("label", "")),
		"lib_count": d.library.enabled_count(),
		"regen": gm.wolf_regen_per_sec,
		"speed_mult": gm.wolf_speed_mult,
	})
