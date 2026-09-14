extends Node
# Central data store for all game config

const TOWERS := {
	"arrow": {
		"name": "Arrow Tower",
		"cost": 15,
		"stats": {
			"damage": 8.0,
			"attack_speed": 1.5,
			"attack_range": 220.0,
			"projectile_speed": 350.0,
		},
		"attribute_upgrades": {
			"damage":       [5.0, 8.0, 12.0],
			"attack_speed": [1.8, 2.2, 2.8],
			"attack_range": [250.0, 280.0, 320.0],
		},
		"element_upgrades": {
			"fire": {
				"name": "Fire Arrows",
				"cost": 40,
				"description": "Arrows ignite wolves for 3s DoT",
				"dot_damage": 4.0,
				"dot_duration": 3.0,
				"levels": [1.0, 1.5, 2.0],
			},
			"ice": {
				"name": "Ice Arrows",
				"cost": 40,
				"description": "Usually slows; low chance to freeze solid",
				"slow_amount": 0.4,
				"slow_duration": 2.0,
				"freeze_chance": 0.12,
				"freeze_duration": 1.0,
				"levels": [1.0, 1.5, 2.0],
			},
			"lightning": {
				"name": "Lightning Arrows",
				"cost": 50,
				"description": "Arrows chain to 2 nearby wolves",
				"chain_count": 2,
				"chain_range": 120.0,
				"levels": [1.0, 1.5, 2.0],
			},
		},
		"scene": "res://scenes/towers/arrow_tower.tscn",
		"color": Color(0.6, 0.4, 0.2),
	},
	"cannon": {
		"name": "Cannon Tower",
		"cost": 30,
		"stats": {
			"damage": 25.0,
			"attack_speed": 0.5,
			"attack_range": 180.0,
			"projectile_speed": 250.0,
			"splash_radius": 60.0,
		},
		"attribute_upgrades": {
			"damage":        [12.0, 18.0, 25.0],
			"attack_speed":  [0.6, 0.75, 0.9],
			"splash_radius": [75.0, 90.0, 110.0],
		},
		"element_upgrades": {
			"explosive": {
				"name": "Explosive Shells",
				"cost": 50,
				"description": "Bigger splash area",
				"splash_bonus": 1.5,
				"levels": [1.0, 1.5, 2.0],
			},
			"poison": {
				"name": "Poison Cloud",
				"cost": 50,
				"description": "Leaves a poison cloud that damages wolves",
				"cloud_damage": 6.0,
				"cloud_duration": 4.0,
				"cloud_radius": 80.0,
				"levels": [1.0, 1.5, 2.0],
			},
			"shock": {
				"name": "Shock Shells",
				"cost": 55,
				"description": "Electric hits stack; stun at 15 stacks",
				"stun_chance": 0.0,
				"stun_duration": 0.45,
				"levels": [1.0, 1.5, 2.0],
			},
		},
		"scene": "res://scenes/towers/cannon_tower.tscn",
		"color": Color(0.2, 0.2, 0.2),
	},
	"shock": {
		"name": "Shock Tower",
		"cost": 25,
		"stats": {
			"damage": 10.0,
			"attack_speed": 0.8,
			"attack_range": 120.0,
		},
		"attribute_upgrades": {
			"damage":       [6.0, 10.0, 14.0],
			"attack_speed": [1.0, 1.2, 1.5],
			"attack_range": [140.0, 160.0, 180.0],
		},
		"element_upgrades": {
			"stun": {
				"name": "Paralysis Pulse",
				"cost": 45,
				"description": "Electric hits stack; stun at 15 stacks",
				"stun_chance": 0.0,
				"stun_duration": 0.45,
				"levels": [1.0, 1.5, 2.0],
			},
			"slow": {
				"name": "Frost Pulse",
				"cost": 40,
				"description": "Shockwave slows wolves in range",
				"slow_amount": 0.35,
				"slow_duration": 2.0,
				"levels": [1.0, 1.5, 2.0],
			},
			"burn": {
				"name": "Plasma Pulse",
				"cost": 45,
				"description": "Shockwave ignites wolves for DoT",
				"dot_damage": 3.0,
				"dot_duration": 3.0,
				"levels": [1.0, 1.5, 2.0],
			},
		},
		"scene": "res://scenes/towers/shock_tower.tscn",
		"color": Color(0.2, 0.5, 0.9),
	},
}

const WOLVES := {
	"scout": {
		"name": "Scout Wolf",
		"stats": {
			"hp": 20.0,
			"speed": 120.0,
			"damage": 0.0,
			"gold_yield": 3,
		},
		"visual_scale": 0.50,
		"color": Color(0.5, 0.5, 0.5),
	},
	"warrior": {
		"name": "Warrior Wolf",
		"stats": {
			"hp": 50.0,
			"speed": 90.0,
			"damage": 0.0,
			"gold_yield": 6,
		},
		"visual_scale": 0.54,
		"color": Color(0.6, 0.3, 0.1),
	},
	"tank": {
		"name": "Tank Wolf",
		"stats": {
			"hp": 120.0,
			"speed": 60.0,
			"damage": 0.0,
			"gold_yield": 10,
		},
		"visual_scale": 0.58,
		"color": Color(0.3, 0.2, 0.2),
	},
	"boss": {
		"name": "Alpha Wolf",
		"stats": {
			"hp": 300.0,
			"speed": 75.0,
			"damage": 0.0,
			"gold_yield": 28,
		},
		"visual_scale": 0.62,
		"color": Color(0.8, 0.1, 0.1),
	},
}

