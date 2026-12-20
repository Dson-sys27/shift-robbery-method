extends Control
## Victory / End-of-Run summary screen shown after completing the final day
## of a run (GDD 4.4, 9.1, P85 / S38).

const COIN_ICON: Texture2D = preload("res://Textures/Icons/icon_coin_purse.png")

var _title_label: Label = null
var _subtitle_label: Label = null
var _record_badge: Label = null
var _haul_label: Label = null
var _days_label: Label = null
var _best_label: Label = null
var _seed_label: Label = null
var _play_again_button: Button = null
var _menu_button: Button = null

var _final_money: int = 0
var _completed_days: int = 1
var _total_days: int = 1
var _saved_seed: int = 0
var _is_new_record: bool = false
var _time: float = 0.0


func _ready() -> void:
	if get_tree().paused:
		get_tree().paused = false
	var best_before := HighScore.get_best_money()
	_final_money = maxi(RunManager.money, GameManager.total_bounty)
	_completed_days = maxi(RunManager.day, 1)
	_total_days = maxi(RunManager.total_days, _completed_days)
	_saved_seed = RunManager.run_seed
	var wrote_record := HighScore.submit(_final_money, _completed_days)
	_is_new_record = wrote_record or (_final_money > 0 and _final_money >= best_before and best_before == 0)

	_build_ui()
	UiSettings.locale_changed.connect(_on_locale_changed)
	_refresh_texts()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var rect_size := size
	draw_rect(Rect2(Vector2.ZERO, rect_size), Color(0.04, 0.07, 0.08, 1.0))
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	var border_col := Color(1.0, 0.82, 0.25, 0.35 + 0.2 * pulse)
	draw_rect(Rect2(12, 12, rect_size.x - 24, rect_size.y - 24), border_col, false, 3.0)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_GOLD, 28, 22, 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var icon_box := HBoxContainer.new()
	icon_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(icon_box)

	var coin := TextureRect.new()
	coin.texture = COIN_ICON
	coin.custom_minimum_size = Vector2(40, 40)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_box.add_child(coin)

	_title_label = UiSettings.make_display_label("", 44, UiSettings.ACCENT_GOLD, 6)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_subtitle_label = UiSettings.make_label("", 16, Color(0.86, 0.94, 0.9), 3)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_subtitle_label)

	_record_badge = UiSettings.make_label("", 22, UiSettings.ACCENT_GREEN, 4)
	_record_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record_badge.visible = _is_new_record
	vbox.add_child(_record_badge)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.07, 0.11, 0.13, 0.95), UiSettings.ACCENT_GREEN, 16, 12, 4))
	vbox.add_child(stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats_vbox)

	_haul_label = UiSettings.make_label("", 22, UiSettings.ACCENT_GOLD, 4)
	stats_vbox.add_child(_haul_label)

	_days_label = UiSettings.make_label("", 17, UiSettings.ACCENT_CYAN, 3)
	stats_vbox.add_child(_days_label)

	_best_label = UiSettings.make_label("", 16, UiSettings.ACCENT_GREEN, 3)
	stats_vbox.add_child(_best_label)

	_seed_label = UiSettings.make_label("", 14, Color(0.72, 0.78, 0.84), 3)
	_seed_label.visible = _saved_seed != 0
	stats_vbox.add_child(_seed_label)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_box)

	_play_again_button = UiSettings.make_button(
		"",
		20,
		Color(0.11, 0.46, 0.24, 0.98),
		Color(0.16, 0.62, 0.33, 0.99),
		UiSettings.ACCENT_GREEN,
		6)
	_play_again_button.custom_minimum_size = Vector2(0, 48)
	_play_again_button.pressed.connect(func() -> void:
		UiSettings.play_confirm()
		RunManager.start_run(0))
	btn_box.add_child(_play_again_button)

	_menu_button = UiSettings.make_button("", 17)
	_menu_button.pressed.connect(_on_menu_pressed)
	btn_box.add_child(_menu_button)


func _refresh_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("HEIST STREAK COMPLETE!")
	_subtitle_label.text = tr("You survived every day and walked away with the haul.")
	_record_badge.text = tr("NEW RECORD!")
	_haul_label.text = tr("FINAL HAUL: $%d") % _final_money
	_days_label.text = tr("DAYS COMPLETED: %d / %d") % [_completed_days, _total_days]

	var best_money := HighScore.get_best_money()
	var best_day := HighScore.get_best_day()
	if best_money > 0:
		_best_label.text = tr("BEST RUN: $%d  ·  DAY %d") % [best_money, best_day]
	else:
		_best_label.text = tr("BEST RUN: NONE YET")

	if _saved_seed != 0:
		_seed_label.text = tr("RUN SEED: %d") % _saved_seed

	_play_again_button.text = tr("PLAY AGAIN")
	_menu_button.text = tr("MAIN MENU")


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _on_menu_pressed() -> void:
	UiSettings.play_confirm()
	if RunManager.phase == RunManager.Phase.RUN_END:
		RunManager.advance()
	else:
		RunManager.return_to_menu()
