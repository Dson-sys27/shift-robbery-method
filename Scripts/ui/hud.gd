extends CanvasLayer
## Full Heist HUD (Bloque 5, GDD 9.2, P60 / S37):
## - Top-left: current level loot, accumulated run total and RunLog errors.
## - Top-center: day/round counter, active turn banner, visual action pips and
##   contextual interaction prompt ([E] escape / [E] slot).
## - Top-right: Vision [V], Noise [N] and Route [R] tactical layer toggles + Pause [ESC].
## - Bottom-left: active Invest perks and equipped items slots.
## - Bottom-right: clickable End Turn [SHIFT] button to pass remaining moves.

const COIN_ICON: Texture2D = preload("res://Textures/Icons/icon_coin_purse.png")
const EMPTY_SLOT_ICON: Texture2D = preload("res://Textures/Icons/icon_bobby_pin.png")
const PERK_EXTRA_MOVE: HabilidadData = preload("res://Resources/skills/movimiento_extra.tres")
const PERK_SILENT_STEP: HabilidadData = preload("res://Resources/skills/paso_silencioso.tres")
const PERK_LUCKY: HabilidadData = preload("res://Resources/skills/que_suertudo.tres")

const MAX_EQUIP_SLOTS := 3

@export var font: Font

var _tactical_layers: HeistTacticalLayers = null
var _custom_items: Array = []

# Top-left controls
var _loot_label: Label = null
var _total_label: Label = null
var _errors_label: Label = null
var _objective_label: Label = null

# Top-center controls
var _tc_panel: PanelContainer = null
var _day_round_label: Label = null
var _turn_label: Label = null
var _pips_box: HBoxContainer = null
var _context_label: Label = null

# Top-right controls
var _vision_button: Button = null
var _noise_button: Button = null
var _route_button: Button = null
var _pause_button: Button = null

# Bottom-left equipped bar
var _equip_title_label: Label = null
var _equip_slots_box: HBoxContainer = null
var _perm_upgrades_box: HBoxContainer = null
var _equip_hint_label: Label = null

# Bottom-right End Turn button
var _end_turn_button: Button = null

var _error_flash: float = 0.0
var _loot_flash: float = 0.0
var _last_bounty: int = 0
var _cached_state_key: String = ""


func _ready() -> void:
	layer = 8
	add_to_group("heist_hud")
	_build_ui()
	_attach_tactical_layers()
	if not GameManager.bounty_changed.is_connected(_on_bounty_changed):
		GameManager.bounty_changed.connect(_on_bounty_changed)
	if not GameManager.total_bounty_changed.is_connected(_on_total_changed):
		GameManager.total_bounty_changed.connect(_on_total_changed)
	if not GameManager.turn_changed.is_connected(_on_turn_changed):
		GameManager.turn_changed.connect(_on_turn_changed)
	if not GameManager.player_spotted.is_connected(_on_player_spotted):
		GameManager.player_spotted.connect(_on_player_spotted)
	if not RunManager.money_changed.is_connected(_on_total_changed):
		RunManager.money_changed.connect(_on_total_changed)
	if not GameManager.inventory_changed.is_connected(_on_inventory_changed):
		GameManager.inventory_changed.connect(_on_inventory_changed)
	UiSettings.locale_changed.connect(_on_locale_changed)
	_last_bounty = GameManager.bounty
	_refresh_all()


func _exit_tree() -> void:
	if _tactical_layers != null and is_instance_valid(_tactical_layers):
		_tactical_layers.queue_free()
	_tactical_layers = null


func _process(delta: float) -> void:
	_attach_tactical_layers()
	if _error_flash > 0.0:
		_error_flash = maxf(_error_flash - delta, 0.0)
	if _loot_flash > 0.0:
		_loot_flash = maxf(_loot_flash - delta, 0.0)
	if not visible:
		return
	_refresh_dynamic_state()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or GameManager.is_search_phase() or GameManager.is_capture_pending():
		return
	if _is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_V:
			toggle_vision_layer()
			get_viewport().set_input_as_handled()
		elif key_event.keycode == KEY_N:
			toggle_noise_layer()
			get_viewport().set_input_as_handled()


