class_name SearchPhase
extends Node2D
## Tactical Search phase overlay (GDD 5.1.1, Bloque 5).
## Lets the player freely pan/zoom the full level, preview guard patrols/vision
## on the map, and plot a connected zone route before starting the Heist.
## Route plotting can stay visible as a subtle guide during the Heist ([R]).
## TODO: confirm whether Search routes persist and preview patrols (P75, P86 / S33-S35).

signal heist_route_toggled(visible_in_heist: bool)

const FONT: Font = preload("res://Fonts/Jersey25/Jersey25-Regular.ttf")
const SFX_PLOT: AudioStream = preload("res://Sounds/Effects/UI_2/click1.ogg")
const SFX_UNDO: AudioStream = preload("res://Sounds/Effects/UI_2/switch2.ogg")
const SFX_START: AudioStream = preload("res://Sounds/Effects/UI_2/mouseclick1.ogg")

const COLOR_ROUTE := Color(0.28, 0.9, 1.0, 0.95)
const COLOR_ROUTE_SHADOW := Color(0.02, 0.08, 0.14, 0.85)
const COLOR_ROUTE_HEIST := Color(0.32, 0.92, 1.0, 0.42)
const COLOR_PREVIEW := Color(0.6, 0.96, 1.0, 0.55)
const COLOR_TURN_MARK := Color(1.0, 0.82, 0.25, 0.95)
const COLOR_ENTRANCE := Color(0.35, 1.0, 0.52, 0.95)
const COLOR_EXIT := Color(0.3, 0.92, 1.0, 0.95)
const COLOR_SLOTS := Color(1.0, 0.8, 0.25, 0.95)
const COLOR_SAFE := Color(1.0, 0.62, 0.18, 0.98)
const COLOR_GOLD := Color(1.0, 0.88, 0.3, 0.96)
const COLOR_PATROL_FILL := Color(1.0, 0.78, 0.18, 0.16)
const COLOR_PATROL_BORDER := Color(1.0, 0.78, 0.18, 0.72)
const COLOR_VISION_FILL := Color(1.0, 0.25, 0.22, 0.28)
const COLOR_VISION_BORDER := Color(1.0, 0.35, 0.3, 0.75)
const COLOR_HOVER := Color(0.95, 0.98, 1.0, 0.9)
const COLOR_INSPECT := Color(1.0, 0.86, 0.32, 0.95)

const BTN_START_BG := Color(0.11, 0.46, 0.23, 0.98)
const BTN_START_HOVER := Color(0.15, 0.6, 0.31, 0.98)
const BTN_START_BORDER := Color(0.38, 0.98, 0.56, 0.98)

const PAN_SPEED := 520.0
const ZOOM_STEP := 1.15
const DRAG_THRESHOLD_PX := 6.0
const CAMERA_PADDING_CELLS := 6.0

@export var pan_speed: float = PAN_SPEED

var is_active: bool = false
var planned_route: Array[int] = []
var keep_route_in_heist: bool = true
var show_route_in_heist: bool = true
var show_all_patrols: bool = false
var hovered_zone: int = -1
var inspected_zone: int = -1
var pinned_guard: StalkerNpc = null

var _route_history: Array[int] = []
var _fit_zoom: float = 1.0
var _min_zoom: float = 0.5
var _max_zoom: float = 3.5
var _is_dragging: bool = false
var _drag_button: int = -1
var _drag_start_screen: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _floor_layer: Node2D = null
var _ui_layer: CanvasLayer = null
var _heist_toggle_layer: CanvasLayer = null
var _hidden_gameplay_ui: Array[CanvasLayer] = []
var _time: float = 0.0
var _viewport_connected: bool = false

# Top bar controls
var _title_label: Label = null
var _stats_label: Label = null
var _perks_label: Label = null
var _route_label: Label = null
var _start_button: Button = null
var _pause_button: Button = null

# Bottom-left toolbar controls
var _undo_button: Button = null
var _clear_button: Button = null
var _fit_button: Button = null
var _player_button: Button = null
var _patrols_button: Button = null
var _guide_button: Button = null

# Fallback Heist route toggle pill
var _heist_toggle_button: Button = null

@onready var _music_player: AudioStreamPlayer = $SearchMusic
@onready var _sfx_player: AudioStreamPlayer = $UiSfx


func _ready() -> void:
	z_index = 18
	_build_ui()
	if AudioServer.get_bus_index(UiSettings.BUS_MUSIC) >= 0:
		_music_player.bus = UiSettings.BUS_MUSIC
	if AudioServer.get_bus_index(UiSettings.BUS_SFX) >= 0:
		_sfx_player.bus = UiSettings.BUS_SFX
	_music_player.finished.connect(_on_music_finished)
	UiSettings.locale_changed.connect(_on_locale_changed)
	if not _viewport_connected:
		get_viewport().size_changed.connect(_on_viewport_size_changed)
		_viewport_connected = true
	_ui_layer.visible = false
	_heist_toggle_layer.visible = false


func _exit_tree() -> void:
	_stop_music()
	if _music_player != null:
		_music_player.stream = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
	if _floor_layer != null and is_instance_valid(_floor_layer):
		_floor_layer.queue_free()
	_floor_layer = null
	_hidden_gameplay_ui.clear()


func _process(delta: float) -> void:
	_time += delta
	if is_active:
		_update_camera_pan(delta)
		_attach_floor_layer()
		queue_redraw()
		if _floor_layer != null:
			_floor_layer.queue_redraw()
	elif show_route_in_heist and planned_route.size() >= 2:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_active:
		_handle_search_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_R and planned_route.size() >= 2:
			if not GameManager.is_capture_pending() and not _is_modal_open():
				toggle_heist_route()
				get_viewport().set_input_as_handled()


