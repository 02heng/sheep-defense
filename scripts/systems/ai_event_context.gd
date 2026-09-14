extends RefCounted
class_name AiEventContext

## Safe facade that AI-generated events use to affect the game.
## Every operation validates and clamps its inputs; in dry-run mode nothing
## touches the live game (used by AiEventFactory to smoke-test new events).

## field -> [min, max]; values outside are clamped, unknown fields rejected.
const EFFECT_LIMITS := {
	"wolf_hp_mult": [0.5, 3.0],
	"wolf_speed_mult": [0.5, 2.0],
	"wolf_damage_taken_mult": [0.35, 1.5],
	"gold_reward_mult": [0.25, 2.0],
	"tower_aspd_mult": [0.45, 1.5],
	"wolf_regen_per_sec": [0.0, 6.0],
	"tower_damage_from_wolves_mult": [0.5, 2.5],
	"range_mult": [0.45, 1.3],
	"wolf_evasion_chance": [0.0, 0.4],
}

const BOOL_EFFECTS := [
	"wolf_wander", "sheep_relay", "scatter_spawn",
	"towers_attackable", "wolves_phase_towers",
]

const VFX_WHITELIST := [
	"explosion", "shock", "shock_wave", "lightning",
	"ice_hit", "fire_hit", "poison_cloud", "arrow_trail",
]

const MAX_EXTRA_WOLVES_PER_WAVE := 12
const MAX_WAYPOINTS := 3
const PLAY_MIN := Vector2(40.0, 40.0)
const PLAY_MAX := Vector2(1240.0, 680.0)
const ANNOUNCE_COOLDOWN_SEC := 1.5

var dry_run: bool = false

var _extra_spawned: int = 0
var _last_announce_msec: int = -10000


## Reset per-wave budgets. Called by the director each wave.
func begin_wave() -> void:
	_extra_spawned = 0


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _gm() -> Node:
	if dry_run:
		return null
	var t := _tree()
	if t == null:
		return null
	return t.root.get_node_or_null("GameManager")


# ---------------------------------------------------------------- read access

func wave() -> int:
	var gm := _gm()
	return int(gm.get("current_wave")) if gm else 100


func gold() -> int:
	var gm := _gm()
	return int(gm.get("gold")) if gm else 0


func wolf_count() -> int:
	var gm := _gm()
	if gm == null:
		return 0
	return (gm.get("wolves") as Array).size()


func alive_wolves() -> Array:
	var gm := _gm()
	if gm == null:
		return []
	var out: Array = []
	for w in (gm.get("wolves") as Array):
		if is_instance_valid(w):
			out.append(w)
	return out


func sheep_position() -> Vector2:
	var gm := _gm()
	if gm == null:
		return Vector2.ZERO
	var sheep = gm.get("sheep")
	return sheep.global_position if sheep and is_instance_valid(sheep) else Vector2.ZERO


func cave_position() -> Vector2:
	var t := _tree()
	if dry_run or t == null:
		return Vector2.ZERO
	var cave := t.get_first_node_in_group("cave")
	return cave.global_position if cave else Vector2.ZERO


func rand_range(a: float, b: float) -> float:
	return randf_range(minf(a, b), maxf(a, b))


# --------------------------------------------------------------- game effects

## Set a whitelisted GameManager modifier (clamped). Returns the applied value.
func set_effect(field: String, value) -> Variant:
	if EFFECT_LIMITS.has(field):
		var lim: Array = EFFECT_LIMITS[field]
		var v := clampf(float(value), float(lim[0]), float(lim[1]))
		var gm := _gm()
		if gm != null:
			gm.set(field, v)
			_refresh_after_effect(gm, field)
		return v
	if field in BOOL_EFFECTS:
		var b := bool(value)
		var gm2 := _gm()
		if gm2 != null:
			gm2.set(field, b)
		return b
	return null


## Multiply a whitelisted numeric modifier by `mult` (result clamped).
func scale_effect(field: String, mult: float) -> Variant:
	if not EFFECT_LIMITS.has(field):
		return null
	var gm := _gm()
	var current: float = float(gm.get(field)) if gm else 1.0
	return set_effect(field, current * mult)


func _refresh_after_effect(gm: Node, field: String) -> void:
	if field == "range_mult":
		gm.call("_refresh_all_tower_ranges")
	elif field == "tower_aspd_mult":
		gm.call("_refresh_all_tower_aspd")


## Queue extra wolves into the current wave (budgeted + wave cap). Returns count added.
func spawn_wolves(type: String, count: int) -> int:
	if not Data.WOLVES.has(type):
		return 0
	count = clampi(count, 0, MAX_EXTRA_WOLVES_PER_WAVE - _extra_spawned)
	if count <= 0:
		return 0
	if dry_run:
		return count
	var gm := _gm()
	if gm == null:
		return 0
	var sp = gm.get("spawner_ref")
	if sp == null or not is_instance_valid(sp):
		return 0
	var room: int = Data.MAX_WOLVES_PER_WAVE - int(sp.wolves_to_spawn)
	count = mini(count, maxi(room, 0))
	for i in count:
		sp.wolf_types_for_wave.append(type)
	sp.wolves_to_spawn += count
	_extra_spawned += count
	return count


## Give a wolf tactical waypoints (positions clamped to the playfield).
func set_wolf_waypoints(wolf, points: Array) -> void:
	var clean := _clamp_waypoints(points)
	if dry_run or clean.is_empty():
		return
	if wolf == null or not is_instance_valid(wolf) or not wolf is Wolf:
		return
	(wolf as Wolf).set_tactic_waypoints(clean)


## Buff a single wolf: speed multiplier (clamped) and/or flat heal (clamped).
func buff_wolf(wolf, speed_mult: float = 1.0, heal: float = 0.0) -> void:
	speed_mult = clampf(speed_mult, 0.8, 1.6)
	heal = clampf(heal, 0.0, 200.0)
	if dry_run:
		return
	if wolf == null or not is_instance_valid(wolf) or not wolf is Wolf:
		return
	var w := wolf as Wolf
	if w.state == Wolf.WolfState.DEAD:
		return
	w.speed = clampf(w.speed * speed_mult, 20.0, w._base_speed * 2.0)
	if heal > 0.0:
		w.hp = minf(w.max_hp, w.hp + heal)


## Show a short banner to the player (rate-limited).
func announce(text: String) -> void:
	text = str(text).strip_edges().left(60)
	if dry_run or text.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - _last_announce_msec < int(ANNOUNCE_COOLDOWN_SEC * 1000.0):
		return
	_last_announce_msec = now
	var t := _tree()
	if t == null:
		return
	var director := t.root.get_node_or_null("AiEnemyDirector")
	if director:
		director.call("announce", text)


## Spawn a whitelisted visual effect at a clamped position.
func play_vfx(effect: String, pos: Vector2) -> void:
	if effect not in VFX_WHITELIST:
		return
	if dry_run:
		return
	var t := _tree()
	if t == null or t.current_scene == null:
		return
	pos = pos.clamp(PLAY_MIN, PLAY_MAX)
	VFXManager.spawn(t.current_scene, pos, effect, 1.0)


func _clamp_waypoints(points: Array) -> Array:
	var out: Array = []
	for p in points:
		if out.size() >= MAX_WAYPOINTS:
			break
		var v := Vector2.ZERO
		if p is Vector2:
			v = p
		elif typeof(p) == TYPE_ARRAY and (p as Array).size() >= 2:
			v = Vector2(float(p[0]), float(p[1]))
		else:
			continue
		out.append(v.clamp(PLAY_MIN, PLAY_MAX))
	return out
