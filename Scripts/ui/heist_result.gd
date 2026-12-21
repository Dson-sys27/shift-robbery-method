class_name HeistResult
extends CanvasLayer
## Post-heist verdict and breakdown screen shown when escaping via EXIT + E.
## Summarizes stolen loot, accumulated run total and RunLog security errors
## before advancing to Invest / Black Market / next day (GDD 5.1.3, P35, P95 / S36).

signal continued

const COIN_ICON: Texture2D = preload("res://Textures/Icons/icon_coin_purse.png")

var _title_label: Label = null
var _subtitle_label: Label = null
var _loot_label: Label = null
var _penalty_label: Label = null
var _total_label: Label = null
var _sec_header_label: Label = null
var _sec_summary_label: Label = null
var _sec_details_label: Label = null
var _continue_button: Button = null

var _last_day: int = 1
var _last_loot: int = 0
var _last_total: int = 0
var _last_log: RunLog = null


func _ready() -> void:
	layer = 26
	visible = false
	add_to_group("heist_result")
	_build_ui()
	UiSettings.locale_changed.connect(_on_locale_changed)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_on_continue_pressed()
			get_viewport().set_input_as_handled()


func open_result(day: int, heist_loot: int, run_total: int, log: RunLog) -> void:
	_last_day = day
	_last_loot = heist_loot
	_last_total = run_total
	_last_log = log
	_refresh_texts()
	visible = true


func close_result() -> void:
	if not visible:
		return
	visible = false
	continued.emit()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.04, 0.06, 0.8)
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
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_GREEN, 26, 22, 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var top_bar := ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 2)
	top_bar.color = Color(0.32, 0.98, 0.54, 0.60)
	vbox.add_child(top_bar)

	_title_label = UiSettings.make_display_label("", 44, UiSettings.ACCENT_GREEN, 6)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_subtitle_label = UiSettings.make_label("", 16, UiSettings.ACCENT_CYAN, 3)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_subtitle_label)

	var money_panel := PanelContainer.new()
	money_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.08, 0.11, 0.15, 0.95), UiSettings.ACCENT_GOLD, 16, 12, 4))
	vbox.add_child(money_panel)

	var money_hbox := HBoxContainer.new()
	money_hbox.add_theme_constant_override("separation", 14)
	money_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	money_panel.add_child(money_hbox)

	var icon := TextureRect.new()
	icon.texture = COIN_ICON
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	money_hbox.add_child(icon)

	var money_vbox := VBoxContainer.new()
	money_vbox.add_theme_constant_override("separation", 3)
	money_hbox.add_child(money_vbox)

	_loot_label = UiSettings.make_label("", 20, UiSettings.ACCENT_GOLD, 4)
	money_vbox.add_child(_loot_label)

	_penalty_label = UiSettings.make_label("", 15, UiSettings.ACCENT_RED, 3)
	_penalty_label.visible = false
	money_vbox.add_child(_penalty_label)

	_total_label = UiSettings.make_label("", 16, Color(0.88, 0.92, 0.96), 3)
	money_vbox.add_child(_total_label)

	var sec_panel := PanelContainer.new()
	sec_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.08, 0.09, 0.13, 0.95), UiSettings.PANEL_BORDER, 16, 12, 4))
	vbox.add_child(sec_panel)

	var sec_vbox := VBoxContainer.new()
	sec_vbox.add_theme_constant_override("separation", 6)
	sec_panel.add_child(sec_vbox)

	_sec_header_label = UiSettings.make_label("", 17, UiSettings.ACCENT_CYAN, 3)
	sec_vbox.add_child(_sec_header_label)

	_sec_summary_label = UiSettings.make_label("", 16, UiSettings.ACCENT_GREEN, 3)
	sec_vbox.add_child(_sec_summary_label)

	_sec_details_label = UiSettings.make_label("", 15, Color(0.9, 0.86, 0.86), 3)
	_sec_details_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sec_vbox.add_child(_sec_details_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer)

	_continue_button = UiSettings.make_button(
		"",
		20,
		Color(0.11, 0.46, 0.24, 0.98),
		Color(0.16, 0.62, 0.33, 0.99),
		UiSettings.ACCENT_GREEN,
		6)
	_continue_button.custom_minimum_size = Vector2(0, 48)
	_continue_button.pressed.connect(_on_continue_pressed)
	vbox.add_child(_continue_button)