## Toggles the live guard line-of-sight vision overlay ([V]).
func toggle_vision_layer() -> void:
	_attach_tactical_layers()
	if _tactical_layers == null:
		return
	_tactical_layers.show_vision = not _tactical_layers.show_vision
	UiSettings.play_toggle()
	_refresh_layer_buttons()


## Toggles the live noise-source overlay ([N]).
func toggle_noise_layer() -> void:
	_attach_tactical_layers()
	if _tactical_layers == null:
		return
	_tactical_layers.show_noise = not _tactical_layers.show_noise
	UiSettings.play_toggle()
	_refresh_layer_buttons()


## Ends the player's current turn immediately without moving further.
func pass_turn() -> void:
	if not GameManager.is_player_turn() or GameManager.is_capture_pending() or _is_modal_open():
		return
	UiSettings.play_confirm()
	GameManager.end_player_turn()


func is_vision_layer_enabled() -> bool:
	return _tactical_layers != null and _tactical_layers.show_vision


func is_noise_layer_enabled() -> bool:
	return _tactical_layers != null and _tactical_layers.show_noise


## Contract hook for Bloque 1 ItemData equipment slots (WORK_SPLIT section 3).
func set_equipped_items(items: Array) -> void:
	_custom_items = items.duplicate()
	_refresh_equipped_bar()


func _attach_tactical_layers() -> void:
	if _tactical_layers != null and is_instance_valid(_tactical_layers):
		return
	var scenario := get_tree().get_first_node_in_group("scenario")
	if scenario == null:
		return
	_tactical_layers = HeistTacticalLayers.new()
	_tactical_layers.name = "HeistTacticalLayers"
	scenario.add_child(_tactical_layers)


