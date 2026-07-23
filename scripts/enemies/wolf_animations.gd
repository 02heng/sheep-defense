extends RefCounted
class_name WolfAnimations

const SHEET_DIR := "res://assets/sprites/wolves/"
const WALK_FRAMES := 4
const CARRY_FRAMES := 2
const WALK_FPS := 8.0
const CARRY_FPS := 6.0


static func apply_to(animated: AnimatedSprite2D, wolf_type: String) -> void:
	var sprite_frames := build_sprite_frames(wolf_type)
	if sprite_frames.get_animation_names().is_empty():
		_apply_static_fallback(animated, wolf_type)
		return
	animated.sprite_frames = sprite_frames
	animated.play("idle")


static func build_sprite_frames(wolf_type: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	_add_horizontal_sheet(frames, "walk", _sheet_path(wolf_type, "walk"), WALK_FRAMES, WALK_FPS, true)
	_add_horizontal_sheet(frames, "carry", _sheet_path(wolf_type, "carry"), CARRY_FRAMES, CARRY_FPS, true)
	if frames.has_animation("walk") and frames.get_frame_count("walk") > 0:
		frames.add_animation("idle")
		frames.set_animation_speed("idle", 1.0)
		frames.set_animation_loop("idle", true)
		frames.add_frame("idle", frames.get_frame_texture("walk", 0))
	return frames


static func _sheet_path(wolf_type: String, action: String) -> String:
	return SHEET_DIR + "wolf_%s_%s.png" % [wolf_type, action]


static func _add_horizontal_sheet(
	sf: SpriteFrames,
	anim_name: String,
	path: String,
	frame_count: int,
	fps: float,
	loop: bool
) -> void:
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var sheet_w := tex.get_width()
	var sheet_h := tex.get_height()
	if frame_count <= 0 or sheet_w < frame_count:
		return
	var frame_w := sheet_w / frame_count
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for i in range(frame_count):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * frame_w, 0, frame_w, sheet_h)
		sf.add_frame(anim_name, atlas)


static func _apply_static_fallback(animated: AnimatedSprite2D, wolf_type: String) -> void:
	var path := "res://assets/sprites/wolf_%s.png" % wolf_type
	if not ResourceLoader.exists(path):
		return
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_loop("idle", true)
	frames.add_frame("idle", load(path))
	frames.add_animation("walk")
	frames.set_animation_loop("walk", true)
	frames.add_frame("walk", load(path))
	frames.add_animation("carry")
	frames.set_animation_loop("carry", true)
	frames.add_frame("carry", load(path))
	animated.sprite_frames = frames
	animated.play("idle")
