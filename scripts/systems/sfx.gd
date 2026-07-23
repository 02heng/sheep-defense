extends Object
class_name SFX


static func _am() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("AudioManager")


static func hit() -> void:
	var am := _am()
	if am:
		am.call("play_hit")


static func shoot() -> void:
	var am := _am()
	if am:
		am.call("play_shoot")


static func build() -> void:
	var am := _am()
	if am:
		am.call("play_build")


static func kill() -> void:
	var am := _am()
	if am:
		am.call("play_kill")


static func alert() -> void:
	var am := _am()
	if am:
		am.call("play_alert")


static func ui() -> void:
	var am := _am()
	if am:
		am.call("play_ui")