func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# --- 1. Top-Left Economy & Errors Card ---
	var tl_panel := PanelContainer.new()
	tl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_panel.offset_left = 12
	tl_panel.offset_top = 10
	tl_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 12, 8, 4))
	root.add_child(tl_panel)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 2)
	tl_panel.add_child(tl_vbox)

	var loot_hbox := HBoxContainer.new()
	loot_hbox.add_theme_constant_override("separation", 8)
	tl_vbox.add_child(loot_hbox)

	var coin_rect := TextureRect.new()
	coin_rect.texture = COIN_ICON
	coin_rect.custom_minimum_size = Vector2(22, 22)
	coin_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	loot_hbox.add_child(coin_rect)

	_loot_label = UiSettings.make_label("", 19, UiSettings.ACCENT_GOLD, 4)
	loot_hbox.add_child(_loot_label)

	_total_label = UiSettings.make_label("", 14, Color(0.84, 0.9, 0.96), 3)
	tl_vbox.add_child(_total_label)

	_errors_label = UiSettings.make_label("", 15, Color.WHITE, 4)
	tl_vbox.add_child(_errors_label)

	_objective_label = UiSettings.make_label("", 13, UiSettings.ACCENT_GOLD, 3)
	tl_vbox.add_child(_objective_label)

	# --- 2. Top-Center Day / Turn / Moves Banner ---
	var tc_panel := PanelContainer.new()
	_tc_panel = tc_panel
	tc_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc_panel.anchor_left = 0.42
	tc_panel.anchor_right = 0.42
	tc_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tc_panel.offset_left = -140
	tc_panel.offset_top = 10
	tc_panel.offset_right = 140
	tc_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 12, 6, 4))
	root.add_child(tc_panel)

	var tc_vbox := VBoxContainer.new()
	tc_vbox.add_theme_constant_override("separation", 3)
	tc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tc_panel.add_child(tc_vbox)

	_day_round_label = UiSettings.make_label("", 13, UiSettings.ACCENT_CYAN, 3)
	_day_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc_vbox.add_child(_day_round_label)

	var turn_row := HBoxContainer.new()
	turn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_row.add_theme_constant_override("separation", 10)
	tc_vbox.add_child(turn_row)

	_turn_label = UiSettings.make_label("", 18, UiSettings.ACCENT_GREEN, 4)
	turn_row.add_child(_turn_label)

	_pips_box = HBoxContainer.new()
	_pips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips_box.add_theme_constant_override("separation", 4)
	turn_row.add_child(_pips_box)

	_context_label = UiSettings.make_label("", 13, Color(0.82, 0.88, 0.94), 3)
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tc_vbox.add_child(_context_label)

	# --- 3. Top-Right Tactical Toggles & Pause ---
	var tr_hbox := HBoxContainer.new()
	tr_hbox.anchor_left = 1.0
	tr_hbox.anchor_right = 1.0
	tr_hbox.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr_hbox.offset_top = 10
	tr_hbox.offset_right = -12
	tr_hbox.add_theme_constant_override("separation", 6)
	root.add_child(tr_hbox)

	_vision_button = UiSettings.make_button("", 13)
	_vision_button.pressed.connect(toggle_vision_layer)
	tr_hbox.add_child(_vision_button)

	_noise_button = UiSettings.make_button("", 13)
	_noise_button.pressed.connect(toggle_noise_layer)
	tr_hbox.add_child(_noise_button)

	_route_button = UiSettings.make_button("", 13)
	_route_button.pressed.connect(_on_route_button_pressed)
	tr_hbox.add_child(_route_button)

	_pause_button = UiSettings.make_button("", 13)
	_pause_button.pressed.connect(_on_pause_button_pressed)
	tr_hbox.add_child(_pause_button)

	# --- 4. Bottom-Left Equipped Perks / Items Bar ---
	var bl_panel := PanelContainer.new()
	bl_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	bl_panel.anchor_top = 1.0
	bl_panel.anchor_bottom = 1.0
	bl_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl_panel.offset_left = 12
	bl_panel.offset_bottom = -12
	bl_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 10, 7, 4))
	root.add_child(bl_panel)

	var bl_vbox := VBoxContainer.new()
	bl_vbox.add_theme_constant_override("separation", 4)
	bl_panel.add_child(bl_vbox)

	_equip_title_label = UiSettings.make_label("", 13, UiSettings.ACCENT_GOLD, 3)
	bl_vbox.add_child(_equip_title_label)

	_equip_slots_box = HBoxContainer.new()
	_equip_slots_box.add_theme_constant_override("separation", 6)
	bl_vbox.add_child(_equip_slots_box)

	_perm_upgrades_box = HBoxContainer.new()
	_perm_upgrades_box.add_theme_constant_override("separation", 4)
	_perm_upgrades_box.visible = false
	bl_vbox.add_child(_perm_upgrades_box)

	_equip_hint_label = UiSettings.make_label("", 12, Color(0.75, 0.8, 0.86), 3)
	bl_vbox.add_child(_equip_hint_label)

	# --- 5. Bottom-Right Pass / End Turn Action Button ---
	_end_turn_button = UiSettings.make_button(
		tr("END TURN [SHIFT]"),
		16,
		Color(0.24, 0.18, 0.07, 0.96),
		Color(0.35, 0.26, 0.1, 0.98),
		UiSettings.ACCENT_GOLD,
		6)
	_end_turn_button.custom_minimum_size = Vector2(210, 46)
	_end_turn_button.anchor_left = 1.0
	_end_turn_button.anchor_top = 1.0
	_end_turn_button.anchor_right = 1.0
	_end_turn_button.anchor_bottom = 1.0
	_end_turn_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_end_turn_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_end_turn_button.offset_right = -14
	_end_turn_button.offset_bottom = -14
	_end_turn_button.pressed.connect(pass_turn)
	root.add_child(_end_turn_button)


func _refresh_all() -> void:
	_cached_state_key = ""
	_refresh_economy()
	_refresh_layer_buttons()
	_refresh_equipped_bar()
	_refresh_dynamic_state()


func _refresh_economy() -> void:
	if _loot_label == null:
		return
	_loot_label.text = tr("LOOT: $%d") % GameManager.bounty
	var run_total: int = GameManager.total_bounty
	if RunManager.total_days > 0:
		run_total = RunManager.money + GameManager.bounty
	_total_label.text = tr("TOTAL: $%d") % run_total


