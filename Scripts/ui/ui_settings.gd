extends Node
## Autoload owning UI settings persistence (language, audio buses, display mode),
## legible pixel typography (Pixelify Sans + Jersey 10) and beveled tactical UI
## styling helpers for all Bloque 5 menus and HUDs (S38, S39).

signal locale_changed(new_locale: String)
signal settings_changed

const SAVE_PATH := "user://settings.cfg"
const SECTION := "ui"
const FONT: FontFile = preload("res://Fonts/Jersey25/Jersey25-Regular.ttf")
const BOLD_FONT: FontFile = preload("res://Fonts/Jersey25/Jersey25-Regular.ttf")
const DISPLAY_FONT: FontFile = preload("res://Fonts/Jersey10/Jersey10-Regular.ttf")
const UI_FONT_SCALE: float = 1.18
const SFX_CLICK: AudioStream = preload("res://Sounds/Effects/UI_2/click1.ogg")
const SFX_TOGGLE: AudioStream = preload("res://Sounds/Effects/UI_2/switch2.ogg")
const SFX_CONFIRM: AudioStream = preload("res://Sounds/Effects/UI_2/mouseclick1.ogg")

const PANEL_BG := Color(0.06, 0.08, 0.12, 0.92)
const PANEL_BG_DARK := Color(0.04, 0.05, 0.09, 0.96)
const PANEL_BORDER := Color(0.28, 0.44, 0.58, 0.9)
const BTN_BG := Color(0.1, 0.14, 0.2, 0.96)
const BTN_HOVER := Color(0.16, 0.23, 0.33, 0.98)
const BTN_ACTIVE_BG := Color(0.12, 0.3, 0.38, 0.98)
const ACCENT_CYAN := Color(0.28, 0.92, 1.0, 0.98)
const ACCENT_GREEN := Color(0.32, 0.98, 0.54, 0.98)
const ACCENT_GOLD := Color(1.0, 0.82, 0.24, 0.98)
const ACCENT_RED := Color(1.0, 0.28, 0.26, 0.98)

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"

var current_locale: String = "en"
var master_volume: float = 0.85
var music_volume: float = 0.80
var sfx_volume: float = 0.85
var fullscreen: bool = false

var ui_font: Font = null
var _sfx_player: AudioStreamPlayer = null
var _hover_player: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_font = FONT
	_ensure_audio_buses()
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "GlobalUiSfx"
	_sfx_player.bus = BUS_SFX
	_sfx_player.volume_db = -8.0
	add_child(_sfx_player)
	_hover_player = AudioStreamPlayer.new()
	_hover_player.name = "GlobalUiHoverSfx"
	_hover_player.bus = BUS_SFX
	_hover_player.volume_db = -18.0
	_hover_player.pitch_scale = 1.25
	add_child(_hover_player)
	load_settings()


func _exit_tree() -> void:
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
	if _hover_player != null:
		_hover_player.stop()
		_hover_player.stream = null


func get_ui_font() -> Font:
	return ui_font if ui_font != null else FONT


func get_bold_font() -> Font:
	return BOLD_FONT


## Loads user settings from disk, auto-detecting system language on first run.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	var default_locale := _detect_system_locale()
	if err == OK:
		current_locale = str(cfg.get_value(SECTION, "locale", default_locale))
		master_volume = clampf(float(cfg.get_value(SECTION, "master_volume", 0.85)), 0.0, 1.0)
		music_volume = clampf(float(cfg.get_value(SECTION, "music_volume", 0.80)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value(SECTION, "sfx_volume", 0.85)), 0.0, 1.0)
		fullscreen = bool(cfg.get_value(SECTION, "fullscreen", false))
	else:
		current_locale = default_locale
	if current_locale != "es" and current_locale != "en":
		current_locale = default_locale
	_apply_all()


## Persists current UI settings to user://settings.cfg.
func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "locale", current_locale)
	cfg.set_value(SECTION, "master_volume", master_volume)
	cfg.set_value(SECTION, "music_volume", music_volume)
	cfg.set_value(SECTION, "sfx_volume", sfx_volume)
	cfg.set_value(SECTION, "fullscreen", fullscreen)
	cfg.save(SAVE_PATH)


## Switches active language ("es" or "en") and notifies all open screens live.
func set_locale(new_locale: String) -> void:
	var normalized := "es" if new_locale.begins_with("es") else "en"
	var changed := normalized != current_locale or TranslationServer.get_locale() != normalized
	current_locale = normalized
	TranslationServer.set_locale(current_locale)
	save_settings()
	if changed:
		locale_changed.emit(current_locale)
		settings_changed.emit()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MASTER, master_volume)
	save_settings()
	settings_changed.emit()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MUSIC, music_volume)
	save_settings()
	settings_changed.emit()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_SFX, sfx_volume)
	save_settings()
	settings_changed.emit()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_display_mode()
	save_settings()
	settings_changed.emit()