func _refresh_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("HEIST ESCAPED!")
	if RunManager.endless_mode:
		_subtitle_label.text = tr("DAY %d (ENDLESS)  ·  VERDICT: SUCCESS") % _last_day
	elif RunManager.total_days > 0:
		_subtitle_label.text = tr("DAY %d / %d  ·  VERDICT: SUCCESS") % [_last_day, RunManager.total_days]
	else:
		_subtitle_label.text = tr("DAY %d  ·  VERDICT: SUCCESS") % _last_day

	if _last_log != null and _last_log.error_penalty_amount() > 0:
		_loot_label.text = tr("NET BANKED TODAY: +$%d  (GROSS: $%d)") % [_last_log.net_stolen_value(), _last_log.stolen_value]
		_penalty_label.text = tr("SECURITY PENALTY (-%d%%): -$%d") % [_last_log.error_penalty_percent(), _last_log.error_penalty_amount()]
		_penalty_label.visible = true
	else:
		_loot_label.text = tr("LOOT STOLEN TODAY: +$%d") % _last_loot
		_penalty_label.visible = false
	_total_label.text = tr("ACCUMULATED RUN TOTAL: $%d") % _last_total
	_sec_header_label.text = tr("SECURITY REPORT")

	if _last_log == null or _last_log.errors.is_empty():
		_sec_summary_label.text = tr("CLEAN GETAWAY — 0% PENALTY (GHOST)")
		_sec_summary_label.add_theme_color_override("font_color", UiSettings.ACCENT_GREEN)
		_sec_details_label.text = ""
		_sec_details_label.visible = false
	else:
		var err_count := _last_log.errors.size()
		var err_weight := _last_log.total_error_weight()
		_sec_summary_label.text = tr("ERRORS COMMITTED: %d  ·  TOTAL WEIGHT: %.1f") % [err_count, err_weight]
		_sec_summary_label.add_theme_color_override("font_color", UiSettings.ACCENT_RED)
		_sec_details_label.text = _format_error_breakdown(_last_log)
		_sec_details_label.visible = true

	if not RunManager.endless_mode and RunManager.total_days > 0 and _last_day >= RunManager.total_days:
		_continue_button.text = tr("FINISH STREAK [SPACE]")
	else:
		_continue_button.text = tr("CONTINUE [SPACE]")


func _format_error_breakdown(log: RunLog) -> String:
	var counts: Dictionary = {}
	var weights: Dictionary = {}
	for entry in log.errors:
		var key := String(entry.get("id", "unknown"))
		var w := float(entry.get("weight", 0.0))
		counts[key] = int(counts.get(key, 0)) + 1
		weights[key] = float(weights.get(key, 0.0)) + w
	var lines: PackedStringArray = []
	for key: String in counts.keys():
		var c := int(counts[key])
		var total_w := float(weights[key])
		if key == "spotted_close":
			lines.append(tr("• Seen up close: x%d  (+%.1f)") % [c, total_w])
		elif key == "spotted_far":
			lines.append(tr("• Seen from a distance: x%d  (+%.1f)") % [c, total_w])
		elif key == "spotted_camera":
			lines.append(tr("• Seen by a camera: x%d  (+%.1f)") % [c, total_w])
		elif key == "motion_detected":
			lines.append(tr("• Motion detector triggered: x%d  (+%.1f)") % [c, total_w])
		elif key == "pot_broken":
			lines.append(tr("• Broken vase: x%d  (+%.1f)") % [c, total_w])
		else:
			lines.append(tr("• Security incident (%s): x%d  (+%.1f)") % [key, c, total_w])
	return "\n".join(lines)


func _on_locale_changed(_locale: String) -> void:
	if visible:
		_refresh_texts()


func _on_continue_pressed() -> void:
	if not visible:
		return
	UiSettings.play_confirm()
	close_result()