func _refresh_dynamic_state() -> void:
	if _turn_label == null:
		return
	var day: int = GameManager.get_current_day()
	var total_days: int = RunManager.total_days
	var round_num: int = maxi(int(GameManager.get("round_number")), 1)
	var player := get_tree().get_first_node_in_group("player")
	var moves_left: int = int(player.get("moves_left")) if player != null else 0
	var max_moves: int = GameManager.get_moves_per_turn()
	var player_room: int = int(player.get("current_room")) if player != null else -1
	var is_p_turn: bool = GameManager.is_player_turn()
	var err_count: int = RunManager.run_log.errors.size()
	var err_weight: float = RunManager.run_log.total_error_weight()
	var search := get_tree().get_first_node_in_group("search_phase")
	var has_route: bool = search != null and (search.get("planned_route") as Array).size() >= 2
	var route_shown: bool = has_route and bool(search.get("show_route_in_heist"))
	var cracking_safe: bool = GameManager.is_player_cracking_safe()
	var safe_open: bool = GameManager.is_safe_opened()
	var inv_key := ",".join(GameManager.inventory) + ";" + ",".join(GameManager.permanent_upgrades) + ";%d" % GameManager.badge_shield_charges
	var is_boss: bool = SecuritySchedule.is_boss_day(day)
	var high_alert: bool = RunManager.run_log.is_high_alert(day)

	var key := "%s|%d|%d|%d|%d|%d|%d|%s|%d|%.2f|%s|%s|%s|%s|%s|%s|%s" % [
		UiSettings.current_locale, day, total_days, round_num, moves_left, max_moves,
		player_room, str(is_p_turn), err_count, err_weight, str(has_route), str(route_shown),
		str(cracking_safe), str(safe_open), inv_key, str(is_boss), str(high_alert)]

	if key != _cached_state_key:
		_cached_state_key = key
		var boss_tag := ("  [%s]" % tr("BOSS")) if is_boss else ""
		if RunManager.endless_mode:
			_day_round_label.text = (tr("CASINO  ·  DAY %d (ENDLESS)  ·  ROUND %d") % [day, round_num]) + boss_tag
		elif total_days > 0:
			_day_round_label.text = (tr("CASINO  ·  DAY %d / %d  ·  ROUND %d") % [day, total_days, round_num]) + boss_tag
		else:
			_day_round_label.text = (tr("CASINO  ·  DAY %d  ·  ROUND %d") % [day, round_num]) + boss_tag

		if _objective_label != null:
			if safe_open:
				_objective_label.text = tr("GOAL: REACH EXIT!")
				_objective_label.add_theme_color_override("font_color", UiSettings.ACCENT_GREEN)
			else:
				_objective_label.text = tr("GOAL: CRACK THE SAFE")
				_objective_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)

		_end_turn_button.text = tr("END TURN [SHIFT]")
		_end_turn_button.disabled = not is_p_turn or GameManager.is_capture_pending() or cracking_safe

		if cracking_safe:
			if _tc_panel != null:
				_tc_panel.add_theme_stylebox_override("panel", UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.ACCENT_CYAN, 12, 6, 4))
			_turn_label.text = tr("CRACKING SAFE (1/2)...")
			_turn_label.add_theme_color_override("font_color", UiSettings.ACCENT_CYAN)
			_pips_box.visible = false
			_context_label.text = tr("HOLD POSITION — OPENS NEXT TURN")
			_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)
		elif is_p_turn:
			if _tc_panel != null:
				_tc_panel.add_theme_stylebox_override("panel", UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.ACCENT_GREEN, 12, 6, 4))
			_turn_label.text = tr("YOUR TURN  ·  MOVES %d / %d") % [moves_left, max_moves]
			_turn_label.add_theme_color_override("font_color", UiSettings.ACCENT_GREEN)
			_rebuild_pips(moves_left, max_moves)
			_pips_box.visible = true
			_update_context_prompt(player_room)
		elif not GameManager.is_capture_pending() and GameManager.grid != null:
			if _tc_panel != null:
				_tc_panel.add_theme_stylebox_override("panel", UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.ACCENT_GOLD, 12, 6, 4))
			_turn_label.text = tr("GUARDS' TURN")
			_turn_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)
			_pips_box.visible = false
			_context_label.text = ""
		else:
			if _tc_panel != null:
				_tc_panel.add_theme_stylebox_override("panel", UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 12, 6, 4))
			_turn_label.text = ""
			_pips_box.visible = false
			_context_label.text = ""

		var alert_limit := RunManager.run_log.effective_high_alert_threshold(day)
		if high_alert:
			_errors_label.text = tr("HIGH ALERT! %.1f/%.1f (INSTANT BUST)") % [err_weight, alert_limit]
		else:
			_errors_label.text = tr("ERRORS: %d (%.1f / %.1f)") % [err_count, err_weight, alert_limit]
		_route_button.visible = has_route
		if has_route:
			_route_button.text = tr("ROUTE [R]: ON") if route_shown else tr("ROUTE [R]: OFF")
			_route_button.add_theme_stylebox_override(
				"normal",
				UiSettings.make_button_style(
					UiSettings.BTN_ACTIVE_BG if route_shown else UiSettings.BTN_BG,
					UiSettings.ACCENT_CYAN if route_shown else UiSettings.PANEL_BORDER,
					9, 5, 3, 3))
		_refresh_equipped_bar()

	if _loot_flash > 0.0:
		_loot_label.add_theme_color_override("font_color", UiSettings.ACCENT_GREEN)
	else:
		_loot_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)

	if _error_flash > 0.0 or err_count > 0:
		_errors_label.add_theme_color_override("font_color", UiSettings.ACCENT_RED)
	else:
		_errors_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.94))


