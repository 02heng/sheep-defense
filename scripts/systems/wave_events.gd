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
	# New events
	SCATTER,
	BLOOD_MOON,
	IRONHIDE,
	SWARM,
	GREED,
	FATIGUE,
	REGEN,
	HUNTER,
	ECLIPSE,
	FRENZY,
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
	Kind.SCATTER: "散落巢穴：随机刷新点",
	Kind.BLOOD_MOON: "血月狂暴：狼更厚更快",
	Kind.IRONHIDE: "铁甲狼群：受伤降低",
	Kind.SWARM: "兽潮：本波狼数暴增",
	Kind.GREED: "贪婪诅咒：击杀掉钱变少",
	Kind.FATIGUE: "炮塔疲乏：攻速下降",
	Kind.REGEN: "再生诅咒：狼持续回血",
	Kind.HUNTER: "猎杀本能：优先拆塔",
	Kind.ECLIPSE: "日食：视野/射程受压",
	Kind.FRENZY: "狂涌：出怪极快",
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
	Kind.SCATTER: "狼不再固定从洞穴刷出，改为地图边缘随机点刷出。",
	Kind.BLOOD_MOON: "全体狼血量提升约 40%，移速提升约 25%。",
	Kind.IRONHIDE: "全体狼受到的伤害降低约 30%。",
	Kind.SWARM: "本波刷怪数量提升约 50%（仍受单波上限约束）。",
	Kind.GREED: "击杀狼获得的金币减半。",
	Kind.FATIGUE: "全场炮塔攻击速度降低约 30%。",
	Kind.REGEN: "狼每秒回复少量生命，拖得越久越难打。",
	Kind.HUNTER: "狼会主动攻击炮塔，且对塔伤害更高。",
	Kind.ECLIPSE: "日食遮蔽视野，炮塔射程缩短约 25%。",
	Kind.FRENZY: "出怪间隔变得极短，几乎连绵涌入。",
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
	Kind.SCATTER: "res://assets/sprites/bg/bg_scatter.png",
	Kind.BLOOD_MOON: "res://assets/sprites/bg/bg_blood_moon.png",
	Kind.IRONHIDE: "res://assets/sprites/bg/bg_ironhide.png",
	Kind.SWARM: "res://assets/sprites/bg/bg_swarm.png",
	Kind.GREED: "res://assets/sprites/bg/bg_greed.png",
	Kind.FATIGUE: "res://assets/sprites/bg/bg_fatigue.png",
	Kind.REGEN: "res://assets/sprites/bg/bg_regen.png",
	Kind.HUNTER: "res://assets/sprites/bg/bg_hunter.png",
	Kind.ECLIPSE: "res://assets/sprites/bg/bg_eclipse.png",
	Kind.FRENZY: "res://assets/sprites/bg/bg_frenzy.png",
}

## Non-calm pool used for rolling stacks.
const ACTIVE_POOL: Array[Kind] = [
	Kind.RUSH, Kind.ALPHA, Kind.FOG, Kind.RELOCATE, Kind.PHASE, Kind.SHORT_RANGE,
	Kind.SIEGE, Kind.EVASION, Kind.WANDER, Kind.RELAY, Kind.PORTAL,
	Kind.SCATTER, Kind.BLOOD_MOON, Kind.IRONHIDE, Kind.SWARM, Kind.GREED,
	Kind.FATIGUE, Kind.REGEN, Kind.HUNTER, Kind.ECLIPSE, Kind.FRENZY,
]

const ENDLESS_POOL: Array[Kind] = [
	Kind.NONE, Kind.NONE,
	Kind.RUSH, Kind.ALPHA, Kind.FOG, Kind.RELOCATE, Kind.PHASE, Kind.SHORT_RANGE,
	Kind.SIEGE, Kind.EVASION, Kind.WANDER, Kind.RELAY, Kind.PORTAL,
	Kind.SCATTER, Kind.BLOOD_MOON, Kind.IRONHIDE, Kind.SWARM, Kind.GREED,
	Kind.FATIGUE, Kind.REGEN, Kind.HUNTER, Kind.ECLIPSE, Kind.FRENZY,
]


