extends RefCounted
class_name WaveEvents

enum Kind {
	NONE,
	RUSH,
	ALPHA,
	FOG,
	RELOCATE,
	PHASE,
	SHORT_RANGE,
	SIEGE,
	EVASION,
	WANDER,
	RELAY,
	PORTAL,
}

const EVENT_NAMES := {
	Kind.NONE: "平静",
	Kind.RUSH: "冲锋！出怪加快",
	Kind.ALPHA: "精英狼来袭！",
	Kind.FOG: "雾夜：射程缩短",
	Kind.RELOCATE: "阵地调整：可移动炮塔",
	Kind.PHASE: "虚影：狼可穿塔",
	Kind.SHORT_RANGE: "压制：射程大幅缩短",
	Kind.SIEGE: "攻城：狼攻击炮塔",
	Kind.EVASION: "灵巧：狼概率躲弹",
	Kind.WANDER: "游荡：不走最短路",
	Kind.RELAY: "接力：羊会传递",
	Kind.PORTAL: "传送门：择近跃迁",
}

const EVENT_DESCRIPTIONS := {
	Kind.NONE: "无特殊规则，正常防守。",
	Kind.RUSH: "出怪间隔大幅缩短，短时间内涌入更多狼。",
	Kind.ALPHA: "本波会混入精英/首领狼，血更厚、更危险。",
	Kind.FOG: "全场炮塔射程缩短约 15%。",
	Kind.RELOCATE: "可拖动已放置的炮塔重新摆位。",
	Kind.PHASE: "狼可穿过炮塔（围栏仍阻挡），墙体战术暂时失效。",
	Kind.SHORT_RANGE: "全场炮塔射程大幅缩短约 35%。",
	Kind.SIEGE: "狼会近战攻击炮塔；摧毁后需花钱永久重建。",
	Kind.EVASION: "狼有概率躲避子弹，伤害可能落空。",
	Kind.WANDER: "狼不走最短路线，会上下游荡绕路。",
	Kind.RELAY: "抱羊狼被击杀时，羊会传给附近另一只狼。",
	Kind.PORTAL: "地图出现多对传送门，狼会择近跃迁抄近路。",
}

const BG_PATHS := {
	Kind.NONE: "res://assets/sprites/grass_bg.png",
	Kind.RUSH: "res://assets/sprites/bg/bg_rush.png",
	Kind.ALPHA: "res://assets/sprites/bg/bg_alpha.png",
	Kind.FOG: "res://assets/sprites/bg/bg_fog.png",
	Kind.RELOCATE: "res://assets/sprites/bg/bg_relocate.png",
	Kind.PHASE: "res://assets/sprites/bg/bg_phase.png",
	Kind.SHORT_RANGE: "res://assets/sprites/bg/bg_short_range.png",
	Kind.SIEGE: "res://assets/sprites/bg/bg_siege.png",
	Kind.EVASION: "res://assets/sprites/bg/bg_evasion.png",
	Kind.WANDER: "res://assets/sprites/bg/bg_wander.png",
	Kind.RELAY: "res://assets/sprites/bg/bg_relay.png",
	Kind.PORTAL: "res://assets/sprites/bg/bg_portal.png",
}

const ENDLESS_POOL: Array[Kind] = [
	Kind.NONE,
	Kind.NONE,
	Kind.RUSH,
	Kind.ALPHA,
	Kind.FOG,
	Kind.RELOCATE,
	Kind.PHASE,
	Kind.SHORT_RANGE,
	Kind.SIEGE,
	Kind.EVASION,
	Kind.WANDER,
	Kind.RELAY,
	Kind.PORTAL,
]


static func default_effect() -> Dictionary:
	return {
		"kind": Kind.NONE,
		"label": EVENT_NAMES[Kind.NONE],
		"description": EVENT_DESCRIPTIONS[Kind.NONE],
		"range_mult": 1.0,
		"spawn_interval_mult": 1.0,
		"towers_movable": false,
		"wolves_phase_towers": false,
		"towers_attackable": false,
		"wolf_evasion_chance": 0.0,
		"wolf_wander": false,
		"sheep_relay": false,
		"spawn_portals": 0,
		"bg_path": BG_PATHS[Kind.NONE],
	}


static func pick_for_wave(_wave: int, _campaign: bool) -> Kind:
	## Always random — no fixed campaign order.
	return ENDLESS_POOL[randi() % ENDLESS_POOL.size()]


static func roll_duration() -> int:
	return randi_range(5, 10)


static func description_for(kind: Kind) -> String:
	return str(EVENT_DESCRIPTIONS.get(kind, ""))


static func apply(kind: Kind, _wave_data: Dictionary, spawner: Node) -> Dictionary:
	var result := default_effect()
	result["kind"] = kind
	result["label"] = EVENT_NAMES.get(kind, "")
	result["description"] = description_for(kind)
	result["bg_path"] = _resolve_bg(kind)
	match kind:
		Kind.RUSH:
			result["spawn_interval_mult"] = 0.5
			if spawner:
				spawner.spawn_interval = maxf(0.2, spawner.spawn_interval * 0.5)
		Kind.ALPHA:
			if spawner and spawner.wolf_types_for_wave.size() > 0:
				spawner.wolf_types_for_wave[0] = "boss"
		Kind.FOG:
			result["range_mult"] = 0.85
		Kind.RELOCATE:
			result["towers_movable"] = true
		Kind.PHASE:
			result["wolves_phase_towers"] = true
		Kind.SHORT_RANGE:
			result["range_mult"] = 0.65
		Kind.SIEGE:
			result["towers_attackable"] = true
		Kind.EVASION:
			result["wolf_evasion_chance"] = 0.25
		Kind.WANDER:
			result["wolf_wander"] = true
		Kind.RELAY:
			result["sheep_relay"] = true
		Kind.PORTAL:
			result["spawn_portals"] = 2 + (randi() % 2)
		_:
			pass
	return result


static func _resolve_bg(kind: Kind) -> String:
	var path: String = BG_PATHS.get(kind, BG_PATHS[Kind.NONE])
	if kind != Kind.NONE and not ResourceLoader.exists(path):
		return BG_PATHS[Kind.NONE]
	return path