func _rebuild_pips(moves_left: int, max_moves: int) -> void:
	for child in _pips_box.get_children():
		child.queue_free()
	for i in range(max_moves):
		var active := i < moves_left
		var pip := PanelContainer.new()
		pip.custom_minimum_size = Vector2(14, 10)
		var bg := UiSettings.ACCENT_GREEN if active else Color(0.16, 0.2, 0.26, 0.85)
		var border := Color(0.05, 0.14, 0.08, 0.95) if active else Color(0.3, 0.36, 0.44, 0.7)
		var st := StyleBoxFlat.new()
		st.bg_color = bg
		st.border_color = border
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
		st.corner_radius_top_left = 2
		st.corner_radius_top_right = 2
		st.corner_radius_bottom_left = 2
		st.corner_radius_bottom_right = 2
		pip.add_theme_stylebox_override("panel", st)
		_pips_box.add_child(pip)


func _update_context_prompt(player_room: int) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or player_room < 0:
		_context_label.text = ""
		return
	if player_room == grid.exit_room:
		if not GameManager.is_safe_opened():
			_context_label.text = tr("EXIT LOCKED — CRACK THE SAFE FIRST")
			_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_RED)
		else:
			_context_label.text = tr("[E] ESCAPE LEVEL")
			_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_CYAN)
		return
	if GameManager.active_safe != null and is_instance_valid(GameManager.active_safe) \
			and not GameManager.active_safe.is_open and GameManager.active_safe.room_index == player_room:
		_context_label.text = tr("[E] CRACK SAFE (1T)  ·  [F] FORCE (1T, LOUD)") if GameManager.has_permanent_upgrade("estetoscopio_pro") else tr("[E] CRACK SAFE (2T)  ·  [F] FORCE (1T, LOUD)")
		_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)
		return
	if _room_has_minor_treasure(player_room):
		_context_label.text = tr("[E] TAKE GOLD (1 MOVE)")
		_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)
		return
	if _room_has_slot_machine(grid, player_room):
		_context_label.text = tr("[E] PLAY SLOT (1 MOVE)")
		_context_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)
		return
	_context_label.text = tr("WASD: MOVE")
	_context_label.add_theme_color_override("font_color", Color(0.74, 0.8, 0.88))


func _room_has_minor_treasure(room_index: int) -> bool:
	for node in get_tree().get_nodes_in_group("minor_treasure"):
		var pallet := node as MinorTreasure
		if pallet != null and is_instance_valid(pallet) and pallet.room_index == room_index:
			return true
	return false


func _room_has_slot_machine(grid: CasinoGrid, room_index: int) -> bool:
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var prop := node as Node2D
		if prop != null and is_instance_valid(prop):
			if grid.room_at_world(prop.global_position) == room_index:
				return true
	return false


