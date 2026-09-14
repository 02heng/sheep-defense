extends Node
class_name VFXManager

## Spawns short-lived 2D combat effects for towers and projectiles.
## Uses AI-generated sprites from assets/sprites/vfx/ when available.

const VFX_DIR := "res://assets/sprites/vfx/"
const GLOBAL_SCALE := 0.45
const MAX_LIVE_FX := 42
const MAX_TRAIL_FX := 22

static var _live_fx: int = 0

const TRAIL_TYPES := {
	"arrow_trail": true,
	"arrow_trail_fast": true,
	"cannon_trail": true,
	"catapult_dust": true,
	"muzzle_flash": true,
}


## Late-game LOD: denser combat → fewer / rarer trails.
static func trail_policy() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {"enabled": true, "interval_mult": 1.0, "scale_mult": 1.0}
	var wolves := tree.get_nodes_in_group("wolf").size()
	var projectiles := tree.get_nodes_in_group("projectile").size()
	var load := float(wolves) * 0.35 + float(projectiles) * 1.1 + float(_live_fx) * 0.5
	if load >= 55.0 or _live_fx >= MAX_TRAIL_FX:
		return {"enabled": false, "interval_mult": 3.0, "scale_mult": 0.7}
	if load >= 32.0:
		return {"enabled": true, "interval_mult": 2.2, "scale_mult": 0.75}
	if load >= 18.0:
		return {"enabled": true, "interval_mult": 1.5, "scale_mult": 0.85}
	return {"enabled": true, "interval_mult": 1.0, "scale_mult": 1.0}


static func _track(node: Node) -> void:
	_live_fx += 1
	node.tree_exiting.connect(func():
		_live_fx = maxi(_live_fx - 1, 0)
	, CONNECT_ONE_SHOT)


static func spawn(parent: Node, pos: Vector2, effect_type: String, scale: float = 1.0) -> void:
	if not parent:
		return
	var is_trail := TRAIL_TYPES.has(effect_type)
	if is_trail and _live_fx >= MAX_TRAIL_FX:
		return
	if _live_fx >= MAX_LIVE_FX:
		# Prefer keeping impact pops; drop trails / tiny flashes first.
		if is_trail:
			return
		if _live_fx >= MAX_LIVE_FX + 12:
			return
	scale *= GLOBAL_SCALE
	match effect_type:
		"explosion":
			_spawn_explosion(parent, pos, scale)
		"fire_hit":
			_spawn_fire_hit(parent, pos, scale)
		"ice_hit":
			_spawn_ice_hit(parent, pos, scale)
		"lightning":
			_spawn_lightning(parent, pos, scale)
		"poison_cloud":
			_spawn_poison_cloud(parent, pos, scale)
		"shock":
			_spawn_shock_ring(parent, pos, scale)
		"shock_wave":
			_spawn_shock_wave(parent, pos, scale)
		"muzzle_flash":
			_spawn_muzzle_flash(parent, pos, scale)
		"arrow_trail":
			_spawn_trail(parent, pos, scale)
		"arrow_trail_fast":
			_spawn_trail_fast(parent, pos, scale)
		"arrow_impact_heavy":
			_spawn_heavy_impact(parent, pos, scale)
		"thorn_burst":
			_spawn_thorn_burst(parent, pos, scale)
		"catapult_dust":
			_spawn_catapult_dust(parent, pos, scale)
		"cannon_trail":
			_spawn_cannon_trail(parent, pos, scale)
		"apex_arrow_bloom":
			_spawn_apex_bloom(parent, pos, scale)


static func _vfx_texture(filename: String) -> Texture2D:
	var path := VFX_DIR + filename
	if ResourceLoader.exists(path):
		return load(path)
	return null


