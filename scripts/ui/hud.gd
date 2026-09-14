extends Control
class_name GameHUD

const RanchStyle = preload("res://scripts/ui/ranch_theme.gd")

@onready var gold_label: Label = $GoldLabel
@onready var wave_label: Label = $WaveLabel
@onready var phase_label: Label = $PhaseLabel
@onready var sheep_label: Label = $SheepLabel
@onready var prep_timer_label: Label = $PrepTimerLabel
@onready var upgrade_panel: Panel = $UpgradePanel
@onready var game_over_panel: Panel = $GameOverPanel
@onready var result_label: Label = $GameOverPanel/ResultLabel
@onready var restart_btn: Button = $GameOverPanel/RestartBtn
@onready var hint_label: Label = $HintLabel
@onready var start_wave_btn: Button = $StartWaveBtn

var _event_label: Label = null
var _ai_label: Label = null
var _sheep_alert_active: bool = false
var _pause_btn: Button = null
var _speed_down_btn: Button = null
var _speed_label_btn: Button = null
var _speed_up_btn: Button = null
var _event_info_btn: Button = null
var _pause_panel: Control = null
var _event_panel: Panel = null
var _event_title: Label = null
var _event_desc: RichTextLabel = null
var _event_remain: Label = null


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	RanchStyle.apply(self)
	GameManager.gold_changed.connect(_on_gold_changed)
	GameManager.wave_changed.connect(_on_wave_changed)
	GameManager.phase_changed.connect(_on_phase_changed)
	GameManager.game_over.connect(_on_game_over)
	GameManager.sheep_grabbed_update.connect(_on_sheep_grabbed)
	GameManager.wave_countdown_changed.connect(_on_wave_countdown_changed)
	GameManager.wave_event_changed.connect(_on_wave_event)
	GameManager.intermission_changed.connect(_on_intermission)
	GameManager.pause_changed.connect(_on_pause_changed)
	GameManager.event_period_changed.connect(_on_event_period_changed)
	GameManager.game_speed_changed.connect(_on_game_speed_changed)
	AiEnemyDirector.director_announced.connect(_on_ai_director_announced)
	_update_gold(GameManager.gold)
	upgrade_panel.visible = false
	game_over_panel.visible = false
	prep_timer_label.visible = false
	restart_btn.text = "返回主菜单"
	restart_btn.pressed.connect(_on_restart_pressed)
	start_wave_btn.visible = false
	start_wave_btn.text = "提前开波"
	start_wave_btn.pressed.connect(_on_early_wave_pressed)
	_style_hud_labels()
	_setup_event_label()
	_setup_pause_ui()
	_setup_speed_ui()
	_setup_event_info_ui()
	_setup_mouse_filters(self)
	# Ensure interactive buttons stay clickable and show hand cursor.
	for btn in [_pause_btn, _speed_down_btn, _speed_label_btn, _speed_up_btn, _event_info_btn, start_wave_btn, restart_btn]:
		if btn:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	RanchStyle._apply_hand_cursor(self)
	wave_label.text = GameManager.wave_label_text()
	_refresh_speed_ui()



func _style_hud_labels() -> void:
	for label in [gold_label, wave_label, phase_label, sheep_label, hint_label, result_label]:
		if label == null:
			continue
		label.add_theme_color_override("font_color", RanchStyle.CREAM)
		label.add_theme_color_override("font_outline_color", RanchStyle.WOOD_EDGE)
		label.add_theme_constant_override("outline_size", 3)
	gold_label.add_theme_color_override("font_color", RanchStyle.GOLD)
	sheep_label.add_theme_color_override("font_color", RanchStyle.GRASS)
	prep_timer_label.add_theme_color_override("font_color", RanchStyle.GOLD)
	prep_timer_label.add_theme_color_override("font_outline_color", RanchStyle.WOOD_EDGE)
	prep_timer_label.add_theme_constant_override("outline_size", 4)


