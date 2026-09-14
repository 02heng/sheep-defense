extends RefCounted

## Injects a synthetic director plan containing a code-mode event, so the
## real start_next_wave() flow consumes it (factory -> library -> activate).
## Invoke: return load("res://tests/ai_inject_code_plan.gd").inject()

const CODE := """extends AiEventBase

var pulse := 0.0

func on_wave_start(ctx):
	ctx.scale_effect("wolf_speed_mult", 1.15)
	ctx.set_effect("wolf_regen_per_sec", 3.0)
	ctx.announce("嗜血月环：狼群回血加速！")

func on_tick(ctx, delta):
	pulse += delta
	if pulse > 4.0:
		pulse = 0.0
		ctx.play_vfx("lightning", ctx.sheep_position())

func on_wolf_spawned(ctx, wolf):
	ctx.buff_wolf(wolf, 1.05, 20.0)
"""


static func inject() -> String:
	var d = (Engine.get_main_loop() as SceneTree).root.get_node("/root/AiEnemyDirector")
	var target_wave := GameManager.current_wave + 1
	d._plans[target_wave] = {
		"reason": "测试注入：嗜血月环降临",
		"squad": {"spawns": [["boss", 6], ["tank", 10], ["scout", 30]], "interval_mult": 0.7},
		"tactics": {"groups": [
			{"pct": 50, "waypoints": [[640, 80], [1050, 200]]},
			{"pct": 30, "waypoints": [[640, 660], [1130, 700]]},
		]},
		"event": {
			"mode": "code",
			"name": "嗜血月环",
			"description": "狼群持续回血且愈发迅捷，羊圈上空雷光闪烁。",
			"code": CODE,
		},
	}
	d.last_reason = "测试注入：嗜血月环降临"
	GameManager.event_waves_left = 0
	return "injected at wave %d" % GameManager.current_wave
