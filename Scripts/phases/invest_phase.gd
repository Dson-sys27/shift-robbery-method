extends Control
## Black-Market / Invest phase screen shown between days in F5 (GDD 5.4, 5.6, 9.1 / S38, S58).
## Offers 3 random tactical gadgets from the 10-item ShopCatalog at fixed medium
## prices, displays the player's real 3-slot Next-Heist Loadout rack, and plays SongShop.mp3.

const ICON_COIN: Texture2D = preload("res://Textures/Icons/icon_coin_purse.png")
const ICON_SAFE_OPEN: Texture2D = preload("res://Textures/Security/SafeOpen.png")
const ICON_EMPTY_SLOT: Texture2D = preload("res://Textures/Icons/icon_bobby_pin.png")
const SFX_CHIPS: AudioStream = preload("res://Sounds/Effects/CasinoSoundEffects/chips-handle-1.ogg")

var _offers: Array[Dictionary] = []
var _card_widgets: Array[Dictionary] = []

var _title_label: Label = null
var _phase_sub_label: Label = null
var _recap_label: Label = null
var _funds_label: Label = null
var _intel_panel: PanelContainer = null
var _intel_label: Label = null
var _offers_header_label: Label = null
var _loadout_header_label: Label = null
var _loadout_slots_box: HBoxContainer = null
var _next_button: Button = null
var _buy_sfx: AudioStreamPlayer = null
var _sparks: Array[Dictionary] = []
var _time: float = 0.0

@onready var _music_player: AudioStreamPlayer = $ShopMusic


func _ready() -> void:
	if get_tree().paused:
		get_tree().paused = false
	_init_sparks()
	var visit_seed := 0
	if RunManager.run_seed != 0:
		visit_seed = RunManager.run_seed ^ (maxi(RunManager.day, 1) * 0x517CC1B7)
	_offers = ShopCatalog.pick_random_offers(3, GameManager.inventory, visit_seed)

	_buy_sfx = AudioStreamPlayer.new()
	_buy_sfx.stream = SFX_CHIPS
	_buy_sfx.volume_db = -5.0
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		_buy_sfx.bus = UiSettings.BUS_SFX
	add_child(_buy_sfx)

	_build_ui()
	if _music_player != null:
		if AudioServer.get_bus_index(UiSettings.BUS_MUSIC) >= 0:
			_music_player.bus = UiSettings.BUS_MUSIC
		_music_player.finished.connect(_on_music_finished)
		_music_player.play()
	RunManager.money_changed.connect(_on_money_changed)
	if not GameManager.inventory_changed.is_connected(_refresh_all):
		GameManager.inventory_changed.connect(_refresh_all)
	UiSettings.locale_changed.connect(_on_locale_changed)
	_refresh_all()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	if _buy_sfx != null:
		_buy_sfx.stop()
		_buy_sfx.stream = null


func _process(delta: float) -> void:
	_time += delta
	for sp in _sparks:
		var ny := float(sp["y"]) - float(sp["speed"]) * delta
		if ny < -0.02:
			ny = 1.02
		sp["y"] = ny
	queue_redraw()


func _init_sparks() -> void:
	_sparks.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xB1AC4047
	for i in range(18):
		_sparks.append({
			"x": rng.randf(),
			"y": rng.randf(),
			"speed": rng.randf_range(0.012, 0.032),
			"size": float(rng.randi_range(2, 3)),
			"phase": rng.randf() * TAU,
		})


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_on_next_pressed()
			get_viewport().set_input_as_handled()