static func max_active_events(wave: int) -> int:
	if wave <= 10:
		return 0
	if wave <= 30:
		return 1
	if wave <= 100:
		return 3
	return 5


static func default_effect() -> Dictionary:
	return {
		"kind": Kind.NONE,
		"kinds": [] as Array,
		"label": EVENT_NAMES[Kind.NONE],
		"description": EVENT_DESCRIPTIONS[Kind.NONE],
		"range_mult": 1.0,
		"spawn_interval_mult": 1.0,
		"spawn_count_mult": 1.0,
		"towers_movable": false,
		"wolves_phase_towers": false,
		"towers_attackable": false,
		"wolf_evasion_chance": 0.0,
		"wolf_wander": false,
		"sheep_relay": false,
		"spawn_portals": 0,
		"scatter_spawn": false,
		"wolf_hp_mult": 1.0,
		"wolf_speed_mult": 1.0,
		"wolf_damage_taken_mult": 1.0,
		"gold_reward_mult": 1.0,
		"tower_aspd_mult": 1.0,
		"wolf_regen_per_sec": 0.0,
		"tower_damage_from_wolves_mult": 1.0,
		"force_alpha": false,
		"bg_path": BG_PATHS[Kind.NONE],
	}


static func pick_for_wave(wave: int, _campaign: bool) -> Kind:
	var kinds := pick_kinds_for_wave(wave)
	if kinds.is_empty():
		return Kind.NONE
	return kinds[0]


static func pick_kinds_for_wave(wave: int) -> Array[Kind]:
	var cap := max_active_events(wave)
	if cap <= 0:
		return [] as Array[Kind]
	var pool: Array[Kind] = ACTIVE_POOL.duplicate()
	pool.shuffle()
	var count := mini(cap, 1 + (randi() % cap))
	var picked: Array[Kind] = []
	for k in pool:
		if picked.size() >= count:
			break
		picked.append(k)
	return picked


static func roll_duration() -> int:
	return randi_range(5, 10)


static func description_for(kind: Kind) -> String:
	return str(EVENT_DESCRIPTIONS.get(kind, ""))


static func name_for(kind: Kind) -> String:
	return str(EVENT_NAMES.get(kind, "?"))


static func kind_key(kind: Kind) -> String:
	var key: Variant = Kind.find_key(kind)
	return str(key) if key != null else "?"


static func kind_from_name(name: String) -> Kind:
	var key := name.strip_edges().to_upper()
	if key.is_empty() or key == "NONE":
		return Kind.NONE
	for k in ACTIVE_POOL:
		if kind_key(k) == key:
			return k
	# Allow Chinese label match as last resort
	for k in ACTIVE_POOL:
		if str(EVENT_NAMES.get(k, "")) == name.strip_edges():
			return k
	return Kind.NONE


static func apply(kind: Kind, wave_data: Dictionary, spawner: Node) -> Dictionary:
	return apply_many([kind] if kind != Kind.NONE else [], wave_data, spawner)


