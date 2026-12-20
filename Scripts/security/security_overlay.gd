class_name SecurityOverlay
extends Node2D
## Visual feedback for security (S31), drawn with plain shapes until Bloque 6
## provides art: guard state icons, watched-room tint, active-guard pulse,
## "spotted" and "caught" messages, turn indicator, error count and arrows that
## point to guards outside the camera, plus a ring under the player (guards and
## player share a placeholder sprite). GameManager adds it to the level.

const FONT: Font = preload("res://Fonts/Micro5-Regular.ttf")
const COLOR_PATROL := Color(0.85, 0.85, 0.85)
const COLOR_INVESTIGATE := Color(1.0, 0.82, 0.2)
const COLOR_CHASE := Color(1.0, 0.25, 0.2)
const COLOR_PLAYER := Color(0.4, 1.0, 0.5)
const TINT_ALPHA_PATROL := 0.1
const TINT_ALPHA_ALERT := 0.3
const TINT_BORDER := 2.0
const ICON_OFFSET := Vector2(0, -32)
const ICON_SIZE := 36
const FLOATER_SIZE := 22
const FLOATER_TIME := 1.6
const FLOATER_RISE := 14.0
const FLASH_TIME := 0.7
const FLASH_WIDTH := 22.0
const HUD_SIZE := 32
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


## The room tint lives under the scenario tile layer so it is drawn over the
## floor but under the player and the guards (the level is y-sorted).
func _attach_tint_layer() -> void:
	if _tint_layer != null and is_instance_valid(_tint_layer):
		return
	var scenario := get_tree().get_first_node_in_group("scenario")
	if scenario == null:
		return
	_tint_layer = Node2D.new()
	_tint_layer.name = "SecurityRoomTint"
	_tint_layer.draw.connect(_draw_tints)
	scenario.add_child(_tint_layer)


func _on_player_spotted(npc: Node2D, _error_id: StringName, weight: float) -> void:
	_flash = FLASH_TIME
	if is_instance_valid(npc):
		_floaters.append({
			"pos": npc.global_position + ICON_OFFSET + Vector2(0, -16),
			"text": tr("SPOTTED! +%.1f") % weight,
			"color": COLOR_CHASE,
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
		if guard != null and is_instance_valid(guard) and guard.current_room >= 0:
			result.append(guard)
	return result


func _state_color(guard: StalkerNpc) -> Color:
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
	for guard in _guards():
		var room := grid.get_room_rect(guard.current_room)
		if room.size == Vector2i.ZERO:
			continue
		var rect := Rect2(Vector2(room.position * CasinoGrid.CELL_SIZE),
			Vector2(room.size * CasinoGrid.CELL_SIZE))
		var color := _state_color(guard)
		var alpha := TINT_ALPHA_PATROL
		if guard.state != StalkerNpc.AIState.PATROL:
			alpha = TINT_ALPHA_ALERT
		_tint_layer.draw_rect(rect, Color(color, alpha))
		_tint_layer.draw_rect(rect.grow(-TINT_BORDER * 0.5), Color(color, 0.9), false, TINT_BORDER)


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		_draw_ellipse(player.global_position + Vector2(0, 4), 10.0, COLOR_PLAYER)
	for guard in _guards():
		var pos := guard.global_position
		var color := _state_color(guard)
		if guard.is_acting or guard == _caught_npc:
			var radius := 11.0 + 2.0 * sin(_time * 8.0)
			_draw_ellipse(pos + Vector2(0, 4), radius, color)
		var icon := "-"
		match guard.state:
			StalkerNpc.AIState.CHASE:
				icon = "!"
			StalkerNpc.AIState.INVESTIGATE:
				icon = "?"
		var bob := Vector2(0, roundf(sin(_time * 4.0) * 1.5))
		_draw_text(self, pos + ICON_OFFSET + bob, icon, ICON_SIZE, color, 6)
	for floater in _floaters:
		var t: float = floater.age / FLOATER_TIME
		var color: Color = floater.color
		color.a = 1.0 - t * t
		var pos: Vector2 = floater.pos + Vector2(0, -FLOATER_RISE * t)
		_draw_text(self, pos, floater.text, FLOATER_SIZE, color, 5)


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
	# Provisional turn & error text moved to the real Heist HUD when present (WORK_SPLIT S31/S37).
	if get_tree().get_first_node_in_group("heist_hud") == null:
		_draw_turn_label(size)
		_draw_errors()
	if GameManager.is_capture_pending():
		# Light dim and banner above the center, so the capture stays visible.
		_screen.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.2))
		_draw_text(_screen, Vector2(size.x * 0.5, size.y * 0.28), tr("CAUGHT!"), 96,
			COLOR_CHASE, 12)


func _draw_turn_label(size: Vector2) -> void:
	var text := ""
	var color := Color.WHITE
	if GameManager.is_player_turn():
		var player := get_tree().get_first_node_in_group("player")
		var moves_left := int(player.get("moves_left")) if player != null else 0
		text = tr("YOUR TURN  -  MOVES %d/%d") % [moves_left, GameManager.MOVES_PER_TURN]
		color = Color(0.55, 1.0, 0.6)
	elif not GameManager.is_capture_pending() and GameManager.grid != null:
		text = tr("GUARDS' TURN")
		color = COLOR_INVESTIGATE
	if text != "":
		_draw_text(_screen, Vector2(size.x * 0.5, 34), text, HUD_SIZE, color, 6)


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