## Enters the Search phase for the currently generated level without rebuilding it.
## TODO: free camera + full visibility + Search music (P18, P86 / S33).
func enter_search() -> void:
	var grid: CasinoGrid = GameManager.grid
	is_active = true
	_is_dragging = false
	_drag_button = -1
	_drag_moved = false
	hovered_zone = -1
	inspected_zone = -1
	pinned_guard = null
	_route_history.clear()
	planned_route.clear()
	if grid != null and grid.zone_count() > 0:
		planned_route.append(grid.entrance_zone)
	_attach_floor_layer()
	_hide_gameplay_ui()
	_ui_layer.visible = true
	_heist_toggle_layer.visible = false
	_start_music()
	frame_full_map()
	_refresh_ui()
	queue_redraw()
	if _floor_layer != null:
		_floor_layer.queue_redraw()


## Leaves Search and transitions into Heist on the same level grid.
func exit_search() -> void:
	is_active = false
	_is_dragging = false
	_drag_button = -1
	_drag_moved = false
	_stop_music()
	_ui_layer.visible = false
	_restore_gameplay_ui()
	var has_route := planned_route.size() >= 2
	show_route_in_heist = keep_route_in_heist and has_route
	_heist_toggle_layer.visible = has_route and get_tree().get_first_node_in_group("heist_hud") == null
	_refresh_heist_toggle_button()
	heist_route_toggled.emit(show_route_in_heist)
	queue_redraw()
	if _floor_layer != null:
		_floor_layer.queue_redraw()


## Cleans up Search UI/audio and restores gameplay layers before another modal
## overlay (such as the black-market shop) snapshots visible UI.
func deactivate_for_overlay() -> void:
	is_active = false
	_is_dragging = false
	_drag_button = -1
	_drag_moved = false
	_stop_music()
	_ui_layer.visible = false
	_heist_toggle_layer.visible = false
	_restore_gameplay_ui()
	queue_redraw()
	if _floor_layer != null:
		_floor_layer.queue_redraw()


## Frames the entire generated map inside the viewport and resets zoom limits.
func frame_full_map() -> void:
	var camera := _get_camera()
	var grid: CasinoGrid = GameManager.grid
	if camera == null or grid == null:
		return
	_recompute_zoom_bounds()
	var map_px := Vector2(grid.width, grid.height) * float(CasinoGrid.CELL_SIZE)
	camera.position_smoothing_enabled = false
	camera.global_position = map_px * 0.5
	camera.zoom = Vector2(_fit_zoom, _fit_zoom)
	camera.make_current()


## Centers the Search camera on the player's entrance zone at Heist zoom.
func focus_player() -> void:
	var camera := _get_camera()
	var grid: CasinoGrid = GameManager.grid
	if camera == null or grid == null:
		return
	_recompute_zoom_bounds()
	var heist_zoom := _compute_heist_zoom()
	camera.position_smoothing_enabled = false
	camera.global_position = grid.cell_to_world(grid.entrance) + GameManager.CAMERA_OFFSET
	camera.zoom = Vector2(heist_zoom, heist_zoom)
	camera.make_current()


## Extends the planned route from its current end zone to [param zone_index]
## along the shortest connected zone path. Returns true when steps were added.
## TODO: zone-graph route plotting (P86 / S34).
func extend_route_to(zone_index: int) -> bool:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or zone_index < 0 or zone_index >= grid.zone_count():
		return false
	if planned_route.is_empty():
		planned_route.append(grid.entrance_zone)
	var current_tip: int = planned_route[planned_route.size() - 1]
	if zone_index == current_tip:
		return false
	var segment := grid.find_zone_path(current_tip, zone_index)
	if segment.is_empty():
		return false
	_route_history.append(planned_route.size())
	for next_zone in segment:
		planned_route.append(next_zone)
	_play_sfx(SFX_PLOT)
	_refresh_ui()
	queue_redraw()
	return true


## Undoes the last plotted route click segment. Returns true if anything changed.
func undo_route_step() -> bool:
	if _route_history.is_empty():
		return false
	var prev_size: int = _route_history.pop_back()
	planned_route.resize(maxi(prev_size, 1))
	_play_sfx(SFX_UNDO)
	_refresh_ui()
	queue_redraw()
	return true


## Clears the planned route back to the entrance zone.
func clear_route() -> void:
	var grid: CasinoGrid = GameManager.grid
	var had_steps := planned_route.size() > 1
	_route_history.clear()
	planned_route.clear()
	if grid != null and grid.zone_count() > 0:
		planned_route.append(grid.entrance_zone)
	if had_steps:
		_play_sfx(SFX_UNDO)
	_refresh_ui()
	queue_redraw()


## Number of zone-to-zone steps in the currently plotted route.
func get_route_step_count() -> int:
	return maxi(planned_route.size() - 1, 0)


## Effective zone steps per player turn (including active Invest perks & Runner Shoes).
func get_moves_per_turn() -> int:
	return GameManager.get_moves_per_turn()


## Estimated number of player turns needed to walk the plotted route.
func get_estimated_turns() -> int:
	var steps := get_route_step_count()
	if steps == 0:
		return 0
	return ceili(float(steps) / float(maxi(get_moves_per_turn(), 1)))


