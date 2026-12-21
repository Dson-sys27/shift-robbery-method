extends Control
## Game Over screen displayed after a guard captures the player (GDD 4.4, 9.1 / S38).
## Submits any banked run money to HighScore and lets the player start a fresh
## run, retry the same seed or return to the Main Menu.

var _title_label: Label = null
var _subtitle_label: Label = null
var _record_badge: Label = null
var _day_label: Label = null
var _banked_label: Label = null
var _lost_label: Label = null
var _errors_label: Label = null
var _best_label: Label = null
var _seed_label: Label = null
var _new_run_button: Button = null
var _retry_button: Button = null
var _menu_button: Button = null

var _reached_day: int = 1
var _total_days: int = 0
var _banked_money: int = 0
var _lost_loot: int = 0
var _err_count: int = 0
var _err_weight: float = 0.0
var _saved_seed: int = 0
var _is_new_record: bool = false
var _time: float = 0.0


func _ready() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_reached_day = maxi(RunManager.day, GameManager.get_current_day())
	_total_days = RunManager.total_days
	_lost_loot = maxi(GameManager.bounty, RunManager.run_log.stolen_value)
	var streak_banked := maxi(GameManager.total_bounty - GameManager.bounty, 0)
	_banked_money = RunManager.money if RunManager.total_days > 0 else streak_banked
	_err_count = RunManager.run_log.errors.size()
	_err_weight = RunManager.run_log.total_error_weight()
	_saved_seed = RunManager.run_seed
	_is_new_record = HighScore.submit(_banked_money, _reached_day)

	_build_ui()
	UiSettings.locale_changed.connect(_on_locale_changed)
	_refresh_texts()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	var bands := 10
	var top_col := Color(0.055, 0.020, 0.028, 1.0)
	var mid_col := Color(0.095, 0.032, 0.042, 1.0)
	var bot_col := Color(0.045, 0.018, 0.025, 1.0)
	for i in range(bands):
		var t0 := float(i) / float(bands)
		var t_mid := (float(i) + 0.5) / float(bands)
		var col := top_col.lerp(mid_col, t_mid * 2.0) if t_mid < 0.5 else mid_col.lerp(bot_col, (t_mid - 0.5) * 2.0)
		draw_rect(Rect2(0.0, t0 * s.y, s.x, (s.y / float(bands)) + 1.0), col)

	var step := 36.0
	var drift := fmod(_time * 6.0, step)
	var grid_col := Color(0.55, 0.16, 0.18, 0.12)
	var x := -step + drift
	while x < s.x + step:
		draw_line(Vector2(x, 0), Vector2(x, s.y), grid_col, 1.0)
		x += step
	var y := -step + drift * 0.5
	while y < s.y + step:
		draw_line(Vector2(0, y), Vector2(s.x, y), grid_col, 1.0)
		y += step

	var sweep := sin(_time * 0.75) * 0.24
	var origin1 := Vector2(s.x * 0.14, -30.0)
	var aim1 := Vector2(s.x * (0.48 + sweep), s.y + 40.0)
	draw_colored_polygon(PackedVector2Array([origin1, aim1 + Vector2(-150.0, 0.0), aim1 + Vector2(150.0, 0.0)]), Color(1.0, 0.18, 0.18, 0.055))
	var origin2 := Vector2(s.x * 0.86, -30.0)
	var aim2 := Vector2(s.x * (0.52 - sweep), s.y + 40.0)
	draw_colored_polygon(PackedVector2Array([origin2, aim2 + Vector2(-140.0, 0.0), aim2 + Vector2(140.0, 0.0)]), Color(1.0, 0.26, 0.22, 0.042))

	var pad := 12.0
	var br := 28.0
	var pulse := 0.5 + 0.5 * sin(_time * 2.5)
	draw_rect(Rect2(pad, pad, s.x - pad * 2.0, s.y - pad * 2.0), Color(0.85, 0.18, 0.18, 0.24 + 0.16 * pulse), false, 1.5)
	var c := Color(1.0, 0.28, 0.26, 0.72 + 0.2 * pulse)
	draw_line(Vector2(pad, pad), Vector2(pad + br, pad), c, 3.0)
	draw_line(Vector2(pad, pad), Vector2(pad, pad + br), c, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad - br, pad), c, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad, pad + br), c, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad + br, s.y - pad), c, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad, s.y - pad - br), c, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad - br, s.y - pad), c, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad, s.y - pad - br), c, 3.0)