func _refresh_layer_buttons() -> void:
	if _vision_button == null:
		return
	var vis_on := is_vision_layer_enabled()
	var noise_on := is_noise_layer_enabled()
	_vision_button.text = tr("VISION [V]: ON") if vis_on else tr("VISION [V]: OFF")
	_vision_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			Color(0.38, 0.14, 0.16, 0.96) if vis_on else UiSettings.BTN_BG,
			UiSettings.ACCENT_RED if vis_on else UiSettings.PANEL_BORDER,
			9, 5, 3, 3))
	_noise_button.text = tr("NOISE [N]: ON") if noise_on else tr("NOISE [N]: OFF")
	_noise_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			Color(0.36, 0.28, 0.1, 0.96) if noise_on else UiSettings.BTN_BG,
			UiSettings.ACCENT_GOLD if noise_on else UiSettings.PANEL_BORDER,
			9, 5, 3, 3))
	_pause_button.text = tr("PAUSE [ESC]")
	_pause_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(UiSettings.BTN_BG, UiSettings.PANEL_BORDER, 9, 5, 3, 3))


func _refresh_equipped_bar() -> void:
	if _equip_slots_box == null:
		return
	var max_slots := GameManager.get_max_inventory_slots()
	_equip_title_label.text = tr("EQUIPPED  ·  CLICK OR [1]-[%d]") % max_slots
	for child in _equip_slots_box.get_children():
		child.queue_free()

	var entries: Array[Dictionary] = []
	for slot_idx in range(GameManager.inventory.size()):
		var item_id := GameManager.inventory[slot_idx]
		var spec := ShopCatalog.get_spec(item_id)
		if not spec.is_empty():
			entries.append({
				"slot_index": slot_idx,
				"usable": true,
				"icon": spec.get("icon", EMPTY_SLOT_ICON) as Texture2D,
				"name": tr(str(spec.get("name_key", item_id))),
				"desc": tr(str(spec.get("desc_key", ""))),
			})
	for item in _custom_items:
		if item is Object:
			var icon_tex: Texture2D = item.get("icon") as Texture2D
			if icon_tex == null:
				icon_tex = item.get("icono") as Texture2D
			var item_name := str(item.get("name") if item.get("name") != null else item.get("nombre"))
			var item_desc := str(item.get("description") if item.get("description") != null else item.get("descripcion"))
			entries.append({
				"slot_index": -1,
				"usable": false,
				"icon": icon_tex,
				"name": item_name,
				"desc": item_desc,
			})

	var active_names: PackedStringArray = []
	var can_use_now := GameManager.is_player_turn() and not GameManager.is_search_phase() \
		and not GameManager.is_capture_pending() and not GameManager.is_player_cracking_safe()

	for i in range(max_slots):
		if i < entries.size():
			var entry: Dictionary = entries[i]
			active_names.append("[%d] %s" % [i + 1, str(entry["name"])])
			var slot_btn := Button.new()
			slot_btn.custom_minimum_size = Vector2(46, 52)
			slot_btn.focus_mode = Control.FOCUS_NONE
			slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			slot_btn.tooltip_text = "[%d] %s\n%s" % [i + 1, str(entry["name"]), str(entry["desc"])]
			slot_btn.disabled = not (bool(entry.get("usable", false)) and can_use_now)
			slot_btn.add_theme_stylebox_override(
				"normal",
				UiSettings.make_button_style(Color(0.14, 0.2, 0.28, 0.96), UiSettings.ACCENT_GOLD, 4, 4, 3, 3))
			slot_btn.add_theme_stylebox_override(
				"hover",
				UiSettings.make_button_style(Color(0.2, 0.3, 0.4, 0.99), UiSettings.ACCENT_GREEN, 4, 4, 3, 3))
			slot_btn.add_theme_stylebox_override(
				"disabled",
				UiSettings.make_button_style(Color(0.1, 0.14, 0.2, 0.72), Color(0.55, 0.48, 0.22, 0.55), 4, 4, 2, 2))
			if bool(entry.get("usable", false)):
				var s_idx := int(entry["slot_index"])
				slot_btn.pressed.connect(func() -> void: GameManager.use_inventory_slot(s_idx))

			var tex := TextureRect.new()
			tex.set_anchors_preset(Control.PRESET_FULL_RECT)
			tex.offset_left = 5
			tex.offset_top = 4
			tex.offset_right = -5
			tex.offset_bottom = -12
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tex.texture = entry["icon"] as Texture2D
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			slot_btn.add_child(tex)

			var key_lbl := UiSettings.make_label("[%d]" % (i + 1), 11, UiSettings.ACCENT_CYAN, 3)
			key_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			key_lbl.offset_top = -14
			key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_btn.add_child(key_lbl)
			_equip_slots_box.add_child(slot_btn)
		else:
			var slot_card := PanelContainer.new()
			slot_card.custom_minimum_size = Vector2(46, 52)
			slot_card.tooltip_text = tr("EMPTY")
			slot_card.add_theme_stylebox_override(
				"panel",
				UiSettings.make_panel_style(Color(0.08, 0.1, 0.14, 0.65), Color(0.26, 0.32, 0.4, 0.5), 6, 6, 2))
			var empty_tex := TextureRect.new()
			empty_tex.texture = EMPTY_SLOT_ICON
			empty_tex.modulate = Color(1, 1, 1, 0.18)
			empty_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			empty_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			empty_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			slot_card.add_child(empty_tex)
			_equip_slots_box.add_child(slot_card)

	if _perm_upgrades_box != null:
		for child in _perm_upgrades_box.get_children():
			child.queue_free()
		var has_perms := not GameManager.permanent_upgrades.is_empty()
		_perm_upgrades_box.visible = has_perms
		if has_perms:
			var star_lbl := UiSettings.make_label("★", 13, Color(0.78, 0.52, 1.0, 1.0), 2)
			_perm_upgrades_box.add_child(star_lbl)
			for upg_id in GameManager.permanent_upgrades:
				var upg_spec := ShopCatalog.get_spec(upg_id)
				if upg_spec.is_empty():
					continue
				var badge := PanelContainer.new()
				badge.custom_minimum_size = Vector2(28, 28)
				badge.tooltip_text = "★ %s\n%s" % [tr(str(upg_spec["name_key"])), tr(str(upg_spec["desc_key"]))]
				badge.add_theme_stylebox_override(
					"panel",
					UiSettings.make_panel_style(Color(0.14, 0.08, 0.24, 0.96), Color(0.78, 0.52, 1.0, 0.9), 3, 3, 2))
				var u_tex := TextureRect.new()
				u_tex.texture = upg_spec["icon"] as Texture2D
				u_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				u_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				u_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				u_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
				badge.add_child(u_tex)
				_perm_upgrades_box.add_child(badge)

	if active_names.is_empty():
		_equip_hint_label.text = tr("No gadgets — buy in Black Market")
		_equip_hint_label.add_theme_color_override("font_color", Color(0.66, 0.72, 0.78))
	else:
		_equip_hint_label.text = " · ".join(active_names)
		_equip_hint_label.add_theme_color_override("font_color", UiSettings.ACCENT_GOLD)


