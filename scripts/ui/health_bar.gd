extends Node2D
class_name HealthBar

## Single composite HP bar (dark track + left-aligned fill). Avoids stacked Polygon2D look.

const BAR_W := 28.0
const BAR_H := 5.0
const BORDER := 1.0

var _track: Polygon2D
var _fill: Polygon2D
var _built: bool = false


func _ready() -> void:
	z_index = 20
	position = Vector2(0, -28)
	_ensure_built()


func _ensure_built() -> void:
	if _built:
		return
	_built = true
	for child in get_children():
		child.queue_free()
	_track = Polygon2D.new()
	_track.color = Color(0.08, 0.08, 0.1, 0.9)
	_track.polygon = _box(0.0, BAR_W + BORDER * 2.0, BAR_H + BORDER * 2.0)
	add_child(_track)
	_fill = Polygon2D.new()
	_fill.color = Color(0.25, 0.9, 0.35, 0.95)
	_fill.polygon = _box(BORDER, BAR_W, BAR_H)
	add_child(_fill)


func set_ratio(ratio: float) -> void:
	_ensure_built()
	var r := clampf(ratio, 0.0, 1.0)
	var fill_w := BAR_W * r
	_fill.polygon = _box(BORDER, fill_w, BAR_H)
	if r > 0.5:
		_fill.color = Color(0.25, 0.9, 0.35, 0.95)
	elif r > 0.25:
		_fill.color = Color(0.95, 0.8, 0.2, 0.95)
	else:
		_fill.color = Color(0.95, 0.25, 0.2, 0.95)
	visible = r < 0.999 and fill_w > 0.5


func _box(x_left: float, width: float, height: float) -> PackedVector2Array:
	## Left-aligned box centered on X=0 for the full bar width.
	var origin_x := - (BAR_W + BORDER * 2.0) * 0.5 + x_left
	var y0 := -height * 0.5
	return PackedVector2Array([
		Vector2(origin_x, y0),
		Vector2(origin_x + width, y0),
		Vector2(origin_x + width, y0 + height),
		Vector2(origin_x, y0 + height),
	])
