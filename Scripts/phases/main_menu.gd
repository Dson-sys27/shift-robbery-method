extends Control
## Redesigned Main Menu screen (Bloque 5, GDD 9.1, 12.4, P61 / S38).
## Features a large layered pixel hero logo, sweeping security searchlights,
## persistent HighScore trophy bar, beveled icon buttons, seed chip, quick ES/EN
## toggle, How-to-Play briefing, Options modal and SongMainMenu.mp3.

const OPTIONS_SCENE: PackedScene = preload("res://Scenes/ui/options_menu.tscn")
const ICON_PICK: Texture2D = preload("res://Textures/Icons/icon_hook_pick.png")
const ICON_COIN: Texture2D = preload("res://Textures/Icons/icon_coin_purse.png")
const ICON_WRENCH: Texture2D = preload("res://Textures/Icons/icon_tension_wrench.png")
const ICON_LATCH: Texture2D = preload("res://Textures/Icons/icon_door_latch.png")
const SAFE_TEX: Texture2D = preload("res://Textures/Security/SafeClose.png")

var _logo_shadow_label: Label = null
var _logo_main_label: Label = null
var _subtitle_label: Label = null
var _record_label: Label = null
var _seed_label: Label = null
var _seed_input: LineEdit = null
var _new_run_button: Button = null
var _how_button: Button = null
var _options_button: Button = null
var _quit_button: Button = null
var _es_button: Button = null
var _en_button: Button = null

var _briefing_backdrop: ColorRect = null
var _briefing_title: Label = null
var _briefing_body: Label = null
var _briefing_close: Button = null
var _options_menu: OptionsMenu = null
var _sparks: Array[Dictionary] = []
var _time: float = 0.0

@onready var _music_player: AudioStreamPlayer = $MenuMusic


func _ready() -> void:
	if get_tree().paused:
		get_tree().paused = false
	RunManager.phase = RunManager.Phase.MENU
	_init_sparks()
	_build_ui()
	_options_menu = OPTIONS_SCENE.instantiate() as OptionsMenu
	if _options_menu != null:
		add_child(_options_menu)
	if _music_player != null:
		if AudioServer.get_bus_index(UiSettings.BUS_MUSIC) >= 0:
			_music_player.bus = UiSettings.BUS_MUSIC
		_music_player.finished.connect(_on_music_finished)
		_music_player.play()
	UiSettings.locale_changed.connect(_on_locale_changed)
	_refresh_texts()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null


func _process(delta: float) -> void:
	_time += delta
	_update_sparks(delta)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _options_menu != null and _options_menu.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_ESCAPE and _briefing_backdrop != null and _briefing_backdrop.visible:
			UiSettings.play_toggle()
			_set_briefing_visible(false)
			get_viewport().set_input_as_handled()