func _process(_delta: float) -> void:
	# Belt-and-suspenders: keep the big prep number in sync even if a signal
	# was missed while entering F9 endgame prep.
	if GameManager.is_combat_prep() and prep_timer_label:
		var sec := maxi(int(ceil(GameManager.wave_seconds_left)), 0)
		prep_timer_label.text = str(sec)
		prep_timer_label.visible = true
		phase_label.text = "备战 · 自由移动炮塔（不可跳过）"
		prep_timer_label.modulate = Color(1.0, 0.5, 0.4) if sec <= 5 else Color(1.0, 0.75, 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _event_panel and _event_panel.visible:
				_hide_event_panel()
				get_viewport().set_input_as_handled()
				return
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if GameManager.phase == GameManager.Phase.GAME_OVER:
				return
			GameManager.toggle_pause()
			get_viewport().set_input_as_handled()


func _setup_event_label() -> void:
	_event_label = Label.new()
	_event_label.name = "EventLabel"
	_event_label.visible = false
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.add_theme_font_size_override("font_size", 28)
	_event_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.28))
	_event_label.add_theme_color_override("font_outline_color", RanchStyle.WOOD_EDGE)
	_event_label.add_theme_constant_override("outline_size", 4)
	_event_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event_label.offset_top = 80
	_event_label.offset_bottom = 120
	_event_label.offset_left = -300
	_event_label.offset_right = 300
	add_child(_event_label)
	# Banner for wave-100+ enemy AI director announcements (distinct style).
	_ai_label = Label.new()
	_ai_label.name = "AiDirectorLabel"
	_ai_label.visible = false
	_ai_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ai_label.add_theme_font_size_override("font_size", 24)
	_ai_label.add_theme_color_override("font_color", Color(0.85, 0.45, 1.0))
	_ai_label.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
	_ai_label.add_theme_constant_override("outline_size", 4)
	_ai_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_ai_label.offset_top = 124
	_ai_label.offset_bottom = 160
	_ai_label.offset_left = -360
	_ai_label.offset_right = 360
	add_child(_ai_label)


func _setup_pause_ui() -> void:
	# Top-right toolbar: speed − / label / + | pause | event — laid out in one
	# HBox so themed borders never overlap.
	var bar := HBoxContainer.new()
	bar.name = "TopRightBar"
	bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = -420
	bar.offset_right = -14
	bar.offset_top = 12
	bar.offset_bottom = 56
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	_speed_down_btn = Button.new()
	_speed_down_btn.name = "SpeedDownBtn"
	_speed_down_btn.text = "−"
	_speed_down_btn.custom_minimum_size = Vector2(44, 40)
	_speed_down_btn.pressed.connect(_on_speed_down_pressed)
	bar.add_child(_speed_down_btn)

	_speed_label_btn = Button.new()
	_speed_label_btn.name = "SpeedLabelBtn"
	_speed_label_btn.text = "1x"
	_speed_label_btn.tooltip_text = "点击恢复正常速度"
	_speed_label_btn.custom_minimum_size = Vector2(64, 40)
	_speed_label_btn.pressed.connect(_on_speed_reset_pressed)
	bar.add_child(_speed_label_btn)

	_speed_up_btn = Button.new()
	_speed_up_btn.name = "SpeedUpBtn"
	_speed_up_btn.text = "+"
	_speed_up_btn.custom_minimum_size = Vector2(44, 40)
	_speed_up_btn.pressed.connect(_on_speed_up_pressed)
	bar.add_child(_speed_up_btn)

	_pause_btn = Button.new()
	_pause_btn.name = "PauseBtn"
	_pause_btn.text = "暂停"
	_pause_btn.custom_minimum_size = Vector2(88, 40)
	_pause_btn.pressed.connect(_on_pause_pressed)
	bar.add_child(_pause_btn)

	_event_info_btn = Button.new()
	_event_info_btn.name = "EventInfoBtn"
	_event_info_btn.text = "事件"
	_event_info_btn.custom_minimum_size = Vector2(88, 40)
	_event_info_btn.pressed.connect(_on_event_info_pressed)
	bar.add_child(_event_info_btn)

	# Full-screen host must NOT be a themed Panel (that paints opaque parchment over the map).
	_pause_panel = Control.new()
	_pause_panel.name = "PausePanel"
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.05, 0.08, 0.04, 0.28)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_panel.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -140
	box.offset_right = 140
	box.offset_top = -80
	box.offset_bottom = 80
	box.add_theme_constant_override("separation", 16)
	var title := Label.new()
	title.text = "已暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", RanchStyle.INK)
	title.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.35))
	title.add_theme_constant_override("outline_size", 2)
	box.add_child(title)
	var tip := Label.new()
	tip.text = "按 Esc / P 或点下方按钮继续"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_color", RanchStyle.INK_MUTED)
	box.add_child(tip)
	var resume := Button.new()
	resume.text = "继续游戏"
	resume.custom_minimum_size = Vector2(0, 44)
	resume.pressed.connect(func(): GameManager.set_paused(false))
	box.add_child(resume)
	var card := Panel.new()
	card.name = "PauseCard"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -160
	card.offset_right = 160
	card.offset_top = -100
	card.offset_bottom = 100
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_panel.add_child(card)
	card.add_child(box)
	add_child(_pause_panel)


