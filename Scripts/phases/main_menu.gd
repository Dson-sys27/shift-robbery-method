extends Control
## Redesigned Main Menu screen (Bloque 5, GDD 9.1, 12.4, P61 / S38).
## Features a large layered pixel hero logo, sweeping security searchlights,
## persistent HighScore trophy bar, beveled icon buttons, seed chip, quick ES/EN
## toggle, How-to-Play briefing, Options modal and SongMainMenu.mp3.

const OPTIONS_SCENE: PackedScene = preload("res://Scenes/ui/options_menu.tscn")

var _logo_shadow_label: Label = null
var _logo_glow_label: Label = null
var _logo_main_label: Label = null
var _record_label: Label = null
var _record_sep: Label = null
var _record_day_label: Label = null
var _bottom_hint_label: Label = null
var _seed_label: Label = null
var _seed_chip: PanelContainer = null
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
	if _logo_glow_label != null:
		var glow_a := 0.24 + 0.16 * (0.5 + 0.5 * sin(_time * 2.2))
		_logo_glow_label.modulate = Color(1.0, 1.0, 1.0, glow_a)
	if _new_run_button != null and not _new_run_button.is_hovered():
		var pulse := 0.5 + 0.5 * sin(_time * 2.6)
		var border_col := UiSettings.ACCENT_GREEN.lerp(UiSettings.ACCENT_GOLD, pulse * 0.28)
		_new_run_button.add_theme_stylebox_override(
			"normal",
			UiSettings.make_button_style(Color(0.10, 0.48, 0.25, 0.98), border_col, 16, 8, 8, 6))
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
		elif key_event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			var briefing_open := _briefing_backdrop != null and _briefing_backdrop.visible
			var editing_seed := _seed_input != null and _seed_input.has_focus()
			if not briefing_open and not editing_seed:
				_on_new_run_pressed()
				get_viewport().set_input_as_handled()


