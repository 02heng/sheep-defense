extends SceneTree

## Headless: godot --path . --headless -s res://tests/pen_exit_verify_runner.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_packed(load("res://scenes/main.tscn") as PackedScene)
	await process_frame
	await process_frame
	var verify: RefCounted = load("res://tests/pen_exit_verify.gd") as RefCounted
	var sw: String = verify.run()
	var br: String = verify.run_br()
	print("=== SW ===\n", sw)
	print("=== BR ===\n", br)
	var ok: bool = sw.ends_with("PASS") and br.ends_with("PASS")
	print("OVERALL:", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