func _setup_speed_ui() -> void:
	# Speed buttons are created inside `_setup_pause_ui` top-right bar.
	pass


func _on_speed_down_pressed() -> void:
	SFX.ui()
	GameManager.adjust_game_speed(-1)
	show_hint("游戏速度 %s" % GameManager.game_speed_label())


func _on_speed_up_pressed() -> void:
	SFX.ui()
	GameManager.adjust_game_speed(1)
	show_hint("游戏速度 %s" % GameManager.game_speed_label())


func _on_speed_reset_pressed() -> void:
	SFX.ui()
	GameManager.set_game_speed(1.0)
	show_hint("游戏速度 1x")


func _on_game_speed_changed(_speed: float) -> void:
	_refresh_speed_ui()


func _refresh_speed_ui() -> void:
	if _speed_label_btn == null:
		return
	_speed_label_btn.text = GameManager.game_speed_label()
	_speed_down_btn.disabled = GameManager._speed_index <= 0
	_speed_up_btn.disabled = GameManager._speed_index >= GameManager.SPEED_PRESETS.size() - 1
	# Highlight non-default speeds so players notice.
	if absf(GameManager.game_speed - 1.0) > 0.01:
		_speed_label_btn.add_theme_color_override("font_color", RanchStyle.GOLD)
	else:
		_speed_label_btn.remove_theme_color_override("font_color")


