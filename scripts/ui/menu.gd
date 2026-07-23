extends Control

@onready var start_btn: Button = $CenterPanel/VBox/StartBtn
@onready var vbox: VBoxContainer = $CenterPanel/VBox

var _endless_btn: Button


func _ready() -> void:
	start_btn.text = "战役模式（15 波）"
	start_btn.pressed.connect(_on_campaign_pressed)
	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(0, 48)
	_endless_btn.add_theme_font_size_override("font_size", 20)
	_endless_btn.text = "无尽模式"
	vbox.add_child(_endless_btn)
	_endless_btn.pressed.connect(_on_endless_pressed)


func _on_campaign_pressed() -> void:
	GameManager.game_mode = GameManager.GameMode.CAMPAIGN
	SFX.ui()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_endless_pressed() -> void:
	GameManager.game_mode = GameManager.GameMode.ENDLESS
	SFX.ui()
	get_tree().change_scene_to_file("res://scenes/main.tscn")