const MAX_WOLVES_PER_WAVE := 100
const TOWER_REBUILD_COST_RATE := 0.8
const TOWER_BASE_HP := {
	"arrow": 80.0,
	"cannon": 120.0,
	"shock": 90.0,
}

const WAVES := [
	{"spawns": [["scout", 6]], "prep_time": 15.0},
	{"spawns": [["scout", 8]], "prep_time": 15.0},
	{"spawns": [["scout", 6], ["warrior", 3]], "prep_time": 20.0},
	{"spawns": [["scout", 6], ["warrior", 4]], "prep_time": 20.0},
	{"spawns": [["scout", 5], ["warrior", 4], ["tank", 1]], "prep_time": 25.0},
	{"spawns": [["warrior", 6], ["tank", 2]], "prep_time": 25.0},
	{"spawns": [["scout", 8], ["warrior", 5], ["tank", 2]], "prep_time": 30.0},
	{"spawns": [["warrior", 7], ["tank", 3]], "prep_time": 30.0},
	{"spawns": [["scout", 10], ["warrior", 6], ["tank", 3]], "prep_time": 35.0},
	{"spawns": [["warrior", 8], ["tank", 4]], "prep_time": 35.0},
	{"spawns": [["scout", 12], ["warrior", 7], ["tank", 4]], "prep_time": 40.0},
	{"spawns": [["warrior", 10], ["tank", 5]], "prep_time": 40.0},
	{"spawns": [["scout", 12], ["warrior", 8], ["tank", 5]], "prep_time": 40.0},
	{"spawns": [["warrior", 10], ["tank", 6], ["boss", 1]], "prep_time": 45.0},
	{"spawns": [["scout", 14], ["warrior", 10], ["tank", 6], ["boss", 1]], "prep_time": 45.0},
]


func get_wave_config(wave: int) -> Dictionary:
	var idx := (wave - 1) % WAVES.size()
	var config: Dictionary = WAVES[idx].duplicate(true)
	var cycle: int = int(floor(float(wave - 1) / float(WAVES.size())))
	if cycle > 0:
		var scaled: Array = []
		for spawn in config["spawns"]:
			var count := int(round(float(spawn[1]) * (1.0 + float(cycle) * 0.15)))
			scaled.append([spawn[0], maxi(count, 1)])
		config["spawns"] = scaled
	_clamp_wave_spawns(config)
	return config


func _clamp_wave_spawns(config: Dictionary) -> void:
	var total := 0
	for spawn in config["spawns"]:
		total += int(spawn[1])
	if total <= MAX_WOLVES_PER_WAVE:
		return
	var scaled: Array = []
	var remaining := MAX_WOLVES_PER_WAVE
	for spawn in config["spawns"]:
		if remaining <= 0:
			break
		var want := int(spawn[1])
		var take := mini(want, remaining)
		if take > 0:
			scaled.append([spawn[0], take])
			remaining -= take
	config["spawns"] = scaled


func get_tower_max_hp(tower: Node) -> float:
	var line := "arrow"
	if tower and "base_line" in tower and str(tower.base_line) != "":
		line = str(tower.base_line)
	elif tower and "tower_type" in tower:
		line = str(tower.tower_type)
	var base := float(TOWER_BASE_HP.get(line, 80.0))
	var tier := 0
	if tower and "tier" in tower:
		tier = int(tower.tier)
	return base * (1.0 + 0.25 * float(tier))


const STARTING_GOLD := 200
const ATTRIBUTE_UPGRADE_COST := 100
const TIER1_UPGRADE_COST := 200
const TIER2_UPGRADE_COST := 320
const TIER3_UPGRADE_COST := 480
const WOLF_HP_EXP_BASE := 1.18
const WOLF_GOLD_EXP_BASE := 1.06

## Spec path (panel-only specialization after T1)
const SPEC_MAX_LEVEL := 5
const SPEC_DAMAGE_MULT := 1.18
const SPEC_ASPD_MULT := 1.12
const SPEC_UPGRADE_COSTS := [320, 440, 560, 700, 860]
const SPEC_ROMAN := ["I", "II", "III", "IV", "V"]

## Combat status / damage panel (2026-07-24 overhaul)
const POISON_CURRENT_HP_PCT := 0.10
const BURN_EXECUTE_MISSING_PCT := 0.15
const BURN_DOT_DPS := 4.0
const BURN_DOT_DURATION_BASE := 3.0
const BURN_DOT_DURATION_PER_TIER := 1.5
const LIGHTNING_STACKS_TO_STUN := 15
const LIGHTNING_STUN_DURATION := 0.45
const DAMAGE_UPLIFT_CC := 1.20
const DAMAGE_UPLIFT_NON_CC := 1.45

const CC_ELEMENTS := {
	"ice": true,
	"stun": true,
	"shock": true,
	"slow": true,
}


static func is_cc_element(element_key: String) -> bool:
	return CC_ELEMENTS.has(element_key)


