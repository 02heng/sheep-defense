extends Node2D
class_name RebuildMarker

var rebuild_cost: int = 0
var snapshot: Dictionary = {}

signal rebuild_requested(marker: RebuildMarker)


func setup(cost: int, snap: Dictionary) -> void:
	rebuild_cost = cost
	snapshot = snap.duplicate(true)
	z_index = -1
	var poly := Polygon2D.new()
	poly.color = Color(0.35, 0.2, 0.15, 0.75)
	poly.polygon = PackedVector2Array([
		Vector2(-16, -16), Vector2(16, -16), Vector2(16, 16), Vector2(-16, 16)
	])
	add_child(poly)
	var label := Label.new()
	label.text = "重建 %d" % rebuild_cost
	label.position = Vector2(-28, -28)
	label.add_theme_font_size_override("font_size", 12)
	add_child(label)
	add_to_group("rebuild_marker")


func try_rebuild() -> bool:
	if not GameManager.spend_gold(rebuild_cost):
		return false
	rebuild_requested.emit(self)
	return true
