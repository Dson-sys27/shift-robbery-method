class_name SecurityOverlay
extends Node2D
## Visual feedback for security (S31), drawn with plain shapes until Bloque 6
## provides art: guard state icons, watched-zone tint, active-guard pulse,
## "spotted" and "caught" messages, turn indicator, error count and arrows that
## point to guards outside the camera, cameras and motion detectors with their
## current and next state (S44, S45), plus a ring under the player (guards and
## player share a placeholder sprite). GameManager adds it to the level.

const FONT: Font = preload("res://Fonts/Jersey25/Jersey25-Regular.ttf")
const COLOR_PATROL := Color(0.85, 0.85, 0.85)
const COLOR_INVESTIGATE := Color(1.0, 0.82, 0.2)
const COLOR_CHASE := Color(1.0, 0.25, 0.2)
const COLOR_PLAYER := Color(0.4, 1.0, 0.5)
const COLOR_CAMERA := Color(0.72, 0.5, 1.0)
const COLOR_DETECTOR := Color(1.0, 0.45, 0.75)
const COLOR_POTS := Color(1.0, 0.72, 0.28)
const COLOR_STUNNED := Color(0.38, 0.92, 1.0)
const COLOR_DEVICE_OFF := Color(0.6, 0.6, 0.65)
const DEVICE_LABEL_SIZE := 11
## Rounds of notice before a reinforcement guard arrives (S46).
const REINFORCEMENT_NOTICE := 2
const TINT_ALPHA_PATROL := 0.1
const TINT_ALPHA_ALERT := 0.3
const TINT_BORDER := 2.0
const ICON_OFFSET := Vector2(0, -32)
const ICON_SIZE := 28
const FLOATER_SIZE := 20
const FLOATER_TIME := 1.6
const FLOATER_RISE := 14.0
const FLASH_TIME := 0.7
const FLASH_WIDTH := 22.0
const HUD_SIZE := 26
const ARROW_MARGIN := 30.0

var _tint_layer: Node2D = null
var _screen: Control = null
var _floaters: Array[Dictionary] = []
var _flash := 0.0
var _caught_npc: Node2D = null
var _time := 0.0


func _ready() -> void:
	z_index = 20
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.draw.connect(_draw_screen)
	layer.add_child(_screen)
	GameManager.player_spotted.connect(_on_player_spotted)
	GameManager.player_captured.connect(_on_player_captured)


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(_flash - delta, 0.0)
	for floater in _floaters:
		floater.age += delta
	_floaters = _floaters.filter(func(f: Dictionary) -> bool: return f.age < FLOATER_TIME)
	_attach_tint_layer()
	queue_redraw()
	if _tint_layer != null:
		_tint_layer.queue_redraw()
	_screen.queue_redraw()


## The zone tint lives under the scenario tile layer so it is drawn over the
## floor but under the player and the guards (the level is y-sorted).
func _attach_tint_layer() -> void:
	if _tint_layer != null and is_instance_valid(_tint_layer):
		return
	var scenario := get_tree().get_first_node_in_group("scenario")
	if scenario == null:
		return
	_tint_layer = Node2D.new()
	_tint_layer.name = "SecurityZoneTint"
	_tint_layer.draw.connect(_draw_tints)
	scenario.add_child(_tint_layer)


func _on_player_spotted(npc: Node2D, _error_id: StringName, weight: float) -> void:
	_flash = FLASH_TIME
	if is_instance_valid(npc):
		add_floater(npc.global_position + ICON_OFFSET + Vector2(0, -16), tr("SPOTTED! +%.1f") % weight, COLOR_CHASE)


## Spawns a rising world-space text popup (used for loot rewards and gadget feedback).
func add_floater(world_pos: Vector2, text: String, color: Color) -> void:
	_floaters.append({
		"pos": world_pos,
		"text": text,
		"color": color,
		"age": 0.0,
	})


func _on_player_captured(npc: Node2D) -> void:
	_flash = FLASH_TIME * 2.0
	_caught_npc = npc
	if is_instance_valid(npc):
		npc.modulate = Color(1.0, 0.45, 0.45)


func _guards() -> Array[StalkerNpc]:
	var result: Array[StalkerNpc] = []
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard != null and is_instance_valid(guard) and guard.current_zone >= 0:
			result.append(guard)
	return result


func _state_color(guard: StalkerNpc) -> Color:
	if guard.is_stunned():
		return COLOR_STUNNED
	match guard.state:
		StalkerNpc.AIState.CHASE:
			return COLOR_CHASE
		StalkerNpc.AIState.INVESTIGATE:
			return COLOR_INVESTIGATE
	return COLOR_PATROL