func _draw() -> void:
	var s := size
	# Deep heist noir base
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.045, 0.075, 1.0))

	# Blueprint tactical grid
	var step := 36.0
	var drift := fmod(_time * 9.0, step)
	var grid_col := Color(0.16, 0.3, 0.42, 0.13)
	var x := -step + drift
	while x < s.x + step:
		draw_line(Vector2(x, 0), Vector2(x, s.y), grid_col, 1.0)
		x += step
	var y := -step + drift * 0.55
	while y < s.y + step:
		draw_line(Vector2(0, y), Vector2(s.x, y), grid_col, 1.0)
		y += step

	# Sweeping security searchlight beams from top corners
	var sweep1 := sin(_time * 0.65) * 0.24
	var origin1 := Vector2(s.x * 0.12, -30.0)
	var aim1 := Vector2(s.x * (0.46 + sweep1), s.y + 40.0)
	var beam1 := PackedVector2Array([
		origin1,
		aim1 + Vector2(-145.0, 0.0),
		aim1 + Vector2(145.0, 0.0),
	])
	draw_colored_polygon(beam1, Color(0.22, 0.78, 0.96, 0.045))

	var sweep2 := cos(_time * 0.52) * 0.22
	var origin2 := Vector2(s.x * 0.88, -30.0)
	var aim2 := Vector2(s.x * (0.54 + sweep2), s.y + 40.0)
	var beam2 := PackedVector2Array([
		origin2,
		aim2 + Vector2(-130.0, 0.0),
		aim2 + Vector2(130.0, 0.0),
	])
	draw_colored_polygon(beam2, Color(1.0, 0.8, 0.24, 0.038))

	# Floating gold pixel glints
	for sp in _sparks:
		var px: float = float(sp["x"]) * s.x
		var py: float = float(sp["y"]) * s.y
		var sz: float = float(sp["size"])
		var alpha := (0.25 + 0.35 * sin(_time * 2.4 + float(sp["phase"])))
		var col: Color = Color(1.0, 0.84, 0.3, alpha) if bool(sp["gold"]) else Color(0.3, 0.9, 1.0, alpha * 0.8)
		draw_rect(Rect2(px, py, sz, sz), col)

	# Outer frame + security camera corner brackets
	var pad := 14.0
	var br_len := 28.0
	var frame_col := Color(0.24, 0.44, 0.58, 0.28)
	draw_rect(Rect2(pad, pad, s.x - pad * 2.0, s.y - pad * 2.0), frame_col, false, 1.5)

	var corner_col := Color(0.3, 0.9, 1.0, 0.72)
	# Top-left bracket
	draw_line(Vector2(pad, pad), Vector2(pad + br_len, pad), corner_col, 3.0)
	draw_line(Vector2(pad, pad), Vector2(pad, pad + br_len), corner_col, 3.0)
	# Top-right bracket
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad - br_len, pad), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad, pad + br_len), corner_col, 3.0)
	# Bottom-left bracket
	draw_line(Vector2(pad, s.y - pad), Vector2(pad + br_len, s.y - pad), corner_col, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad, s.y - pad - br_len), corner_col, 3.0)
	# Bottom-right bracket
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad - br_len, s.y - pad), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad, s.y - pad - br_len), corner_col, 3.0)

	# Blinking security camera REC indicator in top-left corner
	var blink := 0.35 + 0.65 * maxf(sin(_time * 3.4), 0.0)
	draw_circle(Vector2(34.0, 32.0), 4.5, Color(1.0, 0.24, 0.22, blink))
	var fnt: Font = UiSettings.get_ui_font()
	draw_string(fnt, Vector2(45.0, 37.0), "CAM-01 // CASINO", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.55, 0.72, 0.84, 0.65))


## Parses the optional custom seed input (0 = random seed).
func get_selected_seed() -> int:
	if _seed_input == null:
		return 0
	var raw := _seed_input.text.strip_edges()
	if raw.is_empty():
		return 0
	if raw.is_valid_int():
		var val := absi(int(raw))
		return val if val != 0 else 1
	return maxi(absi(raw.hash()), 1)


func open_options() -> void:
	if _options_menu != null:
		_options_menu.open_options()


func _init_sparks() -> void:
	_sparks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x51F72026
	for i in range(22):
		_sparks.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"speed": rng.randf_range(0.015, 0.042),
			"size": float(rng.randi_range(2, 4)),
			"phase": rng.randf() * TAU,
			"gold": i % 3 != 0,
		})


func _update_sparks(delta: float) -> void:
	for sp in _sparks:
		var ny := float(sp["y"]) - float(sp["speed"]) * delta
		if ny < -0.02:
			ny = 1.02
		sp["y"] = ny