func _draw() -> void:
	var s := size
	# Dark-amber noir vertical gradient
	var bands := 10
	var top_col := Color(0.035, 0.030, 0.052, 1.0)
	var mid_col := Color(0.068, 0.052, 0.078, 1.0)
	var bot_col := Color(0.030, 0.026, 0.044, 1.0)
	for i in range(bands):
		var t0 := float(i) / float(bands)
		var t_mid := (float(i) + 0.5) / float(bands)
		var col := top_col.lerp(mid_col, t_mid * 2.0) if t_mid < 0.5 else mid_col.lerp(bot_col, (t_mid - 0.5) * 2.0)
		draw_rect(Rect2(0.0, t0 * s.y, s.x, (s.y / float(bands)) + 1.0), col)

	var step := 36.0
	var drift := fmod(_time * 6.0, step)
	var grid_col := Color(0.45, 0.34, 0.14, 0.10)
	var cross_col := Color(0.95, 0.76, 0.24, 0.16)
	var col_idx := 0
	var x := -step + drift
	while x < s.x + step:
		draw_line(Vector2(x, 0), Vector2(x, s.y), grid_col, 1.0)
		if col_idx % 3 == 0:
			var row_idx := 0
			var y_c := -step + drift * 0.5
			while y_c < s.y + step:
				if row_idx % 3 == 0:
					draw_line(Vector2(x - 4.0, y_c), Vector2(x + 4.0, y_c), cross_col, 1.0)
					draw_line(Vector2(x, y_c - 4.0), Vector2(x, y_c + 4.0), cross_col, 1.0)
				y_c += step
				row_idx += 1
		x += step
		col_idx += 1
	var y := -step + drift * 0.5
	while y < s.y + step:
		draw_line(Vector2(0, y), Vector2(s.x, y), grid_col, 1.0)
		y += step

	# Soft double-layered warm overhead lamp cone
	var lamp_origin := Vector2(s.x * 0.5, -42.0)
	draw_colored_polygon(PackedVector2Array([lamp_origin, Vector2(s.x * 0.08, s.y + 30.0), Vector2(s.x * 0.92, s.y + 30.0)]), Color(1.0, 0.78, 0.26, 0.026))
	draw_colored_polygon(PackedVector2Array([lamp_origin, Vector2(s.x * 0.28, s.y + 30.0), Vector2(s.x * 0.72, s.y + 30.0)]), Color(1.0, 0.84, 0.34, 0.036))

	# Subtle floating gold dust motes
	for sp in _sparks:
		var px: float = float(sp["x"]) * s.x
		var py: float = float(sp["y"]) * s.y
		var sz: float = float(sp["size"])
		var alpha := 0.18 + 0.26 * sin(_time * 2.0 + float(sp["phase"]))
		draw_rect(Rect2(px, py, sz, sz), Color(1.0, 0.82, 0.28, alpha))

	var pad := 12.0
	var br := 26.0
	draw_rect(Rect2(pad, pad, s.x - pad * 2.0, s.y - pad * 2.0), Color(0.55, 0.44, 0.18, 0.32), false, 1.5)
	var c := Color(1.0, 0.82, 0.26, 0.82)
	draw_line(Vector2(pad, pad), Vector2(pad + br, pad), c, 3.0)
	draw_line(Vector2(pad, pad), Vector2(pad, pad + br), c, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad - br, pad), c, 3.0)
	draw_line(Vector2(s.x - pad, pad), Vector2(s.x - pad, pad + br), c, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad + br, s.y - pad), c, 3.0)
	draw_line(Vector2(pad, s.y - pad), Vector2(pad, s.y - pad - br), c, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad - br, s.y - pad), c, 3.0)
	draw_line(Vector2(s.x - pad, s.y - pad), Vector2(s.x - pad, s.y - pad - br), c, 3.0)


