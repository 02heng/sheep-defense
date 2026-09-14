extends Object
## Pastoral wood-ranch Theme for menus and HUD.
## Use: preload("res://scripts/ui/ranch_theme.gd").apply(root)

const INK := Color(0.17, 0.094, 0.063, 1.0)
const INK_MUTED := Color(0.35, 0.24, 0.16, 1.0)
const GOLD := Color(0.83, 0.63, 0.09, 1.0)
const GRASS := Color(0.35, 0.56, 0.24, 1.0)
const CREAM := Color(0.96, 0.91, 0.78, 1.0)
const WOOD_DARK := Color(0.42, 0.28, 0.16, 0.96)
const WOOD_MID := Color(0.58, 0.40, 0.24, 0.98)
const WOOD_LIGHT := Color(0.72, 0.52, 0.32, 1.0)
const WOOD_EDGE := Color(0.28, 0.16, 0.08, 1.0)
const PARCHMENT := Color(0.93, 0.86, 0.70, 0.94)

static var _theme: Theme


static func apply(root: Control) -> void:
	if _theme == null:
		_theme = _build_theme()
	root.theme = _theme
	_apply_hand_cursor(root)


static func _apply_hand_cursor(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for child in node.get_children():
		_apply_hand_cursor(child)


static func _build_theme() -> Theme:
	var t := Theme.new()
	var font := _make_font()
	if font:
		t.default_font = font
		t.set_font("font", "Button", font)
		t.set_font("font", "Label", font)
	t.default_font_size = 18

	t.set_color("font_color", "Label", INK)
	t.set_color("font_shadow_color", "Label", Color(1, 1, 1, 0.2))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)

	t.set_stylebox("panel", "Panel", _panel_style())
	t.set_stylebox("panel", "PanelContainer", _panel_style())

	t.set_stylebox("normal", "Button", _button_style(WOOD_MID, false))
	t.set_stylebox("hover", "Button", _button_style(WOOD_LIGHT, false))
	t.set_stylebox("pressed", "Button", _button_style(WOOD_DARK, true))
	t.set_stylebox("disabled", "Button", _button_style(Color(0.45, 0.38, 0.32, 0.7), false))
	t.set_stylebox("focus", "Button", _button_style(WOOD_LIGHT, false))
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.97, 0.88, 1.0))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color(0.75, 0.7, 0.65, 0.7))
	t.set_color("font_outline_color", "Button", WOOD_EDGE)
	t.set_constant("outline_size", "Button", 2)
	t.set_font_size("font_size", "Button", 18)
	return t


static func _make_font() -> Font:
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"微软雅黑",
		"Noto Sans SC",
		"Source Han Sans SC",
		"Segoe UI",
	])
	sys.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return sys


static func _panel_style() -> StyleBox:
	var tex := _load_cutout("ui_panel_parchment.png")
	if tex:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 20
		sb.texture_margin_top = 20
		sb.texture_margin_right = 20
		sb.texture_margin_bottom = 20
		sb.content_margin_left = 22
		sb.content_margin_top = 18
		sb.content_margin_right = 22
		sb.content_margin_bottom = 18
		return sb
	var flat := StyleBoxFlat.new()
	flat.bg_color = PARCHMENT
	flat.border_color = Color(0.55, 0.40, 0.22, 1.0)
	flat.set_border_width_all(3)
	flat.set_corner_radius_all(14)
	flat.content_margin_left = 22
	flat.content_margin_top = 18
	flat.content_margin_right = 22
	flat.content_margin_bottom = 18
	flat.shadow_color = Color(0, 0, 0, 0.28)
	flat.shadow_size = 6
	flat.shadow_offset = Vector2(0, 3)
	return flat


static func _button_style(fill: Color, pressed: bool) -> StyleBox:
	if not pressed:
		var tex := _load_cutout("ui_button_primary.png")
		if tex:
			var sb := StyleBoxTexture.new()
			sb.texture = tex
			sb.texture_margin_left = 14
			sb.texture_margin_top = 10
			sb.texture_margin_right = 14
			sb.texture_margin_bottom = 10
			sb.content_margin_left = 18
			sb.content_margin_top = 10
			sb.content_margin_right = 18
			sb.content_margin_bottom = 10
			sb.modulate_color = Color(1.05, 1.02, 0.96, 1.0) if fill.r >= WOOD_MID.r else Color(0.9, 0.86, 0.8, 1.0)
			return sb
	var flat := StyleBoxFlat.new()
	flat.bg_color = fill
	flat.border_color = Color(0.32, 0.55, 0.28, 1.0) if not pressed else WOOD_EDGE
	flat.set_border_width_all(2)
	flat.set_corner_radius_all(10)
	flat.content_margin_left = 18
	flat.content_margin_top = 10
	flat.content_margin_right = 18
	flat.content_margin_bottom = 10
	if not pressed:
		flat.shadow_color = Color(0, 0, 0, 0.28)
		flat.shadow_size = 4
		flat.shadow_offset = Vector2(0, 2)
	else:
		flat.content_margin_top = 12
		flat.content_margin_bottom = 8
	return flat


static func _load_cutout(filename: String) -> Texture2D:
	var path := "res://assets/sprites/ui/%s" % filename
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var transparent := 0
	var checked := 0
	var total := img.get_width() * img.get_height()
	var step := maxi(1, total / 2048)
	var i := 0
	while i < total and checked < 2048:
		var x := i % img.get_width()
		var y := int(i / img.get_width())
		if img.get_pixel(x, y).a < 0.5:
			transparent += 1
		checked += 1
		i += step
	if float(transparent) / float(maxi(checked, 1)) < 0.06:
		return null
	return tex