# --- World layer: tints (under actors) and marks (over actors) ---

func _draw_tints() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	_draw_device_tints(grid)
	for guard in _guards():
		if guard.is_stunned():
			continue
		var zone := grid.get_zone_rect(guard.current_zone)
		if zone.size == Vector2i.ZERO:
			continue
		var rect := Rect2(Vector2(zone.position * CasinoGrid.CELL_SIZE),
			Vector2(zone.size * CasinoGrid.CELL_SIZE))
		var color := _state_color(guard)
		var alpha := TINT_ALPHA_PATROL
		if guard.state != StalkerNpc.AIState.PATROL:
			alpha = TINT_ALPHA_ALERT
		_tint_layer.draw_rect(rect, Color(color, alpha))
		_tint_layer.draw_rect(rect.grow(-TINT_BORDER * 0.5), Color(color, 0.9), false, TINT_BORDER)


## Rooms covered by cameras (solid now, dashed next round), doorway detectors and pot rooms.
func _draw_device_tints(grid: CasinoGrid) -> void:
	for device in GameManager.spawned_devices:
		var camera := device as SecurityCamera
		if camera != null:
			if camera.is_disabled():
				continue
			_tint_zone(grid, camera.zone_index, COLOR_CAMERA, TINT_ALPHA_ALERT)
			_tint_zone(grid, camera.get_pan_zone(), COLOR_CAMERA, TINT_ALPHA_ALERT)
			if camera.get_next_pan_zone() != camera.get_pan_zone():
				_dash_zone(grid, camera.get_next_pan_zone(), COLOR_CAMERA)
			continue
		var detector := device as MotionDetector
		if detector != null:
			if detector.is_disabled():
				continue
			var door_rect := _detector_door_world_rect(grid, detector)
			if detector.is_active():
				_tint_rect(door_rect, COLOR_DETECTOR, TINT_ALPHA_ALERT + 0.08)
			else:
				_dash_rect(door_rect, COLOR_DETECTOR)
			continue
		var pot_room := device as BreakablePotRoom
		if pot_room != null and not pot_room.is_broken:
			var room_rect := _cells_to_world(grid.get_room_rect(pot_room.room_index))
			_dash_rect(room_rect, COLOR_POTS)


func _zone_world_rect(grid: CasinoGrid, zone_index: int) -> Rect2:
	return _cells_to_world(grid.get_zone_rect(zone_index))


func _cells_to_world(cells: Rect2i) -> Rect2:
	return Rect2(Vector2(cells.position * CasinoGrid.CELL_SIZE),
		Vector2(cells.size * CasinoGrid.CELL_SIZE))


func _tint_zone(grid: CasinoGrid, zone_index: int, color: Color, alpha: float) -> void:
	if zone_index >= 0:
		_tint_rect(_zone_world_rect(grid, zone_index), color, alpha)


func _tint_rect(rect: Rect2, color: Color, alpha: float) -> void:
	_tint_layer.draw_rect(rect, Color(color, alpha))
	_tint_layer.draw_rect(rect.grow(-TINT_BORDER * 0.5), Color(color, 0.9), false, TINT_BORDER)


func _dash_zone(grid: CasinoGrid, zone_index: int, color: Color) -> void:
	if zone_index < 0:
		return
	_dash_rect(_zone_world_rect(grid, zone_index), color)


func _dash_rect(world_rect: Rect2, color: Color) -> void:
	var rect := world_rect.grow(-TINT_BORDER * 0.5)
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in range(4):
		_tint_layer.draw_dashed_line(corners[i], corners[(i + 1) % 4], color, TINT_BORDER, 5.0)


func _detector_door_world_rect(grid: CasinoGrid, detector: MotionDetector) -> Rect2:
	if detector.door_cell != Vector2i(-1, -1):
		return _cells_to_world(Rect2i(detector.door_cell, Vector2i.ONE)).grow(2.0)
	return _zone_world_rect(grid, detector.zone_index)


