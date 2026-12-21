class_name HeistTacticalLayers
extends Node2D
## World-space floor overlay active during the Heist phase (GDD 9.2, P60 / S37).
## Draws the EXIT room frame, optional real-time guard vision cells ([V]),
## optional noise-source markers ([N]), and expanding acoustic alert ripples.

const COLOR_EXIT := Color(0.3, 0.92, 1.0, 0.92)
const COLOR_VISION_FILL := Color(1.0, 0.24, 0.2, 0.22)
const COLOR_VISION_BORDER := Color(1.0, 0.36, 0.3, 0.68)
const COLOR_NOISE := Color(1.0, 0.76, 0.2, 0.88)
const RIPPLE_DURATION := 1.2
const RIPPLE_MAX_CELLS := 4.5

var show_vision: bool = false
var show_noise: bool = false

var _ripples: Array[Dictionary] = []
var _connected_props: Dictionary = {}
var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	_refresh_prop_connections()
	for ripple in _ripples:
		ripple["age"] = float(ripple["age"]) + delta
	_ripples = _ripples.filter(func(r: Dictionary) -> bool: return float(r["age"]) < RIPPLE_DURATION)
	queue_redraw()


## Spawns an expanding acoustic wave at [param cell] (e.g. when a slot machine fires).
func trigger_noise_ripple(cell: Vector2i) -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null:
		return
	_ripples.append({
		"pos": grid.cell_to_world(cell),
		"age": 0.0,
	})
	queue_redraw()


func _refresh_prop_connections() -> void:
	var noisy_nodes := get_tree().get_nodes_in_group("interactive") \
		+ get_tree().get_nodes_in_group("breakable_pot_room")
	for node in noisy_nodes:
		if node != null and is_instance_valid(node) and node.has_signal("alert_emitted"):
			if not _connected_props.has(node):
				node.connect("alert_emitted", trigger_noise_ripple)
				_connected_props[node] = true
	for prop in _connected_props.keys():
		if not is_instance_valid(prop):
			_connected_props.erase(prop)


func _draw() -> void:
	var grid: CasinoGrid = GameManager.grid
	if grid == null or GameManager.is_search_phase():
		return
	_draw_exit_marker(grid)
	if show_vision:
		_draw_live_vision(grid)
	if show_noise:
		_draw_noise_sources(grid)
	_draw_ripples()


func _draw_exit_marker(grid: CasinoGrid) -> void:
	if grid.exit_room < 0 or grid.exit_room >= grid.room_count():
		return
	var room := grid.get_room_rect(grid.exit_room)
	var rect := Rect2(
		Vector2(room.position * CasinoGrid.CELL_SIZE),
		Vector2(room.size * CasinoGrid.CELL_SIZE))
	var player := get_tree().get_first_node_in_group("player")
	var player_in_exit := player != null and int(player.get("current_room")) == grid.exit_room
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	var fill_alpha := 0.22 + 0.1 * pulse if player_in_exit else 0.1
	var border_alpha := 0.98 if player_in_exit else 0.72 + 0.18 * pulse
	draw_rect(rect, Color(COLOR_EXIT.r, COLOR_EXIT.g, COLOR_EXIT.b, fill_alpha))
	draw_rect(rect.grow(-1.0), Color(COLOR_EXIT.r, COLOR_EXIT.g, COLOR_EXIT.b, border_alpha), false, 2.0)
	_draw_text(
		Vector2(rect.get_center().x, rect.end.y - 6.0),
		tr("EXIT"),
		11,
		Color(COLOR_EXIT.r, COLOR_EXIT.g, COLOR_EXIT.b, border_alpha),
		4)


func _draw_live_vision(grid: CasinoGrid) -> void:
	var cell_px := float(CasinoGrid.CELL_SIZE)
	var drawn: Dictionary = {}
	for node in get_tree().get_nodes_in_group("npc"):
		var guard := node as StalkerNpc
		if guard == null or not is_instance_valid(guard):
			continue
		# Same rule the guard uses to spot the player (S41).
		for zone_index in guard.get_watched_zones():
			if drawn.has(zone_index):
				continue
			drawn[zone_index] = true
			for cell in grid.get_zone_cells(zone_index):
				var r := Rect2(Vector2(cell) * cell_px, Vector2(cell_px, cell_px))
				draw_rect(r, COLOR_VISION_FILL)
				draw_rect(r.grow(-0.5), COLOR_VISION_BORDER, false, 1.0)