func _draw() -> void:
	var s := size
	# Multi-band vertical heist noir gradient
	var bands := 12
	var top_col := Color(0.025, 0.036, 0.068, 1.0)
	var mid_col := Color(0.055, 0.088, 0.145, 1.0)
	var bot_col := Color(0.025, 0.038, 0.066, 1.0)
	for i in range(bands):
		var t0 := float(i) / float(bands)
		var t_mid := (float(i) + 0.5) / float(bands)
		var col := top_col.lerp(mid_col, t_mid * 2.0) if t_mid < 0.5 else mid_col.lerp(bot_col, (t_mid - 0.5) * 2.0)
		draw_rect(Rect2(0.0, t0 * s.y, s.x, (s.y / float(bands)) + 1.0), col)

	# Blueprint tactical grid with crosshair intersections
	var step := 36.0
	var drift := fmod(_time * 8.0, step)
	var grid_col := Color(0.18, 0.36, 0.5, 0.13)
	var cross_col := Color(0.32, 0.72, 0.9, 0.22)
	var col_idx := 0
	var x := -step + drift
	while x < s.x + step:
		draw_line(Vector2(x, 0), Vector2(x, s.y), grid_col, 1.0)
		if col_idx % 3 == 0:
			var row_idx := 0
			var y_c := -step + drift * 0.55
			while y_c < s.y + step:
				if row_idx % 3 == 0:
					draw_line(Vector2(x - 4.0, y_c), Vector2(x + 4.0, y_c), cross_col, 1.0)
					draw_line(Vector2(x, y_c - 4.0), Vector2(x, y_c + 4.0), cross_col, 1.0)
				y_c += step
				row_idx += 1
		x += step
		col_idx += 1
	var y := -step + drift * 0.55
	while y < s.y + step:
		draw_line(Vector2(0, y), Vector2(s.x, y), grid_col, 1.0)
		y += step

	# Subtle architectural casino floorplan watermarks on left & right flanks
	_draw_blueprint_watermark(s)

	# Soft dual-layered sweeping security searchlights
	var sweep1 := sin(_time * 0.62) * 0.22
	var origin1 := Vector2(s.x * 0.10, -34.0)
	var aim1 := Vector2(s.x * (0.44 + sweep1), s.y + 44.0)
	draw_colored_polygon(PackedVector2Array([origin1, aim1 + Vector2(-190.0, 0.0), aim1 + Vector2(190.0, 0.0)]), Color(0.22, 0.80, 0.98, 0.028))
	draw_colored_polygon(PackedVector2Array([origin1, aim1 + Vector2(-95.0, 0.0), aim1 + Vector2(95.0, 0.0)]), Color(0.28, 0.90, 1.0, 0.042))

	var sweep2 := cos(_time * 0.48) * 0.20
	var origin2 := Vector2(s.x * 0.90, -34.0)
	var aim2 := Vector2(s.x * (0.56 + sweep2), s.y + 44.0)
	draw_colored_polygon(PackedVector2Array([origin2, aim2 + Vector2(-175.0, 0.0), aim2 + Vector2(175.0, 0.0)]), Color(1.0, 0.80, 0.24, 0.024))
	draw_colored_polygon(PackedVector2Array([origin2, aim2 + Vector2(-85.0, 0.0), aim2 + Vector2(85.0, 0.0)]), Color(1.0, 0.84, 0.30, 0.036))

	# Floating gold & cyan pixel dust motes with sinusoidal horizontal sway
	for sp in _sparks:
		var sway := sin(_time * 1.1 + float(sp["phase"])) * 0.006
		var px: float = (float(sp["x"]) + sway) * s.x
		var py: float = float(sp["y"]) * s.y
		var sz: float = float(sp["size"])
		var alpha := (0.22 + 0.34 * sin(_time * 2.4 + float(sp["phase"])))
		var col: Color = Color(1.0, 0.84, 0.3, alpha) if bool(sp["gold"]) else Color(0.3, 0.9, 1.0, alpha * 0.85)
		draw_rect(Rect2(px, py, sz, sz), col)

	# Subtle dark side/edge vignettes so the central console pops
	draw_rect(Rect2(0.0, 0.0, s.x, 42.0), Color(0.01, 0.015, 0.03, 0.32))
	draw_rect(Rect2(0.0, s.y - 42.0, s.x, 42.0), Color(0.01, 0.015, 0.03, 0.36))

	# Outer CCTV frame + corner brackets with tick accents
	var pad := 14.0
	var br_len := 30.0
	var frame_col := Color(0.24, 0.48, 0.64, 0.26)
	draw_rect(Rect2(pad, pad, s.x - pad * 2.0, s.y - pad * 2.0), frame_col, false, 1.5)

	var corner_col := Color(0.3, 0.92, 1.0, 0.78)
	draw_line(Vector2(pad, pad), Vector2(pad + br_len, pad), corner_col, 3.0)
	draw_line(Vector2(pad, pad), Vector2(pad, pad + br_len), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad - br_len, pad), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad, pad + br_len), corner_col, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad + br_len, s.y - pad), corner_col, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad, s.y - pad - br_len), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad - br_len, s.y - pad), corner_col, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad, s.y - pad - br_len), corner_col, 3.0)

	var gold_tick := Color(1.0, 0.82, 0.24, 0.55)
	draw_rect(Rect2(pad + 6.0, pad + 6.0, 4.0, 4.0), gold_tick)
	draw_rect(Rect2(s.x - pad - 10.0, pad + 6.0, 4.0, 4.0), gold_tick)
	draw_rect(Rect2(pad + 6.0, s.y - pad - 10.0, 4.0, 4.0), gold_tick)
	draw_rect(Rect2(s.x - pad - 10.0, s.y - pad - 10.0, 4.0, 4.0), gold_tick)

	# Blinking security camera REC indicator top-left
	var blink := 0.35 + 0.65 * maxf(sin(_time * 3.4), 0.0)
	draw_circle(Vector2(36.0, 34.0), 4.5, Color(1.0, 0.24, 0.22, blink))
	var fnt: Font = UiSettings.get_bold_font()
	draw_string(fnt, Vector2(48.0, 39.0), "REC  CAM-01 // CASINO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.68, 0.86, 0.96, 0.85))


func _draw_blueprint_watermark(s: Vector2) -> void:
	var wall_col := Color(0.28, 0.66, 0.86, 0.14)
	var fill_col := Color(0.14, 0.32, 0.46, 0.08)
	var route_col := Color(0.30, 0.92, 1.0, 0.16)
	var dot_col := Color(1.0, 0.82, 0.26, 0.20)
	# Left flank blueprint rooms
	var l1 := Rect2(44.0, 120.0, 118.0, 96.0)
	var l2 := Rect2(182.0, 120.0, 76.0, 96.0)
	var l3 := Rect2(44.0, 238.0, 92.0, 130.0)
	var l4 := Rect2(156.0, 260.0, 102.0, 108.0)
	for r: Rect2 in [l1, l2, l3, l4]:
		draw_rect(r, fill_col)
		draw_rect(r, wall_col, false, 1.5)
	draw_line(l1.get_center(), Vector2(l2.position.x + 10.0, l1.get_center().y), wall_col, 2.0)
	draw_line(l3.get_center(), Vector2(l4.position.x + 12.0, l4.get_center().y), wall_col, 2.0)
	# Animated dashed route on left floorplan
	var wp_l := PackedVector2Array([Vector2(90.0, 340.0), Vector2(90.0, 304.0), Vector2(204.0, 304.0), Vector2(204.0, 168.0), Vector2(102.0, 168.0)])
	for i in range(wp_l.size() - 1):
		draw_dashed_line(wp_l[i], wp_l[i + 1], route_col, 2.0, 7.0)
	for p: Vector2 in wp_l:
		draw_circle(p, 3.0, dot_col)

	# Right flank blueprint rooms (mirrored 44px margin) + subtle pulsing camera cone
	var rx := s.x - 44.0 - 214.0
	var r1 := Rect2(rx, 140.0, 110.0, 110.0)
	var r2 := Rect2(rx + 126.0, 140.0, 88.0, 86.0)
	var r3 := Rect2(rx + 32.0, 272.0, 182.0, 118.0)
	for r: Rect2 in [r1, r2, r3]:
		draw_rect(r, fill_col)
		draw_rect(r, wall_col, false, 1.5)
	var cam_pos := Vector2(r3.end.x - 10.0, r3.position.y + 10.0)
	var cam_ang := 2.45 + sin(_time * 0.9) * 0.25
	var c_dir1 := Vector2(cos(cam_ang - 0.28), sin(cam_ang - 0.28)) * 92.0
	var c_dir2 := Vector2(cos(cam_ang + 0.28), sin(cam_ang + 0.28)) * 92.0
	draw_colored_polygon(PackedVector2Array([cam_pos, cam_pos + c_dir1, cam_pos + c_dir2]), Color(1.0, 0.28, 0.26, 0.085))
	draw_circle(cam_pos, 3.5, Color(1.0, 0.30, 0.28, 0.26))
	var wp_r := PackedVector2Array([Vector2(rx + 175.0, 182.0), Vector2(rx + 56.0, 182.0), Vector2(rx + 56.0, 330.0), Vector2(rx + 148.0, 330.0)])
	for i in range(wp_r.size() - 1):
		draw_dashed_line(wp_r[i], wp_r[i + 1], route_col, 2.0, 7.0)
	for p: Vector2 in wp_r:
		draw_circle(p, 3.0, dot_col)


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

	# Centered main menu column (vertically balanced between top border & bottom pill)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 12
	center.offset_bottom = -44
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var main_vbox := VBoxContainer.new()
	main_vbox.custom_minimum_size = Vector2(540, 0)
	main_vbox.add_theme_constant_override("separation", 14)
	main_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(main_vbox)

	# --- HERO TITLE BLOCK (clean centered SHIFT ROBBERY METHOD, no icons) ---
	var hero_box := VBoxContainer.new()
	hero_box.add_theme_constant_override("separation", 2)
	hero_box.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(hero_box)

	var logo_holder := Control.new()
	logo_holder.custom_minimum_size = Vector2(540, 146)
	logo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(logo_holder)

	# Deep pixel drop-shadow layer behind SHIFT
	_logo_shadow_label = UiSettings.make_display_label("SHIFT", 184, Color(0.05, 0.20, 0.34, 0.96), 14)
	_logo_shadow_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_shadow_label.offset_left = 7
	_logo_shadow_label.offset_top = 7
	_logo_shadow_label.offset_right = 7
	_logo_shadow_label.offset_bottom = 7
	_logo_shadow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_shadow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_holder.add_child(_logo_shadow_label)

	# Soft pulsing cyan aura behind foreground SHIFT letters
	_logo_glow_label = UiSettings.make_display_label("SHIFT", 184, Color(0.32, 0.95, 1.0, 0.85), 22)
	_logo_glow_label.add_theme_color_override("font_outline_color", Color(0.18, 0.82, 1.0, 0.52))
	_logo_glow_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_glow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_glow_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_logo_glow_label.modulate = Color(1.0, 1.0, 1.0, 0.32)
	logo_holder.add_child(_logo_glow_label)

	_logo_main_label = UiSettings.make_display_label("SHIFT", 184, UiSettings.ACCENT_CYAN, 12)
	_logo_main_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_logo_main_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_logo_main_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo_holder.add_child(_logo_main_label)

	# Completing the full title: ROBBERY METHOD flanked by thin gold hairlines
	var title_sub_row := HBoxContainer.new()
	title_sub_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_sub_row.add_theme_constant_override("separation", 14)
	hero_box.add_child(title_sub_row)

	var left_rule := ColorRect.new()
	left_rule.custom_minimum_size = Vector2(64, 2)
	left_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_rule.color = Color(1.0, 0.82, 0.24, 0.65)
	title_sub_row.add_child(left_rule)

	var title_sub_label := UiSettings.make_display_label("ROBBERY METHOD", 38, UiSettings.ACCENT_GOLD, 5)
	title_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_sub_row.add_child(title_sub_label)

	var right_rule := ColorRect.new()
	right_rule.custom_minimum_size = Vector2(64, 2)
	right_rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_rule.color = Color(1.0, 0.82, 0.24, 0.65)
	title_sub_row.add_child(right_rule)

	# --- HIGH SCORE TROPHY BAR (pure clean centered text, no icons) ---
	var record_card := PanelContainer.new()
	record_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.08, 0.11, 0.16, 0.94), Color(1.0, 0.82, 0.24, 0.78), 16, 8, 4))
	main_vbox.add_child(record_card)

	var record_hbox := HBoxContainer.new()
	record_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	record_hbox.add_theme_constant_override("separation", 12)
	record_card.add_child(record_hbox)

	_record_label = UiSettings.make_label("", 17, UiSettings.ACCENT_GOLD, 3)
	_record_label.add_theme_font_override("font", UiSettings.get_bold_font())
	record_hbox.add_child(_record_label)

	_record_sep = UiSettings.make_label("|", 16, Color(1.0, 0.82, 0.24, 0.45), 2)
	record_hbox.add_child(_record_sep)

	_record_day_label = UiSettings.make_label("", 17, UiSettings.ACCENT_CYAN, 3)
	_record_day_label.add_theme_font_override("font", UiSettings.get_bold_font())
	record_hbox.add_child(_record_day_label)

	# --- STYLED COMMAND CONSOLE ---
	var menu_card := PanelContainer.new()
	menu_card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.05, 0.07, 0.11, 0.95), UiSettings.PANEL_BORDER, 20, 18, 6))
	main_vbox.add_child(menu_card)

	var console_vbox := VBoxContainer.new()
	console_vbox.add_theme_constant_override("separation", 12)
	menu_card.add_child(console_vbox)

	# Thin glowing accent bar at top of console
	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 2)
	top_bar.color = Color(0.28, 0.92, 1.0, 0.55)
	console_vbox.add_child(top_bar)

	# Primary Hero Button: NEW RUN (big emerald beveled button, dead-centered text)
	_new_run_button = _make_styled_button(
		23,
		Color(0.10, 0.48, 0.25, 0.98),
		Color(0.16, 0.66, 0.35, 0.99),
		UiSettings.ACCENT_GREEN,
		8,
		6)
	_new_run_button.custom_minimum_size = Vector2(0, 58)
	_new_run_button.pressed.connect(_on_new_run_pressed)
	console_vbox.add_child(_new_run_button)

	# 2-column tactical row: HOW TO PLAY (cyan) | OPTIONS (gold)
	var mid_row := HBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 10)
	console_vbox.add_child(mid_row)

	_how_button = _make_styled_button(
		16,
		Color(0.09, 0.16, 0.24, 0.97),
		Color(0.14, 0.26, 0.38, 0.99),
		UiSettings.ACCENT_CYAN,
		5,
		4)
	_how_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_how_button.custom_minimum_size = Vector2(0, 44)
	_how_button.pressed.connect(func() -> void:
		UiSettings.play_click()
		_set_briefing_visible(true))
	mid_row.add_child(_how_button)

	_options_button = _make_styled_button(
		16,
		Color(0.16, 0.14, 0.08, 0.97),
		Color(0.24, 0.20, 0.11, 0.99),
		UiSettings.ACCENT_GOLD,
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

	_seed_chip = PanelContainer.new()
	_seed_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_chip.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.04, 0.06, 0.09, 0.95), Color(0.24, 0.36, 0.48, 0.8), 12, 6, 3))
	bottom_row.add_child(_seed_chip)

	var seed_hbox := HBoxContainer.new()
	seed_hbox.add_theme_constant_override("separation", 8)
	seed_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_seed_chip.add_child(seed_hbox)

	_seed_label = UiSettings.make_label("", 15, Color(0.80, 0.88, 0.96), 3)
	seed_hbox.add_child(_seed_label)

	_seed_input = LineEdit.new()
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.max_length = 16
	_seed_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_input.add_theme_font_override("font", UiSettings.get_ui_font())
	_seed_input.add_theme_font_size_override("font_size", 18)
	_seed_input.add_theme_color_override("font_color", UiSettings.ACCENT_CYAN)
	_seed_input.add_theme_color_override("font_placeholder_color", Color(0.64, 0.74, 0.86))
	var empty_box := StyleBoxEmpty.new()
	_seed_input.add_theme_stylebox_override("normal", empty_box)
	_seed_input.add_theme_stylebox_override("focus", empty_box)
	_seed_input.focus_entered.connect(func() -> void:
		_seed_chip.add_theme_stylebox_override(
			"panel",
			UiSettings.make_panel_style(Color(0.05, 0.08, 0.13, 0.98), UiSettings.ACCENT_CYAN, 12, 6, 3)))
	_seed_input.focus_exited.connect(func() -> void:
		_seed_chip.add_theme_stylebox_override(
			"panel",
			UiSettings.make_panel_style(Color(0.04, 0.06, 0.09, 0.95), Color(0.24, 0.36, 0.48, 0.8), 12, 6, 3)))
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

	# Bottom centered crisp keybind pill
	var bottom_pill := PanelContainer.new()
	bottom_pill.anchor_left = 0.5
	bottom_pill.anchor_right = 0.5
	bottom_pill.anchor_top = 1.0
	bottom_pill.anchor_bottom = 1.0
	bottom_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom_pill.offset_bottom = -20
	bottom_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_pill.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.05, 0.07, 0.12, 0.90), Color(1.0, 0.82, 0.24, 0.55), 18, 5, 3))
	add_child(bottom_pill)

	_bottom_hint_label = UiSettings.make_label("", 14, UiSettings.ACCENT_GOLD, 3)
	_bottom_hint_label.add_theme_font_override("font", UiSettings.get_bold_font())
	_bottom_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom_pill.add_child(_bottom_hint_label)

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