func _build_ui() -> void:
	# Top-right quick language toggle pills
	var lang_bar := HBoxContainer.new()
	lang_bar.anchor_left = 1.0
	lang_bar.anchor_right = 1.0
	lang_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lang_bar.offset_top = 24
	lang_bar.offset_right = -26
	lang_bar.add_theme_constant_override("separation", 6)
	add_child(lang_bar)

	_es_button = UiSettings.make_button("ES", 14)
	_es_button.custom_minimum_size = Vector2(46, 32)
	_es_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		UiSettings.set_locale("es"))
	lang_bar.add_child(_es_button)

	_en_button = UiSettings.make_button("EN", 14)
	_en_button.custom_minimum_size = Vector2(46, 32)
	_en_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		UiSettings.set_locale("en"))
	lang_bar.add_child(_en_button)

	# Centered main menu column
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var main_vbox := VBoxContainer.new()
	main_vbox.custom_minimum_size = Vector2(510, 0)
	main_vbox.add_theme_constant_override("separation", 12)
	main_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(main_vbox)

	# --- HERO TITLE BLOCK (much larger SHIFT + gold ribbon subtitle, NO extra tagline!) ---
	var hero_box := VBoxContainer.new()
	hero_box.add_theme_constant_override("separation", -8)
	hero_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(hero_box)

	var logo_holder := Control.new()
	logo_holder.custom_minimum_size = Vector2(560, 152)
	logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(logo_holder)

	# Deep pixel drop-shadow layer behind SHIFT
	_logo_shadow_label = UiSettings.make_display_label("SHIFT", 184, Color(0.06, 0.24, 0.38, 0.96), 12)
	_logo_shadow_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_shadow_label.offset_left = 7
	_logo_shadow_label.offset_top = 7
	_logo_shadow_label.offset_right = 7
	_logo_shadow_label.offset_bottom = 7
	_logo_shadow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_shadow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_holder.add_child(_logo_shadow_label)

	_logo_main_label = UiSettings.make_display_label("SHIFT", 184, UiSettings.ACCENT_CYAN, 12)
	_logo_main_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_main_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_main_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_holder.add_child(_logo_main_label)

	# Gold subtitle plaque with flanking pixel heist icons
	var sub_center := HBoxContainer.new()
	sub_center.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_center.add_theme_constant_override("separation", 12)
	hero_box.add_child(sub_center)

	sub_center.add_child(_make_pixel_icon(ICON_PICK, Vector2(26, 26)))

	var sub_pill := PanelContainer.new()
	sub_pill.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.14, 0.11, 0.05, 0.92), UiSettings.ACCENT_GOLD, 18, 5, 3))
	sub_center.add_child(sub_pill)

	_subtitle_label = UiSettings.make_label("", 20, UiSettings.ACCENT_GOLD, 4)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_pill.add_child(_subtitle_label)

	sub_center.add_child(_make_pixel_icon(ICON_LATCH, Vector2(26, 26)))

	# --- HIGH SCORE TROPHY BAR ---
	var record_card := PanelContainer.new()
	record_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.08, 0.11, 0.16, 0.94), Color(1.0, 0.82, 0.24, 0.78), 16, 8, 4))
	main_vbox.add_child(record_card)

	var record_hbox := HBoxContainer.new()
	record_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	record_hbox.add_theme_constant_override("separation", 10)
	record_card.add_child(record_hbox)

	record_hbox.add_child(_make_pixel_icon(SAFE_TEX, Vector2(22, 22)))
	_record_label = UiSettings.make_label("", 17, UiSettings.ACCENT_GOLD, 4)
	_record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	record_hbox.add_child(_record_label)
	record_hbox.add_child(_make_pixel_icon(ICON_COIN, Vector2(22, 22)))

	# --- STYLED COMMAND CONSOLE ---
	var menu_card := PanelContainer.new()
	menu_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.05, 0.07, 0.11, 0.95), UiSettings.PANEL_BORDER, 20, 18, 6))
	main_vbox.add_child(menu_card)

	var console_vbox := VBoxContainer.new()
	console_vbox.add_theme_constant_override("separation", 12)
	menu_card.add_child(console_vbox)

	# Primary Hero Button: NEW RUN (big emerald beveled button with icon)
	_new_run_button = _make_icon_action_button(
		ICON_COIN,
		23,
		Color(0.11, 0.46, 0.24, 0.98),
		Color(0.16, 0.62, 0.33, 0.99),
		UiSettings.ACCENT_GREEN,
		8,
		6)
	_new_run_button.custom_minimum_size = Vector2(0, 56)
	_new_run_button.pressed.connect(_on_new_run_pressed)
	console_vbox.add_child(_new_run_button)

	# 2-column tactical row: HOW TO PLAY | OPTIONS
	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 10)
	console_vbox.add_child(mid_row)

	_how_button = _make_icon_action_button(
		ICON_PICK,
		16,
		Color(0.1, 0.15, 0.22, 0.97),
		Color(0.16, 0.24, 0.34, 0.99),
		UiSettings.ACCENT_CYAN,
		5,
		4)
	_how_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_how_button.custom_minimum_size = Vector2(0, 44)
	_how_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		_set_briefing_visible(true))
	mid_row.add_child(_how_button)

	_options_button = _make_icon_action_button(
		ICON_WRENCH,
		16,
		Color(0.1, 0.15, 0.22, 0.97),
		Color(0.16, 0.24, 0.34, 0.99),
		UiSettings.ACCENT_CYAN,
		5,
		4)
	_options_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_button.custom_minimum_size = Vector2(0, 44)
	_options_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		open_options())
	mid_row.add_child(_options_button)

	# Footer row inside console: compact Seed chip + Quit button
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	console_vbox.add_child(bottom_row)

	var seed_chip := PanelContainer.new()
	seed_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_chip.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.04, 0.06, 0.09, 0.95), Color(0.24, 0.36, 0.48, 0.8), 12, 6, 3))
	bottom_row.add_child(seed_chip)

	var seed_hbox := HBoxContainer.new()
	seed_hbox.add_theme_constant_override("separation", 8)
	seed_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	seed_chip.add_child(seed_hbox)

	_seed_label = UiSettings.make_label("", 14, Color(0.75, 0.84, 0.92), 3)
	seed_hbox.add_child(_seed_label)

	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.max_length = 16
	_seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_input.add_theme_font_override("font", UiSettings.get_ui_font())
	_seed_input.add_theme_font_size_override("font_size", 15)
	_seed_input.add_theme_color_override("font_color", UiSettings.ACCENT_CYAN)
	_seed_input.add_theme_color_override("font_placeholder_color", Color(0.46, 0.56, 0.66))
	var empty_box := StyleBoxEmpty.new()
	_seed_input.add_theme_stylebox_override("normal", empty_box)
	_seed_input.add_theme_stylebox_override("focus", empty_box)
	seed_hbox.add_child(_seed_input)

	_quit_button = UiSettings.make_button(
		"",
		16,
		Color(0.28, 0.1, 0.12, 0.96),
		Color(0.42, 0.15, 0.17, 0.99),
		UiSettings.ACCENT_RED,
		5)
	_quit_button.custom_minimum_size = Vector2(138, 42)
	_quit_button.pressed.connect(_on_quit_pressed)
	bottom_row.add_child(_quit_button)

	# Briefing modal overlay
	_briefing_backdrop = ColorRect.new()
	_briefing_backdrop.visible = false
	_briefing_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_briefing_backdrop.color = Color(0.02, 0.03, 0.05, 0.84)
	_briefing_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_briefing_backdrop)

	var b_center := CenterContainer.new()
	b_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_briefing_backdrop.add_child(b_center)

	var b_card := PanelContainer.new()
	b_card.custom_minimum_size = Vector2(620, 0)
	b_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_GOLD, 26, 22, 5))
	b_center.add_child(b_card)

	var b_vbox := VBoxContainer.new()
	b_vbox.add_theme_constant_override("separation", 12)
	b_card.add_child(b_vbox)

	_briefing_title = UiSettings.make_display_label("", 36, UiSettings.ACCENT_GOLD, 6)
	_briefing_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_vbox.add_child(_briefing_title)

	_briefing_body = UiSettings.make_label("", 16, Color(0.9, 0.94, 0.98), 3)
	_briefing_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_vbox.add_child(_briefing_body)

	_briefing_close = UiSettings.make_button(
		"",
		18,
		UiSettings.BTN_ACTIVE_BG,
		UiSettings.BTN_HOVER,
		UiSettings.ACCENT_GOLD,
		5)
	_briefing_close.pressed.connect(func() -> void:
		UiSettings.play_confirm()
		_set_briefing_visible(false))
	b_vbox.add_child(_briefing_close)