func _setup_event_info_ui() -> void:
	# Event button lives in the top-right bar; only build the info panel here.
	if _event_info_btn == null:
		_event_info_btn = Button.new()
		_event_info_btn.name = "EventInfoBtn"
		_event_info_btn.text = "事件"
		_event_info_btn.custom_minimum_size = Vector2(88, 40)
		_event_info_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_event_info_btn.offset_left = -102
		_event_info_btn.offset_right = -14
		_event_info_btn.offset_top = 12
		_event_info_btn.offset_bottom = 52
		_event_info_btn.pressed.connect(_on_event_info_pressed)
		add_child(_event_info_btn)

	if _event_panel != null and is_instance_valid(_event_panel):
		_event_panel.name = "EventInfoPanel_old"
		_event_panel.queue_free()
		_event_panel = null
	var old_panel := get_node_or_null("EventInfoPanel")
	if old_panel != null and is_instance_valid(old_panel):
		old_panel.name = "EventInfoPanel_old"
		old_panel.queue_free()

	_event_panel = Panel.new()
	_event_panel.name = "EventInfoPanel"
	_event_panel.visible = false
	_event_panel.custom_minimum_size = Vector2(360, 280)
	_event_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_event_panel.anchor_left = 1.0
	_event_panel.anchor_right = 1.0
	_event_panel.anchor_top = 0.0
	_event_panel.anchor_bottom = 0.0
	_event_panel.offset_left = -374
	_event_panel.offset_right = -14
	_event_panel.offset_top = 64
	_event_panel.offset_bottom = 344
	_event_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_event_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_event_panel.clip_contents = true

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_event_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(vbox)

	# Header stays visible: remain text + close (long titles used to push 关闭 off-screen).
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vbox.add_child(header)

	_event_remain = Label.new()
	_event_remain.add_theme_color_override("font_color", Color(0.45, 0.32, 0.08, 1.0))
	_event_remain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_remain.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_event_remain)

	var close_btn := Button.new()
	close_btn.name = "EventCloseBtn"
	close_btn.text = "关闭"
	close_btn.custom_minimum_size = Vector2(72, 36)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	close_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.pressed.connect(_hide_event_panel)
	header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.name = "EventDescScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 140)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	vbox.add_child(scroll)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)

	_event_title = Label.new()
	_event_title.add_theme_font_size_override("font_size", 20)
	_event_title.add_theme_color_override("font_color", RanchStyle.INK)
	_event_title.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.25))
	_event_title.add_theme_constant_override("outline_size", 1)
	_event_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(_event_title)

	_event_desc = RichTextLabel.new()
	_event_desc.bbcode_enabled = false
	_event_desc.fit_content = true
	_event_desc.scroll_active = false
	_event_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_event_desc.add_theme_color_override("default_color", RanchStyle.INK_MUTED)
	body.add_child(_event_desc)

	add_child(_event_panel)
	_refresh_event_panel()


func _setup_mouse_filters(node: Node) -> void:
	if node is Control:
		var control := node as Control
		if control is Button:
			control.mouse_filter = Control.MOUSE_FILTER_STOP
		elif control.name in ["GameOverPanel", "PausePanel", "EventInfoPanel"]:
			control.mouse_filter = Control.MOUSE_FILTER_STOP
		else:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_setup_mouse_filters(child)


func show_hint(text: String) -> void:
	hint_label.text = text
	hint_label.visible = true
	var tween := create_tween()
	tween.tween_interval(1.8)
	tween.tween_callback(func():
		if not _sheep_alert_active:
			hint_label.visible = false
	)


func _on_restart_pressed() -> void:
	game_over_panel.visible = false
	SFX.ui()
	GameManager.restart_game()


func _on_early_wave_pressed() -> void:
	SFX.ui()
	var bonus := GameManager.try_early_start_wave()
	if bonus > 0:
		show_hint("提前开波！+%d 金币" % bonus)
	else:
		show_hint("波次已开始！")


func _on_pause_pressed() -> void:
	SFX.ui()
	GameManager.toggle_pause()


func _on_pause_changed(paused: bool) -> void:
	_pause_panel.visible = paused
	_pause_btn.text = "继续" if paused else "暂停"


func _on_event_info_pressed() -> void:
	SFX.ui()
	if _event_panel == null:
		return
	if _event_panel.visible:
		_event_panel.visible = false
		return
	_refresh_event_panel()
	_event_panel.visible = true


func _hide_event_panel() -> void:
	if _event_panel == null or not _event_panel.visible:
		return
	SFX.ui()
	_event_panel.visible = false


func _on_event_period_changed(_kind: WaveEvents.Kind, _waves_left: int, _duration: int) -> void:
	if _event_panel and _event_panel.visible:
		_refresh_event_panel()


func _refresh_event_panel() -> void:
	var info := GameManager.event_info_text()
	_event_title.text = str(info.get("title", "平静"))
	_event_desc.text = str(info.get("description", ""))
	# ScrollContainer needs a fixed wrap width for Label autowrap to compute height.
	var wrap_w := maxf(220.0, _event_panel.size.x - 52.0) if _event_panel else 300.0
	_event_desc.custom_minimum_size = Vector2(wrap_w, 0)
	var left := int(info.get("waves_left", 0))
	var total := int(info.get("duration", 0))
	if total <= 0:
		_event_remain.text = "本段事件尚未开始"
	else:
		_event_remain.text = "剩余 %d / %d 波" % [left, total]