## Attempts to purchase gadget offer [param index] with RunManager.money.
func buy_offer(index: int) -> bool:
	if index < 0 or index >= _offers.size():
		return false
	var perk: HabilidadData = _offers[index]["data"] as HabilidadData
	if perk == null or not GameManager.can_add_inventory_item(perk.id):
		return false
	if not RunManager.spend(perk.precio):
		return false
	GameManager.add_inventory_item(perk.id)
	if _buy_sfx != null:
		_buy_sfx.play()
	_refresh_all()
	return true


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(root_vbox)

	# --- 1. Top Header Bar ---
	var header_panel := PanelContainer.new()
	header_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.07, 0.08, 0.12, 0.95), UiSettings.ACCENT_GOLD, 18, 10, 4))
	root_vbox.add_child(header_panel)

	var header_hbox := HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 16)
	header_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	header_panel.add_child(header_hbox)

	header_hbox.add_child(_make_icon(ICON_SAFE_OPEN, Vector2(40, 40)))

	var title_vbox := VBoxContainer.new()
	title_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vbox.add_theme_constant_override("separation", 1)
	header_hbox.add_child(title_vbox)

	_title_label = UiSettings.make_display_label("", 36, UiSettings.ACCENT_GOLD, 6)
	title_vbox.add_child(_title_label)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 16)
	title_vbox.add_child(sub_row)

	_phase_sub_label = UiSettings.make_label("", 14, UiSettings.ACCENT_CYAN, 3)
	sub_row.add_child(_phase_sub_label)

	_recap_label = UiSettings.make_label("", 14, Color(0.82, 0.88, 0.94), 3)
	sub_row.add_child(_recap_label)

	var wallet_panel := PanelContainer.new()
	wallet_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.14, 0.11, 0.05, 0.96), UiSettings.ACCENT_GOLD, 16, 10, 4))
	header_hbox.add_child(wallet_panel)

	var wallet_hbox := HBoxContainer.new()
	wallet_hbox.add_theme_constant_override("separation", 10)
	wallet_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_panel.add_child(wallet_hbox)

	wallet_hbox.add_child(_make_icon(ICON_COIN, Vector2(28, 28)))
	_funds_label = UiSettings.make_label("", 20, UiSettings.ACCENT_GOLD, 4)
	wallet_hbox.add_child(_funds_label)

	# --- 1b. Tomorrow's Heist Intel Strip ---
	_intel_panel = PanelContainer.new()
	_intel_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.05, 0.10, 0.16, 0.94), Color(0.28, 0.82, 0.96, 0.72), 14, 6, 3))
	root_vbox.add_child(_intel_panel)

	_intel_label = UiSettings.make_label("", 14, UiSettings.ACCENT_CYAN, 3)
	_intel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intel_panel.add_child(_intel_label)

	# --- 2. Offers Section Header ---
	_offers_header_label = UiSettings.make_label("", 15, Color(0.9, 0.84, 0.66), 3)
	_offers_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vbox.add_child(_offers_header_label)

	# --- 3. Three Random Black-Market Gadget Cards ---
	var cards_hbox := HBoxContainer.new()
	cards_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_hbox.add_theme_constant_override("separation", 16)
	cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_child(cards_hbox)

	_card_widgets.clear()
	for i in range(_offers.size()):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(260, 0)
		card.add_theme_stylebox_override(
			"panel",
			UiSettings.make_panel_style(Color(0.06, 0.08, 0.13, 0.95), UiSettings.PANEL_BORDER, 16, 14, 5))
		cards_hbox.add_child(card)

		var c_vbox := VBoxContainer.new()
		c_vbox.add_theme_constant_override("separation", 10)
		c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(c_vbox)

		var art_frame := PanelContainer.new()
		art_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_frame.custom_minimum_size = Vector2(0, 124)
		art_frame.add_theme_stylebox_override(
			"panel",
			UiSettings.make_panel_style(Color(0.04, 0.05, 0.08, 0.96), Color(0.95, 0.78, 0.25, 0.65), 10, 10, 3))
		c_vbox.add_child(art_frame)

		var perk_data: HabilidadData = _offers[i]["data"] as HabilidadData
		var art_holder := Control.new()
		art_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		art_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_frame.add_child(art_holder)

		var art_tex := _make_icon(perk_data.icono, Vector2(84, 84))
		art_tex.set_anchors_preset(Control.PRESET_CENTER)
		art_tex.offset_left = -42
		art_tex.offset_right = 42
		art_tex.offset_top = -54
		art_tex.offset_bottom = 30
		art_holder.add_child(art_tex)

		var badge_pill := PanelContainer.new()
		badge_pill.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		badge_pill.offset_left = 18
		badge_pill.offset_right = -18
		badge_pill.offset_top = -28
		badge_pill.offset_bottom = -2
		badge_pill.add_theme_stylebox_override(
			"panel",
			UiSettings.make_panel_style(Color(0.06, 0.12, 0.19, 0.95), Color(0.28, 0.86, 1.0, 0.62), 8, 2, 2))
		art_holder.add_child(badge_pill)

		var badge_lbl := UiSettings.make_display_label("", 18, UiSettings.ACCENT_CYAN, 3)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_pill.add_child(badge_lbl)

		var name_lbl := UiSettings.make_label("", 18, UiSettings.ACCENT_GOLD, 4)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c_vbox.add_child(name_lbl)

		var desc_lbl := UiSettings.make_label("", 14, Color(0.84, 0.9, 0.96), 3)
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.custom_minimum_size = Vector2(0, 44)
		c_vbox.add_child(desc_lbl)

		var buy_btn := UiSettings.make_button("", 16)
		buy_btn.custom_minimum_size = Vector2(0, 42)
		var idx := i
		buy_btn.pressed.connect(func() -> void: buy_offer(idx))
		buy_btn.mouse_entered.connect(func() -> void:
			if not buy_btn.disabled:
				card.add_theme_stylebox_override(
					"panel",
					UiSettings.make_panel_style(Color(0.08, 0.11, 0.17, 0.98), UiSettings.ACCENT_GREEN, 16, 14, 5)))
		buy_btn.mouse_exited.connect(func() -> void:
			if not buy_btn.disabled:
				card.add_theme_stylebox_override(
					"panel",
					UiSettings.make_panel_style(Color(0.06, 0.08, 0.13, 0.95), UiSettings.ACCENT_GOLD, 16, 14, 5)))
		c_vbox.add_child(buy_btn)

		_card_widgets.append({
			"card": card,
			"badge_label": badge_lbl,
			"name_label": name_lbl,
			"desc_label": desc_lbl,
			"buy_button": buy_btn,
		})

	# --- 4. Bottom Real 3-Slot Loadout Rack + Next Day CTA ---
	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(Color(0.06, 0.08, 0.12, 0.95), UiSettings.PANEL_BORDER, 16, 10, 4))
	root_vbox.add_child(footer_panel)

	var footer_hbox := HBoxContainer.new()
	footer_hbox.add_theme_constant_override("separation", 18)
	footer_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	footer_panel.add_child(footer_hbox)

	var loadout_vbox := VBoxContainer.new()
	loadout_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout_vbox.add_theme_constant_override("separation", 6)
	footer_hbox.add_child(loadout_vbox)

	_loadout_header_label = UiSettings.make_label("", 13, UiSettings.ACCENT_CYAN, 3)
	loadout_vbox.add_child(_loadout_header_label)

	_loadout_slots_box = HBoxContainer.new()
	_loadout_slots_box.add_theme_constant_override("separation", 10)
	loadout_vbox.add_child(_loadout_slots_box)

	_next_button = UiSettings.make_button(
		"",
		19,
		Color(0.11, 0.46, 0.24, 0.98),
		Color(0.16, 0.62, 0.33, 0.99),
		UiSettings.ACCENT_GREEN,
		7)
	_next_button.custom_minimum_size = Vector2(250, 54)
	_next_button.pressed.connect(_on_next_pressed)
	footer_hbox.add_child(_next_button)