func _draw_devices(grid: CasinoGrid) -> void:
	for device in GameManager.spawned_devices:
		var pos := device.global_position
		var camera := device as SecurityCamera
		if camera != null:
			var area := _zone_world_rect(grid, camera.zone_index)
			var label_pos := Vector2(area.get_center().x, area.end.y - 16.0)
			if camera.is_disabled():
				_draw_text(self, label_pos, tr("CAMERA: OFF"), DEVICE_LABEL_SIZE, COLOR_DEVICE_OFF, 4)
			else:
				_draw_camera(grid, camera, pos)
				_draw_text(self, label_pos, tr("CAMERA"), DEVICE_LABEL_SIZE, COLOR_CAMERA, 4)
			continue
		var detector := device as MotionDetector
		if detector != null:
			var arch_label_pos := pos + Vector2(0, 14.0)
			if detector.is_disabled():
				_draw_text(self, arch_label_pos, tr("MOTION: OFF"), DEVICE_LABEL_SIZE, COLOR_DEVICE_OFF, 4)
				continue
			var active := detector.is_active()
			var color := COLOR_DETECTOR if active else COLOR_DEVICE_OFF
			if active:
				draw_arc(pos + Vector2(0, -4), 8.0 + 4.0 * fposmod(_time, 1.0), 0.0, TAU, 20, color, 1.2)
			_draw_text(self, arch_label_pos, tr("MOTION: ON") if active else tr("MOTION: OFF"),
				DEVICE_LABEL_SIZE, color, 4)
			_draw_text(self, arch_label_pos + Vector2(0, 10),
				tr("NEXT ROUND: ON") if detector.is_active_next_round() else tr("NEXT ROUND: OFF"),
				DEVICE_LABEL_SIZE, Color.WHITE, 4)
			continue
		var pot_room := device as BreakablePotRoom
		if pot_room != null and not pot_room.is_broken:
			var room_area := _cells_to_world(grid.get_room_rect(pot_room.room_index))
			var pot_label_pos := Vector2(room_area.get_center().x, room_area.end.y - 16.0)
			_draw_text(self, pot_label_pos, tr("POTS"), DEVICE_LABEL_SIZE, COLOR_POTS, 4)


## Directional pointer from the camera sprite towards the extra zone it watches.
func _draw_camera(grid: CasinoGrid, camera: SecurityCamera, pos: Vector2) -> void:
	var pan_zone := camera.get_pan_zone()
	if pan_zone < 0:
		return
	var dir := (grid.cell_to_world(grid.get_zone_center(pan_zone)) - pos).normalized()
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([
		pos + dir * 18.0, pos + dir * 10.0 + side * 4.5, pos + dir * 10.0 - side * 4.5]), COLOR_CAMERA)


func _draw() -> void:
	if GameManager.grid != null:
		_draw_devices(GameManager.grid)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		_draw_ellipse(player.global_position + Vector2(0, 4), 10.0, COLOR_PLAYER)
		if GameManager.is_smoke_active() and not GameManager.is_search_phase():
			_draw_smoke_cloud(player.global_position + Vector2(0, -4))
	for guard in _guards():
		var pos := guard.global_position
		var color := _state_color(guard)
		if guard.is_acting or guard == _caught_npc:
			var radius := 11.0 + 2.0 * sin(_time * 8.0)
			_draw_ellipse(pos + Vector2(0, 4), radius, color)
		var icon := "-"
		if guard.is_stunned():
			icon = "Zzz"
		else:
			match guard.state:
				StalkerNpc.AIState.CHASE:
					icon = "!"
				StalkerNpc.AIState.INVESTIGATE:
					icon = "?"
			_draw_gaze(guard)
		var bob := Vector2(0, roundf(sin(_time * 4.0) * 1.5))
		_draw_text(self, pos + ICON_OFFSET + bob, icon, ICON_SIZE, color, 6)
	for floater in _floaters:
		var t: float = floater.age / FLOATER_TIME
		var color: Color = floater.color
		color.a = 1.0 - t * t
		var pos: Vector2 = floater.pos + Vector2(0, -FLOATER_RISE * t)
		_draw_text(self, pos, floater.text, FLOATER_SIZE, color, 5)


## A billowing translucent smoke/fog cloud concealing the player while Smoke Bomb is active.
func _draw_smoke_cloud(center: Vector2) -> void:
	for i in range(7):
		var angle := _time * 1.15 + TAU * float(i) / 7.0
		var orbit := 6.5 + 3.0 * sin(_time * 2.1 + float(i) * 1.7)
		var puff_pos := center + Vector2(cos(angle) * orbit, sin(angle) * orbit * 0.72)
		var puff_radius := 9.0 + 2.4 * sin(_time * 2.6 + float(i) * 2.1)
		var alpha := 0.24 + 0.10 * (0.5 + 0.5 * sin(_time * 1.9 + float(i)))
		draw_circle(puff_pos, puff_radius, Color(0.68, 0.88, 0.96, alpha))
	draw_circle(center, 11.0, Color(0.76, 0.93, 1.0, 0.22))
	var ring_pts := PackedVector2Array()
	for i in range(24):
		var a := _time * 0.7 + TAU * float(i) / 24.0
		ring_pts.append(center + Vector2(cos(a) * 22.0, sin(a) * 18.0))
	for i in range(0, 24, 2):
		_draw_smoke_dash(ring_pts[i], ring_pts[(i + 1) % 24])


