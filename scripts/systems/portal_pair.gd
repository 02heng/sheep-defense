extends Node2D

const TELEPORT_COOLDOWN := 1.5
const USE_MARGIN := 40.0

var gate_a: Area2D
var gate_b: Area2D
var _cooldowns: Dictionary = {}


func setup(pos_a: Vector2, pos_b: Vector2) -> void:
	gate_a = _make_gate()
	gate_b = _make_gate()
	add_child(gate_a)
	add_child(gate_b)
	gate_a.global_position = pos_a
	gate_b.global_position = pos_b
	gate_a.body_entered.connect(func(body): _try_teleport(body, gate_a, gate_b))
	gate_b.body_entered.connect(func(body): _try_teleport(body, gate_b, gate_a))


func _make_gate() -> Area2D:
	var gate := Area2D.new()
	gate.collision_layer = 0
	gate.collision_mask = 2
	gate.monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 28.0
	shape.shape = circle
	gate.add_child(shape)
	var path := "res://assets/sprites/portal_gate.png"
	if ResourceLoader.exists(path):
		var spr := Sprite2D.new()
		spr.texture = load(path)
		spr.scale = Vector2(0.9, 0.9)
		gate.add_child(spr)
	else:
		var poly := Polygon2D.new()
		poly.color = Color(0.7, 0.35, 1.0, 0.85)
		var pts: PackedVector2Array = []
		for i in 12:
			var a := TAU * float(i) / 12.0
			pts.append(Vector2(cos(a), sin(a)) * 22.0)
		poly.polygon = pts
		gate.add_child(poly)
	return gate


func _try_teleport(body: Node2D, from_gate: Area2D, to_gate: Area2D) -> void:
	if not body.is_in_group("wolf"):
		return
	if body.get("state") != null and int(body.get("state")) == 2:  # WolfState.DEAD
		return
	var now := Time.get_ticks_msec() / 1000.0
	var key := body.get_instance_id()
	if float(_cooldowns.get(key, 0.0)) > now:
		return
	var goal: Vector2 = body.global_position
	if body.has_method("get_nav_goal"):
		goal = body.call("get_nav_goal") as Vector2
	var via: float = from_gate.global_position.distance_to(body.global_position) + to_gate.global_position.distance_to(goal)
	var direct: float = body.global_position.distance_to(goal)
	if via >= direct - USE_MARGIN:
		return
	var out_dir: Vector2 = (to_gate.global_position - from_gate.global_position).normalized()
	if out_dir == Vector2.ZERO:
		out_dir = Vector2.RIGHT
	body.global_position = to_gate.global_position + out_dir * 12.0
	if body.has_method("notify_teleported"):
		body.call("notify_teleported")
	_cooldowns[key] = now + TELEPORT_COOLDOWN


static func best_portal_detour(from: Vector2, goal: Vector2, pairs: Array) -> Vector2:
	var best_entrance := Vector2.ZERO
	var best_score := from.distance_to(goal) - USE_MARGIN
	var found := false
	for pair in pairs:
		if not is_instance_valid(pair):
			continue
		if not pair.has_method("setup"):
			continue
		var entrance_a: Area2D = pair.get("gate_a") as Area2D
		var entrance_b: Area2D = pair.get("gate_b") as Area2D
		if entrance_a == null or entrance_b == null:
			continue
		for gates in [[entrance_a, entrance_b], [entrance_b, entrance_a]]:
			var entrance: Area2D = gates[0]
			var exit_g: Area2D = gates[1]
			var score := from.distance_to(entrance.global_position) + exit_g.global_position.distance_to(goal)
			if score < best_score:
				best_score = score
				best_entrance = entrance.global_position
				found = true
	return best_entrance if found else Vector2.ZERO