func _is_modal_open() -> bool:
	var shop := get_tree().get_first_node_in_group("black_market_shop")
	if shop != null and shop.visible:
		return true
	var res := get_tree().get_first_node_in_group("heist_result")
	if res != null and res.visible:
		return true
	var pause := get_tree().get_first_node_in_group("pause_menu")
	if pause != null and pause.visible:
		return true
	return false


func _on_bounty_changed(value: int) -> void:
	if value > _last_bounty:
		_loot_flash = 0.65
	_last_bounty = value
	_refresh_economy()


func _on_total_changed(_value: int) -> void:
	_refresh_economy()


func _on_turn_changed(_phase: int) -> void:
	_cached_state_key = ""
	_refresh_economy()
	_refresh_dynamic_state()


func _on_player_spotted(_npc: Node2D, _error_id: StringName, _weight: float) -> void:
	_error_flash = 0.9
	_cached_state_key = ""
	_refresh_dynamic_state()


func _on_locale_changed(_locale: String) -> void:
	_refresh_all()


func _on_inventory_changed() -> void:
	_cached_state_key = ""
	_refresh_equipped_bar()
	_refresh_dynamic_state()


func _on_route_button_pressed() -> void:
	var search := get_tree().get_first_node_in_group("search_phase")
	if search != null and search.has_method("toggle_heist_route"):
		UiSettings.play_toggle()
		search.call("toggle_heist_route")
		_cached_state_key = ""
		_refresh_dynamic_state()


func _on_pause_button_pressed() -> void:
	UiSettings.play_toggle()
	if GameManager.has_method("toggle_pause_menu"):
		GameManager.call("toggle_pause_menu")