func _draw_smoke_dash(a: Vector2, b: Vector2) -> void:
	draw_line(a, b, Color(0.38, 0.92, 1.0, 0.72), 1.4)


## A flat ring on the floor around the guard that is acting or caught you.
func _draw_ellipse(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(25):
		var angle := TAU * float(i) / 24.0
		points.append(center + Vector2(cos(angle) * radius, sin(angle) * radius * 0.5))
	draw_polyline(points, color, 1.5)


# --- Screen layer: flash, turn, errors, arrows, caught banner ---

func _draw_screen() -> void:
	var size := _screen.size
	if _flash > 0.0:
		var alpha := clampf(_flash / FLASH_TIME, 0.0, 1.0) * 0.45
		var red := Color(COLOR_CHASE, alpha)
		_screen.draw_rect(Rect2(0, 0, size.x, FLASH_WIDTH), red)
		_screen.draw_rect(Rect2(0, size.y - FLASH_WIDTH, size.x, FLASH_WIDTH), red)
		_screen.draw_rect(Rect2(0, 0, FLASH_WIDTH, size.y), red)
		_screen.draw_rect(Rect2(size.x - FLASH_WIDTH, 0, FLASH_WIDTH, size.y), red)
	_draw_arrows(size)
	_draw_reinforcement_notice(size)
	if GameManager.is_smoke_active() and not GameManager.is_search_phase() and not GameManager.is_capture_pending():
		var mist := Color(0.58, 0.88, 0.96, 0.14)
		var edge_w := 14.0
		_screen.draw_rect(Rect2(0, 0, size.x, edge_w), mist)
		_screen.draw_rect(Rect2(0, size.y - edge_w, size.x, edge_w), mist)
		_screen.draw_rect(Rect2(0, 0, edge_w, size.y), mist)
		_screen.draw_rect(Rect2(size.x - edge_w, 0, edge_w, size.y), mist)
		var smoke_txt := tr("SMOKE COVER ACTIVE")
		var sw := FONT.get_string_size(smoke_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOATER_SIZE).x
		var pill_rect := Rect2(size.x * 0.5 - sw * 0.5 - 14.0, 118.0, sw + 28.0, 28.0)
		_screen.draw_rect(pill_rect, Color(0.04, 0.10, 0.15, 0.86))
		_screen.draw_rect(pill_rect, COLOR_STUNNED, false, 1.5)
		_draw_text(_screen, Vector2(size.x * 0.5, 134), smoke_txt, FLOATER_SIZE, COLOR_STUNNED, 4)
	if GameManager.has_badge_shield() and not GameManager.is_search_phase() and not GameManager.is_capture_pending():
		var shield_y := 152.0 if GameManager.is_smoke_active() else 118.0
		var shield_txt := tr("FAKE BADGE SHIELD x%d") % GameManager.badge_shield_charges
		var bw := FONT.get_string_size(shield_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, FLOATER_SIZE).x
		var b_rect := Rect2(size.x * 0.5 - bw * 0.5 - 14.0, shield_y, bw + 28.0, 28.0)
		_screen.draw_rect(b_rect, Color(0.14, 0.11, 0.04, 0.88))
		_screen.draw_rect(b_rect, COLOR_INVESTIGATE, false, 1.5)
		_draw_text(_screen, Vector2(size.x * 0.5, shield_y + 16.0), shield_txt, FLOATER_SIZE, COLOR_INVESTIGATE, 4)
	# Provisional turn & error text moved to the real Heist HUD when present (WORK_SPLIT S31/S37).
	if get_tree().get_first_node_in_group("heist_hud") == null:
		_draw_turn_label(size)
		_draw_errors()
	if GameManager.is_capture_pending():
		# Light dim and banner above the center, so the capture stays visible.
		_screen.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.2))
		var display_fnt: Font = UiSettings.DISPLAY_FONT
		var caught_txt := tr("CAUGHT!")
		var cw := display_fnt.get_string_size(caught_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 92).x
		var origin := Vector2(size.x * 0.5 - cw * 0.5, size.y * 0.28 + 28.0)
		_screen.draw_string_outline(display_fnt, origin, caught_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, 12, Color.BLACK)
		_screen.draw_string(display_fnt, origin, caught_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, COLOR_CHASE)