func _draw_noise_sources(grid: CasinoGrid) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 4.2)
	var room_seen: Dictionary = {}
	for node in get_tree().get_nodes_in_group("slot_machine_spawn"):
		var prop := node as Node2D
		if prop == null or not is_instance_valid(prop):
			continue
		var pos := prop.global_position
		var ring_r := 11.0 + 5.0 * pulse
		draw_arc(pos, ring_r, 0.0, TAU, 24, Color(COLOR_NOISE, 0.55 - 0.25 * pulse), 1.5)
		var room_idx := grid.room_at_world(pos)
		if room_idx >= 0 and not room_seen.has(room_idx):
			room_seen[room_idx] = true
			var room := grid.get_room_rect(room_idx)
			var rect := Rect2(
				Vector2(room.position * CasinoGrid.CELL_SIZE),
				Vector2(room.size * CasinoGrid.CELL_SIZE))
			_draw_dashed_rect(rect.grow(-1.5), Color(COLOR_NOISE, 0.72), 1.5, 4.0)
			_draw_text(
				Vector2(rect.get_center().x, rect.end.y + 10.0),
				tr("NOISE"),
				11,
				COLOR_NOISE,
				4)
	for node in get_tree().get_nodes_in_group("breakable_pot_room"):
		var pot_room := node as BreakablePotRoom
		if pot_room == null or not is_instance_valid(pot_room) or pot_room.is_broken:
			continue
		var pos := pot_room.global_position
		var ring_r := 11.0 + 5.0 * pulse
		draw_arc(pos, ring_r, 0.0, TAU, 24, Color(COLOR_NOISE, 0.55 - 0.25 * pulse), 1.5)
		if pot_room.room_index >= 0 and not room_seen.has(pot_room.room_index):
			room_seen[pot_room.room_index] = true
			var room := grid.get_room_rect(pot_room.room_index)
			var rect := Rect2(
				Vector2(room.position * CasinoGrid.CELL_SIZE),
				Vector2(room.size * CasinoGrid.CELL_SIZE))
			_draw_dashed_rect(rect.grow(-1.5), Color(COLOR_NOISE, 0.72), 1.5, 4.0)
			_draw_text(
				Vector2(rect.get_center().x, rect.end.y + 10.0),
				tr("NOISE"),
				11,
				COLOR_NOISE,
				4)


func _draw_ripples() -> void:
	var max_r := RIPPLE_MAX_CELLS * float(CasinoGrid.CELL_SIZE)
	for ripple in _ripples:
		var t := clampf(float(ripple["age"]) / RIPPLE_DURATION, 0.0, 1.0)
		var pos: Vector2 = ripple["pos"]
		var alpha := (1.0 - t) * (1.0 - t) * 0.85
		var r1 := lerpf(8.0, max_r, t)
		draw_arc(pos, r1, 0.0, TAU, 32, Color(COLOR_NOISE.r, COLOR_NOISE.g, COLOR_NOISE.b, alpha), 2.0)
		if t > 0.18:
			var t2 := clampf((t - 0.18) / 0.82, 0.0, 1.0)
			var r2 := lerpf(6.0, max_r * 0.72, t2)
			draw_arc(pos, r2, 0.0, TAU, 28, Color(COLOR_NOISE.r, COLOR_NOISE.g, COLOR_NOISE.b, alpha * 0.65), 1.5)


func _draw_dashed_rect(rect: Rect2, color: Color, width: float, dash: float) -> void:
	var tl := rect.position
	var tr_pt := Vector2(rect.end.x, rect.position.y)
	var br := rect.end
	var bl := Vector2(rect.position.x, rect.end.y)
	draw_dashed_line(tl, tr_pt, color, width, dash)
	draw_dashed_line(tr_pt, br, color, width, dash)
	draw_dashed_line(br, bl, color, width, dash)
	draw_dashed_line(bl, tl, color, width, dash)


func _draw_text(center: Vector2, text: String, font_size: int, color: Color, outline: int) -> void:
	var active_font: Font = UiSettings.get_ui_font()
	var width := active_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var origin := center + Vector2(-width * 0.5, font_size * 0.35)
	var outline_color := Color(0, 0, 0, color.a)
	draw_string_outline(active_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_color)
	draw_string(active_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
