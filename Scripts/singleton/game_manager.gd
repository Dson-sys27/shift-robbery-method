extends Node
## Prototype autoload: builds the procedural casino grid, places actors and
## owns the turn order (player, then every NPC). Run-level state lives in
## RunManager, not here (AGENTS.md section 5).

# Constants
const START_ROOMS: int = 14
const MAX_ROOMS: int = 33  # +10% board size (S40)
const ROOMS_PER_DAY: int = 2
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
const SECURITY_OVERLAY : PackedScene = preload("res://Scenes/security/security_overlay.tscn")
const SEARCH_PHASE : PackedScene = preload("res://Scenes/phases/search_phase.tscn")
const SHOP_UI : PackedScene = preload("res://Scenes/ui/tienda_ui.tscn")
const PAUSE_MENU : PackedScene = preload("res://Scenes/ui/pause_menu.tscn")
const HEIST_RESULT : PackedScene = preload("res://Scenes/ui/heist_result.tscn")
const SONG_CASINO : AudioStream = preload("res://Sounds/Songs/SongCasino.mp3")
const SOUND_WIN : AudioStream = preload("res://Sounds/Effects/SoundWin.mp3")
const SOUND_LOSE : AudioStream = preload("res://Sounds/Effects/SoundLose.mp3")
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


func _process(delta: float) -> void:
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
		end_player_turn()
		return
	# E activates the closest prop in the player's room (slot machine).
	if key_event.is_action_pressed("e_interact"):
		_interact_with_room_prop()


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
	# TODO: +10% room budget is an interim reading of "10% larger boards" (S40).
	var base := START_ROOMS + (day - 1) * ROOMS_PER_DAY
	return mini(ceili(float(base) * 1.1), MAX_ROOMS)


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
	_stop_heist_music()
	_stop_outcome_sfx()
	RunManager.run_log = RunLog.new()
	# A new run starts on day 1: reset the streak total (S32).
	if day <= 1:
		total_bounty = 0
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
	_spawn_slot_machines(day_seed)
	_spawn_npcs(day_seed, day)
	_spawn_security_devices(day_seed, day)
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
	round_number += 1
	turn_phase = TurnPhase.PLAYER
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null and player_node.has_method("begin_turn"):
		var moves := MOVES_PER_TURN + (1 if has_skill("movimiento_extra") else 0)
		player_node.call("begin_turn", moves)
	for device in spawned_devices:
		device.notify_round_started()
	_spawn_reinforcement_if_due()
	turn_changed.emit(turn_phase)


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


## Player escaped via the EXIT room: stop turns, sync loot to RunLog and show
## the Heist Result breakdown screen (GDD 5.1.3, P35, P95 / S36).
func escape_heist() -> void:
	if grid == null or _capture_pending or _is_heist_result_open():
		return
	_turn_token += 1
	_stop_heist_music()
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	if bounty > RunManager.run_log.stolen_value:
		RunManager.run_log.add_loot(bounty - RunManager.run_log.stolen_value)
	if RunManager.run_log.is_success():
		_play_outcome_sfx(SOUND_WIN)  # TODO: confirm victory/capture audio (P66 / S48)
	var run_total := total_bounty
	if RunManager.total_days > 0:
		run_total = RunManager.money + RunManager.run_log.stolen_value
	HighScore.submit(run_total, get_current_day())
	var result := _ensure_heist_result()
	if result == null:
		_on_heist_result_continued()
		return
	result.call("open_result", get_current_day(), RunManager.run_log.stolen_value, run_total, RunManager.run_log)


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
	var search := get_tree().get_first_node_in_group("search_phase")
	if search != null and search.has_method("deactivate_for_overlay"):
		search.call("deactivate_for_overlay")
	turn_phase = TurnPhase.BUSY
	turn_changed.emit(turn_phase)
	shop.call("abrir", total_bounty)


## Spends the run's accumulated money and queues the perk for the next day (S32).
func _on_skill_bought(habilidad: HabilidadData) -> void:
	if habilidad == null or habilidad.precio > total_bounty:
		return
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


func _spawn_slot_machines(day_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x9E3779B9
	var rooms := _ordered_machine_rooms(rng)
	var rows_to_place := rng.randi_range(1, 2)
	var placed := 0
	for room in rooms:
		if placed >= rows_to_place:
			break
		if _contains(room, grid.entrance) or _contains(room, grid.exit):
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
## the zone where the player is at that moment (S46).
func _spawn_reinforcement_if_due() -> void:
	if SecuritySchedule.rounds_until_reinforcement(round_number) > 0:
		return
	var guard := _spawn_guard(grid.entrance_zone, _day_seed ^ (0x165667B1 * round_number))
	guard.investigate(grid.zone_at_cell(grid.player_cell))
	print("[Security] Reinforcement guard arrived on round %d." % round_number)


## Distinct zones for the NPCs, far enough not to see the player at the start.
func _pick_npc_zones(rng: RandomNumberGenerator, count: int) -> Array[int]:
	var result: Array[int] = []
	var candidates: Array[int] = []
	for i in range(grid.zone_count()):
		if grid.find_zone_path(grid.entrance_zone, i).size() >= MIN_GUARD_DISTANCE:
			candidates.append(i)
	_shuffle(candidates, rng)
	for i in range(mini(count, candidates.size())):
		result.append(candidates[i])
	return result


## Spawns the cameras and motion detectors of [param day], one per zone and
## never in the entrance or the exit (S43-S45).
func _spawn_security_devices(day_seed: int, day: int) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = day_seed ^ 0x2545F491
	var amounts := SecuritySchedule.for_day(day)
	var candidates: Array[int] = []
	for i in range(grid.zone_count()):
		if not grid.is_endpoint_zone(i):
			candidates.append(i)
	_shuffle(candidates, rng)
	# A camera always watches its whole room (S51): one per room, leaving a way
	# around them, and no motion detectors under a camera.
	var camera_zones: Array[int] = []
	var filmed_zones: Array[int] = []
	for zone_index in candidates:
		if camera_zones.size() >= int(amounts["cameras"]):
			break
		if filmed_zones.has(zone_index):
			continue
		var filmed := filmed_zones + grid.get_room_zones(grid.get_zone_room(zone_index))
		if _exit_reachable_avoiding(filmed):
			camera_zones.append(zone_index)
			filmed_zones = filmed
	var detector_zones: Array[int] = []
	for zone_index in candidates:
		if detector_zones.size() >= int(amounts["detectors"]):
			break
		if not filmed_zones.has(zone_index):
			detector_zones.append(zone_index)
	for zone_index in camera_zones:
		_spawn_device(SECURITY_CAMERA, zone_index, rng)
	for zone_index in detector_zones:
		_spawn_device(MOTION_DETECTOR, zone_index, rng)


func _spawn_device(device_scene: PackedScene, zone_index: int, rng: RandomNumberGenerator) -> void:
	var device := device_scene.instantiate() as SecurityDevice
	get_tree().current_scene.add_child(device)
	device.player_spotted.connect(player_spotted.emit)
	device.setup(zone_index, rng)
	spawned_devices.append(device)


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
		if prop == null or prop.is_in_group("slot_machine_spawn"):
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