func damage_uplift_for_element(element_key: String) -> float:
	if element_key.is_empty():
		return DAMAGE_UPLIFT_NON_CC
	if is_cc_element(element_key):
		return DAMAGE_UPLIFT_CC
	return DAMAGE_UPLIFT_NON_CC


func burn_dot_duration_for_tier(tier: int) -> float:
	return BURN_DOT_DURATION_BASE + BURN_DOT_DURATION_PER_TIER * float(maxi(tier, 0))


func wave_spawn_interval(wave: int) -> float:
	## Seconds until the next auto wave after `wave` has started.
	return maxf(3.0, 10.0 - float(maxi(wave - 1, 0)) * 0.35)


func wave_clear_stipend(wave: int) -> int:
	## Lean clear reward; grows slowly so endless doesn't flood gold.
	return 20 + maxi(wave, 0)

## Arrow-line evolution defs (tower_type -> display / combat profile).
const TOWER_DEFS := {
	"arrow": {
		"name": "木箭塔",
		"sprite": "res://assets/sprites/tower_arrow.png",
		"attack_mode": "arrow",
		"projectile": "res://assets/sprites/arrow.png",
		"trail_vfx": "arrow_trail",
		"hit_vfx": "arrow_trail",
	},
	"arrow_speed": {
		"name": "速射塔",
		"sprite": "res://assets/sprites/tower_arrow_speed.png",
		"attack_mode": "arrow",
		"projectile": "res://assets/sprites/arrow_fast.png",
		"trail_vfx": "arrow_trail_fast",
		"hit_vfx": "arrow_trail_fast",
		"stat_mods": {"attack_speed": 1.1, "damage": -1.5},
	},
	"arrow_range": {
		"name": "长弓塔",
		"sprite": "res://assets/sprites/tower_arrow_range.png",
		"attack_mode": "arrow",
		"projectile": "res://assets/sprites/arrow.png",
		"trail_vfx": "arrow_trail",
		"hit_vfx": "arrow_trail",
		"stat_mods": {"attack_range": 80.0},
	},
	"arrow_power": {
		"name": "重箭塔",
		"sprite": "res://assets/sprites/tower_arrow_power.png",
		"attack_mode": "arrow",
		"projectile": "res://assets/sprites/arrow_heavy.png",
		"trail_vfx": "arrow_trail",
		"hit_vfx": "arrow_impact_heavy",
		"stat_mods": {"damage": 10.0, "attack_speed": -0.35},
	},
	"thorn": {
		"name": "荆棘塔",
		"sprite": "res://assets/sprites/tower_thorn.png",
		"attack_mode": "thorn",
		"projectile": "res://assets/sprites/thorn_spike.png",
		"hit_vfx": "thorn_burst",
		"stat_mods": {"attack_range": -40.0, "attack_speed": 0.2, "damage": -2.0},
		"slow_amount": 0.35,
		"slow_duration": 1.2,
	},
	"catapult": {
		"name": "投石塔",
		"sprite": "res://assets/sprites/tower_catapult.png",
		"attack_mode": "catapult",
		"projectile": "res://assets/sprites/catapult_rock.png",
		"hit_vfx": "catapult_dust",
		"stat_mods": {"attack_speed": -0.4, "damage": 8.0, "attack_range": 20.0},
		"splash_radius": 55.0,
	},
	"cannon": {
		"name": "石炮塔",
		"sprite": "res://assets/sprites/tower_cannon.png",
		"attack_mode": "cannon",
		"projectile": "res://assets/sprites/cannonball.png",
		"hit_vfx": "explosion",
	},
	"cannon_speed": {
		"name": "连发炮",
		"sprite": "res://assets/sprites/tower_cannon_speed.png",
		"attack_mode": "cannon",
		"projectile": "res://assets/sprites/cannonball_fast.png",
		"hit_vfx": "shock",
		"stat_mods": {"attack_speed": 0.35, "damage": -4.0},
	},
	"cannon_range": {
		"name": "远程炮",
		"sprite": "res://assets/sprites/tower_cannon_range.png",
		"attack_mode": "cannon",
		"projectile": "res://assets/sprites/cannonball_range.png",
		"hit_vfx": "explosion",
		"stat_mods": {"attack_range": 70.0},
	},
	"cannon_power": {
		"name": "重炮塔",
		"sprite": "res://assets/sprites/tower_cannon_power.png",
		"attack_mode": "cannon",
		"projectile": "res://assets/sprites/cannonball_heavy.png",
		"hit_vfx": "explosion",
		"stat_mods": {"damage": 18.0, "attack_speed": -0.12},
	},
	"grenade": {
		"name": "榴弹塔",
		"sprite": "res://assets/sprites/tower_grenade.png",
		"attack_mode": "grenade",
		"projectile": "res://assets/sprites/grenade_bomb.png",
		"hit_vfx": "explosion",
		"stat_mods": {"damage": 6.0, "attack_speed": -0.1},
		"splash_radius": 95.0,
	},
	"gas_cannon": {
		"name": "毒气炮",
		"sprite": "res://assets/sprites/tower_gas_cannon.png",
		"attack_mode": "gas",
		"projectile": "res://assets/sprites/gas_orb.png",
		"hit_vfx": "poison_cloud",
		"stat_mods": {"damage": -5.0},
		"splash_radius": 70.0,
	},
	"shock": {
		"name": "脉冲塔",
		"sprite": "res://assets/sprites/tower_shock.png",
		"attack_mode": "pulse",
		"hit_vfx": "shock_wave",
	},
	"shock_speed": {
		"name": "快脉冲塔",
		"sprite": "res://assets/sprites/tower_shock_speed.png",
		"attack_mode": "pulse",
		"hit_vfx": "shock_wave",
		"stat_mods": {"attack_speed": 0.45, "damage": -2.0},
	},
	"shock_range": {
		"name": "广域塔",
		"sprite": "res://assets/sprites/tower_shock_range.png",
		"attack_mode": "pulse",
		"hit_vfx": "shock_wave",
		"stat_mods": {"attack_range": 50.0},
	},
	"shock_power": {
		"name": "强脉冲塔",
		"sprite": "res://assets/sprites/tower_shock_power.png",
		"attack_mode": "pulse",
		"hit_vfx": "shock_wave",
		"stat_mods": {"damage": 10.0, "attack_speed": -0.15},
	},
	"chain_shock": {
		"name": "链电塔",
		"sprite": "res://assets/sprites/tower_chain_shock.png",
		"attack_mode": "chain",
		"projectile": "res://assets/sprites/chain_bolt.png",
		"hit_vfx": "lightning",
		"stat_mods": {"damage": 2.0},
		"chain_count": 3,
		"chain_range": 140.0,
	},
	"stasis": {
		"name": "静滞塔",
		"sprite": "res://assets/sprites/tower_stasis.png",
		"attack_mode": "stasis",
		"projectile": "res://assets/sprites/stasis_shard.png",
		"hit_vfx": "ice_hit",
		"stat_mods": {"damage": -3.0, "attack_range": 20.0},
		"slow_amount": 0.55,
		"slow_duration": 1.6,
	},
}


