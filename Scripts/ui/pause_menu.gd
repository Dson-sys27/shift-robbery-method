class_name PauseMenu
extends CanvasLayer
## In-game Pause menu available during both Search and Heist ([ESC]).
## Freezes the SceneTree while open and provides access to Options, Briefing,
## and returning to the Main Menu (GDD 9.3, P61 / S38).

const OPTIONS_SCENE: PackedScene = preload("res://Scenes/ui/options_menu.tscn")

var _main_card: PanelContainer = null
var _briefing_card: PanelContainer = null
var _title_label: Label = null
var _day_label: Label = null
var _resume_button: Button = null
var _options_button: Button = null
var _how_button: Button = null
var _menu_button: Button = null
var _briefing_title: Label = null
var _briefing_body: Label = null
var _briefing_close: Button = null
var _options_menu: OptionsMenu = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	add_to_group("pause_menu")
	_build_ui()
	_options_menu = OPTIONS_SCENE.instantiate() as OptionsMenu
	if _options_menu != null:
		add_child(_options_menu)
	UiSettings.locale_changed.connect(_on_locale_changed)
	_refresh_texts()


func _exit_tree() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key_event := event as InputEventKey
	if key_event.keycode != KEY_ESCAPE:
		return
	if _options_menu != null and _options_menu.visible:
		return
	if visible:
		UiSettings.play_toggle()
		if _briefing_card != null and _briefing_card.visible:
			_show_briefing(false)
		else:
			close_pause()
		get_viewport().set_input_as_handled()
		return
	if GameManager.grid != null and not GameManager.is_capture_pending() and not _is_blocking_modal_open():
		UiSettings.play_toggle()
		open_pause()
		get_viewport().set_input_as_handled()


func open_pause() -> void:
	if visible or GameManager.is_capture_pending() or _is_blocking_modal_open():
		return
	_main_card.visible = true
	_briefing_card.visible = false
	_refresh_texts()
	visible = true
	get_tree().paused = true


func close_pause() -> void:
	if _options_menu != null and _options_menu.visible:
		_options_menu.close_options()
	if _briefing_card != null:
		_briefing_card.visible = false
	if _main_card != null:
		_main_card.visible = true
	visible = false
	if get_tree() != null:
		get_tree().paused = false


func toggle_pause() -> void:
	if visible:
		close_pause()
	else:
		open_pause()


func _is_blocking_modal_open() -> bool:
	var shop := get_tree().get_first_node_in_group("black_market_shop")
	if shop != null and shop.visible:
		return true
	var result := get_tree().get_first_node_in_group("heist_result")
	if result != null and result.visible:
		return true
	return false


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.03, 0.05, 0.74)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_main_card = PanelContainer.new()
	_main_card.custom_minimum_size = Vector2(400, 0)
	_main_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_CYAN, 24, 20, 5))
	center.add_child(_main_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_main_card.add_child(vbox)

	_title_label = UiSettings.make_display_label("", 42, UiSettings.ACCENT_CYAN, 6)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_day_label = UiSettings.make_label("", 16, UiSettings.ACCENT_GOLD, 3)
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_day_label)

	_resume_button = UiSettings.make_button(
		"",
		18,
		Color(0.11, 0.46, 0.24, 0.96),
		Color(0.16, 0.6, 0.32, 0.98),
		UiSettings.ACCENT_GREEN,
		6)
	_resume_button.pressed.connect(_on_resume_pressed)
	vbox.add_child(_resume_button)

	_options_button = UiSettings.make_button("", 17)
	_options_button.pressed.connect(_on_options_pressed)
	vbox.add_child(_options_button)

	_how_button = UiSettings.make_button("", 17)
	_how_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		_show_briefing(true))
	vbox.add_child(_how_button)

	_menu_button = UiSettings.make_button(
		"",
		17,
		Color(0.32, 0.11, 0.12, 0.95),
		Color(0.46, 0.15, 0.16, 0.98),
		UiSettings.ACCENT_RED,
		5)
	_menu_button.pressed.connect(_on_menu_pressed)
	vbox.add_child(_menu_button)

	_briefing_card = PanelContainer.new()
	_briefing_card.visible = false
	_briefing_card.custom_minimum_size = Vector2(600, 0)
	_briefing_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_GOLD, 24, 20, 5))
	center.add_child(_briefing_card)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 12)
	_briefing_card.add_child(b_vbox)

	_briefing_title = UiSettings.make_display_label("", 34, UiSettings.ACCENT_GOLD, 6)
	_briefing_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_vbox.add_child(_briefing_title)

	_briefing_body = UiSettings.make_label("", 16, Color(0.9, 0.94, 0.98), 3)
	_briefing_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_vbox.add_child(_briefing_body)

	_briefing_close = UiSettings.make_button("", 18, UiSettings.BTN_ACTIVE_BG, UiSettings.BTN_HOVER, UiSettings.ACCENT_GOLD, 5)
	_briefing_close.pressed.connect(func() -> void:
		UiSettings.play_confirm()
		_show_briefing(false))
	b_vbox.add_child(_briefing_close)


func _show_briefing(open: bool) -> void:
	_main_card.visible = not open
	_briefing_card.visible = open


func _refresh_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("PAUSED")
	var day: int = GameManager.get_current_day()
	if RunManager.total_days > 0:
		_day_label.text = tr("DAY REACHED: %d / %d") % [day, RunManager.total_days]
	else:
		_day_label.text = tr("DAY REACHED: %d") % day
	_resume_button.text = tr("RESUME [ESC]")
	_options_button.text = tr("OPTIONS")
	_how_button.text = tr("HOW TO PLAY")
	_menu_button.text = tr("ABANDON TO MENU")

	_briefing_title.text = tr("HOW TO PLAY — BRIEFING")
	var lines: PackedStringArray = [
		tr("1. SEARCH: Pan/zoom freely, inspect guards & slots, click rooms to plot your route, then press SPACE."),
		tr("2. HEIST: Move up to 3 rooms per turn (WASD/Arrows). Click END TURN or press SHIFT to pass your turn."),
		tr("3. LOOT & NOISE: Press E in a slot room (costs 1 move, alerts patrolling guards!)."),
		tr("4. ESCAPE: Reach the EXIT room and press E to bank your loot. Getting caught by a chasing guard ends the run!"),
		tr("5. LAYERS: [V] Guard vision  ·  [N] Noise sources  ·  [R] Route guide  ·  [ESC] Pause"),
	]
	_briefing_body.text = "\n\n".join(lines)
	_briefing_close.text = tr("GOT IT")


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _on_resume_pressed() -> void:
	UiSettings.play_confirm()
	close_pause()


func _on_options_pressed() -> void:
	UiSettings.play_click()
	if _options_menu != null:
		_options_menu.open_options()


func _on_menu_pressed() -> void:
	UiSettings.play_confirm()
	close_pause()
	RunManager.return_to_menu()