func _draw_turn_label(size: Vector2) -> void:
	var text := ""
	var color := Color.WHITE
	if GameManager.is_player_turn():
		var player := get_tree().get_first_node_in_group("player")
		var moves_left := int(player.get("moves_left")) if player != null else 0
		text = tr("YOUR TURN  -  MOVES %d/%d") % [moves_left, GameManager.get_moves_per_turn()]
		color = Color(0.55, 1.0, 0.6)
	elif not GameManager.is_capture_pending() and GameManager.grid != null:
		text = tr("GUARDS' TURN")
		color = COLOR_INVESTIGATE
	if text != "":
		_draw_text(_screen, Vector2(size.x * 0.5, 34), text, HUD_SIZE, color, 6)


## Below the Heist HUD turn panel: countdown and arrival of reinforcements.
func _draw_reinforcement_notice(size: Vector2) -> void:
	if GameManager.is_search_phase() or GameManager.round_number < 1 \
			or GameManager.is_capture_pending():
		return
	var rounds := GameManager.rounds_until_reinforcement()
	if rounds > REINFORCEMENT_NOTICE:
		return
	var text := tr("REINFORCEMENT AT THE ENTRANCE!")
	if rounds > 0:
		text = tr("ROUNDS TO REINFORCEMENT: %d") % rounds
	_draw_text(_screen, Vector2(size.x * 0.5, 112), text, FLOATER_SIZE,
		COLOR_INVESTIGATE if rounds > 0 else COLOR_CHASE, 6)


## Small arrow towards the extra zone a patrolling guard is watching (S41).
func _draw_gaze(guard: StalkerNpc) -> void:
	var watched := guard.get_watched_zones()
	if guard.state != StalkerNpc.AIState.PATROL or watched.size() < 2:
		return
	var grid: CasinoGrid = GameManager.grid
	var from := grid.cell_to_world(grid.get_zone_center(guard.current_zone))
	var dir := (grid.cell_to_world(grid.get_zone_center(watched[1])) - from).normalized()
	var side := Vector2(-dir.y, dir.x)
	var tip := guard.global_position + dir * 36.0
	draw_colored_polygon(PackedVector2Array([
		tip, tip - dir * 9.0 + side * 6.0, tip - dir * 9.0 - side * 6.0]), COLOR_PATROL)


## Under the prototype SCORE label (top left).
func _draw_errors() -> void:
	var log := RunManager.run_log
	var text := tr("ERRORS: %d  (%.1f)") % [log.errors.size(), log.total_error_weight()]
	var color := Color.WHITE if log.errors.is_empty() else COLOR_CHASE
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_SIZE).x
	_draw_text(_screen, Vector2(14 + width * 0.5, 78), text, HUD_SIZE, color, 6)


## Triangles on the screen edge pointing to guards the camera does not show.
func _draw_arrows(size: Vector2) -> void:
	var to_screen := get_viewport().get_canvas_transform()
	var center := size * 0.5
	var half := center - Vector2(ARROW_MARGIN, ARROW_MARGIN)
	for guard in _guards():
		var offset := to_screen * guard.global_position - center
		if absf(offset.x) <= half.x and absf(offset.y) <= half.y:
			continue
		var scale := minf(half.x / maxf(absf(offset.x), 0.001), half.y / maxf(absf(offset.y), 0.001))
		var dir := offset.normalized()
		var tip := center + offset * scale
		var side := Vector2(-dir.y, dir.x) * 9.0
		var points := PackedVector2Array([tip, tip - dir * 16.0 + side, tip - dir * 16.0 - side])
		_screen.draw_colored_polygon(points, _state_color(guard))
		points.append(tip)
		_screen.draw_polyline(points, Color.BLACK, 2.0)


## Centered text with a black outline, on [param canvas] (self or the screen).
func _draw_text(canvas: CanvasItem, center: Vector2, text: String, font_size: int,
		color: Color, outline: int) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := center + Vector2(-width * 0.5, font_size * 0.3)
	var outline_color := Color(0, 0, 0, color.a)
	canvas.draw_string_outline(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		font_size, outline, outline_color)
	canvas.draw_string(FONT, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