func get_wolf_hp_multiplier(wave: int) -> float:
	return pow(WOLF_HP_EXP_BASE, maxi(wave - 1, 0))


func get_wolf_gold_multiplier(wave: int) -> float:
	return pow(WOLF_GOLD_EXP_BASE, maxi(wave - 1, 0))


func uses_evolution_tree(base_line: String) -> bool:
	return base_line in ["arrow", "cannon", "shock"]


func get_stat_file_key(stat_path: String) -> String:
	if stat_path == "damage":
		return "power"
	return stat_path


func get_morph_file_key(attack_mode: String) -> String:
	match attack_mode:
		"thorn":
			return "thorn"
		"catapult":
			return "catapult"
		"grenade":
			return "grenade"
		"gas":
			return "gas_cannon"
		"chain":
			return "chain_shock"
		"stasis":
			return "stasis"
		_:
			return ""


func get_tower_texture_path_for_tower(tower: Node) -> String:
	## Resolve tower body art: morph×elem → stat×elem → legacy element → morph/stat/base.
	if tower == null:
		return "res://assets/sprites/tower_arrow.png"
	var base_line: String = str(tower.get("base_line"))
	var attack_mode: String = str(tower.get("attack_mode"))
	var element_key: String = str(tower.get("element_key"))
	var stat_key := get_stat_file_key(str(tower.get("stat_path")))
	var morph_key := get_morph_file_key(attack_mode)
	var spec_level: int = int(tower.get("spec_level")) if "spec_level" in tower else 0
	var candidates: Array[String] = []
	if spec_level > 0 and base_line != "":
		candidates.append("res://assets/sprites/tower_%s_spec_%d.png" % [base_line, spec_level])
	if morph_key != "" and element_key != "":
		candidates.append("res://assets/sprites/tower_%s_%s.png" % [morph_key, element_key])
	if morph_key != "":
		candidates.append("res://assets/sprites/tower_%s.png" % morph_key)
	if stat_key != "" and element_key != "":
		candidates.append("res://assets/sprites/tower_%s_%s_%s.png" % [base_line, stat_key, element_key])
	if element_key != "" and base_line != "":
		candidates.append("res://assets/sprites/tower_%s_upgrade_%s.png" % [base_line, element_key])
	if stat_key != "":
		candidates.append("res://assets/sprites/tower_%s_%s.png" % [base_line, stat_key])
	candidates.append("res://assets/sprites/tower_%s.png" % base_line)
	for path in candidates:
		if ResourceLoader.exists(path):
			return path
	return get_tower_sprite_path(get_visual_type_for_tower(tower))