static func _spawn_sprite_fx(
	parent: Node,
	pos: Vector2,
	filename: String,
	scale: float,
	duration: float,
	end_scale_mult: float = 2.0
) -> bool:
	var tex := _vfx_texture(filename)
	if not tex:
		return false
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.global_position = pos
	spr.scale = Vector2(scale, scale)
	spr.z_index = 10
	parent.add_child(spr)
	_track(spr)
	var tween := spr.create_tween()
	tween.set_parallel(true)
	tween.tween_property(spr, "scale", Vector2(scale * end_scale_mult, scale * end_scale_mult), duration)
	tween.tween_property(spr, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(spr.queue_free)
	return true


static func _spawn_muzzle_flash(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "muzzle_flash.png", scale * 0.55, 0.12, 1.25):
		return
	_spawn_burst(parent, pos, Color(1.0, 0.95, 0.6), 4, 0.12, scale * 0.45)


static func _spawn_fire_hit(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "fire_hit.png", scale * 0.65, 0.28, 1.35):
		return
	_spawn_burst(parent, pos, Color(1.0, 0.45, 0.1), 5, 0.28, scale * 0.7)


static func _spawn_ice_hit(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "ice_hit.png", scale * 0.65, 0.32, 1.3):
		return
	_spawn_burst(parent, pos, Color(0.5, 0.85, 1.0), 6, 0.32, scale * 0.7)


static func _spawn_explosion(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "explosion.png", scale * 0.55, 0.32, 1.25):
		return
	var root := Node2D.new()
	root.global_position = pos
	parent.add_child(root)

	var flash := _make_circle(18.0 * scale, Color(1.0, 0.85, 0.3, 0.9))
	root.add_child(flash)

	var ring := _make_ring(12.0 * scale, 28.0 * scale, Color(1.0, 0.5, 0.1, 0.85))
	root.add_child(ring)

	var particles := CPUParticles2D.new()
	particles.amount = int(16 * scale)
	particles.lifetime = 0.38
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.initial_velocity_min = 50.0 * scale
	particles.initial_velocity_max = 110.0 * scale
	particles.gravity = Vector2(0, 120)
	particles.scale_amount_min = 1.5
	particles.scale_amount_max = 3.5
	particles.color = Color(1.0, 0.55, 0.15, 0.9)
	root.add_child(particles)
	particles.emitting = true

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector2(1.6, 1.6) * scale, 0.16)
	tween.tween_property(flash, "modulate:a", 0.0, 0.18).set_delay(0.06)
	tween.tween_property(ring, "scale", Vector2(1.8, 1.8) * scale, 0.28)
	tween.tween_property(ring, "modulate:a", 0.0, 0.28)
	tween.chain().tween_callback(root.queue_free).set_delay(0.4)


static func _spawn_burst(parent: Node, pos: Vector2, color: Color, count: int, duration: float, scale: float) -> void:
	var root := Node2D.new()
	root.global_position = pos
	parent.add_child(root)
	_track(root)

	var particles := CPUParticles2D.new()
	particles.amount = count
	particles.lifetime = duration
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.initial_velocity_min = 40.0 * scale
	particles.initial_velocity_max = 100.0 * scale
	particles.gravity = Vector2.ZERO
	particles.scale_amount_min = 1.5
	particles.scale_amount_max = 3.5
	particles.color = color
	root.add_child(particles)
	particles.emitting = true

	var timer := Timer.new()
	timer.wait_time = duration + 0.1
	timer.one_shot = true
	timer.timeout.connect(root.queue_free)
	root.add_child(timer)
	timer.start()