func _on_gold_changed(amount: int):
	_update_gold(amount)


func _on_wave_changed(_wave: int):
	wave_label.text = GameManager.wave_label_text()
	phase_label.text = "移动选位，左键确认"
	if _event_panel and _event_panel.visible:
		_refresh_event_panel()


func _on_phase_changed(phase: GameManager.Phase):
	match phase:
		GameManager.Phase.PREP, GameManager.Phase.COMBAT:
			if GameManager.current_wave > 0:
				phase_label.text = "移动选位，左键确认"
		GameManager.Phase.GAME_OVER:
			prep_timer_label.visible = false
			start_wave_btn.visible = false
			_pause_panel.visible = false
			_event_panel.visible = false


func _on_wave_countdown_changed(seconds_left: int) -> void:
	if GameManager.phase == GameManager.Phase.GAME_OVER:
		prep_timer_label.visible = false
		return
	# First-wave prep: big countdown + early start.
	if GameManager.is_intermission() and GameManager.current_wave <= 0:
		phase_label.text = "首波倒计时 — 提前开波可获奖励"
		prep_timer_label.text = "%d" % seconds_left
		prep_timer_label.visible = true
		prep_timer_label.modulate = Color(1.0, 0.85, 0.3) if seconds_left <= 5 else Color.WHITE
		return
	# Endless wave 100+: fixed non-skippable prep countdown (towers movable).
	if GameManager.is_combat_prep():
		phase_label.text = "备战 · 自由移动炮塔（不可跳过）"
		prep_timer_label.text = "%d" % seconds_left
		prep_timer_label.visible = true
		prep_timer_label.modulate = Color(1.0, 0.5, 0.4) if seconds_left <= 5 else Color(1.0, 0.75, 0.5)
		return
	# Combat mode C: show next-wave countdown.
	if GameManager.phase == GameManager.Phase.COMBAT and seconds_left >= 0:
		phase_label.text = "下一波 %ds" % seconds_left
		prep_timer_label.visible = false
		return
	prep_timer_label.visible = false


func _on_intermission(active: bool) -> void:
	# Early-start only makes sense during the first-wave prep countdown.
	start_wave_btn.visible = active and GameManager.current_wave <= 0 and GameManager.phase != GameManager.Phase.GAME_OVER
	# Don't hide the endgame prep timer when the first-wave intermission ends.
	if (not active or GameManager.current_wave > 0) and not GameManager.is_combat_prep():
		prep_timer_label.visible = false


func _on_wave_event(label: String) -> void:
	if label == "" or label == "平静":
		# Still briefly show calm period start.
		pass
	_event_label.text = label if label != "" else "平静"
	_event_label.visible = true
	_event_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(2.2)
	tween.tween_property(_event_label, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func(): _event_label.visible = false)


func _on_ai_director_announced(text: String) -> void:
	if text.is_empty():
		return
	_ai_label.text = text
	_ai_label.visible = true
	_ai_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(_ai_label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func(): _ai_label.visible = false)


func _on_game_over(won: bool):
	game_over_panel.visible = true
	result_label.text = "胜利！羊羊安全" if won else "失败！狼叮走了羊"


func _update_gold(amount: int):
	gold_label.text = "金币: %d" % amount


func _on_sheep_grabbed(grabbed: bool) -> void:
	_sheep_alert_active = grabbed
	sheep_label.text = "羊: 被抢走！" if grabbed else "羊: 安全"
	sheep_label.modulate = Color(1.0, 0.35, 0.35) if grabbed else Color(0.4, 1.0, 0.5)
	if grabbed:
		hint_label.text = "警报：羊被抢走！立刻击杀那只狼！"
		hint_label.visible = true
		hint_label.modulate = Color(1.0, 0.35, 0.35)
	else:
		hint_label.modulate = Color(1, 0.85, 0.3, 1)
		show_hint("羊已回到羊圈")


func show_tower_manage(_tower: TowerBase) -> void:
	pass


func hide_tower_manage() -> void:
	pass