func get_projectile_path_for_tower(tower: Node) -> String:
	## Resolve ammo art with the same combo priority as tower body art.
	if tower == null:
		return ""
	var base_line: String = str(tower.get("base_line"))
	var attack_mode: String = str(tower.get("attack_mode"))
	var element_key: String = str(tower.get("element_key"))
	var stat_key := get_stat_file_key(str(tower.get("stat_path")))
	var morph_key := get_morph_file_key(attack_mode)
	var candidates: Array[String] = []
	if morph_key != "" and element_key != "":
		candidates.append("res://assets/sprites/%s_%s.png" % [morph_key, element_key])
	match morph_key:
		"thorn":
			candidates.append("res://assets/sprites/thorn_spike.png")
		"catapult":
			candidates.append("res://assets/sprites/catapult_rock.png")
		"grenade":
			candidates.append("res://assets/sprites/grenade_bomb.png")
		"gas_cannon":
			candidates.append("res://assets/sprites/gas_orb.png")
		"chain_shock":
			candidates.append("res://assets/sprites/chain_bolt.png")
		"stasis":
			candidates.append("res://assets/sprites/stasis_shard.png")
	if attack_mode in ["arrow", "cannon", "pulse", ""] or morph_key == "":
		if base_line == "arrow" and stat_key != "" and element_key != "":
			candidates.append("res://assets/sprites/arrow_%s_%s.png" % [stat_key, element_key])
		if base_line == "arrow" and element_key != "":
			candidates.append("res://assets/sprites/arrow_%s.png" % element_key)
		if base_line == "arrow" and stat_key != "":
			match stat_key:
				"speed":
					candidates.append("res://assets/sprites/arrow_fast.png")
				"power":
					candidates.append("res://assets/sprites/arrow_heavy.png")
				_:
					candidates.append("res://assets/sprites/arrow.png")
		if base_line == "cannon" and stat_key != "" and element_key != "":
			candidates.append("res://assets/sprites/cannonball_%s_%s.png" % [stat_key, element_key])
		if base_line == "cannon" and element_key != "":
			candidates.append("res://assets/sprites/cannonball_%s.png" % element_key)
		if base_line == "cannon" and stat_key != "":
			match stat_key:
				"speed":
					candidates.append("res://assets/sprites/cannonball_fast.png")
				"power":
					candidates.append("res://assets/sprites/cannonball_heavy.png")
				"range":
					candidates.append("res://assets/sprites/cannonball_range.png")
				_:
					candidates.append("res://assets/sprites/cannonball.png")
		if base_line == "shock" and stat_key != "" and element_key != "":
			candidates.append("res://assets/sprites/shock_%s_%s.png" % [stat_key, element_key])
		if base_line == "shock" and element_key != "":
			candidates.append("res://assets/sprites/shock_%s.png" % element_key)
	# Always allow generic fallbacks at end.
	candidates.append("res://assets/sprites/cannonball.png")
	candidates.append("res://assets/sprites/arrow.png")
	for path in candidates:
		if path != "" and ResourceLoader.exists(path):
			return path
	return "res://assets/sprites/arrow.png"


func get_hit_vfx_for_tower(tower: Node) -> String:
	if tower == null:
		return "arrow_trail"
	var element_key: String = str(tower.get("element_key"))
	var attack_mode: String = str(tower.get("attack_mode"))
	var stat_key := get_stat_file_key(str(tower.get("stat_path")))
	match attack_mode:
		"thorn":
			return "thorn_burst"
		"catapult":
			return "catapult_dust"
		"grenade":
			return "explosion"
		"gas":
			return "poison_cloud"
		"chain":
			return "lightning"
		"stasis":
			return "ice_hit"
		"pulse":
			return "shock_wave"
	match element_key:
		"fire", "burn":
			return "fire_hit"
		"ice", "slow":
			return "ice_hit"
		"lightning", "stun":
			return "lightning"
		"explosive":
			return "explosion"
		"poison":
			return "poison_cloud"
		"shock":
			return "shock"
	if stat_key == "power":
		return "arrow_impact_heavy"
	if stat_key == "speed":
		return "arrow_trail_fast"
	return "arrow_trail"


func get_tower_def(type_id: String) -> Dictionary:
	if TOWER_DEFS.has(type_id):
		return TOWER_DEFS[type_id]
	# Synthesize specialization tower defs: arrow_spec_3, cannon_spec_1, ...
	if "_spec_" in type_id:
		var parts := type_id.split("_spec_")
		if parts.size() == 2 and parts[0] in ["arrow", "cannon", "shock"]:
			var level := int(parts[1])
			if level >= 1 and level <= SPEC_MAX_LEVEL:
				var mode_map := {"arrow": "arrow", "cannon": "cannon", "shock": "pulse"}
				var roman: String = SPEC_ROMAN[level - 1]
				return {
					"name": "%s专精·%s" % [_spec_line_name(parts[0]), roman],
					"sprite": "res://assets/sprites/tower_%s_spec_%d.png" % [parts[0], level],
					"attack_mode": mode_map[parts[0]],
					"stat_mods": {},
				}
	return {}


func _spec_line_name(base_line: String) -> String:
	match base_line:
		"arrow":
			return "箭塔"
		"cannon":
			return "炮塔"
		"shock":
			return "波动塔"
		_:
			return base_line


func get_spec_upgrade_cost(level: int) -> int:
	if level < 1 or level > SPEC_UPGRADE_COSTS.size():
		return TIER2_UPGRADE_COST
	return int(SPEC_UPGRADE_COSTS[level - 1])


func get_spec_roman(level: int) -> String:
	if level < 1 or level > SPEC_ROMAN.size():
		return str(level)
	return str(SPEC_ROMAN[level - 1])