static func apply_many(kinds: Array, wave_data: Dictionary, spawner: Node) -> Dictionary:
	var result := default_effect()
	var clean: Array[Kind] = []
	for k in kinds:
		var kind: Kind = k as Kind
		if kind == Kind.NONE:
			continue
		if kind in clean:
			continue
		clean.append(kind)
	result["kinds"] = clean
	if clean.is_empty():
		result["kind"] = Kind.NONE
		result["label"] = EVENT_NAMES[Kind.NONE]
		result["description"] = EVENT_DESCRIPTIONS[Kind.NONE]
		result["bg_path"] = _resolve_bg(Kind.NONE)
		return result

	result["kind"] = clean[0]
	var labels: PackedStringArray = []
	var descs: PackedStringArray = []
	for kind in clean:
		labels.append(name_for(kind))
		descs.append(description_for(kind))
		_fold_kind(result, kind, wave_data, spawner)
	result["label"] = " + ".join(labels)
	result["description"] = "\n".join(descs)
	result["bg_path"] = _resolve_bg(clean[0])
	# Soft clamp extremes when many events stack.
	result["range_mult"] = maxf(float(result["range_mult"]), 0.45)
	result["spawn_interval_mult"] = maxf(float(result["spawn_interval_mult"]), 0.25)
	result["wolf_hp_mult"] = minf(float(result["wolf_hp_mult"]), 2.5)
	result["wolf_speed_mult"] = minf(float(result["wolf_speed_mult"]), 2.0)
	result["wolf_damage_taken_mult"] = maxf(float(result["wolf_damage_taken_mult"]), 0.4)
	result["gold_reward_mult"] = maxf(float(result["gold_reward_mult"]), 0.25)
	result["tower_aspd_mult"] = maxf(float(result["tower_aspd_mult"]), 0.45)
	result["spawn_count_mult"] = minf(float(result["spawn_count_mult"]), 2.0)
	if spawner and float(result["spawn_interval_mult"]) != 1.0:
		spawner.spawn_interval = maxf(0.15, spawner.spawn_interval * float(result["spawn_interval_mult"]))
	return result


static func _fold_kind(result: Dictionary, kind: Kind, _wave_data: Dictionary, spawner: Node) -> void:
	match kind:
		Kind.RUSH:
			result["spawn_interval_mult"] = float(result["spawn_interval_mult"]) * 0.5
		Kind.ALPHA:
			result["force_alpha"] = true
			if spawner and spawner.wolf_types_for_wave.size() > 0:
				spawner.wolf_types_for_wave[0] = "boss"
		Kind.FOG:
			result["range_mult"] = float(result["range_mult"]) * 0.85
		Kind.RELOCATE:
			result["towers_movable"] = true
		Kind.PHASE:
			result["wolves_phase_towers"] = true
		Kind.SHORT_RANGE:
			result["range_mult"] = float(result["range_mult"]) * 0.65
		Kind.SIEGE:
			result["towers_attackable"] = true
		Kind.EVASION:
			result["wolf_evasion_chance"] = maxf(float(result["wolf_evasion_chance"]), 0.25)
		Kind.WANDER:
			result["wolf_wander"] = true
		Kind.RELAY:
			result["sheep_relay"] = true
		Kind.PORTAL:
			result["spawn_portals"] = maxi(int(result["spawn_portals"]), 2 + (randi() % 2))
		Kind.SCATTER:
			result["scatter_spawn"] = true
		Kind.BLOOD_MOON:
			result["wolf_hp_mult"] = float(result["wolf_hp_mult"]) * 1.4
			result["wolf_speed_mult"] = float(result["wolf_speed_mult"]) * 1.25
		Kind.IRONHIDE:
			result["wolf_damage_taken_mult"] = float(result["wolf_damage_taken_mult"]) * 0.7
		Kind.SWARM:
			result["spawn_count_mult"] = float(result["spawn_count_mult"]) * 1.5
		Kind.GREED:
			result["gold_reward_mult"] = float(result["gold_reward_mult"]) * 0.5
		Kind.FATIGUE:
			result["tower_aspd_mult"] = float(result["tower_aspd_mult"]) * 0.7
		Kind.REGEN:
			result["wolf_regen_per_sec"] = maxf(float(result["wolf_regen_per_sec"]), 2.5)
		Kind.HUNTER:
			result["towers_attackable"] = true
			result["tower_damage_from_wolves_mult"] = float(result["tower_damage_from_wolves_mult"]) * 1.75
			result["wolf_speed_mult"] = float(result["wolf_speed_mult"]) * 1.1
		Kind.ECLIPSE:
			result["range_mult"] = float(result["range_mult"]) * 0.75
		Kind.FRENZY:
			result["spawn_interval_mult"] = float(result["spawn_interval_mult"]) * 0.4
		_:
			pass


static func _resolve_bg(kind: Kind) -> String:
	var path: String = BG_PATHS.get(kind, BG_PATHS[Kind.NONE])
	if kind != Kind.NONE and not ResourceLoader.exists(path):
		return BG_PATHS[Kind.NONE]
	return path