func _make_pixel_icon(tex: Texture2D, min_size: Vector2) -> TextureRect:
	var icon_rect := TextureRect.new()
	icon_rect.texture = tex
	icon_rect.custom_minimum_size = min_size
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return icon_rect


func _make_icon_action_button(icon_tex: Texture2D, font_size: int, bg: Color, hover: Color,
		border: Color, left_accent: int, bottom_bevel: int) -> Button:
	var btn := UiSettings.make_button("", font_size, bg, hover, border, left_accent)
	btn.icon = icon_tex
	btn.expand_icon = true
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_constant_override("h_separation", 10)
	btn.add_theme_constant_override("icon_max_width", 22)
	var hover_border := border.lightened(0.24)
	btn.add_theme_stylebox_override("normal", UiSettings.make_button_style(bg, border, 16, 8, left_accent, bottom_bevel))
	btn.add_theme_stylebox_override("hover", UiSettings.make_button_style(hover, hover_border, 16, 8, left_accent + 2, bottom_bevel))
	btn.add_theme_stylebox_override("pressed", UiSettings.make_button_style(bg.darkened(0.16), hover_border, 16, 9, left_accent + 2, 2))
	return btn


func _set_briefing_visible(open: bool) -> void:
	if _briefing_backdrop != null:
		_briefing_backdrop.visible = open