func get_tower_sprite_path(type_id: String) -> String:
	var def := get_tower_def(type_id)
	if def.has("sprite") and ResourceLoader.exists(def["sprite"]):
		return def["sprite"]
	# Prefer longest known type key contained in type_id (e.g. arrow_speed before arrow).
	var best_key := ""
	for key in TOWER_DEFS.keys():
		if type_id == key or type_id.begins_with(key + "_") or type_id.ends_with("_" + key):
			if key.length() > best_key.length():
				best_key = key
	if best_key != "":
		var best_def: Dictionary = TOWER_DEFS[best_key]
		if best_def.has("sprite") and ResourceLoader.exists(best_def["sprite"]):
			return best_def["sprite"]
		var best_path := "res://assets/sprites/tower_%s.png" % best_key
		if ResourceLoader.exists(best_path):
			return best_path
	var fallback := "res://assets/sprites/tower_%s.png" % type_id
	if ResourceLoader.exists(fallback):
		return fallback
	if type_id.begins_with("cannon") or type_id.contains("grenade") or type_id.contains("gas"):
		return "res://assets/sprites/tower_cannon.png"
	if type_id.begins_with("shock") or type_id.contains("chain") or type_id.contains("stasis"):
		return "res://assets/sprites/tower_shock.png"
	return "res://assets/sprites/tower_arrow.png"


func get_visual_type_for_tower(tower: Node) -> String:
	## Pick the sprite identity for the current evolution state.
	var attack_mode: String = str(tower.get("attack_mode"))
	var base_line: String = str(tower.get("base_line"))
	var stat_path: String = str(tower.get("stat_path"))
	var spec_level: int = int(tower.get("spec_level")) if "spec_level" in tower else 0
	if spec_level > 0:
		return "%s_spec_%d" % [base_line, spec_level]
	match attack_mode:
		"thorn":
			return "thorn"
		"catapult":
			return "catapult"
		"grenade":
			return "grenade"
		"gas":
			return "gas_cannon"
		"chain":
			return "chain_shock"
		"stasis":
			return "stasis"
	if stat_path != "":
		var stat_key := "%s_%s" % [base_line, "power" if stat_path == "damage" else stat_path]
		if TOWER_DEFS.has(stat_key):
			return stat_key
	return base_line


func get_display_name(type_id: String) -> String:
	var def := get_tower_def(type_id)
	if def.has("name"):
		return def["name"]
	if TOWERS.has(type_id):
		return TOWERS[type_id]["name"]
	return type_id


func get_evolution_options(tower: Node) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	if tower == null:
		return options
	var base_line: String = str(tower.get("base_line"))
	if not uses_evolution_tree(base_line):
		return options
	var tier: int = int(tower.get("tier"))
	var element_key: String = str(tower.get("element_key"))
	var attack_mode: String = str(tower.get("attack_mode"))
	var tower_type: String = str(tower.get("tower_type"))
	var spec_level: int = int(tower.get("spec_level")) if "spec_level" in tower else 0

	# Locked onto specialization: only next panel level (no element / morph).
	if spec_level > 0:
		if spec_level < SPEC_MAX_LEVEL:
			var nxt := spec_level + 1
			var preview := "%s_spec_%d" % [base_line, nxt]
			options.append(_evo_opt(
				base_line,
				"spec:%d" % nxt,
				"专精·%s" % get_spec_roman(nxt),
				get_spec_upgrade_cost(nxt),
				preview,
				"攻速与攻击提升，无法附魔"
			))
		return options

	match base_line:
		"arrow":
			if tier == 0:
				options.append(_evo_opt(base_line, "stat:speed", "速射塔", TIER1_UPGRADE_COST, "arrow_speed", "攻速大幅提升"))
				options.append(_evo_opt(base_line, "stat:range", "长弓塔", TIER1_UPGRADE_COST, "arrow_range", "射程大幅提升"))
				options.append(_evo_opt(base_line, "stat:damage", "重箭塔", TIER1_UPGRADE_COST, "arrow_power", "攻击力大幅提升"))
			elif tier == 1:
				options.append(_evo_opt(base_line, "morph:thorn", "荆棘塔", TIER2_UPGRADE_COST, "thorn", "近距多刺减速"))
				options.append(_evo_opt(base_line, "morph:catapult", "投石塔", TIER2_UPGRADE_COST, "catapult", "砸地范围伤害"))
				options.append(_evo_opt(base_line, "element:fire", "火箭", TIER2_UPGRADE_COST, "arrow", "点燃 DoT", "fire"))
				options.append(_evo_opt(base_line, "element:ice", "冰箭", TIER2_UPGRADE_COST, "arrow", "减速，概率冰冻", "ice"))
				options.append(_evo_opt(base_line, "element:lightning", "雷箭", TIER2_UPGRADE_COST, "arrow", "连锁", "lightning"))
				options.append(_evo_opt(base_line, "spec:1", "专精强化", get_spec_upgrade_cost(1), "arrow_spec_1", "只加攻速与攻击，锁死无法附魔"))
			elif tier == 2:
				_append_tier3_options(options, base_line, tower_type, element_key, attack_mode, ["thorn", "catapult"], ["fire", "ice", "lightning"])
		"cannon":
			if tier == 0:
				options.append(_evo_opt(base_line, "stat:speed", "连发炮", TIER1_UPGRADE_COST, "cannon_speed", "射速提升"))
				options.append(_evo_opt(base_line, "stat:range", "远程炮", TIER1_UPGRADE_COST, "cannon_range", "射程提升"))
				options.append(_evo_opt(base_line, "stat:damage", "重炮塔", TIER1_UPGRADE_COST, "cannon_power", "单发伤害提升"))
			elif tier == 1:
				options.append(_evo_opt(base_line, "morph:grenade", "榴弹塔", TIER2_UPGRADE_COST, "grenade", "更大爆炸"))
				options.append(_evo_opt(base_line, "morph:gas", "毒气炮", TIER2_UPGRADE_COST, "gas_cannon", "毒云残留"))
				options.append(_evo_opt(base_line, "element:explosive", "爆破弹", TIER2_UPGRADE_COST, "cannon", "爆炸增强", "explosive"))
				options.append(_evo_opt(base_line, "element:poison", "毒弹", TIER2_UPGRADE_COST, "cannon", "毒云", "poison"))
				options.append(_evo_opt(base_line, "element:shock", "震弹", TIER2_UPGRADE_COST, "cannon", "雷击叠层麻痹", "shock"))
				options.append(_evo_opt(base_line, "spec:1", "专精强化", get_spec_upgrade_cost(1), "cannon_spec_1", "只加攻速与攻击，锁死无法附魔"))
			elif tier == 2:
				_append_tier3_options(options, base_line, tower_type, element_key, attack_mode, ["grenade", "gas"], ["explosive", "poison", "shock"])
		"shock":
			if tier == 0:
				options.append(_evo_opt(base_line, "stat:speed", "快脉冲塔", TIER1_UPGRADE_COST, "shock_speed", "脉冲更快"))
				options.append(_evo_opt(base_line, "stat:range", "广域塔", TIER1_UPGRADE_COST, "shock_range", "范围更大"))
				options.append(_evo_opt(base_line, "stat:damage", "强脉冲塔", TIER1_UPGRADE_COST, "shock_power", "单波更痛"))
			elif tier == 1:
				options.append(_evo_opt(base_line, "morph:chain", "链电塔", TIER2_UPGRADE_COST, "chain_shock", "弹跳连锁"))
				options.append(_evo_opt(base_line, "morph:stasis", "静滞塔", TIER2_UPGRADE_COST, "stasis", "强减速圈"))
				options.append(_evo_opt(base_line, "element:stun", "麻痹脉冲", TIER2_UPGRADE_COST, "shock", "雷击叠层麻痹", "stun"))
				options.append(_evo_opt(base_line, "element:slow", "霜冻脉冲", TIER2_UPGRADE_COST, "shock", "减速", "slow"))
				options.append(_evo_opt(base_line, "element:burn", "等离子脉冲", TIER2_UPGRADE_COST, "shock", "灼烧", "burn"))
				options.append(_evo_opt(base_line, "spec:1", "专精强化", get_spec_upgrade_cost(1), "shock_spec_1", "只加攻速与攻击，锁死无法附魔"))
			elif tier == 2:
				_append_tier3_options(options, base_line, tower_type, element_key, attack_mode, ["chain", "stasis"], ["stun", "slow", "burn"])
	return options


