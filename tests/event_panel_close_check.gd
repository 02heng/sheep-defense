extends RefCounted

## Verify event panel close control is on-screen and toggle/hide works.
## return await load("res://tests/event_panel_close_check.gd").run()


static func run() -> String:
	var L: PackedStringArray = []
	var tree := Engine.get_main_loop() as SceneTree
	var hud: GameHUD = null
	for n in tree.root.find_children("*", "", true, false):
		if n is GameHUD:
			hud = n as GameHUD
			break
	if hud == null:
		return "FAIL no HUD"

	# Hot-apply latest panel layout (frees old EventInfoPanel).
	hud._setup_event_info_ui()
	await tree.process_frame
	await tree.process_frame

	var panel: Panel = hud.get_node_or_null("EventInfoPanel") as Panel
	if panel == null:
		return "FAIL no EventInfoPanel after setup"
	var close_btn: Button = panel.find_child("EventCloseBtn", true, false) as Button
	if close_btn == null:
		return "FAIL no EventCloseBtn"

	hud._refresh_event_panel()
	# Simulate long multi-event title that used to bury the close button.
	hud._event_title.text = "血月狂暴：狼更厚更快 + 炮塔疲乏：攻速下降 + 攻城：狼攻击炮塔 + 接力：羊会传递"
	hud._event_desc.text = "全场炮塔攻击速度降低约 30%。\n狼会近战攻击炮塔；摧毁后需花钱永久重建。\n抱羊狼被击杀时，羊会传给附近另一只狼。"
	panel.visible = true
	await tree.process_frame
	await tree.process_frame

	var panel_rect := panel.get_global_rect()
	var close_rect := close_btn.get_global_rect()
	var inside := panel_rect.intersects(close_rect) and close_rect.position.y + 4.0 < panel_rect.position.y + panel_rect.size.y
	L.append("has_close=true")
	L.append("panel=%s" % str(panel_rect))
	L.append("close=%s" % str(close_rect))
	L.append("close_visible_in_panel=%s" % str(inside))

	hud._on_event_info_pressed()
	L.append("toggle_closes=%s" % str(not panel.visible))
	hud._on_event_info_pressed()
	L.append("toggle_opens=%s" % str(panel.visible))
	hud._hide_event_panel()
	L.append("hide_works=%s" % str(not panel.visible))

	var ok := inside and not panel.visible
	L.append("PASS" if ok else "FAIL")
	return "\n".join(L)