func _make_icon(tex: Texture2D, min_size: Vector2) -> TextureRect:
	var tr_rect := TextureRect.new()
	tr_rect.texture = tex
	tr_rect.custom_minimum_size = min_size
	tr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return tr_rect


func _refresh_all() -> void:
	if _title_label == null:
		return
	var day := maxi(RunManager.day, 1)
	var total := maxi(RunManager.total_days, day)
	var is_last_day := not RunManager.endless_mode and RunManager.total_days > 0 and RunManager.day >= RunManager.total_days

	_title_label.text = tr("BLACK MARKET")
	if RunManager.endless_mode:
		_phase_sub_label.text = tr("INVEST PHASE  ·  DAY %d (ENDLESS)") % day
	elif is_last_day:
		_phase_sub_label.text = tr("INVEST PHASE  ·  FINAL DAY %d / %d") % [day, total]
	else:
		_phase_sub_label.text = tr("INVEST PHASE  ·  DAY %d / %d") % [day, total]

	var log := RunManager.run_log
	_recap_label.text = tr("LAST HEIST: +$%d  ·  ERRORS: %d") % [log.stolen_value, log.errors.size()]
	_funds_label.text = tr("AVAILABLE FUNDS: $%d") % RunManager.money
	if _intel_panel != null and _intel_label != null:
		var show_intel := RunManager.endless_mode or RunManager.total_days <= 0 or RunManager.day < RunManager.total_days
		_intel_panel.visible = show_intel
		if show_intel:
			var next_day := day + 1
			var sched := SecuritySchedule.for_day(next_day)
			var boss_tag := ("  [%s]" % tr("BOSS")) if SecuritySchedule.is_boss_day(next_day) else ""
			_intel_label.text = (tr("NEXT HEIST · DAY %d  —  ROOMS: %d  ·  GUARDS: %d  ·  CAMERAS: %d  ·  DETECTORS: %d") % [
				next_day,
				GameManager.get_rooms_for_day(next_day),
				int(sched["guards"]),
				int(sched["cameras"]),
				int(sched["detectors"]),
			]) + boss_tag
	_offers_header_label.text = tr("DAILY BLACK-MARKET OFFERS  (3 RANDOM TACTICAL GADGETS)")
	_loadout_header_label.text = tr("EQUIPPED GADGETS FOR HEIST  (%d / %d SLOTS  ·  USE WITH [1]-[3])") % [
		GameManager.inventory.size(), GameManager.MAX_INVENTORY_SLOTS]

	var bag_full := GameManager.inventory.size() >= GameManager.MAX_INVENTORY_SLOTS

	for i in range(_offers.size()):
		var offer: Dictionary = _offers[i]
		var perk: HabilidadData = offer["data"] as HabilidadData
		var widget: Dictionary = _card_widgets[i]
		var card := widget["card"] as PanelContainer
		var badge_lbl := widget["badge_label"] as Label
		var name_lbl := widget["name_label"] as Label
		var desc_lbl := widget["desc_label"] as Label
		var btn := widget["buy_button"] as Button

		badge_lbl.text = tr(str(offer.get("badge_key", "")))
		name_lbl.text = tr(str(offer["name_key"]))
		desc_lbl.text = tr(str(offer["desc_key"]))

		var bought := GameManager.has_inventory_item(perk.id)
		var affordable := RunManager.money >= perk.precio
		if bought:
			btn.text = tr("ACQUIRED")
			btn.disabled = true
			btn.add_theme_stylebox_override(
				"disabled",
				UiSettings.make_button_style(Color(0.09, 0.28, 0.16, 0.9), UiSettings.ACCENT_GREEN, 14, 7, 4, 3))
			btn.add_theme_color_override("font_disabled_color", UiSettings.ACCENT_GREEN)
			card.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(Color(0.07, 0.14, 0.11, 0.96), UiSettings.ACCENT_GREEN, 16, 14, 5))
		elif bag_full:
			btn.text = tr("LOADOUT FULL (3/3)")
			btn.disabled = true
			btn.add_theme_stylebox_override(
				"disabled",
				UiSettings.make_button_style(Color(0.22, 0.16, 0.06, 0.88), Color(0.92, 0.72, 0.22, 0.7), 14, 7, 4, 3))
			btn.add_theme_color_override("font_disabled_color", UiSettings.ACCENT_GOLD)
			card.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(Color(0.06, 0.08, 0.13, 0.95), UiSettings.PANEL_BORDER, 16, 14, 5))
		elif affordable:
			btn.text = tr("BUY  ·  $%d") % perk.precio
			btn.disabled = false
			btn.add_theme_stylebox_override(
				"normal",
				UiSettings.make_button_style(Color(0.14, 0.36, 0.18, 0.98), UiSettings.ACCENT_GOLD, 14, 7, 5, 4))
			btn.add_theme_stylebox_override(
				"hover",
				UiSettings.make_button_style(Color(0.2, 0.48, 0.25, 0.99), UiSettings.ACCENT_GREEN, 14, 7, 6, 4))
			card.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(Color(0.06, 0.08, 0.13, 0.95), UiSettings.ACCENT_GOLD, 16, 14, 5))
		else:
			btn.text = tr("NO FUNDS ($%d)") % perk.precio
			btn.disabled = true
			btn.add_theme_stylebox_override(
				"disabled",
				UiSettings.make_button_style(Color(0.18, 0.08, 0.09, 0.88), Color(0.68, 0.26, 0.26, 0.65), 14, 7, 4, 3))
			btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.56, 0.54))
			card.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(Color(0.06, 0.08, 0.13, 0.95), Color(0.45, 0.24, 0.26, 0.72), 16, 14, 5))

	_rebuild_loadout_rack()
	_next_button.text = tr("FINISH STREAK [SPACE]") if is_last_day else tr("NEXT DAY [SPACE]")