func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_RED, 28, 22, 5))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	_title_label = UiSettings.make_display_label("", 44, UiSettings.ACCENT_RED, 6)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	_subtitle_label = UiSettings.make_label("", 16, Color(0.9, 0.78, 0.78), 3)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_subtitle_label)

	_record_badge = UiSettings.make_label("", 19, UiSettings.ACCENT_GOLD, 4)
	_record_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record_badge.visible = _is_new_record
	vbox.add_child(_record_badge)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.1, 0.06, 0.08, 0.95), Color(0.56, 0.24, 0.26, 0.8), 16, 12, 4))
	vbox.add_child(stats_panel)

	var stats_vbox := VBoxContainer.new()
	stats_vbox.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats_vbox)

	_day_label = UiSettings.make_label("", 17, UiSettings.ACCENT_CYAN, 3)
	stats_vbox.add_child(_day_label)

	_banked_label = UiSettings.make_label("", 17, UiSettings.ACCENT_GOLD, 3)
	stats_vbox.add_child(_banked_label)

	_lost_label = UiSettings.make_label("", 16, UiSettings.ACCENT_RED, 3)
	stats_vbox.add_child(_lost_label)

	_errors_label = UiSettings.make_label("", 16, Color(0.9, 0.84, 0.84), 3)
	stats_vbox.add_child(_errors_label)

	_best_label = UiSettings.make_label("", 16, UiSettings.ACCENT_GREEN, 3)
	stats_vbox.add_child(_best_label)

	_seed_label = UiSettings.make_label("", 14, Color(0.7, 0.76, 0.82), 3)
	_seed_label.visible = _saved_seed != 0
	stats_vbox.add_child(_seed_label)

	var btn_box := VBoxContainer.new()
	btn_box.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_box)

	_new_run_button = UiSettings.make_button(
		"",
		20,
		Color(0.11, 0.46, 0.24, 0.98),
		Color(0.16, 0.62, 0.33, 0.99),
		UiSettings.ACCENT_GREEN,
		6)
	_new_run_button.custom_minimum_size = Vector2(0, 48)
	_new_run_button.pressed.connect(func() -> void:
		UiSettings.play_confirm()
		RunManager.start_run(0))
	btn_box.add_child(_new_run_button)

	_retry_button = UiSettings.make_button("", 17)
	_retry_button.visible = _saved_seed != 0
	_retry_button.pressed.connect(func() -> void:
		UiSettings.play_confirm()
		RunManager.start_run(_saved_seed))
	btn_box.add_child(_retry_button)

	_menu_button = UiSettings.make_button("", 17)
	_menu_button.pressed.connect(_on_menu_pressed)
	btn_box.add_child(_menu_button)


func _refresh_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("BUSTED — RUN OVER")
	_subtitle_label.text = tr("A guard caught up with you during the chase.")
	_record_badge.text = tr("NEW RECORD!")

	if RunManager.endless_mode:
		_day_label.text = tr("DAY REACHED: %d (ENDLESS)") % _reached_day
	elif _total_days > 0:
		_day_label.text = tr("DAY REACHED: %d / %d") % [_reached_day, _total_days]
	else:
		_day_label.text = tr("DAY REACHED: %d") % _reached_day
	_banked_label.text = tr("BANKED MONEY: $%d") % _banked_money
	_lost_label.text = tr("UNBANKED LOOT LOST: $%d") % _lost_loot
	_errors_label.text = tr("HEIST ERRORS: %d  (WEIGHT %.1f)") % [_err_count, _err_weight]

	var best_money := HighScore.get_best_money()
	var best_day := HighScore.get_best_day()
	if best_money > 0:
		_best_label.text = tr("BEST RUN: $%d  ·  DAY %d") % [best_money, best_day]
	else:
		_best_label.text = tr("BEST RUN: NONE YET")

	if _saved_seed != 0:
		_seed_label.text = tr("RUN SEED: %d") % _saved_seed

	_new_run_button.text = tr("NEW RUN")
	_retry_button.text = tr("RETRY SAME SEED")
	_menu_button.text = tr("MAIN MENU")


func _on_locale_changed(_locale: String) -> void:
	_refresh_texts()


func _on_menu_pressed() -> void:
	UiSettings.play_confirm()
	if RunManager.phase == RunManager.Phase.GAME_OVER:
		RunManager.advance()
	else:
		RunManager.return_to_menu()