func _append_tier3_options(options: Array[Dictionary], base_line: String, tower_type: String, element_key: String, attack_mode: String, morph_modes: Array, elements: Array) -> void:
	var has_element: bool = element_key != ""
	var is_morph: bool = attack_mode in morph_modes
	if has_element or not is_morph:
		options.append(_evo_opt(base_line, "apex", "顶级强化", TIER3_UPGRADE_COST, tower_type, "华丽弹药·高伤害"))
	elif is_morph:
		for ek in elements:
			options.append(_evo_opt(base_line, "element:%s" % ek, "附魔·%s" % ek, TIER3_UPGRADE_COST, tower_type, "变形塔附魔", ek))


func _evo_opt(base_line: String, id: String, label: String, cost: int, preview_type: String, desc: String, element: String = "") -> Dictionary:
	var sprite_path := get_tower_sprite_path(preview_type)
	if element != "":
		sprite_path = get_upgrade_sprite_path(base_line, element)
	# Spec preview sprites: tower_arrow_spec_1.png etc.
	if preview_type.contains("_spec_"):
		var spec_path := "res://assets/sprites/tower_%s.png" % preview_type
		if ResourceLoader.exists(spec_path):
			sprite_path = spec_path
		else:
			sprite_path = "res://assets/sprites/tower_%s.png" % base_line
	return {
		"id": id,
		"label": label,
		"cost": cost,
		"desc": desc,
		"element": element,
		"sprite_path": sprite_path,
	}