func _rebuild_loadout_rack() -> void:
	for child in _loadout_slots_box.get_children():
		child.queue_free()

	for slot_idx in range(GameManager.MAX_INVENTORY_SLOTS):
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_item := slot_idx < GameManager.inventory.size()
		var spec: Dictionary = ShopCatalog.get_spec(GameManager.inventory[slot_idx]) if has_item else {}
		var border := UiSettings.ACCENT_GREEN if has_item else Color(0.28, 0.38, 0.5, 0.65)
		var bg := Color(0.08, 0.15, 0.12, 0.95) if has_item else Color(0.05, 0.07, 0.1, 0.85)
		chip.add_theme_stylebox_override("panel", UiSettings.make_panel_style(bg, border, 10, 6, 3))

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		chip.add_child(hbox)

		var tex: Texture2D = (spec.get("icon", ICON_EMPTY_SLOT) as Texture2D) if has_item else ICON_EMPTY_SLOT
		var icon_node := _make_icon(tex, Vector2(24, 24))
		if not has_item:
			icon_node.modulate = Color(1, 1, 1, 0.25)
		hbox.add_child(icon_node)

		var txt_vbox := VBoxContainer.new()
		txt_vbox.add_theme_constant_override("separation", 0)
		hbox.add_child(txt_vbox)

		var item_title := ("[%d] %s" % [slot_idx + 1, tr(str(spec.get("name_key", "")))]) if has_item else ("[%d] %s" % [slot_idx + 1, tr("FREE SLOT")])
		var item_tag := tr("READY FOR TOMORROW") if has_item else tr("EMPTY")
		var t_lbl := UiSettings.make_label(
			item_title,
			13,
			UiSettings.ACCENT_GOLD if has_item else Color(0.68, 0.74, 0.82),
			3)
		txt_vbox.add_child(t_lbl)

		var s_lbl := UiSettings.make_label(
			item_tag,
			11,
			UiSettings.ACCENT_GREEN if has_item else Color(0.46, 0.54, 0.64),
			2)
		txt_vbox.add_child(s_lbl)

		_loadout_slots_box.add_child(chip)


func _on_money_changed(_val: int) -> void:
	_refresh_all()


func _on_locale_changed(_locale: String) -> void:
	_refresh_all()


func _on_music_finished() -> void:
	if _music_player != null:
		_music_player.play()


func _on_next_pressed() -> void:
	UiSettings.play_confirm()
	if RunManager.phase == RunManager.Phase.INVEST:
		RunManager.advance()
	else:
		RunManager.return_to_menu()