func play_click() -> void:
	_play(SFX_CLICK)


func play_toggle() -> void:
	_play(SFX_TOGGLE)


func play_confirm() -> void:
	_play(SFX_CONFIRM)


func play_hover() -> void:
	if _hover_player != null and SFX_CLICK != null:
		_hover_player.stream = SFX_CLICK
		_hover_player.play()


func make_panel_style(bg: Color = PANEL_BG, border: Color = PANEL_BORDER, margin_h: int = 12,
		margin_v: int = 8, bottom_bevel: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = maxi(bottom_bevel, 2)
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style


func make_button_style(bg: Color, border: Color, margin_h: int = 14, margin_v: int = 7,
		left_accent: int = 5, bottom_bevel: int = 4) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = left_accent
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = bottom_bevel
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = margin_h
	style.content_margin_right = margin_h
	style.content_margin_top = margin_v
	style.content_margin_bottom = margin_v
	return style


func make_label(text: String, font_size: int = 18, color: Color = Color.WHITE,
		outline: int = 4, use_display_font: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	var effective_size := font_size if use_display_font else roundi(float(font_size) * UI_FONT_SCALE)
	label.add_theme_font_override("font", DISPLAY_FONT if use_display_font else get_ui_font())
	label.add_theme_font_size_override("font_size", effective_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.96))
	label.add_theme_constant_override("outline_size", outline)
	return label


func make_display_label(text: String, font_size: int = 44, color: Color = ACCENT_CYAN,
		outline: int = 6) -> Label:
	return make_label(text, font_size, color, outline, true)


func make_button(text: String, font_size: int = 17, bg: Color = BTN_BG,
		hover: Color = BTN_HOVER, border: Color = PANEL_BORDER, left_accent: int = 4) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", get_bold_font())
	btn.add_theme_font_size_override("font_size", roundi(float(font_size) * UI_FONT_SCALE))
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", ACCENT_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.54, 0.6))
	btn.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.92))
	btn.add_theme_constant_override("outline_size", 3)
	var hover_border := border.lightened(0.22)
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border, 14, 7, left_accent, 4))
	btn.add_theme_stylebox_override("hover", make_button_style(hover, hover_border, 14, 7, left_accent + 1, 4))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.15), hover_border, 14, 8, left_accent + 1, 2))
	btn.add_theme_stylebox_override(
		"disabled",
		make_button_style(Color(bg, 0.45), Color(border, 0.35), 14, 7, 2, 2))
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			play_hover())
	return btn


func _detect_system_locale() -> String:
	var sys := OS.get_locale_language().to_lower()
	return "es" if sys.begins_with("es") else "en"


func _ensure_audio_buses() -> void:
	for bus_name: StringName in [BUS_MUSIC, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, String(bus_name))
			AudioServer.set_bus_send(idx, BUS_MASTER)


func _apply_all() -> void:
	TranslationServer.set_locale(current_locale)
	_apply_bus_volume(BUS_MASTER, master_volume)
	_apply_bus_volume(BUS_MUSIC, music_volume)
	_apply_bus_volume(BUS_SFX, sfx_volume)
	_apply_display_mode()


func _apply_bus_volume(bus_name: StringName, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	if linear <= 0.001:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -60.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))


func _apply_display_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target:
		DisplayServer.window_set_mode(target)


func _play(stream: AudioStream) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()


## How-to-play text in the current language, shared by the main and pause menus.
func get_briefing_text() -> String:
	var lines: PackedStringArray = [
		tr("1. SEARCH: Pan/zoom freely, inspect guards, cameras & loot, click rooms to plot your route, then press SPACE."),
		tr("2. HEIST: Move up to 3 steps per turn (WASD/Arrows). Click END TURN or press SHIFT to pass. Reinforcements arrive from round 10-12 depending on the day!"),
		tr("3. LOOT: Opening the Vault Safe is MANDATORY to exit ([E] 2T silent or [F] loud). Gold Pallets ([E], 1 move) & Slot Machines ([E], from day 3) are bonus."),
		tr("4. GADGETS: Spend your loot in the Black Market between days (up to 3 slots). Trigger gadgets during your turn via HUD click or keys [1]-[3]."),
		tr("5. ERRORS: Being spotted or triggering alarms adds a -5% loot penalty per 1.0 weight (capped at -35%). Cameras, arches & vases (day 3+) alert guards."),
		tr("6. GOAL: Survive 15 days to win (then start over or push Endless!). Layers: [V] Vision  ·  [N] Noise  ·  [R] Route  ·  [ESC] Pause"),
	]
	return "\n\n".join(lines)