func resolve_evolution(tower: Node, option_id: String) -> Dictionary:
	var result := {"ok": false}
	if tower == null or not uses_evolution_tree(tower.base_line):
		return result
	var base_line: String = tower.base_line
	var cost := 0
	var new_type: String = tower.tower_type
	var new_tier: int = tower.tier
	var stat_path: String = tower.stat_path
	var attack_mode: String = tower.attack_mode
	var element_key: String = tower.element_key
	var apex: bool = bool(tower.is_apex)
	var label := ""
	var mode_map := {"arrow": "arrow", "cannon": "cannon", "shock": "pulse"}
	var default_mode: String = mode_map[base_line]

	if option_id.begins_with("stat:"):
		if tower.tier != 0:
			return result
		cost = TIER1_UPGRADE_COST
		new_tier = 1
		stat_path = option_id.substr(5)
		var stat_map := {
			"arrow": {"speed": ["arrow_speed", "速射塔"], "range": ["arrow_range", "长弓塔"], "damage": ["arrow_power", "重箭塔"]},
			"cannon": {"speed": ["cannon_speed", "连发炮"], "range": ["cannon_range", "远程炮"], "damage": ["cannon_power", "重炮塔"]},
			"shock": {"speed": ["shock_speed", "快脉冲塔"], "range": ["shock_range", "广域塔"], "damage": ["shock_power", "强脉冲塔"]},
		}
		if not stat_map[base_line].has(stat_path):
			return result
		new_type = stat_map[base_line][stat_path][0]
		label = stat_map[base_line][stat_path][1]
		attack_mode = default_mode
	elif option_id.begins_with("morph:"):
		if tower.tier != 1:
			return result
		if int(tower.get("spec_level")) > 0:
			return result
		cost = TIER2_UPGRADE_COST
		new_tier = 2
		var morph := option_id.substr(6)
		var morph_map := {
			"arrow": {"thorn": ["thorn", "thorn", "荆棘塔"], "catapult": ["catapult", "catapult", "投石塔"]},
			"cannon": {"grenade": ["grenade", "grenade", "榴弹塔"], "gas": ["gas_cannon", "gas", "毒气炮"]},
			"shock": {"chain": ["chain_shock", "chain", "链电塔"], "stasis": ["stasis", "stasis", "静滞塔"]},
		}
		if not morph_map[base_line].has(morph):
			return result
		new_type = morph_map[base_line][morph][0]
		attack_mode = morph_map[base_line][morph][1]
		label = morph_map[base_line][morph][2]
	elif option_id.begins_with("element:"):
		if int(tower.get("spec_level")) > 0:
			return result
		var ek := option_id.substr(8)
		var valid := {
			"arrow": ["fire", "ice", "lightning"],
			"cannon": ["explosive", "poison", "shock"],
			"shock": ["stun", "slow", "burn"],
		}
		if ek not in valid[base_line]:
			return result
		var morph_modes := {
			"arrow": ["thorn", "catapult"],
			"cannon": ["grenade", "gas"],
			"shock": ["chain", "stasis"],
		}
		if tower.tier == 1:
			cost = TIER2_UPGRADE_COST
			new_tier = 2
			element_key = ek
			new_type = "%s_%s_%s" % [base_line, tower.stat_path, ek]
			attack_mode = default_mode
			label = get_display_name(base_line) + "·" + ek
		elif tower.tier == 2 and str(tower.element_key) == "" and tower.attack_mode in morph_modes[base_line]:
			cost = TIER3_UPGRADE_COST
			new_tier = 3
			element_key = ek
			apex = true
			new_type = "%s_%s" % [tower.attack_mode, ek]
			label = get_display_name(tower.attack_mode) + "·顶级" + ek
		else:
			return result
	elif option_id == "apex":
		if tower.tier != 2:
			return result
		if int(tower.get("spec_level")) > 0:
			return result
		if str(tower.element_key) == "" and tower.attack_mode == default_mode:
			return result
		cost = TIER3_UPGRADE_COST
		new_tier = 3
		apex = true
		new_type = str(tower.tower_type) + "_apex"
		label = "顶级·" + get_display_name(tower.tower_type)
	elif option_id.begins_with("spec:"):
		var level := int(option_id.substr(5))
		if level < 1 or level > SPEC_MAX_LEVEL:
			return result
		var cur_spec: int = int(tower.get("spec_level")) if "spec_level" in tower else 0
		if level == 1:
			if tower.tier != 1 or cur_spec != 0:
				return result
		elif cur_spec != level - 1:
			return result
		cost = get_spec_upgrade_cost(level)
		new_tier = maxi(2, tower.tier)
		stat_path = tower.stat_path
		attack_mode = default_mode
		element_key = ""
		apex = false
		new_type = "%s_spec_%d" % [base_line, level]
		label = "%s专精·%s" % [_spec_line_name(base_line), get_spec_roman(level)]
		return {
			"ok": true,
			"cost": cost,
			"new_type": new_type,
			"tier": new_tier,
			"stat_path": stat_path,
			"attack_mode": attack_mode,
			"element_key": element_key,
			"apex": apex,
			"spec_level": level,
			"label": label,
		}
	else:
		return result

	return {
		"ok": true,
		"cost": cost,
		"new_type": new_type,
		"tier": new_tier,
		"stat_path": stat_path,
		"attack_mode": attack_mode,
		"element_key": element_key,
		"apex": apex,
		"spec_level": int(tower.get("spec_level")) if "spec_level" in tower else 0,
		"label": label,
	}


func get_upgrade_sprite_path(tower_type: String, upgrade_key: String) -> String:
	var path := "res://assets/sprites/tower_%s_upgrade_%s.png" % [tower_type, upgrade_key]
	if ResourceLoader.exists(path):
		return path
	return "res://assets/sprites/tower_%s.png" % tower_type


func get_sell_icon_path() -> String:
	var path := "res://assets/sprites/ui_sell_coin.png"
	if ResourceLoader.exists(path):
		return path
	return ""


const FENCE_COLOR := Color(0.55, 0.27, 0.07)
const FENCE_THICKNESS := 8.0