## Toggles the subtle route guide during Heist.
func toggle_heist_route() -> void:
	if planned_route.size() < 2:
		return
	show_route_in_heist = not show_route_in_heist
	_refresh_heist_toggle_button()
	heist_route_toggled.emit(show_route_in_heist)
	queue_redraw()


## Computes all zones within the guard's patrol radius (matching StalkerNpc BFS).
## TODO: patrol preview during Search (P75, P86 / S35).
func get_guard_patrol_zones(guard: StalkerNpc) -> Array[int]:
	var result: Array[int] = []
	var grid: CasinoGrid = GameManager.grid
	if grid == null or guard == null or not is_instance_valid(guard):
		return result
	var origin: int = guard.spawn_zone
	if origin < 0 or origin >= grid.zone_count():
		return result
	var radius: int = guard.patrol_radius_zones
	var visited: Dictionary = {origin: 0}
	var queue: Array[int] = [origin]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		var dist: int = int(visited[current])
		result.append(current)
		if dist >= radius:
			continue
		for neighbor in grid.get_zone_neighbors(current):
			var next_zone := int(neighbor)
			if visited.has(next_zone):
				continue
			visited[next_zone] = dist + 1
			queue.append(next_zone)
	return result


## Cells of every zone [param guard] watches right now (same rule as the guard, S41).
func get_guard_vision_cells(guard: StalkerNpc) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var grid: CasinoGrid = GameManager.grid
	if grid == null or guard == null or not is_instance_valid(guard):
		return result
	for zone_index in guard.get_watched_zones():
		result.append_array(grid.get_zone_cells(zone_index))
	return result


## Returns structured inspection metadata for [param zone_index].
func get_zone_info(zone_index: int) -> Dictionary:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or zone_index < 0 or zone_index >= grid.zone_count():
		return {}
	var guards_here := 0
	var patrols_here := 0
	for guard in _get_guards():
		if guard.current_zone == zone_index:
			guards_here += 1
		if get_guard_patrol_zones(guard).has(zone_index):
			patrols_here += 1
	var steps_from_entrance := 0
	if zone_index != grid.entrance_zone:
		steps_from_entrance = grid.find_zone_path(grid.entrance_zone, zone_index).size()
	var steps_from_tip := 0
	if not planned_route.is_empty():
		var tip: int = planned_route[planned_route.size() - 1]
		if zone_index != tip:
			steps_from_tip = grid.find_zone_path(tip, zone_index).size()
	return {
		"zone_index": zone_index,
		"is_entrance": grid.get_zone_room(zone_index) == grid.entrance_room,
		"is_exit": grid.get_zone_room(zone_index) == grid.exit_room,
		"slot_machine_count": _count_slot_machines_in_room(grid.get_zone_room(zone_index)),
		"guards_in_zone": guards_here,
		"guards_patrolling": patrols_here,
		"steps_from_entrance": steps_from_entrance,
		"steps_from_route_tip": steps_from_tip,
	}


# --- Input & camera helpers ---

