class_name SafeTreasure
extends InteractivePref
## Major heist objective (exactly 1 per level, S57).
## Displays SafeClose.png until opened, then switches to SafeOpen.png.
## When the player stands in its room during their turn, offers two ways to open:
## 1) Press E (or click Silent Crack): spends 2 complete player turns silently
##    and plays SoundGetCoin2.mp3 when opened.
## 2) Click Force Open [F]: spends 1 full player turn, plays SoundPlayerNoise.mp3
##    and alerts nearby guards to investigate (S65).
## Can also be opened instantly & silently with the "abrecajas_silencioso" gadget.
## TODO: safe reward scaling and 2-turn silent vs loud rules are not confirmed (P87, P91 / S57).

const TEX_SAFE_CLOSED: Texture2D = preload("res://Textures/Security/SafeClose.png")
const TEX_SAFE_OPEN: Texture2D = preload("res://Textures/Security/SafeOpen.png")

var room_index: int = -1
var reward_value: int = 750
var is_open: bool = false
## Remaining additional player turns needed to finish silent cracking (1 after Turn 1).
var cracking_turns_left: int = 0

var _ui_layer: CanvasLayer = null
var _prompt_panel: PanelContainer = null
var _title_label: Label = null
var _silent_btn: Button = null
var _loud_btn: Button = null
var _gadget_btn: Button = null

@onready var _sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super()
	add_to_group("safe_treasure")
	if _sprite != null:
		_sprite.texture = TEX_SAFE_CLOSED
	_build_prompt_ui()
	UiSettings.locale_changed.connect(_on_locale_changed)


func _process(_delta: float) -> void:
	_update_prompt_visibility()


func _unhandled_input(event: InputEvent) -> void:
	if is_open or cracking_turns_left > 0 or _prompt_panel == null or not _prompt_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_F:
			open_loud_instant()
			get_viewport().set_input_as_handled()


func setup(target_room: int, cell: Vector2i, reward: int) -> void:
	room_index = target_room
	reward_value = maxi(reward, 200)
	is_open = false
	cracking_turns_left = 0
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_sprite.texture = TEX_SAFE_CLOSED
	var grid: CasinoGrid = GameManager.grid
	if grid != null:
		global_position = grid.cell_to_world(cell)
		refresh_grid_cell()
	_refresh_prompt_texts()


## True while the player is midway through the 2-turn silent safe crack.
func is_cracking() -> bool:
	return not is_open and cracking_turns_left > 0


## Pressing E in the safe room starts the 2-full-turn silent opening.
func interact() -> void:
	start_silent_crack()


## Effective reward after applying run-permanent loot upgrades (Golden Gloves, S66).
func get_effective_reward() -> int:
	return maxi(int(round(float(reward_value) * GameManager.get_loot_multiplier() / 25.0)) * 25, 200)


## Option 1: Spends 2 complete player turns to open silently (or 1 turn with Master Stethoscope, S66).
func start_silent_crack() -> void:
	if is_open or cracking_turns_left > 0 or not GameManager.is_player_turn():
		return
	if not player_in_range() or GameManager.is_capture_pending():
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null and bool(player_node.get("is_moving")):
		return
	if GameManager.has_permanent_upgrade("estetoscopio_pro"):
		if player_node != null:
			player_node.set("moves_left", 0)
			player_node.set("is_moving", true)
		_complete_open(false)
		await get_tree().create_timer(0.35).timeout
		if player_node != null and is_instance_valid(player_node):
			player_node.set("is_moving", false)
		if not is_inside_tree() or GameManager.is_capture_pending():
			return
		GameManager.end_player_turn()
		return
	cracking_turns_left = 1
	if player_node != null:
		player_node.set("moves_left", 0)
	GameManager.show_world_floater(
		global_position + Vector2(0, -18),
		tr("CRACKING SAFE (1/2)..."),
		UiSettings.ACCENT_CYAN)
	_update_prompt_visibility()
	GameManager.end_player_turn()


## Called by GameManager at the start of the player's next turn to spend the 2nd full turn.
func resolve_second_cracking_turn() -> void:
	if is_open or cracking_turns_left <= 0:
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null:
		player_node.set("moves_left", 0)
		player_node.set("is_moving", true)
	cracking_turns_left = 0
	_complete_open(false)
	await get_tree().create_timer(0.35).timeout
	if player_node != null and is_instance_valid(player_node):
		player_node.set("is_moving", false)
	if not is_inside_tree() or GameManager.is_capture_pending():
		return
	GameManager.end_player_turn()


