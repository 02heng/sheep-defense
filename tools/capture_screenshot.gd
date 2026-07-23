extends SceneTree

func _init() -> void:
	var err := create_timer(2.0).timeout.connect(_capture)
	if err != OK:
		push_error("timer connect failed")
	quit()


func _capture() -> void:
	var vp := root.get_viewport()
	if vp:
		var img: Image = vp.get_texture().get_image()
		img.save_png("res://screenshot_test.png")
		print("Screenshot saved to screenshot_test.png")