func _handle_search_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_event := event as InputEventKey
		match key_event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				_on_start_heist_pressed()
				get_viewport().set_input_as_handled()
			KEY_F:
				frame_full_map()
				get_viewport().set_input_as_handled()
			KEY_C:
				focus_player()
				get_viewport().set_input_as_handled()
			KEY_P:
				_on_toggle_patrols_pressed()
				get_viewport().set_input_as_handled()
			KEY_BACKSPACE, KEY_Z:
				undo_route_step()
				get_viewport().set_input_as_handled()
			KEY_X:
				clear_route()
				get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at_cursor(ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at_cursor(1.0 / ZOOM_STEP)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_is_dragging = true
				_drag_button = mb.button_index
				_drag_start_screen = mb.position
				_drag_moved = false
			elif _is_dragging and mb.button_index == _drag_button:
				var was_right_click := _drag_button == MOUSE_BUTTON_RIGHT and not _drag_moved
				_is_dragging = false
				_drag_button = -1
				if was_right_click:
					undo_route_step()
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var zone_index := _zone_at_world_tolerant(get_global_mouse_position())
			if zone_index >= 0:
				inspected_zone = zone_index
				pinned_guard = _get_first_guard_in_zone(zone_index)
				extend_route_to(zone_index)
				_refresh_ui()
				queue_redraw()
				if _floor_layer != null:
					_floor_layer.queue_redraw()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging:
			var camera := _get_camera()
			if camera != null:
				camera.global_position -= mm.relative / camera.zoom
				_clamp_camera_to_map(camera)
			if mm.position.distance_to(_drag_start_screen) >= DRAG_THRESHOLD_PX:
				_drag_moved = true
			get_viewport().set_input_as_handled()
			return
		var new_hover := _zone_at_world_tolerant(get_global_mouse_position())
		if new_hover != hovered_zone:
			hovered_zone = new_hover
			queue_redraw()
			if _floor_layer != null:
				_floor_layer.queue_redraw()


func _update_camera_pan(delta: float) -> void:
	var camera := _get_camera()
	if camera == null:
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		return
	camera.global_position += dir * (pan_speed / maxf(camera.zoom.x, 0.01)) * delta
	_clamp_camera_to_map(camera)


func _zoom_at_cursor(factor: float) -> void:
	var camera := _get_camera()
	if camera == null:
		return
	_recompute_zoom_bounds()
	var before_world := get_global_mouse_position()
	var target_zoom := clampf(camera.zoom.x * factor, _min_zoom, _max_zoom)
	camera.zoom = Vector2(target_zoom, target_zoom)
	var after_world := get_global_mouse_position()
	camera.global_position += before_world - after_world
	_clamp_camera_to_map(camera)


func _clamp_camera_to_map(camera: Camera2D) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var pad := CAMERA_PADDING_CELLS * float(CasinoGrid.CELL_SIZE)
	var max_x := float(grid.width * CasinoGrid.CELL_SIZE) + pad
	var max_y := float(grid.height * CasinoGrid.CELL_SIZE) + pad
	camera.global_position = Vector2(
		clampf(camera.global_position.x, -pad, max_x),
		clampf(camera.global_position.y, -pad, max_y))


func _get_camera() -> Camera2D:
	if GameManager.level_camera != null and is_instance_valid(GameManager.level_camera):
		return GameManager.level_camera
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node != null:
		var player_cam := player_node.get_node_or_null("Camera2D") as Camera2D
		if player_cam != null:
			player_cam.enabled = false
	var cam := scene.get_node_or_null("LevelCamera") as Camera2D
	if cam != null:
		GameManager.level_camera = cam
		cam.enabled = true
	return cam


func _compute_heist_zoom() -> float:
	var view := get_viewport().get_visible_rect().size
	var reference := float(GameManager.CAMERA_REFERENCE_SIDE * CasinoGrid.CELL_SIZE)
	return minf(view.x * 0.95 / reference, view.y * 0.95 / reference)


func _recompute_zoom_bounds() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var view := get_viewport().get_visible_rect().size
	var map_px := Vector2(grid.width, grid.height) * float(CasinoGrid.CELL_SIZE)
	_fit_zoom = minf((view.x * 0.88) / maxf(map_px.x, 1.0), (view.y * 0.78) / maxf(map_px.y, 1.0))
	_fit_zoom = maxf(_fit_zoom, 0.25)
	_min_zoom = _fit_zoom * 0.75
	_max_zoom = maxf(_compute_heist_zoom() * 1.4, 3.5)


func _on_viewport_size_changed() -> void:
	if is_active:
		_recompute_zoom_bounds()


# --- World overlays & drawing ---

func _attach_floor_layer() -> void:
	if _floor_layer != null and is_instance_valid(_floor_layer):
		return
	var scenario := get_tree().get_first_node_in_group("scenario")
	if scenario == null:
		return
	_floor_layer = Node2D.new()
	_floor_layer.name = "SearchFloorOverlay"
	_floor_layer.draw.connect(_draw_floor_overlay)
	scenario.add_child(_floor_layer)


func _draw_floor_overlay() -> void:
	if not is_active or _floor_layer == null:
		return
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var cell_px := float(CasinoGrid.CELL_SIZE)

	var slot_rooms := _get_slot_machine_room_counts()
	var gold_rooms := _get_minor_treasure_rooms()
	for room_idx in range(grid.room_count()):
		var rect := _room_world_rect(grid, room_idx)
		if room_idx == grid.entrance_room:
			_floor_layer.draw_rect(rect, Color(COLOR_ENTRANCE, 0.14))
			_floor_layer.draw_rect(rect.grow(-1.0), Color(COLOR_ENTRANCE, 0.9), false, 2.0)
		elif room_idx == grid.exit_room:
			_floor_layer.draw_rect(rect, Color(COLOR_EXIT, 0.14))
			_floor_layer.draw_rect(rect.grow(-1.0), Color(COLOR_EXIT, 0.9), false, 2.0)
		elif room_idx == GameManager.safe_room_index:
			_floor_layer.draw_rect(rect, Color(COLOR_SAFE, 0.15))
			_floor_layer.draw_rect(rect.grow(-1.0), Color(COLOR_SAFE, 0.92), false, 2.0)
		elif gold_rooms.has(room_idx):
			_floor_layer.draw_rect(rect, Color(COLOR_GOLD, 0.11))
			_floor_layer.draw_rect(rect.grow(-1.0), Color(COLOR_GOLD, 0.8), false, 1.6)
		elif slot_rooms.has(room_idx):
			_floor_layer.draw_rect(rect, Color(COLOR_SLOTS, 0.1))
			_floor_layer.draw_rect(rect.grow(-1.0), Color(COLOR_SLOTS, 0.72), false, 1.5)

	var focus_guards := _get_guards_to_preview()
	var patrol_drawn: Dictionary = {}
	for guard in focus_guards:
		for zone_idx in get_guard_patrol_zones(guard):
			if patrol_drawn.has(zone_idx):
				continue
			patrol_drawn[zone_idx] = true
			var zone_rect := _zone_world_rect(grid, zone_idx)
			_floor_layer.draw_rect(zone_rect, COLOR_PATROL_FILL)
			_draw_dashed_rect(_floor_layer, zone_rect.grow(-2.0), COLOR_PATROL_BORDER, 1.5, 4.0)

	var vision_drawn: Dictionary = {}
	for guard in focus_guards:
		for cell in get_guard_vision_cells(guard):
			if vision_drawn.has(cell):
				continue
			vision_drawn[cell] = true
			var cell_rect := Rect2(Vector2(cell) * cell_px, Vector2(cell_px, cell_px))
			_floor_layer.draw_rect(cell_rect, COLOR_VISION_FILL)
			_floor_layer.draw_rect(cell_rect.grow(-0.5), COLOR_VISION_BORDER, false, 1.0)

	if inspected_zone >= 0 and inspected_zone < grid.zone_count():
		var inspect_rect := _zone_world_rect(grid, inspected_zone)
		_floor_layer.draw_rect(inspect_rect.grow(1.5), COLOR_INSPECT, false, 2.0)
	if hovered_zone >= 0 and hovered_zone < grid.zone_count():
		var hover_rect := _zone_world_rect(grid, hovered_zone)
		_floor_layer.draw_rect(hover_rect.grow(2.5), COLOR_HOVER, false, 2.0)


func _draw() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	var draw_route := (is_active or show_route_in_heist) and planned_route.size() >= 2
	if draw_route:
		_draw_planned_route(grid)
	if is_active:
		_draw_hover_preview_route(grid)
		_draw_room_badges(grid)


func _draw_planned_route(grid: CasinoGrid) -> void:
	var moves_per_turn := maxi(get_moves_per_turn(), 1)
	var line_color := COLOR_ROUTE if is_active else COLOR_ROUTE_HEIST
	var line_width := 3.0 if is_active else 2.0
	var pts := PackedVector2Array()
	for zone_idx in planned_route:
		pts.append(grid.cell_to_world(grid.get_zone_center(zone_idx)))

	if is_active:
		draw_polyline(pts, COLOR_ROUTE_SHADOW, line_width + 2.5, true)
	draw_polyline(pts, line_color, line_width, true)

	for i in range(1, pts.size()):
		var from := pts[i - 1]
		var to := pts[i]
		var mid := (from + to) * 0.5
		var dir := (to - from).normalized()
		var side := Vector2(-dir.y, dir.x)
		var arrow_len := 7.0 if is_active else 5.0
		var arrow_w := 4.5 if is_active else 3.2
		var tri := PackedVector2Array([
			mid + dir * arrow_len * 0.6,
			mid - dir * arrow_len * 0.5 + side * arrow_w,
			mid - dir * arrow_len * 0.5 - side * arrow_w,
		])
		draw_colored_polygon(tri, line_color)

	for i in range(1, pts.size()):
		var pos := pts[i]
		var is_turn_end := (i % moves_per_turn == 0)
		if is_active:
			var radius := 8.5 if is_turn_end else 7.0
			draw_circle(pos, radius + 1.5, COLOR_ROUTE_SHADOW)
			draw_circle(pos, radius, COLOR_TURN_MARK if is_turn_end else COLOR_ROUTE)
			_draw_text(self, pos, str(i), 11, Color.BLACK, 0)
		else:
			var r := 3.5 if is_turn_end else 2.5
			draw_circle(pos, r, Color(COLOR_TURN_MARK, 0.52) if is_turn_end else line_color)


func _draw_hover_preview_route(grid: CasinoGrid) -> void:
	if hovered_zone < 0 or hovered_zone >= grid.zone_count() or planned_route.is_empty():
		return
	var tip: int = planned_route[planned_route.size() - 1]
	if hovered_zone == tip:
		return
	var preview := grid.find_zone_path(tip, hovered_zone)
	if preview.is_empty():
		return
	var prev_pos := grid.cell_to_world(grid.get_zone_center(tip))
	for zone_idx in preview:
		var next_pos := grid.cell_to_world(grid.get_zone_center(zone_idx))
		draw_dashed_line(prev_pos, next_pos, COLOR_PREVIEW, 2.5, 5.0)
		draw_circle(next_pos, 3.0, COLOR_PREVIEW)
		prev_pos = next_pos


func _draw_room_badges(grid: CasinoGrid) -> void:
	var bob := Vector2(0, roundf(sin(_time * 3.0) * 1.5))
	var start_rect := _room_world_rect(grid, grid.entrance_room)
	_draw_text(
		self,
		Vector2(start_rect.get_center().x, start_rect.position.y - 10.0) + bob,
		tr("START"),
		13,
		COLOR_ENTRANCE,
		4)
	var exit_rect := _room_world_rect(grid, grid.exit_room)
	_draw_text(
		self,
		Vector2(exit_rect.get_center().x, exit_rect.position.y - 10.0) + bob,
		tr("EXIT"),
		13,
		COLOR_EXIT,
		4)
	var slot_rooms := _get_slot_machine_room_counts()
	for room_idx in slot_rooms.keys():
		var count: int = int(slot_rooms[room_idx])
		var rect := _room_world_rect(grid, int(room_idx))
		var badge := tr("SLOTS x%d") % count
		_draw_text(
			self,
			Vector2(rect.get_center().x, rect.end.y + 11.0),
			badge,
			11,
			COLOR_SLOTS,
			4)
	if GameManager.safe_room_index >= 0 and GameManager.safe_room_index < grid.room_count():
		var safe_rect := _room_world_rect(grid, GameManager.safe_room_index)
		_draw_text(
			self,
			Vector2(safe_rect.get_center().x, safe_rect.position.y - 10.0) + bob,
			tr("SAFE"),
			12,
			COLOR_SAFE,
			4)
	for room_idx in _get_minor_treasure_rooms().keys():
		var g_rect := _room_world_rect(grid, int(room_idx))
		_draw_text(
			self,
			Vector2(g_rect.get_center().x, g_rect.end.y + 11.0),
			tr("GOLD"),
			11,
			COLOR_GOLD,
			4)


func _draw_dashed_rect(canvas: CanvasItem, rect: Rect2, color: Color, width: float, dash: float) -> void:
	var tl := rect.position
	var tr_pt := Vector2(rect.end.x, rect.position.y)
	var br := rect.end
	var bl := Vector2(rect.position.x, rect.end.y)
	canvas.draw_dashed_line(tl, tr_pt, color, width, dash)
	canvas.draw_dashed_line(tr_pt, br, color, width, dash)
	canvas.draw_dashed_line(br, bl, color, width, dash)
	canvas.draw_dashed_line(bl, tl, color, width, dash)


func _draw_text(canvas: CanvasItem, center: Vector2, text: String, font_size: int,
		color: Color, outline: int) -> void:
	var active_font: Font = UiSettings.get_ui_font()
	var width := active_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := center + Vector2(-width * 0.5, font_size * 0.35)
	if outline > 0:
		var outline_color := Color(0, 0, 0, color.a)
		canvas.draw_string_outline(active_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			font_size, outline, outline_color)
	canvas.draw_string(active_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# --- Inspection & entity queries ---

func _zone_at_world_tolerant(world_pos: Vector2) -> int:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return -1
	var exact := grid.zone_at_world(world_pos)
	if exact >= 0:
		return exact
	var cell := grid.world_to_cell(world_pos)
	for zone_idx in range(grid.zone_count()):
		if grid.get_zone_rect(zone_idx).grow(1).has_point(cell):
			return zone_idx
	return -1


func _room_world_rect(grid: CasinoGrid, room_index: int) -> Rect2:
	var room := grid.get_room_rect(room_index)
	return Rect2(
		Vector2(room.position * CasinoGrid.CELL_SIZE),
		Vector2(room.size * CasinoGrid.CELL_SIZE))


func _zone_world_rect(grid: CasinoGrid, zone_index: int) -> Rect2:
	var zone := grid.get_zone_rect(zone_index)
	return Rect2(
		Vector2(zone.position * CasinoGrid.CELL_SIZE),
		Vector2(zone.size * CasinoGrid.CELL_SIZE))


func _get_guards() -> Array[StalkerNpc]:
	var result: Array[StalkerNpc] = []
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard != null and is_instance_valid(guard) and guard.current_zone >= 0:
			result.append(guard)
	return result


func _get_first_guard_in_zone(zone_index: int) -> StalkerNpc:
	for guard in _get_guards():
		if guard.current_zone == zone_index:
			return guard
	return null


func _get_guards_to_preview() -> Array[StalkerNpc]:
	var all_guards := _get_guards()
	if show_all_patrols:
		return all_guards
	var result: Array[StalkerNpc] = []
	var hover_guard := _get_first_guard_in_zone(hovered_zone) if hovered_zone >= 0 else null
	if hover_guard != null:
		result.append(hover_guard)
		return result
	if hovered_zone >= 0:
		for guard in all_guards:
			if get_guard_patrol_zones(guard).has(hovered_zone):
				result.append(guard)
		if not result.is_empty():
			return result
	if pinned_guard != null and is_instance_valid(pinned_guard):
		result.append(pinned_guard)
		return result
	if inspected_zone >= 0:
		for guard in all_guards:
			if guard.current_zone == inspected_zone or get_guard_patrol_zones(guard).has(inspected_zone):
				result.append(guard)
	return result


func _get_slot_machine_room_counts() -> Dictionary:
	var counts: Dictionary = {}
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return counts
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var machine := node as Node2D
		if machine == null or not is_instance_valid(machine):
			continue
		var room_idx := grid.room_at_world(machine.global_position)
		if room_idx >= 0:
			counts[room_idx] = int(counts.get(room_idx, 0)) + 1
	return counts


func _count_slot_machines_in_room(room_index: int) -> int:
	return int(_get_slot_machine_room_counts().get(room_index, 0))


func _get_minor_treasure_rooms() -> Dictionary:
	var rooms: Dictionary = {}
	for node in get_tree().get_nodes_in_group("minor_treasure"):
		var pallet := node as MinorTreasure
		if pallet != null and is_instance_valid(pallet) and pallet.room_index >= 0:
			rooms[pallet.room_index] = true
	return rooms


func _count_route_danger_steps() -> int:
	if planned_route.size() < 2:
		return 0
	var danger_zones: Dictionary = {}
	for guard in _get_guards():
		danger_zones[guard.current_zone] = true
		for zone_idx in get_guard_patrol_zones(guard):
			danger_zones[zone_idx] = true
	var doorway_detectors: Array[MotionDetector] = []
	for device in GameManager.spawned_devices:
		var camera := device as SecurityCamera
		if camera != null:
			for zone_idx in camera.pan_zones + [camera.zone_index]:
				danger_zones[zone_idx] = true
			continue
		var detector := device as MotionDetector
		if detector != null:
			doorway_detectors.append(detector)
			continue
		var pot_room := device as BreakablePotRoom
		if pot_room != null and not pot_room.is_broken:
			for zone_idx in GameManager.grid.get_room_zones(pot_room.room_index):
				danger_zones[zone_idx] = true
	var hits := 0
	for i in range(1, planned_route.size()):
		var step_flagged := danger_zones.has(planned_route[i])
		if not step_flagged:
			for detector in doorway_detectors:
				if detector.crosses_doorway(planned_route[i - 1], planned_route[i]):
					step_flagged = true
					break
		if step_flagged:
			hits += 1
	return hits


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


# --- Gameplay UI hiding / restoring ---

func _hide_gameplay_ui() -> void:
	_hidden_gameplay_ui = _hidden_gameplay_ui.filter(
		func(layer: CanvasLayer) -> bool: return is_instance_valid(layer))
	var scene := get_tree().current_scene
	if scene == null:
		return
	var hud := scene.get_node_or_null("Hud") as CanvasLayer
	if hud != null and hud.visible:
		hud.visible = false
		if not _hidden_gameplay_ui.has(hud):
			_hidden_gameplay_ui.append(hud)
	for overlay in get_tree().get_nodes_in_group("security_overlay"):
		for child in overlay.get_children():
			var layer := child as CanvasLayer
			if layer != null and layer.visible:
				layer.visible = false
				if not _hidden_gameplay_ui.has(layer):
					_hidden_gameplay_ui.append(layer)


func _restore_gameplay_ui() -> void:
	for layer in _hidden_gameplay_ui:
		if is_instance_valid(layer):
			layer.visible = true
	_hidden_gameplay_ui.clear()


# --- Audio ---

func _start_music() -> void:
	if _music_player == null or _music_player.stream == null:
		return
	if not _music_player.playing:
		_music_player.play()


func _stop_music() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()


func _on_music_finished() -> void:
	if is_active and _music_player != null:
		_music_player.play()


func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player == null or stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.play()


# --- UI construction & refresh ---

func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "SearchUiLayer"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(root)

	# Top tactical bar
	var top_panel := PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 12
	top_panel.offset_top = 10
	top_panel.offset_right = -12
	top_panel.offset_bottom = 70
	top_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 14, 8, 4))
	root.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 14)
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_panel.add_child(top_hbox)

	var title_vbox := VBoxContainer.new()
	title_vbox.add_theme_constant_override("separation", 0)
	top_hbox.add_child(title_vbox)

	_title_label = UiSettings.make_display_label("", 26, COLOR_EXIT, 5)
	title_vbox.add_child(_title_label)

	_stats_label = UiSettings.make_label("", 13, Color(0.86, 0.9, 0.94), 3)
	title_vbox.add_child(_stats_label)

	var mid_vbox := VBoxContainer.new()
	mid_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_vbox.add_theme_constant_override("separation", 0)
	mid_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_child(mid_vbox)

	_route_label = UiSettings.make_label("", 16, COLOR_ROUTE, 4)
	_route_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_vbox.add_child(_route_label)

	_perks_label = UiSettings.make_label("", 13, COLOR_SLOTS, 3)
	_perks_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_vbox.add_child(_perks_label)

	_start_button = UiSettings.make_button(
		tr("START HEIST [SPACE]"),
		17,
		BTN_START_BG,
		BTN_START_HOVER,
		BTN_START_BORDER,
		5)
	_start_button.pressed.connect(_on_start_heist_pressed)
	top_hbox.add_child(_start_button)

	_pause_button = UiSettings.make_button(
		tr("PAUSE [ESC]"),
		15,
		UiSettings.BTN_BG,
		UiSettings.BTN_HOVER,
		UiSettings.PANEL_BORDER,
		4)
	_pause_button.pressed.connect(_on_pause_pressed)
	top_hbox.add_child(_pause_button)

	# Bottom-left toolbar (no bottom-right info box, keeping the map clear!)
	var tools_panel := PanelContainer.new()
	tools_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	tools_panel.anchor_left = 0.0
	tools_panel.anchor_top = 1.0
	tools_panel.anchor_right = 0.0
	tools_panel.anchor_bottom = 1.0
	tools_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tools_panel.offset_left = 12
	tools_panel.offset_bottom = -12
	tools_panel.add_theme_stylebox_override(
		"panel",
		UiSettings.make_panel_style(UiSettings.PANEL_BG, UiSettings.PANEL_BORDER, 10, 8, 4))
	root.add_child(tools_panel)

	var tools_grid := GridContainer.new()
	tools_grid.columns = 3
	tools_grid.add_theme_constant_override("h_separation", 8)
	tools_grid.add_theme_constant_override("v_separation", 6)
	tools_panel.add_child(tools_grid)

	_undo_button = UiSettings.make_button(tr("UNDO [RMB]"), 14)
	_undo_button.pressed.connect(undo_route_step)
	tools_grid.add_child(_undo_button)

	_clear_button = UiSettings.make_button(tr("CLEAR [X]"), 14)
	_clear_button.pressed.connect(clear_route)
	tools_grid.add_child(_clear_button)

	_fit_button = UiSettings.make_button(tr("FIT MAP [F]"), 14)
	_fit_button.pressed.connect(frame_full_map)
	tools_grid.add_child(_fit_button)

	_player_button = UiSettings.make_button(tr("PLAYER [C]"), 14)
	_player_button.pressed.connect(focus_player)
	tools_grid.add_child(_player_button)

	_patrols_button = UiSettings.make_button(tr("PATROLS [P]: OFF"), 14)
	_patrols_button.pressed.connect(_on_toggle_patrols_pressed)
	tools_grid.add_child(_patrols_button)

	_guide_button = UiSettings.make_button(
		tr("HEIST GUIDE: ON"),
		14,
		UiSettings.BTN_ACTIVE_BG,
		UiSettings.BTN_HOVER,
		COLOR_ROUTE)
	_guide_button.pressed.connect(_on_toggle_guide_pressed)
	tools_grid.add_child(_guide_button)

	# Fallback standalone Heist route toggle pill
	_heist_toggle_layer = CanvasLayer.new()
	_heist_toggle_layer.name = "SearchHeistToggleLayer"
	_heist_toggle_layer.layer = 10
	add_child(_heist_toggle_layer)

	_heist_toggle_button = UiSettings.make_button(
		tr("ROUTE [R]: ON"),
		15,
		UiSettings.PANEL_BG,
		UiSettings.BTN_HOVER,
		Color(COLOR_ROUTE, 0.75))
	_heist_toggle_button.anchor_left = 1.0
	_heist_toggle_button.anchor_right = 1.0
	_heist_toggle_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_heist_toggle_button.offset_top = 12
	_heist_toggle_button.offset_right = -12
	_heist_toggle_button.pressed.connect(toggle_heist_route)
	_heist_toggle_layer.add_child(_heist_toggle_button)