## Option 2: Forces open spending 1 full turn, plays SoundPlayerNoise.mp3 and alerts guards (S65).
func open_loud_instant() -> void:
	if is_open or cracking_turns_left > 0 or not GameManager.is_player_turn():
		return
	if not player_in_range() or GameManager.is_capture_pending():
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null and bool(player_node.get("is_moving")):
		return
	if player_node != null:
		player_node.set("moves_left", 0)
		player_node.set("is_moving", true)
	_complete_open(true)
	await get_tree().create_timer(0.35).timeout
	if player_node != null and is_instance_valid(player_node):
		player_node.set("is_moving", false)
	if not is_inside_tree() or GameManager.is_capture_pending():
		return
	GameManager.end_player_turn()


## Gadget hook ("abrecajas_silencioso"): opens immediately (0 turns) with zero noise.
func open_with_silent_cracker() -> bool:
	if is_open or not player_in_range():
		return false
	cracking_turns_left = 0
	_complete_open(false)
	return true


func _complete_open(make_noise: bool) -> void:
	if is_open:
		return
	is_open = true
	cracking_turns_left = 0
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_sprite.texture = TEX_SAFE_OPEN
	_update_prompt_visibility()
	var payout := get_effective_reward()
	GameManager.bounty += payout
	GameManager.show_world_floater(
		global_position + Vector2(0, -18),
		"+$%d" % payout,
		UiSettings.ACCENT_GOLD)
	if make_noise:
		GameManager.play_safe_loud_sfx()
		emit_alert()
		var grid: CasinoGrid = GameManager.grid
		if grid != null:
			GameManager.alert_guards_loud(grid.zone_at_world(global_position))
	else:
		GameManager.play_safe_silent_sfx()


func _build_prompt_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 14
	add_child(_ui_layer)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.visible = false
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_left = -210
	_prompt_panel.offset_right = 210
	_prompt_panel.offset_bottom = -16
	_prompt_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG_DARK, UiSettings.ACCENT_GOLD, 14, 10, 5))
	_ui_layer.add_child(_prompt_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_prompt_panel.add_child(vbox)

	_title_label = UiSettings.make_label("", 15, UiSettings.ACCENT_GOLD, 4)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_row)

	_silent_btn = UiSettings.make_button(
		"",
		13,
		Color(0.1, 0.28, 0.36, 0.98),
		Color(0.14, 0.38, 0.48, 0.99),
		UiSettings.ACCENT_CYAN,
		4)
	_silent_btn.pressed.connect(start_silent_crack)
	btn_row.add_child(_silent_btn)

	_loud_btn = UiSettings.make_button(
		"",
		13,
		Color(0.38, 0.14, 0.12, 0.98),
		Color(0.52, 0.2, 0.16, 0.99),
		UiSettings.ACCENT_RED,
		4)
	_loud_btn.pressed.connect(open_loud_instant)
	btn_row.add_child(_loud_btn)

	_gadget_btn = UiSettings.make_button(
		"",
		13,
		Color(0.11, 0.42, 0.22, 0.98),
		Color(0.16, 0.56, 0.3, 0.99),
		UiSettings.ACCENT_GREEN,
		4)
	_gadget_btn.visible = false
	_gadget_btn.pressed.connect(func() -> void:
		GameManager.use_item_by_id("abrecajas_silencioso"))
	vbox.add_child(_gadget_btn)

	_refresh_prompt_texts()


func _refresh_prompt_texts() -> void:
	if _title_label == null:
		return
	_title_label.text = tr("VAULT SAFE  ·  EST. +$%d") % get_effective_reward()
	_silent_btn.text = tr("[E] SILENT (1 TURN)") if GameManager.has_permanent_upgrade("estetoscopio_pro") else tr("[E] SILENT (2 TURNS)")
	_loud_btn.text = tr("[F] FORCE (1 TURN, LOUD!)")
	_gadget_btn.text = tr("USE SAFE CRACKER (INSTANT & SILENT)")


func _update_prompt_visibility() -> void:
	if _prompt_panel == null:
		return
	if is_open or cracking_turns_left > 0 or GameManager.is_search_phase() \
			or not GameManager.is_player_turn() or GameManager.is_capture_pending():
		_prompt_panel.visible = false
		return
	if _is_blocking_ui_open():
		_prompt_panel.visible = false
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node == null or bool(player_node.get("is_moving")):
		_prompt_panel.visible = false
		return
	var show_box := player_in_range()
	if show_box:
		_gadget_btn.visible = GameManager.has_inventory_item("abrecajas_silencioso")
		_refresh_prompt_texts()
	_prompt_panel.visible = show_box


func _is_blocking_ui_open() -> bool:
	for group_name in ["black_market_shop", "heist_result", "pause_menu"]:
		var node := get_tree().get_first_node_in_group(group_name)
		if node != null and bool(node.get("visible")):
			return true
	return false


func _on_locale_changed(_locale: String) -> void:
	_refresh_prompt_texts()
