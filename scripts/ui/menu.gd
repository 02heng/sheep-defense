extends Control

const RanchStyle = preload("res://scripts/ui/ranch_theme.gd")

@onready var start_btn: Button = $CenterPanel/VBox/StartBtn
@onready var vbox: VBoxContainer = $CenterPanel/VBox
@onready var title_label: Label = $CenterPanel/VBox/TitleLabel
@onready var subtitle_label: Label = $CenterPanel/VBox/SubtitleLabel
@onready var overlay: ColorRect = $Overlay

var _endless_btn: Button


func _ready() -> void:
	RanchStyle.apply(self)
	overlay.color = Color(0.08, 0.14, 0.06, 0.22)
	title_label.text = "护羊防线"
	title_label.add_theme_font_size_override("font_size", 42)
	title_label.add_theme_color_override("font_color", RanchStyle.INK)
	title_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.35))
	title_label.add_theme_constant_override("outline_size", 2)
	subtitle_label.text = "守住牧场，别让狼叼走小羊"
	subtitle_label.add_theme_color_override("font_color", RanchStyle.INK_MUTED)
	start_btn.text = "战役模式（15 波）"
	start_btn.custom_minimum_size = Vector2(0, 56)
	start_btn.pressed.connect(_on_campaign_pressed)
	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(0, 48)
	_endless_btn.add_theme_font_size_override("font_size", 20)
	_endless_btn.text = "无尽模式"
	vbox.add_child(_endless_btn)
	_endless_btn.pressed.connect(_on_endless_pressed)
	RanchStyle._apply_hand_cursor(self)


func _on_campaign_pressed() -> void:
	GameManager.game_mode = GameManager.GameMode.CAMPAIGN
	SFX.ui()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_endless_pressed() -> void:
	GameManager.game_mode = GameManager.GameMode.ENDLESS
	SFX.ui()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