func _refresh_ui() -> void:
	if _title_label == null:
		return
	var grid: CasinoGrid = GameManager.grid
	var day: int = GameManager.get_current_day()
	var boss_tag := ("  [%s]" % tr("BOSS")) if SecuritySchedule.is_boss_day(day) else ""
	_title_label.text = (tr("SEARCH  ·  DAY %d") % day) + boss_tag
	if grid != null:
		var guard_count := _get_guards().size()
		var camera_count := 0
		var detector_count := 0
		for device in GameManager.spawned_devices:
			if device is SecurityCamera:
				camera_count += 1
			elif device is MotionDetector:
				detector_count += 1
		var slot_count := get_tree().get_nodes_in_group("slot_machine_spawn").size()
		_stats_label.text = tr("ROOMS %d  ·  GUARDS %d  ·  CAMERAS %d  ·  DETECTORS %d  ·  SLOTS %d") % [
			grid.room_count(), guard_count, camera_count, detector_count, slot_count]
	else:
		_stats_label.text = ""

	var steps := get_route_step_count()
	var turns := get_estimated_turns()
	var danger := _count_route_danger_steps()
	if steps == 0:
		_route_label.text = tr("ROUTE: CLICK ROOMS TO PLOT")
		_route_label.add_theme_color_override("font_color", Color(0.78, 0.88, 0.96))
	elif danger > 0:
		_route_label.text = tr("ROUTE: %d STEPS (%dT)  ·  %d CAUTION") % [steps, turns, danger]
		_route_label.add_theme_color_override("font_color", COLOR_PATROL_BORDER)
	else:
		_route_label.text = tr("ROUTE: %d STEPS (%dT)  ·  CLEAR") % [steps, turns]
		_route_label.add_theme_color_override("font_color", COLOR_ROUTE)

	var perks: PackedStringArray = []
	for item_id in GameManager.inventory:
		var spec := ShopCatalog.get_spec(item_id)
		if not spec.is_empty():
			perks.append(tr(str(spec["name_key"])))
	for upg_id in GameManager.permanent_upgrades:
		var upg_spec := ShopCatalog.get_spec(upg_id)
		if not upg_spec.is_empty():
			perks.append("★ " + tr(str(upg_spec["name_key"])))
	if GameManager.has_skill("movimiento_extra"):
		perks.append(tr("+1 MOVE"))
	if GameManager.has_skill("paso_silencioso"):
		perks.append(tr("GUARDS SEE 1 AREA"))
	if GameManager.has_skill("que_suertudo"):
		perks.append(tr("3x SLOTS LUCK"))
	_perks_label.text = tr("GADGETS: %s") % ", ".join(perks) if not perks.is_empty() else ""
	_perks_label.visible = not perks.is_empty()

	_start_button.text = tr("START HEIST [SPACE]")
	_pause_button.text = tr("PAUSE [ESC]")
	_undo_button.text = tr("UNDO [RMB]")
	_clear_button.text = tr("CLEAR [X]")
	_fit_button.text = tr("FIT MAP [F]")
	_player_button.text = tr("PLAYER [C]")
	_undo_button.disabled = _route_history.is_empty()
	_clear_button.disabled = steps == 0

	_patrols_button.text = tr("PATROLS [P]: ON") if show_all_patrols else tr("PATROLS [P]: OFF")
	_patrols_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if show_all_patrols else UiSettings.BTN_BG,
			COLOR_PATROL_BORDER if show_all_patrols else UiSettings.PANEL_BORDER,
			14, 7, 4, 4))
	_guide_button.text = tr("HEIST GUIDE: ON") if keep_route_in_heist else tr("HEIST GUIDE: OFF")
	_guide_button.add_theme_stylebox_override(
		"normal",
		UiSettings.make_button_style(
			UiSettings.BTN_ACTIVE_BG if keep_route_in_heist else UiSettings.BTN_BG,
			COLOR_ROUTE if keep_route_in_heist else UiSettings.PANEL_BORDER,
			14, 7, 4, 4))
	_refresh_heist_toggle_button()


func _refresh_heist_toggle_button() -> void:
	if _heist_toggle_button == null:
		return
	_heist_toggle_button.text = tr("ROUTE [R]: ON") if show_route_in_heist else tr("ROUTE [R]: OFF")


# --- Button callbacks ---

func _on_toggle_patrols_pressed() -> void:
	show_all_patrols = not show_all_patrols
	_play_sfx(SFX_PLOT)
	_refresh_ui()
	if _floor_layer != null:
		_floor_layer.queue_redraw()


func _on_toggle_guide_pressed() -> void:
	keep_route_in_heist = not keep_route_in_heist
	_play_sfx(SFX_PLOT)
	_refresh_ui()


func _on_start_heist_pressed() -> void:
	if not is_active:
		return
	_play_sfx(SFX_START)
	if RunManager.phase == RunManager.Phase.SEARCH:
		RunManager.advance()
	else:
		GameManager.finish_search_phase()


func _on_pause_pressed() -> void:
	_play_sfx(SFX_PLOT)
	if GameManager.has_method("toggle_pause_menu"):
		GameManager.call("toggle_pause_menu")


func _on_locale_changed(_locale: String) -> void:
	_refresh_ui()
	queue_redraw()
