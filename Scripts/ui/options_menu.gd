class_name OptionsMenu
extends CanvasLayer
## Reusable modal options dialog (language ES/EN, Master/Music/SFX volumes,
## fullscreen toggle) shared by the Main Menu and Pause Menu (GDD 9.3, P61 / S38).

signal closed

var _title_label: Label = null
var _lang_label: Label = null
var _es_button: Button = null
var _en_button: Button = null
var _master_label: Label = null
var _master_slider: HSlider = null
var _master_val_label: Label = null
var _music_label: Label = null
var _music_slider: HSlider = null
var _music_val_label: Label = null
var _sfx_label: Label = null
var _sfx_slider: HSlider = null
var _sfx_val_label: Label = null
var _display_label: Label = null
var _display_button: Button = null
var _close_button: Button = null
var _syncing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 35
	visible = false
	_build_ui()
	UiSettings.locale_changed.connect(_on_locale_changed)
	_sync_controls()
	_refresh_texts()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_ESCAPE:
			UiSettings.play_toggle()
			close_options()
			get_viewport().set_input_as_handled()


func open_options() -> void:
	_sync_controls()
	_refresh_texts()
	visible = true


func close_options() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_CYAN, 24, 20, 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 2)
	top_bar.color = Color(0.28, 0.92, 1.0, 0.55)
	vbox.add_child(top_bar)

	_title_label = UiSettings.make_display_label("", 38, UiSettings.ACCENT_CYAN, 6)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	vbox.add_child(lang_row)

	_lang_label = UiSettings.make_label("", 17, Color(0.88, 0.92, 0.96), 3)
	_lang_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_row.add_child(_lang_label)

	_es_button = UiSettings.make_button("ESPAÑOL", 15)
	_es_button.custom_minimum_size = Vector2(124, 0)
	_es_button.pressed.connect(func() -> void: _on_language_selected("es"))
	lang_row.add_child(_es_button)

	_en_button = UiSettings.make_button("ENGLISH", 15)
	_en_button.custom_minimum_size = Vector2(124, 0)
	_en_button.pressed.connect(func() -> void: _on_language_selected("en"))
	lang_row.add_child(_en_button)

	var master_parts := _make_slider_row(vbox, _on_master_changed)
	_master_label = master_parts[0] as Label
	_master_slider = master_parts[1] as HSlider
	_master_val_label = master_parts[2] as Label

	var music_parts := _make_slider_row(vbox, _on_music_changed)
	_music_label = music_parts[0] as Label
	_music_slider = music_parts[1] as HSlider
	_music_val_label = music_parts[2] as Label

	var sfx_parts := _make_slider_row(vbox, _on_sfx_changed)
	_sfx_label = sfx_parts[0] as Label
	_sfx_slider = sfx_parts[1] as HSlider
	_sfx_val_label = sfx_parts[2] as Label

	var disp_row := HBoxContainer.new()
	disp_row.add_theme_constant_override("separation", 10)
	vbox.add_child(disp_row)

	_display_label = UiSettings.make_label("", 17, Color(0.88, 0.92, 0.96), 3)
	_display_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disp_row.add_child(_display_label)

	_display_button = UiSettings.make_button("", 15)
	_display_button.custom_minimum_size = Vector2(258, 0)
	_display_button.pressed.connect(_on_toggle_fullscreen)
	disp_row.add_child(_display_button)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer)

	_close_button = UiSettings.make_button(
		"",
		18,
		UiSettings.BTN_ACTIVE_BG,
		UiSettings.BTN_HOVER,
		UiSettings.ACCENT_CYAN,
		5)
	_close_button.pressed.connect(_on_close_pressed)
	vbox.add_child(_close_button)


func _make_slider_row(parent: VBoxContainer, callback: Callable) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)

	var lbl := UiSettings.make_label("", 16, Color(0.88, 0.92, 0.96), 3)
	lbl.custom_minimum_size = Vector2(195, 0)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(callback)
	row.add_child(slider)

	var val_lbl := UiSettings.make_label("100%", 16, UiSettings.ACCENT_GOLD, 3)
	val_lbl.custom_minimum_size = Vector2(60, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)
	return [lbl, slider, val_lbl]


func _sync_controls() -> void:
	_syncing = true
	_master_slider.value = roundf(UiSettings.master_volume * 100.0)
	_music_slider.value = roundf(UiSettings.music_volume * 100.0)
	_sfx_slider.value = roundf(UiSettings.sfx_volume * 100.0)
	_master_val_label.text = "%d%%" % roundi(_master_slider.value)
	_music_val_label.text = "%d%%" % roundi(_music_slider.value)
	_sfx_val_label.text = "%d%%" % roundi(_sfx_slider.value)
	_syncing = false
	_refresh_active_buttons()


func _refresh_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("OPTIONS")
	_lang_label.text = tr("LANGUAGE")
	_master_label.text = tr("MASTER VOLUME")
	_music_label.text = tr("MUSIC VOLUME")
	_sfx_label.text = tr("SFX VOLUME")
	_display_label.text = tr("DISPLAY MODE")
	_display_button.text = tr("FULLSCREEN") if UiSettings.fullscreen else tr("WINDOWED")
	_close_button.text = tr("CLOSE [ESC]")
	_refresh_active_buttons()


func _refresh_active_buttons() -> void:
	var is_es: bool = UiSettings.current_locale == "es"
	_es_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if is_es else UiSettings.BTN_BG,
			UiSettings.ACCENT_CYAN if is_es else UiSettings.PANEL_BORDER,
			14, 7, 4, 4))
	_en_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if not is_es else UiSettings.BTN_BG,
			UiSettings.ACCENT_CYAN if not is_es else UiSettings.PANEL_BORDER,
			14, 7, 4, 4))
	_display_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if UiSettings.fullscreen else UiSettings.BTN_BG,
			UiSettings.ACCENT_GOLD if UiSettings.fullscreen else UiSettings.PANEL_BORDER,
			14, 7, 4, 4))


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _on_language_selected(locale: String) -> void:
	UiSettings.play_click()
	UiSettings.set_locale(locale)
	_refresh_texts()


func _on_master_changed(val: float) -> void:
	_master_val_label.text = "%d%%" % roundi(val)
	if _syncing:
		return
	UiSettings.set_master_volume(val / 100.0)


func _on_music_changed(val: float) -> void:
	_music_val_label.text = "%d%%" % roundi(val)
	if _syncing:
		return
	UiSettings.set_music_volume(val / 100.0)


func _on_sfx_changed(val: float) -> void:
	_sfx_val_label.text = "%d%%" % roundi(val)
	if _syncing:
		return
	UiSettings.set_sfx_volume(val / 100.0)
	UiSettings.play_click()


func _on_toggle_fullscreen() -> void:
	UiSettings.play_toggle()
	UiSettings.set_fullscreen(not UiSettings.fullscreen)
	_refresh_texts()


func _on_close_pressed() -> void:
	UiSettings.play_confirm()
	close_options()