func _make_styled_button(font_size: int, bg: Color, hover: Color,
		border: Color, left_accent: int, bottom_bevel: int) -> Button:
	var btn := UiSettings.make_button("", font_size, bg, hover, border, left_accent)
	var hover_border := border.lightened(0.24)
	btn.add_theme_stylebox_override("normal", UiSettings.make_button_style(bg, border, 16, 8, left_accent, bottom_bevel))
	btn.add_theme_stylebox_override("hover", UiSettings.make_button_style(hover, hover_border, 16, 8, left_accent + 2, bottom_bevel))
	btn.add_theme_stylebox_override("pressed", UiSettings.make_button_style(bg.darkened(0.16), hover_border, 16, 9, left_accent + 2, 2))
	return btn


func _set_briefing_visible(open: bool) -> void:
	if _briefing_backdrop != null:
		_briefing_backdrop.visible = open


func _refresh_texts() -> void:
	if _record_label == null:
		return

	var best_money := HighScore.get_best_money()
	var best_day := HighScore.get_best_day()
	if best_money > 0:
		_record_label.text = tr("BEST RUN: $%d") % best_money
		_record_sep.visible = true
		_record_day_label.visible = true
		_record_day_label.text = tr("DAY %d") % best_day
	else:
		_record_label.text = tr("BEST RUN: NONE YET")
		_record_sep.visible = false
		_record_day_label.visible = false

	if _bottom_hint_label != null:
		_bottom_hint_label.text = tr("PRESS ENTER TO START")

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
	_briefing_body.text = UiSettings.get_briefing_text()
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
