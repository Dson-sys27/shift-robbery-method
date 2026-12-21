extends Node
## Prototype autoload: builds the procedural casino grid, places actors and
## owns the turn order (player, then every NPC). Run-level state lives in
## RunManager, not here (AGENTS.md section 5).

# Constants
const START_ROOMS: int = 14
const MAX_ROOMS: int = 36  # Expands cleanly across Days 1-12 of the 15-day run (S61, S63)
const ROOMS_PER_DAY: int = 2
const SLOT_MACHINE_MIN_DAY: int = 3
const SEED_STEP: int = 7919
const MACHINES_PER_ROW_MIN: int = 2
const MACHINES_PER_ROW_MAX: int = 4
const MIN_ROOM_SIDE_FOR_MACHINES: int = 5
const PREFERRED_ROOM_SIDE_FOR_MACHINES: int = 7
## Guards spawn at least this many steps away from the entrance (S43).
const MIN_GUARD_DISTANCE: int = 2
const MOVES_PER_TURN: int = 3
## Invest stop every N days, between heists (S32).
const INVEST_EVERY_DAYS: int = 3
## Visible height kept from the old single-board camera (~36 tiles), now
## followed smoothly instead of framing the whole map.
const CAMERA_REFERENCE_SIDE: int = 36
const CAMERA_FOLLOW_SPEED: float = 6.0
const CAMERA_OFFSET := Vector2(0, -8)
enum GAME_STATE{
	starting,
	searching,
	heist,
	improvising,
	end_match
}
enum TurnPhase {
	PLAYER,
	NPCS,
	BUSY
}
const SLOT_MACHINE : PackedScene = preload("res://Scenes/prefabs/animated/slot_machine.tscn")
const STALKER_NPC : PackedScene = preload("res://Scenes/npcs/stalker.tscn")
const SECURITY_CAMERA : PackedScene = preload("res://Scenes/security/security_camera.tscn")
const MOTION_DETECTOR : PackedScene = preload("res://Scenes/security/motion_detector.tscn")
const BREAKABLE_POT_ROOM : PackedScene = preload("res://Scenes/security/breakable_pot_room.tscn")
const CASINO_DECOR : PackedScene = preload("res://Scenes/prefabs/casino_decor.tscn")
const MINOR_TREASURE : PackedScene = preload("res://Scenes/prefabs/minor_treasure.tscn")
const SAFE_TREASURE : PackedScene = preload("res://Scenes/prefabs/safe_treasure.tscn")
const SECURITY_OVERLAY : PackedScene = preload("res://Scenes/security/security_overlay.tscn")
const SEARCH_PHASE : PackedScene = preload("res://Scenes/phases/search_phase.tscn")
const SHOP_UI : PackedScene = preload("res://Scenes/ui/tienda_ui.tscn")
const PAUSE_MENU : PackedScene = preload("res://Scenes/ui/pause_menu.tscn")
const HEIST_RESULT : PackedScene = preload("res://Scenes/ui/heist_result.tscn")
const SONG_CASINO : AudioStream = preload("res://Sounds/Songs/SongCasino.mp3")
const SOUND_WIN : AudioStream = preload("res://Sounds/Effects/SoundWin.mp3")
const SOUND_LOSE : AudioStream = preload("res://Sounds/Effects/SoundLose.mp3")
const SOUND_CAMERA_ALERT : AudioStream = preload("res://Sounds/Effects/SoundCameraAlert.mp3")
const SOUND_POT_BREAK : AudioStream = preload("res://Sounds/Effects/SoundPlayerNoise3.mp3")
const SOUND_COINS : AudioStream = preload("res://Sounds/Effects/SoundCoins.wav")
const SOUND_SAFE_SILENT : AudioStream = preload("res://Sounds/Effects/SoundGetCoin2.mp3")
const SOUND_SAFE_LOUD : AudioStream = preload("res://Sounds/Effects/SoundPlayerNoise.mp3")
const SOUND_GADGET_USE : AudioStream = preload("res://Sounds/Effects/UI_2/switch2.ogg")
const TEX_BLACKJACK : Texture2D = preload("res://Textures/Casino Elements/blackjack_table.png")
const TEX_ROULETTE : Texture2D = preload("res://Textures/Casino Elements/roulette_table.png")
const TEX_LUCKY_DICE : Texture2D = preload("res://Textures/Casino Elements/lucky_dice_sculpture.png")
const TEX_JACKPOT_WHEEL : Texture2D = preload("res://Textures/Casino Elements/jackpot_wheel.png")
const TEX_COCKTAIL_TABLE : Texture2D = preload("res://Textures/Casino Elements/cocktail_table.png")
const TEX_ATM_MACHINE : Texture2D = preload("res://Textures/Casino Elements/atm_machine.png")
## Seconds to play clipped device/pot alert sounds (S53, S54).
const ALERT_CLIP_DURATION: float = 1.0
const ALERT_PLAYER_POOL_SIZE: int = 3
## Minimum day (exclusive) before breakable pot rooms can appear (S54, S61).
const POT_ROOM_MIN_DAY_EXCLUSIVE: int = 2
const POT_ROOM_MAX_PER_LEVEL: int = 4
const DECOR_ROOM_CHANCE: float = 0.78
const MAX_INVENTORY_SLOTS: int = 3
const EXTRA_SLOT_UPGRADE_BONUS: int = 1
const GOLDEN_GLOVES_MULTIPLIER: float = 1.25
const FLASHBANG_RADIUS: int = 3
const RADIO_JAMMER_DELAY: int = 4
const WARP_BEACON_MAX_STEPS: int = 3
const LOUD_SAFE_ALERT_RADIUS: int = 4
## Seconds the capture is shown before the Game Over screen (S31).
const CAPTURE_PAUSE: float = 1.5

# Variables
var map_size: int
var exp_mult: float
var game_state: GAME_STATE
## Money earned in the current level (HUD SCORE); resets every day (S32).
var bounty: int:
	set(value):
		var gained := maxi(value - bounty, 0)
		bounty = value
		if gained > 0:
			total_bounty += gained
		bounty_changed.emit(bounty)
## Accumulated money of the whole streak; this is what the shop spends (S32).
var total_bounty: int:
	set(value):
		total_bounty = value
		total_bounty_changed.emit(total_bounty)
var grid: CasinoGrid = null
var debug_day: int = 0
var spawned_props: Array[Node2D] = []
var spawned_npcs: Array[Node2D] = []
var spawned_devices: Array[SecurityDevice] = []
var turn_phase: TurnPhase = TurnPhase.BUSY
var level_camera: Camera2D = null
var round_number: int = 0
var _turn_token: int = 0
## Seed of the current day, shared by everything spawned during it.
var _day_seed: int = 0
var _capture_pending: bool = false
var _heist_music: AudioStreamPlayer = null
var _outcome_sfx: AudioStreamPlayer = null
var _lose_sfx_played: bool = false
var _alert_players: Array[AudioStreamPlayer] = []
var _alert_timers: Array[float] = []
## Active heist gadgets carried by the player (up to get_max_inventory_slots(), S58, S66).
var inventory: Array[String] = []
## Run-permanent passive upgrades owned for all remaining days of the current run (S66).
## TODO: run-permanent passive upgrades are not confirmed in GDD (P39, P88, P90 / S66).
var permanent_upgrades: Array[String] = []
## Remaining rounds of Smoke Bomb cover (S58).
var smoke_rounds_left: int = 0
## Remaining Fake Badge charges that cancel the next security detection/error (S66).
var badge_shield_charges: int = 0
## Round number on which the next guard reinforcement wave enters (supports Radio Jammer delay, S66).
var _next_reinforcement_round: int = -1
## Reference to today's single major SafeVault and treasure room indices (S56, S57).
var active_safe: SafeTreasure = null
var safe_room_index: int = -1
var minor_treasure_rooms: Array[int] = []
## Perks bought during Invest, activated when the next day starts.
var _pending_skills: Dictionary = {}
## Perks active only during the current day (S32).
var _active_skills: Dictionary = {}

## Emitted whenever the active turn changes (player, NPCs or rebuilding).
signal turn_changed(phase: int)
## Emitted whenever the prototype score changes.
signal bounty_changed(value: int)
## Emitted whenever the run's accumulated money changes (shop, S32).
signal total_bounty_changed(value: int)
## Relayed from the NPCs and the security devices so the security overlay can react (S31).
signal player_spotted(npc: Node2D, error_id: StringName, weight: float)
signal player_captured(npc: Node2D)
## Emitted when the tactical Search phase starts or finishes (S33).
signal search_phase_changed(active: bool)
## Emitted whenever carried heist items change (bought, used or reset on Day 1).
signal inventory_changed


func _ready() -> void:
	# Keep the follow camera fitted if the window is resized.
	get_viewport().size_changed.connect(_configure_camera)
	RunManager.phase_changed.connect(_on_run_phase_changed)
	_heist_music = AudioStreamPlayer.new()
	_heist_music.name = "HeistCasinoMusic"
	_heist_music.stream = SONG_CASINO
	_heist_music.volume_db = -6.0
	if AudioServer.get_bus_index(UiSettings.BUS_MUSIC) >= 0:
		_heist_music.bus = UiSettings.BUS_MUSIC
	_heist_music.finished.connect(_on_heist_music_finished)
	add_child(_heist_music)
	_outcome_sfx = AudioStreamPlayer.new()
	_outcome_sfx.name = "HeistOutcomeSfx"
	_outcome_sfx.volume_db = -5.0
	_outcome_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		_outcome_sfx.bus = UiSettings.BUS_SFX
	add_child(_outcome_sfx)
	for i in range(ALERT_PLAYER_POOL_SIZE):
		var alert_player := AudioStreamPlayer.new()
		alert_player.name = "HeistAlertSfx%d" % i
		alert_player.volume_db = -4.0
		if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
			alert_player.bus = UiSettings.BUS_SFX
		add_child(alert_player)
		_alert_players.append(alert_player)
		_alert_timers.append(0.0)
	check_if_loaded()
	if game_state != GAME_STATE.searching:
		return
	initialize_for_day(get_current_day())


func _exit_tree() -> void:
	if _heist_music != null:
		_heist_music.stop()
		_heist_music.stream = null
	if _outcome_sfx != null:
		_outcome_sfx.stop()
		_outcome_sfx.stream = null
	for alert_player in _alert_players:
		if alert_player != null:
			alert_player.stop()
			alert_player.stream = null