func _refresh_texts() -> void:
	if _subtitle_label == null:
		return
	_subtitle_label.text = tr("METHODS FOR ROBBERY")

	var best_money := HighScore.get_best_money()
	var best_day := HighScore.get_best_day()
	if best_money > 0:
		_record_label.text = tr("BEST RUN: $%d  ·  DAY %d") % [best_money, best_day]
	else:
		_record_label.text = tr("BEST RUN: NONE YET")

	_seed_label.text = tr("SEED:")
	_seed_input.placeholder_text = tr("Random")
	_new_run_button.text = tr("NEW RUN")
	_how_button.text = tr("HOW TO PLAY")
	_options_button.text = tr("OPTIONS")
	_quit_button.text = tr("QUIT")

	var is_es: bool = UiSettings.current_locale == "es"
	_es_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if is_es else UiSettings.BTN_BG,
			UiSettings.ACCENT_CYAN if is_es else UiSettings.PANEL_BORDER,
			10, 4, 3, 3))
	_en_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if not is_es else UiSettings.BTN_BG,
			UiSettings.ACCENT_CYAN if not is_es else UiSettings.PANEL_BORDER,
			10, 4, 3, 3))

	_briefing_title.text = tr("HOW TO PLAY — BRIEFING")
	var lines: PackedStringArray = [
		tr("1. SEARCH: Pan/zoom freely, inspect guards & slots, click rooms to plot your route, then press SPACE."),
		tr("2. HEIST: Move up to 3 steps per turn (WASD/Arrows). Click END TURN or press SHIFT to pass your turn. Reinforcements arrive from round 8!"),
		tr("3. LOOT & NOISE: Press E in a slot room (costs 1 move, alerts patrolling guards!)."),
		tr("4. ESCAPE: Reach the EXIT room and press E to bank your loot. Getting caught by a chasing guard ends the run!"),
		tr("5. DEVICES: Cameras watch their whole room (big rooms: spotted again each round) and a nearby area that changes. Motion detectors switch on every other round. Both alert nearby guards."),
		tr("6. LAYERS: [V] Guard vision  ·  [N] Noise sources  ·  [R] Route guide  ·  [ESC] Pause"),
	]
	_briefing_body.text = "\n\n".join(lines)
	_briefing_close.text = tr("GOT IT")


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _on_music_finished() -> void:
	if _music_player != null:
		_music_player.play()


func _on_new_run_pressed() -> void:
	UiSettings.play_confirm()
	RunManager.start_run(get_selected_seed())


func _on_quit_pressed() -> void:
	UiSettings.play_confirm()
	get_tree().quit()