static func _spawn_lightning(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "lightning.png", scale * 0.7, 0.2, 1.4):
		return
	var root := Node2D.new()
	root.global_position = pos
	parent.add_child(root)

	for i in range(3):
		var bolt := Line2D.new()
		bolt.width = 3.0 * scale
		bolt.default_color = Color(0.7, 0.9, 1.0, 0.95) if i == 0 else Color(1.0, 1.0, 0.6, 0.7)
		var pts: PackedVector2Array = [Vector2.ZERO]
		var cursor := Vector2.ZERO
		for _step in range(5):
			cursor += Vector2(randf_range(-18, 18), randf_range(-28, -8)) * scale
			pts.append(cursor)
		bolt.points = pts
		root.add_child(bolt)

	var ring := _make_ring(8.0 * scale, 24.0 * scale, Color(0.8, 0.95, 1.0, 0.8))
	root.add_child(ring)

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(2.0, 2.0) * scale, 0.2)
	tween.tween_property(ring, "modulate:a", 0.0, 0.25)
	for child in root.get_children():
		if child is Line2D:
			tween.tween_property(child, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(root.queue_free).set_delay(0.3)


static func _spawn_poison_cloud(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "poison_cloud.png", scale * 0.85, 0.85, 1.15):
		return
	var cloud := Node2D.new()
	cloud.global_position = pos
	parent.add_child(cloud)

	var blob := _make_circle(36.0 * scale, Color(0.3, 0.9, 0.2, 0.35))
	cloud.add_child(blob)

	var particles := CPUParticles2D.new()
	particles.amount = 16
	particles.lifetime = 1.2
	particles.one_shot = false
	particles.explosiveness = 0.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 20.0 * scale
	particles.direction = Vector2(0, -1)
	particles.spread = 45.0
	particles.initial_velocity_min = 5.0
	particles.initial_velocity_max = 18.0
	particles.gravity = Vector2(0, -20)
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 4.0
	particles.color = Color(0.4, 1.0, 0.3, 0.5)
	cloud.add_child(particles)
	particles.emitting = true

	var tween := cloud.create_tween()
	tween.tween_property(blob, "modulate:a", 0.0, 1.0).set_delay(0.5)
	tween.tween_callback(cloud.queue_free).set_delay(1.2)


static func _spawn_shock_ring(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "shock_ring.png", scale * 0.65, 0.25, 1.5):
		return
	var root := Node2D.new()
	root.global_position = pos
	parent.add_child(root)

	var ring := _make_ring(10.0 * scale, 30.0 * scale, Color(1.0, 0.95, 0.2, 0.9))
	root.add_child(ring)

	var sparks := CPUParticles2D.new()
	sparks.amount = 12
	sparks.lifetime = 0.3
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector2(0, -1)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 60.0 * scale
	sparks.initial_velocity_max = 140.0 * scale
	sparks.color = Color(1.0, 0.9, 0.3, 0.9)
	root.add_child(sparks)
	sparks.emitting = true

	var tween := root.create_tween()
	tween.tween_property(ring, "scale", Vector2(2.2, 2.2) * scale, 0.25)
	tween.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
	tween.chain().tween_callback(root.queue_free).set_delay(0.35)


static func _spawn_shock_wave(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "shock_wave.png", scale * 0.9, 0.45, 3.0):
		return
	var root := Node2D.new()
	root.global_position = pos
	parent.add_child(root)

	var core := _make_circle(12.0 * scale, Color(0.5, 0.85, 1.0, 0.7))
	root.add_child(core)

	var ring := _make_ring(8.0 * scale, 22.0 * scale, Color(0.3, 0.7, 1.0, 0.85))
	root.add_child(ring)

	var outer := _make_ring(20.0 * scale, 28.0 * scale, Color(0.2, 0.55, 1.0, 0.45))
	root.add_child(outer)

	var sparks := CPUParticles2D.new()
	sparks.amount = int(20 * scale)
	sparks.lifetime = 0.35
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector2(0, -1)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 40.0 * scale
	sparks.initial_velocity_max = 120.0 * scale
	sparks.color = Color(0.6, 0.9, 1.0, 0.85)
	root.add_child(sparks)
	sparks.emitting = true

	var tween := root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(core, "scale", Vector2(1.8, 1.8) * scale, 0.2)
	tween.tween_property(core, "modulate:a", 0.0, 0.25)
	tween.tween_property(ring, "scale", Vector2(4.5, 4.5) * scale, 0.45)
	tween.tween_property(ring, "modulate:a", 0.0, 0.45)
	tween.tween_property(outer, "scale", Vector2(5.5, 5.5) * scale, 0.55)
	tween.tween_property(outer, "modulate:a", 0.0, 0.55)
	tween.chain().tween_callback(root.queue_free).set_delay(0.6)


static func _spawn_trail(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "arrow_trail.png", scale * 0.35, 0.15, 0.65):
		return
	var dot := _make_circle(3.0 * scale, Color(0.9, 0.8, 0.5, 0.6))
	dot.global_position = pos
	parent.add_child(dot)
	var tween := dot.create_tween()
	tween.tween_property(dot, "modulate:a", 0.0, 0.2)
	tween.tween_callback(dot.queue_free)


static func _spawn_trail_fast(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "arrow_trail_fast.png", scale * 0.4, 0.12, 0.7):
		return
	_spawn_burst(parent, pos, Color(0.6, 0.95, 1.0), 4, 0.12, scale * 0.4)


static func _spawn_heavy_impact(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "arrow_impact_heavy.png", scale * 0.7, 0.28, 1.35):
		return
	_spawn_burst(parent, pos, Color(0.7, 0.45, 0.2), 6, 0.28, scale * 0.8)


static func _spawn_thorn_burst(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "thorn_burst.png", scale * 0.75, 0.35, 1.5):
		return
	_spawn_burst(parent, pos, Color(0.35, 0.85, 0.3), 8, 0.35, scale)


static func _spawn_cannon_trail(parent: Node, pos: Vector2, scale: float) -> void:
	## Smoke / ember trail for flying cannonballs (reuses dust + warm burst).
	if _spawn_sprite_fx(parent, pos, "catapult_dust.png", scale * 0.7, 0.28, 1.35):
		return
	_spawn_burst(parent, pos, Color(0.75, 0.7, 0.55, 0.75), 4, 0.22, scale * 0.55)


static func _spawn_catapult_dust(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "catapult_dust.png", scale * 0.85, 0.4, 1.5):
		return
	_spawn_burst(parent, pos, Color(0.55, 0.4, 0.25), 10, 0.4, scale)


static func _spawn_apex_bloom(parent: Node, pos: Vector2, scale: float) -> void:
	if _spawn_sprite_fx(parent, pos, "apex_arrow_bloom.png", scale * 0.85, 0.4, 1.6):
		return
	_spawn_burst(parent, pos, Color(1.0, 0.85, 0.35), 12, 0.4, scale)


static func _make_circle(radius: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts: PackedVector2Array = []
	var segments := 24
	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * radius)
	poly.polygon = pts
	poly.color = color
	return poly


static func _make_ring(inner: float, outer: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts: PackedVector2Array = []
	var segments := 24
	for i in range(segments + 1):
		var angle := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * outer)
	for i in range(segments, -1, -1):
		var angle := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(angle), sin(angle)) * inner)
	poly.polygon = pts
	poly.color = color
	return poly