func _process(delta: float) -> void:
	_tick_clipped_sfx(delta)
	# Reset cached level state when leaving main.tscn (e.g. Invest / Game Over / Menu).
	if grid != null and get_tree().get_first_node_in_group("scenario") == null:
		_reset_level_state()
		return
	# Autoloads can be ready before the main scene exists; retry until it does.
	if grid == null:
		check_if_loaded()
		if game_state == GAME_STATE.searching:
			initialize_for_day(get_current_day())
		return
	if not is_search_phase():
		_follow_camera(delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	# Nothing reacts while the capture is being shown.
	if _capture_pending:
		return
	var key_event := event as InputEventKey
	# The prototype stays in `starting` after setup, so F1 works while it is loaded.
	if key_event.keycode == KEY_F1 and grid != null:
		if _is_shop_open() or _is_heist_result_open():
			return
		debug_next_day()
		return
	# Shift ends the player's turn early (Mayús used to fire the slot machines).
	if key_event.is_action_pressed("shift_interact"):
		if is_player_cracking_safe():
			return
		end_player_turn()
		return
	# E activates the closest prop in the player's room (slot machine, gold or safe).
	if key_event.is_action_pressed("e_interact"):
		if is_player_cracking_safe():
			return
		_interact_with_room_prop()
		return
	# Number keys [1]..[4] trigger equipped heist gadgets during the player's turn.
	if is_player_turn() and not is_search_phase() and not is_player_cracking_safe():
		if not _is_shop_open() and not _is_heist_result_open():
			if key_event.keycode in [KEY_1, KEY_KP_1]:
				use_inventory_slot(0)
			elif key_event.keycode in [KEY_2, KEY_KP_2]:
				use_inventory_slot(1)
			elif key_event.keycode in [KEY_3, KEY_KP_3]:
				use_inventory_slot(2)
			elif key_event.keycode in [KEY_4, KEY_KP_4]:
				use_inventory_slot(3)


func check_if_loaded() -> void:
	var scenario := get_tree().get_first_node_in_group("scenario")
	var player_node := get_tree().get_first_node_in_group("player")
	if scenario != null and player_node != null:
		game_state = GAME_STATE.searching


func get_current_day() -> int:
	if debug_day > 0:
		return debug_day
	return maxi(RunManager.day, 1)


func get_rooms_for_day(day: int) -> int:
	# TODO: balanced tactical room budget 11..26 across days 1-9 (S40, S60).
	return mini(START_ROOMS + (maxi(day, 1) - 1) * ROOMS_PER_DAY, MAX_ROOMS)


## Daily difficulty still grows with the number of rooms; the grid derives the
## square map size from it (CasinoGrid.generate).
func get_new_exp_mult() -> float:
	return float(map_size) / 10.0


## Rebuilds the whole prototype for [param day]: grid, walls, props and actors.
func initialize_for_day(day: int) -> void:
	_turn_token += 1
	_capture_pending = false
	_lose_sfx_played = false
	round_number = 0
	smoke_rounds_left = 0
	badge_shield_charges = 0
	_next_reinforcement_round = SecuritySchedule.first_reinforcement_round(day)
	_stop_heist_music()
	_stop_outcome_sfx()
	_stop_clipped_sfx()
	RunManager.run_log = RunLog.new()
	# A new run starts on day 1: reset the streak total, carried gadgets and run upgrades (S32, S58, S66).
	if day <= 1:
		total_bounty = 0
		var cleared_loadout := false
		if not inventory.is_empty():
			inventory.clear()
			cleared_loadout = true
		if not permanent_upgrades.is_empty():
			permanent_upgrades.clear()
			cleared_loadout = true
		if cleared_loadout:
			inventory_changed.emit()
	if has_permanent_upgrade("identidad_falsa"):
		RunManager.run_log.alert_threshold_bonus = 1.0
		RunManager.run_log.penalty_multiplier = 0.5
	# Bought perks last one day only: promote Invest purchases, then drop the old ones.
	_active_skills = _pending_skills.duplicate()
	_pending_skills.clear()
	turn_phase = TurnPhase.BUSY
	_clear_spawned_props()
	_ensure_security_overlay()
	_ensure_pause_menu()
	var run_seed := RunManager.run_seed
	if run_seed == 0:
		run_seed = randi()
	var day_seed := run_seed + day * SEED_STEP
	_day_seed = day_seed
	grid = CasinoGrid.new()
	grid.generate(day_seed, get_rooms_for_day(day))
	map_size = grid.width
	TerrainGenerator.map_size = map_size
	exp_mult = get_new_exp_mult()
	game_state = GAME_STATE.starting
	bounty = 0
	TerrainGenerator.draw_terrain()
	_spawn_safe_treasure(day_seed, day)
	_spawn_minor_treasures(day_seed, day)
	_spawn_slot_machines(day_seed, day)
	_spawn_npcs(day_seed, day)
	_spawn_security_devices(day_seed, day)
	_spawn_breakable_pot_rooms(day_seed, day)
	_spawn_casino_decorations(day_seed)
	TerrainGenerator.refresh_room_themes()
	# Deferred so the player and NPC nodes finish their own _ready first.
	call_deferred("_place_actors", day_seed)


## Prototype shortcut: F1 advances one day and regenerates everything. Every
## third heist stops at the black market before the next day starts (S32).
func debug_next_day() -> void:
	var next_day := get_current_day() + 1
	if _is_invest_day(next_day):
		_open_shop()
		return
	_advance_prototype_day(next_day)


func _advance_prototype_day(day: int) -> void:
	debug_day = day
	initialize_for_day(day)
	print("Casino prototype: day %d, map %dx%d, rooms %d, npcs %d" % [
		debug_day, grid.width, grid.height, grid.room_count(), spawned_npcs.size()])


func _is_invest_day(day: int) -> bool:
	return day > 1 and (day - 1) % INVEST_EVERY_DAYS == 0


## True when a bought perk is active today.
func has_skill(id: String) -> bool:
	return _active_skills.has(id)


## Queues a perk bought during Invest so it activates on the next day.
func queue_skill_for_next_day(id: String) -> void:
	_pending_skills[id] = true


## True when a perk is already queued for tomorrow's heist.
func is_skill_queued(id: String) -> bool:
	return _pending_skills.has(id)


## True while SongCasino.mp3 is playing during the Heist phase.
func is_heist_music_playing() -> bool:
	return _heist_music != null and _heist_music.playing


## True while SoundWin.mp3 or SoundLose.mp3 is playing.
func is_outcome_sfx_playing() -> bool:
	return _outcome_sfx != null and _outcome_sfx.playing


## Plays the first second of SoundCameraAlert.mp3 when a camera or doorway detector triggers (S53).
func play_camera_alert_sfx() -> void:
	_play_clipped_sfx(SOUND_CAMERA_ALERT, ALERT_CLIP_DURATION)


## Plays the first second of SoundPlayerNoise3.mp3 when a breakable pot shatters (S54).
func play_pot_break_sfx() -> void:
	_play_clipped_sfx(SOUND_POT_BREAK, ALERT_CLIP_DURATION)


## Plays SoundCoins.wav when picking up a minor gold treasure (S56).
func play_coins_sfx() -> void:
	_play_full_sfx(SOUND_COINS)


## Plays SoundGetCoin2.mp3 when opening the Safe silently (S57).
func play_safe_silent_sfx() -> void:
	_play_full_sfx(SOUND_SAFE_SILENT)


## Plays SoundPlayerNoise.mp3 when forcing the Safe open loudly (S57).
func play_safe_loud_sfx() -> void:
	_play_full_sfx(SOUND_SAFE_LOUD)


## True while Smoke Bomb stealth cover is active this round (S58).
func is_smoke_active() -> bool:
	return smoke_rounds_left > 0


## True once the level's Safe has been cracked (or when no Safe spawned).
func is_safe_opened() -> bool:
	return active_safe == null or not is_instance_valid(active_safe) or active_safe.is_open


## True while the player is spending their 2nd turn cracking the Safe silently (S57).
func is_player_cracking_safe() -> bool:
	return active_safe != null and is_instance_valid(active_safe) and active_safe.is_cracking()


## Shows a floating world-space popup through SecurityOverlay.
func show_world_floater(world_pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	var overlay := get_tree().get_first_node_in_group("security_overlay") as SecurityOverlay
	if overlay != null:
		overlay.add_floater(world_pos, text, color)


## Alerts guards within a wide radius (and at least the nearest guard) when the safe is forced loudly.
func alert_guards_loud(zone_index: int) -> void:
	if grid == null or zone_index < 0:
		return
	var alerted_any := false
	var closest_guard: StalkerNpc = null
	var closest_dist := 999999
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard == null or not is_instance_valid(guard) or guard.is_stunned():
			continue
		if guard.state == StalkerNpc.AIState.CHASE:
			alerted_any = true
			continue
		var steps := 0 if guard.current_zone == zone_index else grid.find_zone_path(guard.current_zone, zone_index).size()
		if guard.current_zone != zone_index and steps == 0:
			continue
		if steps <= LOUD_SAFE_ALERT_RADIUS:
			guard.investigate(zone_index)
			alerted_any = true
		elif steps < closest_dist:
			closest_dist = steps
			closest_guard = guard
	if not alerted_any and closest_guard != null:
		closest_guard.investigate(zone_index)


# --- Heist Inventory, Active Gadgets & Permanent Upgrades (S58, S66) ---

## Current consumable gadget slot capacity (3 base, 4 with Utility Belt upgrade).
func get_max_inventory_slots() -> int:
	return MAX_INVENTORY_SLOTS + (EXTRA_SLOT_UPGRADE_BONUS if has_permanent_upgrade("cinturon_tactico") else 0)


## Effective room steps per player turn (base 3 + legacy perk + Runner Shoes permanent upgrade).
func get_moves_per_turn() -> int:
	var bonus := 0
	if has_skill("movimiento_extra"):
		bonus += 1
	if has_permanent_upgrade("zapatillas_fuga"):
		bonus += 1
	return MOVES_PER_TURN + bonus


## Loot value multiplier applied to Vault Safes and Minor Gold Pallets (Golden Gloves upgrade).
func get_loot_multiplier() -> float:
	return GOLDEN_GLOVES_MULTIPLIER if has_permanent_upgrade("guantes_oro") else 1.0


## True when the Black Market VIP permanent discount (-20%) is owned.
func has_vip_discount() -> bool:
	return has_permanent_upgrade("tarjeta_vip")


## True when run-permanent upgrade [param upgrade_id] is owned.
func has_permanent_upgrade(upgrade_id: String) -> bool:
	return permanent_upgrades.has(upgrade_id)


## Grants a run-permanent upgrade once for the rest of the current run (S66).
func add_permanent_upgrade(upgrade_id: String) -> bool:
	if upgrade_id.is_empty() or permanent_upgrades.has(upgrade_id):
		return false
	permanent_upgrades.append(upgrade_id)
	inventory_changed.emit()
	return true


## True when [param item_id] (active gadget or permanent upgrade) can currently be purchased.
func can_buy_shop_item(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	if ShopCatalog.is_permanent(item_id):
		return not has_permanent_upgrade(item_id)
	return can_add_inventory_item(item_id)


## Adds either a permanent upgrade or an active gadget to the player's loadout.
func acquire_shop_item(item_id: String) -> bool:
	if ShopCatalog.is_permanent(item_id):
		return add_permanent_upgrade(item_id)
	return add_inventory_item(item_id)


## True while at least one Fake Badge stealth shield charge is ready (S66).
func has_badge_shield() -> bool:
	return badge_shield_charges > 0


## Consumes one Fake Badge charge to block a security detection/error completely (S66).
func try_consume_badge_shield(world_pos: Vector2) -> bool:
	if badge_shield_charges <= 0:
		return false
	badge_shield_charges -= 1
	_play_full_sfx(SOUND_GADGET_USE)
	show_world_floater(world_pos + Vector2(0, -22), tr("FAKE BADGE BLOCKED!"), UiSettings.ACCENT_GOLD)
	inventory_changed.emit()
	turn_changed.emit(turn_phase)
	return true


## Rounds left until the next guard reinforcement wave (0 = arrives this round).
func rounds_until_reinforcement() -> int:
	if _next_reinforcement_round < 0:
		return SecuritySchedule.rounds_until_reinforcement(round_number, get_current_day())
	return maxi(_next_reinforcement_round - round_number, 0)


func can_add_inventory_item(item_id: String = "") -> bool:
	if inventory.size() >= get_max_inventory_slots():
		return false
	if item_id != "" and inventory.has(item_id):
		return false
	return true


func has_inventory_item(item_id: String) -> bool:
	return inventory.has(item_id)


func add_inventory_item(item_id: String) -> bool:
	if item_id.is_empty() or not can_add_inventory_item(item_id):
		return false
	inventory.append(item_id)
	inventory_changed.emit()
	return true


func use_inventory_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= inventory.size():
		return false
	var item_id := inventory[slot_index]
	if not _execute_gadget(item_id):
		UiSettings.play_click()
		return false
	_play_full_sfx(SOUND_GADGET_USE)
	inventory.remove_at(slot_index)
	inventory_changed.emit()
	turn_changed.emit(turn_phase)
	return true


func use_item_by_id(item_id: String) -> bool:
	var idx := inventory.find(item_id)
	if idx < 0:
		return false
	return use_inventory_slot(idx)


func _execute_gadget(item_id: String) -> bool:
	if grid == null or is_search_phase() or not is_player_turn() or _capture_pending or is_player_cracking_safe():
		return false
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node == null or bool(player_node.get("is_moving")):
		return false
	var p_cell := grid.player_cell
	var p_zone := grid.zone_at_cell(p_cell)
	var p_room := grid.room_at_cell(p_cell)
	var floater_pos := player_node.global_position + Vector2(0, -20)

	match item_id:
		"inhibidor_camara":
			var best_cam: SecurityCamera = null
			var best_dist := 999999
			for device in spawned_devices:
				var cam := device as SecurityCamera
				if cam == null or cam.is_disabled():
					continue
				if cam.room_index == p_room or cam.is_watching(p_zone):
					best_cam = cam
					best_dist = 0
					break
				var d := grid.find_zone_path(p_zone, cam.zone_index).size()
				if d > 0 and d < best_dist:
					best_dist = d
					best_cam = cam
			if best_cam == null:
				show_world_floater(floater_pos, tr("NO ACTIVE CAMERA"), UiSettings.ACCENT_RED)
				return false
			best_cam.disable_permanently()
			show_world_floater(best_cam.global_position + Vector2(0, -10), tr("CAMERA JAMMED!"), UiSettings.ACCENT_CYAN)
			show_world_floater(floater_pos, tr("CAMERA JAMMED!"), UiSettings.ACCENT_CYAN)
			return true

		"abrecajas_silencioso":
			if active_safe == null or not is_instance_valid(active_safe) or active_safe.is_open or not active_safe.player_in_range():
				show_world_floater(floater_pos, tr("USE IN SAFE ROOM!"), UiSettings.ACCENT_RED)
				return false
			return active_safe.open_with_silent_cracker()

		"cortacircuitos_arco":
			var room_arches: Array[MotionDetector] = []
			var closest_arch: MotionDetector = null
			var best_dist := 999999
			for device in spawned_devices:
				var det := device as MotionDetector
				if det == null or det.is_disabled():
					continue
				var touches_here := grid.get_zone_room(det.zone_index) == p_room \
					or (det.partner_zone >= 0 and grid.get_zone_room(det.partner_zone) == p_room)
				if touches_here:
					room_arches.append(det)
				else:
					var d := grid.find_zone_path(p_zone, det.zone_index).size()
					if d > 0 and d < best_dist:
						best_dist = d
						closest_arch = det
			if not room_arches.is_empty():
				for det in room_arches:
					det.disable_permanently()
					show_world_floater(det.global_position + Vector2(0, -12), tr("DETECTOR OFF!"), UiSettings.ACCENT_CYAN)
				return true
			if closest_arch != null:
				closest_arch.disable_permanently()
				show_world_floater(closest_arch.global_position + Vector2(0, -12), tr("DETECTOR OFF!"), UiSettings.ACCENT_CYAN)
				show_world_floater(floater_pos, tr("DETECTOR OFF!"), UiSettings.ACCENT_CYAN)
				return true
			show_world_floater(floater_pos, tr("NO ACTIVE DETECTOR"), UiSettings.ACCENT_RED)
			return false

		"dardo_sedante":
			var target_guard: StalkerNpc = null
			var best_steps := 999999
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard == null or not is_instance_valid(guard) or guard.is_stunned() or guard.current_zone < 0:
					continue
				var steps := 0 if guard.current_zone == p_zone else grid.find_zone_path(p_zone, guard.current_zone).size()
				if guard.current_zone != p_zone and steps == 0:
					continue
				if steps <= 2 and steps < best_steps:
					best_steps = steps
					target_guard = guard
			if target_guard == null:
				show_world_floater(floater_pos, tr("NO GUARD WITHIN 2 STEPS"), UiSettings.ACCENT_RED)
				return false
			target_guard.stun_for_rounds(2)
			show_world_floater(target_guard.global_position + Vector2(0, -24), tr("STUNNED (2T)!"), UiSettings.ACCENT_CYAN)
			return true

		"senuelo_sonoro":
			var far_zone := -1
			var far_dist := -1
			for z in range(grid.zone_count()):
				if z == p_zone:
					continue
				var d := grid.find_zone_path(p_zone, z).size()
				if d > far_dist:
					far_dist = d
					far_zone = z
			if far_zone < 0:
				return false
			var decoy_cell := grid.get_zone_center(far_zone)
			var layers := get_tree().current_scene.find_child("HeistTacticalLayers", true, false) as HeistTacticalLayers
			if layers != null:
				layers.trigger_noise_ripple(decoy_cell)
			var guards_sorted: Array[StalkerNpc] = []
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard != null and is_instance_valid(guard) and not guard.is_stunned() and guard.state != StalkerNpc.AIState.CHASE:
					guards_sorted.append(guard)
			for i in range(mini(2, guards_sorted.size())):
				guards_sorted[i].investigate(far_zone)
			play_pot_break_sfx()
			show_world_floater(floater_pos, tr("DECOY SENT!"), UiSettings.ACCENT_GOLD)
			return true

		"bomba_humo":
			smoke_rounds_left = maxi(smoke_rounds_left, 0) + 1
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard != null and is_instance_valid(guard):
					guard.check_player()
			show_world_floater(floater_pos, tr("SMOKE COVER (1 ROUND)!"), UiSettings.ACCENT_CYAN)
			return true

		"adrenalina":
			var cur_moves := int(player_node.get("moves_left"))
			player_node.set("moves_left", cur_moves + 3)
			show_world_floater(floater_pos, tr("+3 MOVES!"), UiSettings.ACCENT_GREEN)
			return true

		"pulso_emp":
			var hit_count := 0
			for device in spawned_devices:
				if (device is SecurityCamera or device is MotionDetector) and not device.permanently_disabled:
					device.disable_for_rounds(3)
					hit_count += 1
			if hit_count == 0:
				show_world_floater(floater_pos, tr("NO DEVICES ON MAP"), UiSettings.ACCENT_RED)
				return false
			show_world_floater(floater_pos, tr("EMP! %d DEVICES OFF (2T)") % hit_count, UiSettings.ACCENT_CYAN)
			return true

		"iman_botin":
			var near_pallets: Array[MinorTreasure] = []
			var closest_pallet: MinorTreasure = null
			var best_d := 999999.0
			var near_rooms: Dictionary = {p_room: true}
			for nr in grid.get_room_neighbors(p_room):
				near_rooms[nr] = true
			for node in get_tree().get_nodes_in_group("minor_treasure"):
				var pallet := node as MinorTreasure
				if pallet == null or not is_instance_valid(pallet):
					continue
				if near_rooms.has(pallet.room_index):
					near_pallets.append(pallet)
				var dist_sq := player_node.global_position.distance_squared_to(pallet.global_position)
				if dist_sq < best_d:
					best_d = dist_sq
					closest_pallet = pallet
			if not near_pallets.is_empty():
				for pallet in near_pallets:
					pallet.collect(false)
				return true
			if closest_pallet != null:
				closest_pallet.collect(false)
				show_world_floater(floater_pos, tr("GOLD MAGNETIZED!"), UiSettings.ACCENT_GOLD)
				return true
			show_world_floater(floater_pos, tr("NO GOLD LEFT"), UiSettings.ACCENT_RED)
			return false

		"borrador_pistas":
			var calmed := 0
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard != null and is_instance_valid(guard) and guard.state == StalkerNpc.AIState.INVESTIGATE:
					guard.calm_to_patrol()
					calmed += 1
			var erased := 0
			while erased < 2 and not RunManager.run_log.errors.is_empty():
				RunManager.run_log.errors.pop_back()
				erased += 1
			if erased == 0 and calmed == 0:
				show_world_floater(floater_pos, tr("NO ERRORS TO ERASE"), UiSettings.ACCENT_RED)
				return false
			show_world_floater(floater_pos, tr("TRACES CLEANED!"), UiSettings.ACCENT_GREEN)
			return true

		"granada_cegadora":
			var stunned := 0
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard == null or not is_instance_valid(guard) or guard.is_stunned() or guard.current_zone < 0:
					continue
				var steps := 0 if guard.current_zone == p_zone else grid.find_zone_path(p_zone, guard.current_zone).size()
				if guard.current_zone != p_zone and steps == 0:
					continue
				if steps <= FLASHBANG_RADIUS:
					guard.stun_for_rounds(1)
					show_world_floater(guard.global_position + Vector2(0, -24), tr("FLASHED!"), UiSettings.ACCENT_CYAN)
					stunned += 1
			if stunned == 0:
				show_world_floater(floater_pos, tr("NO GUARD WITHIN 3 STEPS"), UiSettings.ACCENT_RED)
				return false
			show_world_floater(floater_pos, tr("FLASHBANG! %d STUNNED") % stunned, UiSettings.ACCENT_CYAN)
			return true

		"placa_falsa":
			badge_shield_charges += 1
			show_world_floater(floater_pos, tr("STEALTH SHIELD ACTIVE!"), UiSettings.ACCENT_GOLD)
			return true

		"inhibidor_radio":
			if _next_reinforcement_round < 0:
				_next_reinforcement_round = SecuritySchedule.first_reinforcement_round(get_current_day())
			_next_reinforcement_round += RADIO_JAMMER_DELAY
			show_world_floater(floater_pos, tr("REINFORCEMENTS +%dR!") % RADIO_JAMMER_DELAY, UiSettings.ACCENT_CYAN)
			return true

		"baliza_escape":
			if not is_safe_opened():
				show_world_floater(floater_pos, tr("CRACK THE SAFE FIRST!"), UiSettings.ACCENT_RED)
				return false
			if p_room == grid.exit_room:
				show_world_floater(floater_pos, tr("ALREADY AT EXIT!"), UiSettings.ACCENT_RED)
				return false
			var path := grid.find_zone_path(p_zone, grid.exit_zone)
			if path.is_empty():
				return false
			var guard_zones: Dictionary = {}
			for node in get_tree().get_nodes_in_group("npc"):
				var guard := node as StalkerNpc
				if guard != null and is_instance_valid(guard) and not guard.is_stunned() and guard.current_zone >= 0:
					guard_zones[guard.current_zone] = true
			var max_idx := mini(WARP_BEACON_MAX_STEPS, path.size()) - 1
			var target_zone := -1
			for idx in range(max_idx, -1, -1):
				var candidate: int = path[idx]
				if not guard_zones.has(candidate):
					target_zone = candidate
					break
			if target_zone < 0:
				target_zone = path[max_idx]
			if player_node.has_method("set_zone"):
				player_node.call("set_zone", target_zone)
			else:
				player_node.call("set_room", grid.get_zone_room(target_zone))
			notify_player_moved()
			show_world_floater(player_node.global_position + Vector2(0, -20), tr("WARPED TOWARD EXIT!"), UiSettings.ACCENT_CYAN)
			return true

	return false


func next_stage() -> void:
	game_state = GAME_STATE.starting


## True while the tactical Search phase is active before the Heist begins.
func is_search_phase() -> bool:
	return game_state == GAME_STATE.searching


## Starts the Search inspection phase over the already generated level (S33).
func start_search_phase() -> void:
	if grid == null:
		return
	_stop_heist_music()
	game_state = GAME_STATE.searching
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	search_phase_changed.emit(true)
	var search := _ensure_search_phase()
	if search != null:
		search.call("enter_search")


## Ends Search, starts SongCasino.mp3 and begins the Heist turn loop on the same grid (S33).
func finish_search_phase() -> void:
	if not is_search_phase():
		return
	game_state = GAME_STATE.heist
	search_phase_changed.emit(false)
	var search := get_tree().get_first_node_in_group("search_phase")
	if search != null and search.has_method("exit_search"):
		search.call("exit_search")
	_start_heist_music()
	_configure_camera()
	start_player_turn()


## True while the player may move or end the turn.
func is_player_turn() -> bool:
	return turn_phase == TurnPhase.PLAYER


## Gives the player a fresh set of room steps.
func start_player_turn() -> void:
	if grid == null:
		return
	if smoke_rounds_left > 0:
		smoke_rounds_left = maxi(smoke_rounds_left - 1, 0)
	round_number += 1
	turn_phase = TurnPhase.PLAYER
	var player_node := get_tree().get_first_node_in_group("player")
	var continuing_safe := is_player_cracking_safe()
	if player_node != null and player_node.has_method("begin_turn"):
		var moves := 0 if continuing_safe else get_moves_per_turn()
		player_node.call("begin_turn", moves)
	for device in spawned_devices:
		device.notify_round_started()
	_spawn_reinforcement_if_due()
	turn_changed.emit(turn_phase)
	if continuing_safe and active_safe != null and is_instance_valid(active_safe):
		active_safe.resolve_second_cracking_turn()


## Ends the player turn (Shift or after the last room step) and runs the NPCs.
func end_player_turn() -> void:
	if turn_phase != TurnPhase.PLAYER:
		return
	turn_phase = TurnPhase.BUSY
	print("[Turn] Player turn ended.")
	turn_changed.emit(turn_phase)
	_run_npc_turns()


## Lets every NPC look again after a player step (S29): walking into an NPC's
## room gets the player spotted at once. Cameras and detectors react too.
func notify_player_moved() -> void:
	for node in get_tree().get_nodes_in_group("npc"):
		if is_instance_valid(node) and node.has_method("check_player"):
			node.call("check_player")
	for device in spawned_devices:
		device.notify_player_moved()


## True while a capture is shown, just before the Game Over screen.
func is_capture_pending() -> bool:
	return _capture_pending


## An NPC caught the player: stop the turn loop, show the capture for a moment
## and lose the run (S4, S28, S31).
func _on_player_captured(npc: Node2D) -> void:
	if _capture_pending:
		return
	_capture_pending = true
	_stop_heist_music()
	_stop_clipped_sfx()
	_lose_sfx_played = true
	_play_outcome_sfx(SOUND_LOSE)  # TODO: confirm victory/capture audio (P66 / S48)
	_turn_token += 1
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	player_captured.emit(npc)
	var token := _turn_token
	await get_tree().create_timer(CAPTURE_PAUSE).timeout
	if token != _turn_token or not _capture_pending:
		return
	_capture_pending = false
	RunManager.fail_run()


## Adds the security feedback layer to the level once (Scenes/security/).
func _ensure_security_overlay() -> void:
	var scene := get_tree().current_scene
	if scene == null or get_tree().get_first_node_in_group("security_overlay") != null:
		return
	var overlay := SECURITY_OVERLAY.instantiate()
	overlay.add_to_group("security_overlay")
	scene.add_child(overlay)


## Adds the Search phase controller to the level once (Scenes/phases/).
func _ensure_search_phase() -> Node2D:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var existing := get_tree().get_first_node_in_group("search_phase") as Node2D
	if existing != null:
		return existing
	var search := SEARCH_PHASE.instantiate() as Node2D
	if search == null:
		return null
	search.add_to_group("search_phase")
	scene.add_child(search)
	return search


func _on_run_phase_changed(new_phase: RunManager.Phase) -> void:
	match new_phase:
		RunManager.Phase.HEIST:
			_stop_outcome_sfx()
			if is_search_phase():
				finish_search_phase()
		RunManager.Phase.GAME_OVER:
			if not _lose_sfx_played:
				_lose_sfx_played = true
				_play_outcome_sfx(SOUND_LOSE)  # TODO: confirm victory/capture audio (P66 / S48)
		RunManager.Phase.RUN_END:
			_lose_sfx_played = false
			_play_outcome_sfx(SOUND_WIN)  # TODO: confirm victory/capture audio (P66 / S48)
		RunManager.Phase.MENU, RunManager.Phase.SEARCH, RunManager.Phase.INVEST:
			_lose_sfx_played = false
			_stop_outcome_sfx()


func _reset_level_state() -> void:
	_turn_token += 1
	_stop_heist_music()
	_stop_clipped_sfx()
	grid = null
	spawned_props.clear()
	spawned_npcs.clear()
	spawned_devices.clear()
	level_camera = null
	debug_day = 0
	round_number = 0
	game_state = GAME_STATE.starting
	turn_phase = TurnPhase.BUSY
	_capture_pending = false


func _start_heist_music() -> void:
	if _heist_music == null:
		return
	if _heist_music.stream == null:
		_heist_music.stream = SONG_CASINO
	if not _heist_music.playing:
		_heist_music.play()


func _stop_heist_music() -> void:
	if _heist_music != null and _heist_music.playing:
		_heist_music.stop()


func _play_outcome_sfx(stream: AudioStream) -> void:
	if _outcome_sfx == null or stream == null:
		return
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		_outcome_sfx.bus = UiSettings.BUS_SFX
	_outcome_sfx.stop()
	_outcome_sfx.stream = stream
	_outcome_sfx.play()


func _stop_outcome_sfx() -> void:
	if _outcome_sfx != null and _outcome_sfx.playing:
		_outcome_sfx.stop()


func _play_clipped_sfx(stream: AudioStream, max_seconds: float = ALERT_CLIP_DURATION) -> void:
	if stream == null or is_search_phase() or _alert_players.is_empty():
		return
	var chosen_idx := 0
	for i in range(_alert_players.size()):
		if not _alert_players[i].playing:
			chosen_idx = i
			break
	var player := _alert_players[chosen_idx]
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		player.bus = UiSettings.BUS_SFX
	player.stop()
	player.stream = stream
	player.play()
	_alert_timers[chosen_idx] = maxf(max_seconds, 0.05)


func _play_full_sfx(stream: AudioStream) -> void:
	if stream == null or _alert_players.is_empty():
		return
	var chosen_idx := 0
	for i in range(_alert_players.size()):
		if not _alert_players[i].playing:
			chosen_idx = i
			break
	var player := _alert_players[chosen_idx]
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		player.bus = UiSettings.BUS_SFX
	player.stop()
	player.stream = stream
	player.play()
	_alert_timers[chosen_idx] = 0.0


func _tick_clipped_sfx(delta: float) -> void:
	for i in range(_alert_timers.size()):
		if _alert_timers[i] <= 0.0:
			continue
		_alert_timers[i] -= delta
		if _alert_timers[i] <= 0.0:
			_alert_timers[i] = 0.0
			if i < _alert_players.size() and _alert_players[i] != null and _alert_players[i].playing:
				_alert_players[i].stop()


func _stop_clipped_sfx() -> void:
	for i in range(_alert_players.size()):
		if _alert_players[i] != null and _alert_players[i].playing:
			_alert_players[i].stop()
		if i < _alert_timers.size():
			_alert_timers[i] = 0.0


func _on_heist_music_finished() -> void:
	if game_state == GAME_STATE.heist and not _capture_pending and not _is_shop_open() and not _is_heist_result_open():
		_start_heist_music()


## Adds the in-game Pause Menu to the level once (Scenes/ui/).
func _ensure_pause_menu() -> CanvasLayer:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var existing := get_tree().get_first_node_in_group("pause_menu") as CanvasLayer
	if existing != null:
		return existing
	var pause := PAUSE_MENU.instantiate() as CanvasLayer
	if pause == null:
		return null
	scene.add_child(pause)
	return pause


func toggle_pause_menu() -> void:
	var pause := _ensure_pause_menu()
	if pause != null and pause.has_method("toggle_pause"):
		pause.call("toggle_pause")


## Adds the Heist Result breakdown modal to the level once (Scenes/ui/).
func _ensure_heist_result() -> CanvasLayer:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var existing := get_tree().get_first_node_in_group("heist_result") as CanvasLayer
	if existing != null:
		return existing
	var result := HEIST_RESULT.instantiate() as CanvasLayer
	if result == null:
		return null
	scene.add_child(result)
	if not result.is_connected("continued", Callable(self, "_on_heist_result_continued")):
		result.connect("continued", Callable(self, "_on_heist_result_continued"))
	return result


func _is_heist_result_open() -> bool:
	var result := get_tree().get_first_node_in_group("heist_result")
	return result != null and result.visible


## Player escaped via the EXIT room: requires the Safe to be cracked first (S63),
## then syncs net loot (after error percentage penalty) to RunLog and opens HeistResult.
func escape_heist() -> void:
	if grid == null or _capture_pending or _is_heist_result_open():
		return
	if not is_safe_opened():
		UiSettings.play_toggle()
		var player_node := get_tree().get_first_node_in_group("player") as Node2D
		var msg_pos := (player_node.global_position if player_node != null else grid.cell_to_world(grid.exit)) + Vector2(0, -20)
		show_world_floater(msg_pos, tr("CRACK THE SAFE FIRST!"), UiSettings.ACCENT_RED)
		return
	_turn_token += 1
	_stop_heist_music()
	_stop_clipped_sfx()
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	if bounty > RunManager.run_log.stolen_value:
		RunManager.run_log.add_loot(bounty - RunManager.run_log.stolen_value)
	var net_loot := RunManager.run_log.net_stolen_value()
	if RunManager.run_log.is_success():
		_play_outcome_sfx(SOUND_WIN)  # TODO: confirm victory/capture audio (P66 / S48)
	var run_total := total_bounty
	if RunManager.total_days > 0:
		run_total = RunManager.money + net_loot
	HighScore.submit(run_total, get_current_day())
	var result := _ensure_heist_result()
	if result == null:
		_on_heist_result_continued()
		return
	result.call("open_result", get_current_day(), net_loot, run_total, RunManager.run_log)


func _on_heist_result_continued() -> void:
	_stop_outcome_sfx()
	if RunManager.phase == RunManager.Phase.HEIST:
		RunManager.advance()
	else:
		debug_next_day()


## Adds the black-market shop to the level once (Scenes/ui/).
func _ensure_shop() -> CanvasLayer:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var existing := get_tree().get_first_node_in_group("black_market_shop") as CanvasLayer
	if existing != null:
		return existing
	var shop := SHOP_UI.instantiate() as CanvasLayer
	if shop == null:
		return null
	shop.add_to_group("black_market_shop")
	scene.add_child(shop)
	if not shop.is_connected("habilidad_adquirida", Callable(self, "_on_skill_bought")):
		shop.connect("habilidad_adquirida", Callable(self, "_on_skill_bought"))
	if not shop.is_connected("tienda_cerrada", Callable(self, "_on_shop_closed")):
		shop.connect("tienda_cerrada", Callable(self, "_on_shop_closed"))
	return shop


func _is_shop_open() -> bool:
	var shop := get_tree().get_first_node_in_group("black_market_shop")
	return shop != null and shop.visible


## Pauses the turns and offers three perks from the pool (S32).
func _open_shop() -> void:
	var shop := _ensure_shop()
	if shop == null:
		_advance_prototype_day(get_current_day() + 1)
		return
	_stop_heist_music()
	_stop_outcome_sfx()
	_stop_clipped_sfx()
	var search := get_tree().get_first_node_in_group("search_phase")
	if search != null and search.has_method("deactivate_for_overlay"):
		search.call("deactivate_for_overlay")
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	shop.call("abrir", total_bounty)


## Spends the run's accumulated money and adds the gadget/upgrade to the loadout (S32, S58, S66).
func _on_skill_bought(habilidad: HabilidadData) -> void:
	if habilidad == null or habilidad.precio > total_bounty:
		return
	if not ShopCatalog.get_spec(habilidad.id).is_empty():
		if not acquire_shop_item(habilidad.id):
			return
		total_bounty -= habilidad.precio
	else:
		total_bounty -= habilidad.precio
		_pending_skills[habilidad.id] = true
	print("[Shop] Bought %s for %d" % [habilidad.id, habilidad.precio])


## Closing the shop starts the next day, which activates the bought perks.
func _on_shop_closed() -> void:
	_advance_prototype_day(get_current_day() + 1)


## E uses the closest interactive prop sharing the player's room, so two props in
## the same room never fire at once.
func _interact_with_room_prop() -> void:
	if not is_player_turn():
		return
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node == null:
		return
	if grid != null and not bool(player_node.get("is_moving")):
		if int(player_node.get("current_room")) == grid.exit_room:
			escape_heist()
			return
	var closest: Node2D = null
	var closest_distance := INF
	for node in get_tree().get_nodes_in_group("interactive"):
		var prop := node as Node2D
		if prop == null or not is_instance_valid(prop):
			continue
		if not prop.has_method("interact") or not prop.has_method("player_in_range"):
			continue
		if not bool(prop.call("player_in_range")):
			continue
		var distance := player_node.global_position.distance_squared_to(prop.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest = prop
	if closest != null:
		closest.call("interact")


## Every NPC takes one turn with the same room-step budget as the player.
func _run_npc_turns() -> void:
	var token := _turn_token
	for node in get_tree().get_nodes_in_group("npc"):
		if token != _turn_token:
			return
		var npc := node as Node2D
		if npc == null or not is_instance_valid(npc):
			continue
		if npc.has_method("take_turn"):
			await npc.call("take_turn", MOVES_PER_TURN)
			print("[Turn] NPC turn ended: %s." % npc.name)
	if token != _turn_token:
		return
	print("[Turn] NPC phase ended. Player turn started.")
	start_player_turn()


func _clear_spawned_props() -> void:
	for prop in spawned_props:
		if is_instance_valid(prop):
			prop.queue_free()
	spawned_props.clear()
	for npc in spawned_npcs:
		if is_instance_valid(npc):
			npc.queue_free()
	spawned_npcs.clear()
	for device in spawned_devices:
		if is_instance_valid(device):
			device.queue_free()
	spawned_devices.clear()
	active_safe = null
	safe_room_index = -1
	minor_treasure_rooms.clear()


## Spawns exactly 1 Major Safe per level, strictly inside a small (1x1) secluded
## room on an outer corner/edge of the board, and tucked into a room corner (S57).
func _spawn_safe_treasure(day_seed: int, day: int) -> void:
	if grid == null or get_tree().current_scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x7F4A7C15
	safe_room_index = _pick_secluded_small_safe_room(rng)
	if safe_room_index < 0:
		return
	var cell := _pick_safe_corner_cell(safe_room_index, rng)
	if cell == Vector2i(-1, -1):
		cell = _pick_treasure_cell_in_room(safe_room_index, true, rng)
	if cell == Vector2i(-1, -1):
		return
	var min_reward := 300 + (day - 1) * 125
	var max_reward := 400 + (day - 1) * 160
	var raw_reward := float(rng.randi_range(min_reward, max_reward))
	if SecuritySchedule.is_boss_day(day):
		raw_reward *= 1.35
	if day > 15:
		raw_reward *= pow(1.25, float(SecuritySchedule.ante_for_day(day) - 5))
	var reward := int(round(raw_reward / 25.0)) * 25
	var safe := SAFE_TREASURE.instantiate() as SafeTreasure
	if safe == null:
		return
	get_tree().current_scene.add_child(safe)
	safe.z_index = 0
	safe.setup(safe_room_index, cell, reward)
	active_safe = safe
	spawned_props.append(safe)


## Chooses a small (1x1) secluded room located on an outer corner/perimeter of the board,
## avoiding central crossroads and the direct START -> EXIT path (S57).
func _pick_secluded_small_safe_room(rng: RandomNumberGenerator) -> int:
	var min_sx := 999999
	var max_sx := -999999
	var min_sy := 999999
	var max_sy := -999999
	for r in range(grid.room_count()):
		for s in grid.get_room_slot_group(r):
			min_sx = mini(min_sx, s.x)
			max_sx = maxi(max_sx, s.x)
			min_sy = mini(min_sy, s.y)
			max_sy = maxi(max_sy, s.y)
	var center_x := float(min_sx + max_sx) * 0.5
	var center_y := float(min_sy + max_sy) * 0.5

	var main_path_rooms: Dictionary = {
		grid.entrance_room: true,
		grid.exit_room: true,
	}
	for r in grid.find_room_path(grid.entrance_room, grid.exit_room):
		main_path_rooms[r] = true

	var small_rooms: Array[int] = []
	var fallback_rooms: Array[int] = []
	for r in range(grid.room_count()):
		if r == grid.entrance_room or r == grid.exit_room:
			continue
		if grid.get_room_slot_group(r).size() == 1:
			small_rooms.append(r)
		else:
			fallback_rooms.append(r)

	var candidates := small_rooms if not small_rooms.is_empty() else fallback_rooms
	if candidates.is_empty():
		return -1

	# Score every small room by board-corner distance, outer-perimeter position,
	# dead-end/low-door count, and being off the main central path.
	var scores: Dictionary = {}
	var best_score := -999999.0
	for r in candidates:
		var slot: Vector2i = grid.get_room_slot_group(r)[0]
		var on_x_edge := (slot.x == min_sx or slot.x == max_sx)
		var on_y_edge := (slot.y == min_sy or slot.y == max_sy)
		var degree := grid.get_room_neighbors(r).size()
		var dist_start := grid.find_room_path(grid.entrance_room, r).size()
		var radial := absf(float(slot.x) - center_x) + absf(float(slot.y) - center_y)

		var score := radial * 14.0
		if on_x_edge and on_y_edge:
			score += 65.0  # True outer corner of the map
		elif on_x_edge or on_y_edge:
			score += 35.0  # Outer perimeter edge of the map
		else:
			score -= 60.0  # Interior middle room — strongly rejected

		if degree <= 1:
			score += 38.0  # True dead-end vault room
		elif degree == 2:
			score += 18.0  # Corner two-door room
		else:
			score -= 28.0  # Busy 3/4-door crossroads

		if not main_path_rooms.has(r):
			score += 24.0
		if dist_start < 2:
			score -= 45.0
		else:
			score += float(mini(dist_start, 6)) * 4.0

		scores[r] = score
		if score > best_score:
			best_score = score

	# Pick randomly among the top secluded corner candidates so seeds still vary.
	var top_picks: Array[int] = []
	for r in candidates:
		if float(scores[r]) >= best_score - 18.0:
			top_picks.append(r)
	_shuffle(top_picks, rng)
	return top_picks[0] if not top_picks.is_empty() else candidates[0]


## Places the Safe strictly in one of the 4 outer corners of its small 5x5 room
## (preferring top-left corner first so top-right stays free if a camera mounts there).
func _pick_safe_corner_cell(room_idx: int, rng: RandomNumberGenerator) -> Vector2i:
	var slots := grid.get_room_slot_group(room_idx)
	if slots.is_empty():
		return Vector2i(-1, -1)
	var g := grid.get_slot_guide(slots[0])
	var back_corners: Array[Vector2i] = [Vector2i(g.x - 2, g.y - 2)]
	var other_corners: Array[Vector2i] = [
		Vector2i(g.x - 2, g.y + 2),
		Vector2i(g.x + 2, g.y + 2),
		Vector2i(g.x + 2, g.y - 2),
	]
	_shuffle(other_corners, rng)
	for c in back_corners + other_corners:
		if grid.is_in_room(c) and grid.can_occupy(c) and not grid.is_guide(c):
			grid.set_prop(c, true)
			if _grid_stays_connected():
				return c
			grid.set_prop(c, false)
	return Vector2i(-1, -1)


## Spawns a capped, day-scaled random number of Minor Treasure rooms (S56).
func _spawn_minor_treasures(day_seed: int, day: int) -> void:
	if grid == null or get_tree().current_scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x3C6EF372
	var min_count := 1
	var max_count := 1
	if day >= 7:
		min_count = 4
		max_count = 5
	elif day >= 5:
		min_count = 3
		max_count = 4
	elif day >= 3:
		min_count = 2
		max_count = 3
	elif day == 2:
		min_count = 1
		max_count = 2
	var target_count := rng.randi_range(min_count, max_count)
	var candidates: Array[int] = []
	for r in range(grid.room_count()):
		if r == grid.entrance_room or r == grid.exit_room or r == safe_room_index:
			continue
		candidates.append(r)
	_shuffle(candidates, rng)
	var min_reward := 90 + (day - 1) * 45
	var max_reward := 140 + (day - 1) * 70
	for r in candidates:
		if minor_treasure_rooms.size() >= target_count:
			break
		var cell := _pick_treasure_cell_in_room(r, false, rng)
		if cell == Vector2i(-1, -1):
			continue
		var reward := int(round(float(rng.randi_range(min_reward, max_reward)) / 10.0)) * 10
		var pallet := MINOR_TREASURE.instantiate() as MinorTreasure
		if pallet == null:
			continue
		get_tree().current_scene.add_child(pallet)
		pallet.z_index = 0
		pallet.setup(r, cell, reward)
		minor_treasure_rooms.append(r)
		spawned_props.append(pallet)


func _pick_treasure_cell_in_room(room_idx: int, prefer_upper: bool, rng: RandomNumberGenerator) -> Vector2i:
	var slots := grid.get_room_slot_group(room_idx)
	if slots.is_empty():
		return Vector2i(-1, -1)
	var slot := slots[0]
	var g := grid.get_slot_guide(slot)
	var offsets: Array[Vector2i] = []
	if prefer_upper:
		offsets = [
			Vector2i(-1, -2), Vector2i(1, -2),
			Vector2i(-2, -1), Vector2i(2, -1),
			Vector2i(-1, -1), Vector2i(1, -1),
		]
	else:
		offsets = [
			Vector2i(-1, -1), Vector2i(1, -1),
			Vector2i(-1, 1), Vector2i(1, 1),
			Vector2i(-2, -1), Vector2i(2, 1),
		]
	_shuffle(offsets, rng)
	for off in offsets:
		var c := g + off
		if grid.is_in_room(c) and grid.can_occupy(c) and not grid.is_guide(c):
			grid.set_prop(c, true)
			if _grid_stays_connected():
				return c
			grid.set_prop(c, false)
	return Vector2i(-1, -1)


func _spawn_slot_machines(day_seed: int, day: int) -> void:
	# Keep Days 1-2 free of slot machines so early runs are not skewed by gambling (S61).
	if day < SLOT_MACHINE_MIN_DAY:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x9E3779B9
	var rooms := _ordered_machine_rooms(rng)
	var rows_to_place := 1 if day <= 5 else 2
	var placed := 0
	for room in rooms:
		if placed >= rows_to_place:
			break
		if _contains(room, grid.entrance) or _contains(room, grid.exit):
			continue
		var room_idx := grid.room_at_cell(room.position)
		if room_idx == safe_room_index or minor_treasure_rooms.has(room_idx):
			continue
		var count := mini(
			rng.randi_range(MACHINES_PER_ROW_MIN, MACHINES_PER_ROW_MAX), room.size.x - 2)
		if count < MACHINES_PER_ROW_MIN:
			continue
		for start_x in _machine_row_starts(room, count):
			var cells: Array[Vector2i] = []
			for i in range(count):
				# First floor row: the sprite's base touches the wall band above it.
				cells.append(Vector2i(start_x + i, room.position.y))
			if not _free_footprint(cells):
				continue
			_reserve_footprint(cells, true)
			if not _grid_stays_connected():
				_reserve_footprint(cells, false)
				continue
			_spawn_machine_cells(cells)
			placed += 1
			break




## Spawns the guards that SecuritySchedule sets for [param day] (S43).
func _spawn_npcs(day_seed: int, day: int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x1B873593
	var count := int(SecuritySchedule.for_day(day)["guards"])
	var zones := _pick_npc_zones(rng, count)
	for npc_index in range(zones.size()):
		var zone_index := zones[npc_index]
		_spawn_guard(zone_index, day_seed ^ (0x27D4EB2F * (npc_index + 1)))


func _spawn_guard(zone_index: int, guard_seed: int) -> StalkerNpc:
	var npc := STALKER_NPC.instantiate() as StalkerNpc
	get_tree().current_scene.add_child(npc)
	# Share the y-sorting level with the player and the props.
	npc.z_index = 0
	npc.add_to_group("npc")
	npc.set_rng_seed(guard_seed)
	npc.player_captured.connect(_on_player_captured)
	npc.player_spotted.connect(player_spotted.emit)
	npc.set_spawn_zone(zone_index)
	spawned_npcs.append(npc)
	return npc


## Long heists get harder: a new guard walks in through the entrance and heads to
## the zone where the player is at that moment (S46, S66).
func _spawn_reinforcement_if_due() -> void:
	var day := get_current_day()
	if _next_reinforcement_round < 0:
		_next_reinforcement_round = SecuritySchedule.first_reinforcement_round(day)
	if round_number < _next_reinforcement_round:
		return
	_next_reinforcement_round = round_number + SecuritySchedule.reinforcement_interval(day)
	var batch := SecuritySchedule.reinforcement_batch_size(day)
	var target_zone := grid.zone_at_cell(grid.player_cell)
	for i in range(batch):
		var guard := _spawn_guard(grid.entrance_zone, _day_seed ^ (0x165667B1 * (round_number * 13 + i)))
		guard.investigate(target_zone)
	print("[Security] %d reinforcement guard(s) arrived on round %d." % [batch, round_number])


## Distinct zones for the NPCs, far enough not to see the player at the start.
## Biases patrol spawns moderately near the Safe and Minor Treasures (S56, S57).
func _pick_npc_zones(rng: RandomNumberGenerator, count: int) -> Array[int]:
	var result: Array[int] = []
	if count <= 0:
		return result
	var valid: Array[int] = []
	for i in range(grid.zone_count()):
		if grid.find_zone_path(grid.entrance_zone, i).size() >= MIN_GUARD_DISTANCE:
			valid.append(i)
	_shuffle(valid, rng)
	if valid.is_empty():
		return result

	# Progressive Safe guard: ~75% chance on Day 2+ that 1 guard patrols 1-2 steps from the Safe
	# (never starting right inside the Safe zone so approaching is fair).
	if safe_room_index >= 0 and rng.randf() < 0.75:
		var safe_zones := grid.get_room_zones(safe_room_index)
		var near_safe: Array[int] = []
		for z in valid:
			if safe_zones.has(z):
				continue
			for sz in safe_zones:
				var d := grid.find_zone_path(z, sz).size()
				if d >= 1 and d <= 2:
					near_safe.append(z)
					break
		_shuffle(near_safe, rng)
		if not near_safe.is_empty():
			result.append(near_safe[0])

	# Moderate Minor Treasure patrol bias (~55% chance to patrol 1-2 steps from a gold room).
	if result.size() < count and not minor_treasure_rooms.is_empty() and rng.randf() < 0.55:
		var near_gold: Array[int] = []
		for z in valid:
			if result.has(z):
				continue
			var z_room := grid.get_zone_room(z)
			for gr in minor_treasure_rooms:
				if z_room == gr:
					continue
				for gz in grid.get_room_zones(gr):
					var d := grid.find_zone_path(z, gz).size()
					if d >= 1 and d <= 2:
						near_gold.append(z)
						break
				if near_gold.has(z):
					break
		_shuffle(near_gold, rng)
		if not near_gold.is_empty():
			result.append(near_gold[0])

	for z in valid:
		if result.size() >= count:
			break
		if not result.has(z):
			result.append(z)
	return result


## Spawns the cameras and doorway detectors of [param day], moderately prioritizing
## approaches to the Safe and Minor Treasures without over-stacking them (S43-S45, S56, S57).
func _spawn_security_devices(day_seed: int, day: int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x2545F491
	var amounts := SecuritySchedule.for_day(day)
	var guard_near_safe := false
	if safe_room_index >= 0:
		for npc_node in spawned_npcs:
			var guard := npc_node as StalkerNpc
			if guard == null:
				continue
			for sz in grid.get_room_zones(safe_room_index):
				var d := grid.find_zone_path(guard.current_zone, sz).size()
				if d >= 1 and d <= 1:
					guard_near_safe = true
					break

	# Order camera candidates: adjacent approach rooms to the Safe / Minor Treasures first
	# (avoiding placing a camera directly inside the Safe room when a guard is already next door).
	var priority_cam_zones: Array[int] = []
	var regular_cam_zones: Array[int] = []
	var treasure_neighbor_rooms: Dictionary = {}
	if safe_room_index >= 0:
		for nr in grid.get_room_neighbors(safe_room_index):
			treasure_neighbor_rooms[nr] = true
		if not guard_near_safe and day >= 5 and rng.randf() < 0.4:
			treasure_neighbor_rooms[safe_room_index] = true
	for gr in minor_treasure_rooms:
		if rng.randf() < 0.5:
			for nr in grid.get_room_neighbors(gr):
				treasure_neighbor_rooms[nr] = true

	for i in range(grid.zone_count()):
		if grid.is_endpoint_zone(i):
			continue
		var z_room := grid.get_zone_room(i)
		if z_room == safe_room_index and guard_near_safe:
			continue
		if treasure_neighbor_rooms.has(z_room):
			priority_cam_zones.append(i)
		else:
			regular_cam_zones.append(i)
	_shuffle(priority_cam_zones, rng)
	_shuffle(regular_cam_zones, rng)
	var candidates := priority_cam_zones + regular_cam_zones

	var camera_zones: Array[int] = []
	var filmed_zones: Array[int] = []
	var used_cam_rooms: Dictionary = {}
	for zone_index in candidates:
		if camera_zones.size() >= int(amounts["cameras"]):
			break
		var z_room := grid.get_zone_room(zone_index)
		if filmed_zones.has(zone_index) or used_cam_rooms.has(z_room):
			continue
		var filmed: Array[int] = filmed_zones.duplicate()
		filmed.append(zone_index)
		if _exit_reachable_avoiding(filmed):
			camera_zones.append(zone_index)
			used_cam_rooms[z_room] = true
			filmed_zones = filmed
	for zone_index in camera_zones:
		_spawn_device(SECURITY_CAMERA, zone_index, rng)
	var detector_doors := _pick_detector_doorways(rng, int(amounts["detectors"]), filmed_zones)
	for door in detector_doors:
		_spawn_doorway_detector(door.x, door.y, rng)


func _spawn_device(device_scene: PackedScene, zone_index: int, rng: RandomNumberGenerator) -> void:
	var device := device_scene.instantiate() as SecurityDevice
	get_tree().current_scene.add_child(device)
	device.player_spotted.connect(player_spotted.emit)
	device.setup(zone_index, rng)
	spawned_devices.append(device)


func _spawn_doorway_detector(zone_a: int, zone_b: int, rng: RandomNumberGenerator) -> void:
	var detector := MOTION_DETECTOR.instantiate() as MotionDetector
	if detector == null:
		return
	get_tree().current_scene.add_child(detector)
	detector.player_spotted.connect(player_spotted.emit)
	detector.setup_doorway(zone_a, zone_b, rng)
	spawned_devices.append(detector)


## Picks up to [param count] inter-room doorways for metal-detector arches (S53),
## avoiding entrance/exit rooms and camera rooms whenever possible.
func _pick_detector_doorways(rng: RandomNumberGenerator, count: int, filmed_zones: Array[int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if count <= 0:
		return result
	var preferred: Array[Vector2i] = []
	var fallback: Array[Vector2i] = []
	var seen_edges: Dictionary = {}
	for z_a in range(grid.zone_count()):
		var room_a := grid.get_zone_room(z_a)
		for z_b in grid.get_zone_neighbors(z_a):
			var room_b := grid.get_zone_room(z_b)
			if room_a == room_b:
				continue
			var edge := Vector2i(mini(z_a, z_b), maxi(z_a, z_b))
			if seen_edges.has(edge):
				continue
			seen_edges[edge] = true
			var touches_endpoint := grid.is_endpoint_zone(edge.x) or grid.is_endpoint_zone(edge.y)
			var touches_camera := filmed_zones.has(edge.x) or filmed_zones.has(edge.y)
			if not touches_endpoint and not touches_camera:
				preferred.append(edge)
			elif not (grid.is_endpoint_zone(edge.x) and grid.is_endpoint_zone(edge.y)):
				fallback.append(edge)
	_shuffle(preferred, rng)
	_shuffle(fallback, rng)
	# Moderately bias 1 doorway arch onto a Safe or Minor Treasure entrance (~60%).
	var treasure_edges: Array[Vector2i] = []
	var other_preferred: Array[Vector2i] = []
	for edge in preferred:
		var ra := grid.get_zone_room(edge.x)
		var rb := grid.get_zone_room(edge.y)
		var touches_treasure := (ra == safe_room_index or rb == safe_room_index \
			or minor_treasure_rooms.has(ra) or minor_treasure_rooms.has(rb))
		if touches_treasure and rng.randf() < 0.6:
			treasure_edges.append(edge)
		else:
			other_preferred.append(edge)
	var all_edges := treasure_edges + other_preferred + fallback
	var used_rooms: Dictionary = {}
	var chosen_edges: Dictionary = {}
	# First pass: spread arches across distinct rooms so one tiny room doesn't get walled in.
	for edge in all_edges:
		if result.size() >= count:
			break
		var ra := grid.get_zone_room(edge.x)
		var rb := grid.get_zone_room(edge.y)
		if used_rooms.has(ra) or used_rooms.has(rb):
			continue
		used_rooms[ra] = true
		used_rooms[rb] = true
		chosen_edges[edge] = true
		result.append(edge)
	# Second pass if the board has fewer spread-out rooms than requested detectors.
	for edge in all_edges:
		if result.size() >= count:
			break
		if not chosen_edges.has(edge):
			chosen_edges[edge] = true
			result.append(edge)
	return result


## Spawns scaling breakable pot rooms from day 3 onward (S54, S61).
func _spawn_breakable_pot_rooms(day_seed: int, day: int) -> void:
	if day <= POT_ROOM_MIN_DAY_EXCLUSIVE or get_tree().current_scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x4CF5AD43
	var min_pots := 1
	var max_pots := 2
	if day >= 7:
		min_pots = 3
		max_pots = POT_ROOM_MAX_PER_LEVEL
	elif day >= 5:
		min_pots = 2
		max_pots = 3
	var target_count := rng.randi_range(min_pots, max_pots)
	if target_count <= 0:
		return
	var camera_rooms: Dictionary = {}
	for device in spawned_devices:
		var cam := device as SecurityCamera
		if cam != null:
			camera_rooms[cam.room_index] = true
	var slot_rooms: Dictionary = {}
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var prop := node as Node2D
		if prop != null and is_instance_valid(prop):
			var r := grid.room_at_world(prop.global_position)
			if r >= 0:
				slot_rooms[r] = true
	var preferred_rooms: Array[int] = []
	var fallback_rooms: Array[int] = []
	for room_idx in range(grid.room_count()):
		if room_idx == grid.entrance_room or room_idx == grid.exit_room:
			continue
		if room_idx == safe_room_index or minor_treasure_rooms.has(room_idx):
			continue
		if camera_rooms.has(room_idx):
			continue
		if not slot_rooms.has(room_idx):
			preferred_rooms.append(room_idx)
		else:
			fallback_rooms.append(room_idx)
	_shuffle(preferred_rooms, rng)
	_shuffle(fallback_rooms, rng)
	var pool := preferred_rooms + fallback_rooms
	for i in range(mini(target_count, pool.size())):
		var zones := grid.get_room_zones(pool[i])
		if not zones.is_empty():
			_spawn_device(BREAKABLE_POT_ROOM, zones[0], rng)


## Populates non-endpoint rooms with the 4 allowed casino props placed strictly along
## outer corners and outer perimeter side walls (never in the room center, S55).
func _spawn_casino_decorations(day_seed: int) -> void:
	if grid == null or get_tree().current_scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x6C8E9CF5
	var skip_rooms: Dictionary = {
		grid.entrance_room: true,
		grid.exit_room: true,
	}
	if safe_room_index >= 0:
		skip_rooms[safe_room_index] = true
	for gr in minor_treasure_rooms:
		skip_rooms[gr] = true
	var camera_corner_cells: Dictionary = {}
	for device in spawned_devices:
		if device is BreakablePotRoom:
			skip_rooms[(device as BreakablePotRoom).room_index] = true
		elif device is SecurityCamera:
			var cam_rect := grid.get_zone_rect((device as SecurityCamera).zone_index)
			camera_corner_cells[Vector2i(cam_rect.end.x - 1, cam_rect.position.y)] = true
			camera_corner_cells[Vector2i(cam_rect.end.x - 2, cam_rect.position.y)] = true
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var prop := node as Node2D
		if prop != null and is_instance_valid(prop):
			var r := grid.room_at_world(prop.global_position)
			if r >= 0:
				skip_rooms[r] = true

	for room_idx in range(grid.room_count()):
		if skip_rooms.has(room_idx):
			continue
		if rng.randf() > DECOR_ROOM_CHANCE:
			continue
		_decorate_casino_room(room_idx, rng, camera_corner_cells)


func _decorate_casino_room(room_idx: int, rng: RandomNumberGenerator, blocked_cells: Dictionary) -> void:
	var slots := grid.get_room_slot_group(room_idx)
	if slots.is_empty():
		return
	var room_rect := grid.get_room_rect(room_idx)
	var guide_xs: Dictionary = {}
	var guide_ys: Dictionary = {}
	for s in slots:
		var g := grid.get_slot_guide(s)
		guide_xs[g.x] = true
		guide_ys[g.y] = true

	var top_wall_cells: Array[Vector2i] = []
	var corner_cells: Array[Vector2i] = []
	var side_wall_cells: Array[Vector2i] = []

	for y in range(room_rect.position.y, room_rect.end.y):
		for x in range(room_rect.position.x, room_rect.end.x):
			var is_left_or_right := (x == room_rect.position.x or x == room_rect.end.x - 1)
			var is_top_or_bottom := (y == room_rect.position.y or y == room_rect.end.y - 1)
			# Strictly perimeter edges and outer corners — never interior/center cells.
			if not is_left_or_right and not is_top_or_bottom:
				continue
			# Never align with any movement guide row or column so centers & door lines stay clear.
			if guide_xs.has(x) or guide_ys.has(y):
				continue
			var cell := Vector2i(x, y)
			if not _can_place_perimeter_decor(cell, room_rect, blocked_cells):
				continue
			if is_left_or_right and is_top_or_bottom:
				corner_cells.append(cell)
				if y == room_rect.position.y:
					top_wall_cells.append(cell)
			elif y == room_rect.position.y:
				top_wall_cells.append(cell)
			else:
				side_wall_cells.append(cell)

	_shuffle(top_wall_cells, rng)
	_shuffle(corner_cells, rng)
	_shuffle(side_wall_cells, rng)
	var edge_pool := corner_cells + side_wall_cells
	var upper_or_edge := top_wall_cells + edge_pool
	if upper_or_edge.is_empty():
		return

	var is_big := slots.size() > 1
	var theme := 4 if (is_big and rng.randf() < 0.65) else rng.randi_range(0, 3)
	var placed: Dictionary = {}

	match theme:
		0: # Roulette & Lucky Dice corners
			_try_place_decor(edge_pool, placed, TEX_ROULETTE, Vector2(0, -2), 0.48, rng.randf() < 0.5)
			if rng.randf() < 0.75:
				_try_place_decor(edge_pool, placed, TEX_LUCKY_DICE, Vector2(0, -4), 0.48, false)
			if rng.randf() < 0.5:
				_try_place_decor(edge_pool, placed, TEX_COCKTAIL_TABLE, Vector2(0, -3), 0.48, false)
		1: # Blackjack & Jackpot side parlor
			_try_place_decor(edge_pool, placed, TEX_BLACKJACK, Vector2(0, -2), 0.48, rng.randf() < 0.5)
			if not top_wall_cells.is_empty() and rng.randf() < 0.65:
				_try_place_decor(top_wall_cells, placed, TEX_JACKPOT_WHEEL, Vector2(0, -6), 0.48, false)
			if rng.randf() < 0.5:
				_try_place_decor(edge_pool, placed, TEX_COCKTAIL_TABLE, Vector2(0, -3), 0.48, false)
		2: # Jackpot Wheel & Lucky Dice showcase
			_try_place_decor(upper_or_edge, placed, TEX_JACKPOT_WHEEL, Vector2(0, -6), 0.48, false)
			_try_place_decor(edge_pool, placed, TEX_LUCKY_DICE, Vector2(0, -4), 0.48, false)
			if not top_wall_cells.is_empty() and rng.randf() < 0.45:
				_try_place_decor(top_wall_cells, placed, TEX_ATM_MACHINE, Vector2(0, -5), 0.48, false)
		3: # VIP Cocktail & ATM Lounge
			_try_place_decor(edge_pool, placed, TEX_COCKTAIL_TABLE, Vector2(0, -3), 0.48, false)
			if not top_wall_cells.is_empty():
				_try_place_decor(top_wall_cells, placed, TEX_ATM_MACHINE, Vector2(0, -5), 0.48, rng.randf() < 0.4)
			if rng.randf() < 0.65:
				_try_place_decor(edge_pool, placed, TEX_COCKTAIL_TABLE, Vector2(0, -3), 0.48, true)
		4: # Grand gaming perimeter (merged rooms)
			_try_place_decor(edge_pool, placed, TEX_ROULETTE, Vector2(0, -2), 0.48, false)
			_try_place_decor(edge_pool, placed, TEX_BLACKJACK, Vector2(0, -2), 0.48, true)
			_try_place_decor(upper_or_edge, placed, TEX_JACKPOT_WHEEL, Vector2(0, -6), 0.48, false)
			_try_place_decor(edge_pool, placed, TEX_LUCKY_DICE, Vector2(0, -4), 0.48, false)
			if not top_wall_cells.is_empty():
				_try_place_decor(top_wall_cells, placed, TEX_ATM_MACHINE, Vector2(0, -5), 0.48, false)
			_try_place_decor(edge_pool, placed, TEX_COCKTAIL_TABLE, Vector2(0, -3), 0.48, false)


func _can_place_perimeter_decor(cell: Vector2i, room_rect: Rect2i, blocked_cells: Dictionary) -> bool:
	if blocked_cells.has(cell) or not grid.can_occupy(cell) or grid.is_guide(cell):
		return false
	# Keep at least 2 cells away from any carved doorway outside room_rect.
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if absi(dx) + absi(dy) > 2:
				continue
			var neighbor := cell + Vector2i(dx, dy)
			if not room_rect.has_point(neighbor) and grid.is_walkable(neighbor):
				return false
	return true


func _try_place_decor(candidates: Array[Vector2i], placed: Dictionary, tex: Texture2D,
		sprite_offset: Vector2, sprite_scale: float, flip: bool) -> bool:
	for cell in candidates:
		if placed.has(cell):
			continue
		# Keep at least 2 tiles between furniture pieces so rooms stay airy.
		var too_close := false
		for other: Vector2i in placed.keys():
			if absi(other.x - cell.x) + absi(other.y - cell.y) < 2:
				too_close = true
				break
		if too_close:
			continue
		var decor := CASINO_DECOR.instantiate() as CasinoDecor
		if decor == null:
			return false
		get_tree().current_scene.add_child(decor)
		decor.z_index = 0
		decor.global_position = grid.cell_to_world(cell)
		decor.setup(tex, sprite_offset, sprite_scale, flip)
		spawned_props.append(decor)
		placed[cell] = true
		return true
	return false


## True when the exit can be reached without crossing any of [param blocked].
func _exit_reachable_avoiding(blocked: Array[int]) -> bool:
	var visited: Dictionary = {grid.entrance_zone: true}
	var queue: Array[int] = [grid.entrance_zone]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		if grid.get_zone_room(current) == grid.exit_room:
			return true
		for neighbor in grid.get_zone_neighbors(current):
			if not visited.has(neighbor) and not blocked.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return false


## Rooms that can host a machine row: large ones first, then the rest.
func _ordered_machine_rooms(rng: RandomNumberGenerator) -> Array[Rect2i]:
	var rooms := grid.get_rooms()
	_shuffle(rooms, rng)
	var ordered: Array[Rect2i] = []
	for room in rooms:
		if room.size.x >= MACHINES_PER_ROW_MAX and room.size.y >= PREFERRED_ROOM_SIDE_FOR_MACHINES:
			ordered.append(room)
	for room in rooms:
		if room.size.x < MACHINES_PER_ROW_MAX or room.size.y < MIN_ROOM_SIDE_FOR_MACHINES:
			continue
		if room.size.y >= PREFERRED_ROOM_SIDE_FOR_MACHINES:
			continue
		ordered.append(room)
	return ordered


## Candidate left edges for a row: centered first, then every other position.
func _machine_row_starts(room: Rect2i, count: int) -> Array[int]:
	var first := room.position.x
	var last := room.end.x - count
	var starts: Array[int] = []
	var seen: Dictionary = {}
	var center := room.position.x + (room.size.x - count) / 2
	for candidate in [center, first, last]:
		if candidate < first or candidate > last or seen.has(candidate):
			continue
		seen[candidate] = true
		starts.append(candidate)
	for x in range(first, last + 1):
		if not seen.has(x):
			starts.append(x)
	return starts


func _spawn_machine_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		var machine := SLOT_MACHINE.instantiate() as Node2D
		if machine == null:
			continue
		var parent := get_tree().current_scene
		parent.add_child(machine)
		# The prefab sets z_index 1; share z with the player so y-sorting works.
		machine.z_index = 0
		machine.global_position = grid.cell_to_world(cell)
		machine.add_to_group("slot_machine_spawn")
		if machine.has_method("refresh_grid_cell"):
			machine.call("refresh_grid_cell")
		spawned_props.append(machine)


## The 1x2 footprint is the wall row plus the first floor row; only the floor
## cell blocks movement, while the sprite is drawn upward against the wall.
func _free_footprint(cells: Array[Vector2i]) -> bool:
	for cell in cells:
		if not grid.is_walkable(cell) or grid.has_prop(cell):
			return false
		if grid.is_walkable(cell + Vector2i.UP):
			return false
	return true


func _reserve_footprint(cells: Array[Vector2i], present: bool) -> void:
	for cell in cells:
		grid.set_prop(cell, present)


func _grid_stays_connected() -> bool:
	if not grid.is_cell_connected(grid.entrance, grid.exit):
		return false
	for guide in grid.get_guides():
		if grid.can_occupy(guide) and not grid.is_cell_connected(grid.entrance, guide):
			return false
	return true


func _contains(rect: Rect2i, cell: Vector2i) -> bool:
	return rect.has_point(cell)


## Movement guides are kept free so every slot stays reachable after props (S49).
func _is_movement_guide(cell: Vector2i) -> bool:
	for guide in grid.get_guides():
		if guide == cell:
			return true
	return false


func _place_actors(day_seed: int) -> void:
	if grid == null:
		return
	var used: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x5f3759df
	# Keep the interaction cell in front of every machine free for other props.
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var machine := node as Node2D
		if machine != null:
			var cell := grid.world_to_cell(machine.global_position)
			used[cell] = true
			used[cell + Vector2i.DOWN] = true
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node != null and player_node.has_method("set_room"):
		player_node.call("set_room", grid.entrance_room)
	used[grid.entrance] = true
	grid.player_cell = grid.entrance
	for npc_node in spawned_npcs:
		if not is_instance_valid(npc_node):
			continue
		var npc_zone: int = int(npc_node.get("spawn_zone"))
		if npc_zone >= 0:
			used[grid.get_zone_center(npc_zone)] = true
		if npc_node.has_method("refresh_alert_connections"):
			npc_node.call("refresh_alert_connections")
	# Any other interactive prop keeps its random room-cell placement.
	for prop_node in get_tree().get_nodes_in_group("interactive"):
		var prop := prop_node as Node2D
		if prop == null or prop.is_in_group("slot_machine_spawn") \
				or prop.is_in_group("safe_treasure") or prop.is_in_group("minor_treasure"):
			continue
		var cell := _pick_prop_cell(used, grid.entrance, 2, rng)
		if cell == Vector2i(-1, -1):
			continue
		prop.global_position = grid.cell_to_world(cell)
		used[cell] = true
		if prop.has_method("refresh_grid_cell"):
			prop.call("refresh_grid_cell")
	start_search_phase()


## Fixed zoom with a smooth follow: the doubled map no longer fits on screen.
func _configure_camera() -> void:
	if is_search_phase():
		return
	var scene := get_tree().current_scene
	if scene == null or grid == null:
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null:
		var player_camera := player_node.get_node_or_null("Camera2D") as Camera2D
		if player_camera != null:
			player_camera.enabled = false
	var camera := scene.get_node_or_null("LevelCamera") as Camera2D
	if camera == null:
		return
	level_camera = camera
	camera.enabled = true
	camera.position_smoothing_enabled = false
	camera.position = _camera_target()
	var view := get_viewport().get_visible_rect().size
	var reference := float(CAMERA_REFERENCE_SIDE * CasinoGrid.CELL_SIZE)
	var scale := minf(view.x * 0.95 / reference, view.y * 0.95 / reference)
	camera.zoom = Vector2(scale, scale)
	camera.make_current()


## Smoothly trails the player, keeping the camera move in sync with each step.
func _follow_camera(delta: float) -> void:
	if level_camera == null or not is_instance_valid(level_camera):
		return
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node == null:
		return
	var target := player_node.global_position + CAMERA_OFFSET
	var weight := 1.0 - exp(-CAMERA_FOLLOW_SPEED * delta)
	level_camera.global_position = level_camera.global_position.lerp(target, weight)


func _camera_target() -> Vector2:
	var player_node := get_tree().get_first_node_in_group("player") as Node2D
	if player_node != null:
		return player_node.global_position + CAMERA_OFFSET
	if grid != null:
		return Vector2(grid.width, grid.height) * CasinoGrid.CELL_SIZE * 0.5
	return Vector2.ZERO


## Picks a free cell inside a room for a prop without cutting the map in two.
func _pick_prop_cell(used: Dictionary, origin: Vector2i, min_distance: int, rng: RandomNumberGenerator) -> Vector2i:
	var candidates := grid.get_free_cells()
	_shuffle(candidates, rng)
	for cell in candidates:
		if used.has(cell) or cell == grid.exit or _is_movement_guide(cell):
			continue
		if not grid.is_in_room(cell):
			continue
		if absi(cell.x - origin.x) + absi(cell.y - origin.y) < min_distance:
			continue
		return cell
	return Vector2i(-1, -1)


func _shuffle(cells: Array, rng: RandomNumberGenerator) -> void:
	for i in range(cells.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var temp = cells[i]
		cells[i] = cells[j]
		cells[j] = temp
