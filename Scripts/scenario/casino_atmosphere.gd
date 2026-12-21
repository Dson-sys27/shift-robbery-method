class_name CasinoAtmosphere
extends Node
## Procedural architectural backdrop and luxury casino interior detailing (S62).
## Draws a blueprint-noir abyss with soft drop shadows beneath the building and
## subtle room-level moldings, wainscoting, brass sconces, warm light pools,
## wall contact AO shadows, ornamental carpet borders and doorway thresholds
## without modifying CasinoGrid geometry or casino.tscn.

const CELL_SIZE := CasinoGrid.CELL_SIZE
const WALL_BACK := CasinoGrid.WALL_BACK
const BACKDROP_MARGIN_CELLS := 36

var _grid: CasinoGrid = null
var _safe_room: int = -1
var _backdrop: Node2D = null
var _detail: Node2D = null
var _time: float = 0.0
var _sconces: Array[Dictionary] = []
var _wall_frames: Array[Dictionary] = []
var _room_themes: Array[String] = []


func _process(delta: float) -> void:
	if _detail == null or not is_instance_valid(_detail):
		return
	_time += delta
	_detail.queue_redraw()


## Rebuilds backdrop and interior detail layers attached to [param casino_layer].
func rebuild(casino_layer: TileMapLayer, grid: CasinoGrid, safe_room_index: int) -> void:
	_grid = grid
	_safe_room = safe_room_index
	if casino_layer == null or grid == null:
		return
	_ensure_layers(casino_layer)
	_classify_rooms()
	_build_sconces()
	if _backdrop != null:
		_backdrop.queue_redraw()
	if _detail != null:
		_detail.queue_redraw()


func _ensure_layers(casino_layer: TileMapLayer) -> void:
	if _backdrop == null or not is_instance_valid(_backdrop):
		_backdrop = casino_layer.get_node_or_null("CasinoBackdropLayer") as Node2D
		if _backdrop == null:
			_backdrop = Node2D.new()
			_backdrop.name = "CasinoBackdropLayer"
			_backdrop.z_index = -50
			_backdrop.draw.connect(_draw_backdrop)
			casino_layer.add_child(_backdrop)
	if _detail == null or not is_instance_valid(_detail):
		_detail = casino_layer.get_node_or_null("CasinoRoomDetailLayer") as Node2D
		if _detail == null:
			_detail = Node2D.new()
			_detail.name = "CasinoRoomDetailLayer"
			_detail.z_index = 0
			_detail.draw.connect(_draw_details)
			casino_layer.add_child(_detail)
	# Keep room detail at child index 0 so SecurityZoneTint, HeistTacticalLayers,
	# actors and interactive props ALWAYS render cleanly on top.
	casino_layer.move_child(_detail, 0)


func _classify_rooms() -> void:
	_room_themes.clear()
	if _grid == null:
		return
	for r in range(_grid.room_count()):
		if r == _safe_room:
			_room_themes.append("vault")
		elif r == _grid.entrance_room:
			_room_themes.append("entrance")
		elif r == _grid.exit_room:
			_room_themes.append("exit")
		elif _grid.get_room_slot_group(r).size() >= 2:
			_room_themes.append("vip_blue")
		else:
			_room_themes.append("crimson")


func _build_sconces() -> void:
	_sconces.clear()
	_wall_frames.clear()
	if _grid == null:
		return
	var camera_wall_cols: Dictionary = {}
	for device in GameManager.spawned_devices:
		if device is SecurityCamera:
			var cam := device as SecurityCamera
			var cam_rect := _grid.get_zone_rect(cam.zone_index)
			if not _grid.is_walkable(Vector2i(cam_rect.end.x - 1, cam_rect.position.y - 1)):
				var cols: Dictionary = camera_wall_cols.get(cam.room_index, {})
				cols[cam_rect.end.x - 1] = true
				camera_wall_cols[cam.room_index] = cols

	var rooms := _grid.get_rooms()
	for r in range(rooms.size()):
		var room := rooms[r]
		var door_row := room.position.y - 1
		var cam_cols: Dictionary = camera_wall_cols.get(r, {})
		var solid_cols: Array[int] = []
		for x in range(room.position.x, room.end.x):
			if _grid.is_walkable(Vector2i(x, door_row)):
				continue
			# Leave the specific corner column clear where SecurityCamera mounts.
			if cam_cols.has(x):
				continue
			solid_cols.append(x)
		if solid_cols.is_empty():
			continue
		var picks: Array[int] = []
		if solid_cols.size() >= 10:
			picks = [solid_cols[1], solid_cols[solid_cols.size() / 2], solid_cols[solid_cols.size() - 2]]
		elif solid_cols.size() >= 4:
			picks = [solid_cols[1], solid_cols[solid_cols.size() - 2]]
		else:
			picks = [solid_cols[solid_cols.size() / 2]]
		var theme := _room_themes[r] if r < _room_themes.size() else "crimson"
		var sconce_y := float((room.position.y - 2) * CELL_SIZE) + CELL_SIZE * 0.5
		var used_sconce_cols: Dictionary = {}
		for col_x in picks:
			used_sconce_cols[col_x] = true
			_sconces.append({
				"pos": Vector2(float(col_x * CELL_SIZE) + CELL_SIZE * 0.5, sconce_y),
				"phase": float(col_x * 17 + r * 31) * 0.37,
				"theme": theme,
			})
		# Add framed gilt casino artwork/plaques centered on bare back-wall columns.
		var frame_y := float(room.position.y - 3) * float(CELL_SIZE) + float(CELL_SIZE) * 1.15
		var last_frame_col := -999
		for col_x in solid_cols:
			if col_x - last_frame_col < 3:
				continue
			if used_sconce_cols.has(col_x) or used_sconce_cols.has(col_x - 1) or used_sconce_cols.has(col_x + 1):
				continue
			if cam_cols.has(col_x) or cam_cols.has(col_x - 1) or cam_cols.has(col_x + 1):
				continue
			if solid_cols.has(col_x - 1) and solid_cols.has(col_x + 1):
				_wall_frames.append({
					"pos": Vector2(float(col_x * CELL_SIZE) + float(CELL_SIZE) * 0.5, frame_y),
					"theme": theme,
					"seed": col_x * 13 + r * 29,
				})
				last_frame_col = col_x
				used_sconce_cols[col_x] = true


func _draw_backdrop() -> void:
	if _grid == null or _backdrop == null:
		return
	var cs := float(CELL_SIZE)
	var pad := float(BACKDROP_MARGIN_CELLS) * cs
	var total_w := float(_grid.width) * cs
	var total_h := float(_grid.height) * cs
	var outer := Rect2(-pad, -pad, total_w + pad * 2.0, total_h + pad * 2.0)

	# Deep midnight-slate architectural expanse
	_backdrop.draw_rect(outer, Color(0.042, 0.052, 0.084, 1.0))

	# Subtle blueprint grid (32px minor, 160px major + '+' intersection ticks)
	var minor_col := Color(0.18, 0.30, 0.44, 0.09)
	var major_col := Color(0.28, 0.50, 0.70, 0.16)
	var tick_col := Color(0.88, 0.74, 0.36, 0.22)
	var step := 32.0
	var major_every := 5

	var x := floorf(outer.position.x / step) * step
	var xi := 0
	while x <= outer.end.x:
		var is_major := (xi % major_every == 0)
		_backdrop.draw_line(Vector2(x, outer.position.y), Vector2(x, outer.end.y), major_col if is_major else minor_col, 1.0)
		x += step
		xi += 1
	var y := floorf(outer.position.y / step) * step
	var yi := 0
	while y <= outer.end.y:
		var is_major := (yi % major_every == 0)
		_backdrop.draw_line(Vector2(outer.position.x, y), Vector2(outer.end.x, y), major_col if is_major else minor_col, 1.0)
		y += step
		yi += 1

	var major_step := step * float(major_every)
	var tx := floorf(outer.position.x / major_step) * major_step
	while tx <= outer.end.x:
		var ty := floorf(outer.position.y / major_step) * major_step
		while ty <= outer.end.y:
			_backdrop.draw_line(Vector2(tx - 4.0, ty), Vector2(tx + 4.0, ty), tick_col, 1.0)
			_backdrop.draw_line(Vector2(tx, ty - 4.0), Vector2(tx, ty + 4.0), tick_col, 1.0)
			ty += major_step
		tx += major_step

	# Soft architectural drop-shadows & crisp outer building rim
	var shadow_col := Color(0.01, 0.015, 0.03, 0.62)
	var shadow_soft := Color(0.01, 0.015, 0.03, 0.28)
	var rim_col := Color(0.32, 0.56, 0.74, 0.28)

	var footprints: Array[Rect2] = []
	for room in _grid.get_rooms():
		var px := float(room.position.x - 1) * cs
		var py := float(room.position.y - 3) * cs
		var pw := float(room.size.x + 2) * cs
		var ph := float(room.size.y + 4) * cs
		footprints.append(Rect2(px, py, pw, ph))

	for corr in _grid.get_corridor_rects():
		var cx := float(corr.position.x) * cs
		var cy := float(corr.position.y) * cs
		var cw := float(corr.size.x) * cs
		var ch := float(corr.size.y) * cs
		if corr.size.x >= corr.size.y:
			footprints.append(Rect2(cx, cy - 3.0 * cs, cw, ch + 4.0 * cs))
		else:
			footprints.append(Rect2(cx - cs, cy, cw + cs * 2.0, ch))

	for fp in footprints:
		_backdrop.draw_rect(Rect2(fp.position + Vector2(10.0, 12.0), fp.size), shadow_soft)
	for fp in footprints:
		_backdrop.draw_rect(Rect2(fp.position + Vector2(6.0, 8.0), fp.size), shadow_col)
	for fp in footprints:
		_backdrop.draw_rect(fp.grow(1.0), rim_col, false, 1.5)


func _draw_details() -> void:
	if _grid == null or _detail == null:
		return
	var cs := float(CELL_SIZE)
	var rooms := _grid.get_rooms()
	for r in range(rooms.size()):
		var room := rooms[r]
		var theme := _room_themes[r] if r < _room_themes.size() else "crimson"
		_draw_room_walls_and_molding(room, theme, cs)
		_draw_room_floor_ao_and_inlay(room, theme, cs)
	_draw_corridor_thresholds(cs)
	_draw_wall_frames()
	_draw_sconces()


func _draw_room_walls_and_molding(room: Rect2i, theme: String, cs: float) -> void:
	var door_row := room.position.y - 1
	# The tileset's visible painted back wall spans the 3 rows directly above floor (y-3..y).
	var wall_top_y := float(room.position.y - 3) * cs
	var wall_bot_y := float(room.position.y) * cs
	var wall_h := wall_bot_y - wall_top_y

	# Theme wall harmony tints + recessed wainscoting panels on solid back-wall columns
	var tint := Color(0, 0, 0, 0)
	var panel_col := Color(0.08, 0.02, 0.04, 0.28)
	var rib_col := Color(0.95, 0.80, 0.36, 0.24)
	if theme == "vip_blue":
		tint = Color(0.05, 0.10, 0.28, 0.48)
		panel_col = Color(0.03, 0.06, 0.20, 0.34)
		rib_col = Color(0.68, 0.82, 1.0, 0.26)
	elif theme == "vault":
		tint = Color(0.07, 0.10, 0.17, 0.58)
		panel_col = Color(0.03, 0.05, 0.10, 0.42)
		rib_col = Color(0.92, 0.78, 0.36, 0.42)
	elif theme == "entrance":
		tint = Color(0.04, 0.14, 0.10, 0.30)
	elif theme == "exit":
		tint = Color(0.04, 0.12, 0.18, 0.32)

	for x in range(room.position.x, room.end.x):
		if _grid.is_walkable(Vector2i(x, door_row)):
			continue
		var wx := float(x) * cs
		if tint.a > 0.0:
			_detail.draw_rect(Rect2(wx, wall_top_y, cs, wall_h), tint)
		# Recessed wainscoting panel (strictly inside the visible painted wall)
		_detail.draw_rect(Rect2(wx + 2.0, wall_top_y + 6.0, cs - 4.0, wall_h - 14.0), panel_col)
		_detail.draw_rect(Rect2(wx + 2.0, wall_top_y + 6.0, cs - 4.0, wall_h - 14.0), Color(rib_col.r, rib_col.g, rib_col.b, rib_col.a * 0.55), false, 1.0)
		if theme == "vault":
			# Vertical steel reinforcement ribs
			_detail.draw_line(Vector2(wx + 0.5, wall_top_y + 2.0), Vector2(wx + 0.5, wall_bot_y - 4.0), rib_col, 1.0)
		# Gold upper cornice line right at top of painted wall
		_detail.draw_rect(Rect2(wx, wall_top_y, cs, 2.0), Color(0.94, 0.78, 0.32, 0.52))
		# Dark mahogany baseboard + crisp brass trim
		_detail.draw_rect(Rect2(wx, wall_bot_y - 4.0, cs, 4.0), Color(0.10, 0.06, 0.04, 0.72))
		_detail.draw_rect(Rect2(wx, wall_bot_y - 5.0, cs, 1.0), Color(0.96, 0.80, 0.34, 0.58))
	# Corner wall pilasters framing the room's back wall
	var pilaster_col := Color(0.14, 0.08, 0.06, 0.62)
	var pilaster_edge := Color(0.92, 0.76, 0.32, 0.40)
	var left_wx := float(room.position.x) * cs
	var right_wx := float(room.end.x) * cs - 3.0
	_detail.draw_rect(Rect2(left_wx, wall_top_y, 3.0, wall_h), pilaster_col)
	_detail.draw_line(Vector2(left_wx + 3.0, wall_top_y), Vector2(left_wx + 3.0, wall_bot_y), pilaster_edge, 1.0)
	_detail.draw_rect(Rect2(right_wx, wall_top_y, 3.0, wall_h), pilaster_col)
	_detail.draw_line(Vector2(right_wx, wall_top_y), Vector2(right_wx, wall_bot_y), pilaster_edge, 1.0)


func _draw_room_floor_ao_and_inlay(room: Rect2i, theme: String, cs: float) -> void:
	var floor_rect := Rect2(Vector2(room.position) * cs, Vector2(room.size) * cs)

	# Soft ambient occlusion along interior walls
	_detail.draw_rect(Rect2(floor_rect.position.x, floor_rect.position.y, floor_rect.size.x, 8.0), Color(0.02, 0.01, 0.03, 0.28))
	_detail.draw_rect(Rect2(floor_rect.position.x, floor_rect.position.y, floor_rect.size.x, 4.0), Color(0.02, 0.01, 0.03, 0.20))
	_detail.draw_rect(Rect2(floor_rect.position.x, floor_rect.position.y, 3.0, floor_rect.size.y), Color(0.02, 0.01, 0.03, 0.16))
	_detail.draw_rect(Rect2(floor_rect.end.x - 3.0, floor_rect.position.y, 3.0, floor_rect.size.y), Color(0.02, 0.01, 0.03, 0.16))
	_detail.draw_rect(Rect2(floor_rect.position.x, floor_rect.end.y - 2.0, floor_rect.size.x, 2.0), Color(0.02, 0.01, 0.03, 0.14))

	# Ornamental carpet inlay border + corner diamond accents
	var inlay_col := Color(0.95, 0.78, 0.30, 0.28)
	var diamond_col := Color(1.0, 0.84, 0.38, 0.44)
	if theme == "vip_blue":
		inlay_col = Color(0.94, 0.82, 0.42, 0.36)
		diamond_col = Color(0.54, 0.86, 1.0, 0.50)
	elif theme == "vault":
		inlay_col = Color(0.98, 0.82, 0.32, 0.55)
		diamond_col = Color(1.0, 0.90, 0.52, 0.72)
	elif theme == "entrance":
		inlay_col = Color(0.32, 0.96, 0.54, 0.34)
		diamond_col = Color(0.45, 1.0, 0.64, 0.56)
	elif theme == "exit":
		inlay_col = Color(0.30, 0.92, 1.0, 0.36)
		diamond_col = Color(0.48, 0.96, 1.0, 0.60)

	var inset := floor_rect.grow(-7.0)
	if inset.size.x > 16.0 and inset.size.y > 16.0:
		_detail.draw_rect(inset, inlay_col, false, 1.0)
		if theme == "vault":
			_detail.draw_rect(inset.grow(-3.0), Color(0.76, 0.86, 0.98, 0.36), false, 1.0)
		for corner: Vector2 in [
			inset.position,
			Vector2(inset.end.x, inset.position.y),
			inset.end,
			Vector2(inset.position.x, inset.end.y),
		]:
			_detail.draw_rect(Rect2(corner - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), diamond_col)
		# Woven center compass medallion / Vault sunburst ring
		var center := floor_rect.get_center()
		var med_r := minf(inset.size.x, inset.size.y) * 0.24
		if med_r >= 9.0:
			var med_col := Color(inlay_col.r, inlay_col.g, inlay_col.b, inlay_col.a * 0.72)
			var pts := PackedVector2Array([
				center + Vector2(0.0, -med_r),
				center + Vector2(med_r, 0.0),
				center + Vector2(0.0, med_r),
				center + Vector2(-med_r, 0.0),
				center + Vector2(0.0, -med_r),
			])
			_detail.draw_polyline(pts, med_col, 1.0)
			if theme == "vault":
				_detail.draw_arc(center, med_r * 0.72, 0.0, TAU, 24, Color(1.0, 0.88, 0.45, 0.42), 1.2)
				_detail.draw_circle(center, med_r * 0.25, Color(1.0, 0.88, 0.45, 0.16))
			else:
				_detail.draw_arc(center, med_r * 0.52, 0.0, TAU, 20, Color(diamond_col.r, diamond_col.g, diamond_col.b, 0.18), 1.0)
	if theme == "vip_blue":
		# Soft warm overhead chandelier glow in grand merged rooms
		var c_pos := floor_rect.get_center()
		var c_pulse := 0.90 + 0.10 * sin(_time * 1.4 + float(room.position.x))
		_detail.draw_circle(c_pos, minf(floor_rect.size.x, floor_rect.size.y) * 0.36, Color(1.0, 0.86, 0.52, 0.06 * c_pulse))
		_detail.draw_circle(c_pos, minf(floor_rect.size.x, floor_rect.size.y) * 0.18, Color(1.0, 0.90, 0.62, 0.08 * c_pulse))
	if theme in ["entrance", "exit", "vault"]:
		# Subtle VIP brass & crimson velvet corner stanchions (strictly outer corners)
		var post_col := Color(0.95, 0.80, 0.34, 0.92)
		var base_col := Color(0.18, 0.12, 0.06, 0.85)
		var rope_col := Color(0.72, 0.14, 0.22, 0.80) if theme != "vault" else Color(0.92, 0.78, 0.34, 0.75)
		var p_left := floor_rect.position + Vector2(6.0, 6.0)
		var p_right := Vector2(floor_rect.end.x - 6.0, floor_rect.position.y + 6.0)
		for p: Vector2 in [p_left, p_right]:
			_detail.draw_rect(Rect2(p.x - 2.0, p.y + 1.0, 4.0, 2.0), base_col)
			_detail.draw_rect(Rect2(p.x - 1.0, p.y - 4.0, 2.0, 6.0), post_col)
			_detail.draw_circle(p + Vector2(0.0, -4.5), 1.6, Color(1.0, 0.90, 0.55, 0.95))
		_detail.draw_line(p_left + Vector2(1.0, -2.5), p_left + Vector2(8.0, 1.0), rope_col, 1.2)
		_detail.draw_line(p_right + Vector2(-1.0, -2.5), p_right + Vector2(-8.0, 1.0), rope_col, 1.2)
	if theme == "vault":
		# Subtle polished travertine marble sheen diagonal highlight
		var sheen := PackedVector2Array([
			floor_rect.position + Vector2(8.0, 0.0),
			floor_rect.position + Vector2(28.0, 0.0),
			Vector2(floor_rect.position.x + 6.0, floor_rect.end.y),
			Vector2(floor_rect.position.x, floor_rect.end.y - 12.0),
		])
		_detail.draw_colored_polygon(sheen, Color(1.0, 0.98, 0.90, 0.07))


func _draw_corridor_thresholds(cs: float) -> void:
	var ao_col := Color(0.02, 0.01, 0.03, 0.18)
	var plate_col := Color(0.90, 0.74, 0.30, 0.58)
	var plate_edge := Color(0.14, 0.09, 0.04, 0.65)
	for corr in _grid.get_corridor_rects():
		var rect := Rect2(Vector2(corr.position) * cs, Vector2(corr.size) * cs)
		if corr.size.x >= corr.size.y:
			# Matching back-wall wainscoting, gold cornice & baseboard above horizontal corridors
			var cw_top_y := rect.position.y - 3.0 * cs
			var cw_h := 3.0 * cs
			for cx in range(corr.position.x, corr.end.x):
				var wx := float(cx) * cs
				_detail.draw_rect(Rect2(wx + 2.0, cw_top_y + 6.0, cs - 4.0, cw_h - 14.0), Color(0.08, 0.02, 0.04, 0.24))
				_detail.draw_rect(Rect2(wx + 2.0, cw_top_y + 6.0, cs - 4.0, cw_h - 14.0), Color(0.95, 0.80, 0.36, 0.14), false, 1.0)
				_detail.draw_rect(Rect2(wx, cw_top_y, cs, 2.0), Color(0.94, 0.78, 0.32, 0.44))
				_detail.draw_rect(Rect2(wx, rect.position.y - 4.0, cs, 4.0), Color(0.10, 0.06, 0.04, 0.70))
				_detail.draw_rect(Rect2(wx, rect.position.y - 5.0, cs, 1.0), Color(0.96, 0.80, 0.34, 0.54))
			_detail.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 2.0), ao_col)
			_detail.draw_rect(Rect2(rect.position.x, rect.end.y - 2.0, rect.size.x, 2.0), ao_col)
			# Subtle marble sheen stripe along horizontal hallway
			_detail.draw_rect(Rect2(rect.position.x + 3.0, rect.position.y + 4.0, maxf(rect.size.x - 6.0, 0.0), 3.0), Color(1.0, 0.96, 0.86, 0.08))
			# Ornamental dark-crimson velvet carpet runner with thin gold piping
			var h_run_w := maxf(rect.size.x - 4.0, 0.0)
			var h_run_y := rect.position.y + rect.size.y * 0.25
			var h_run_h := rect.size.y * 0.50
			_detail.draw_rect(Rect2(rect.position.x + 2.0, h_run_y, h_run_w, h_run_h), Color(0.46, 0.08, 0.14, 0.62))
			_detail.draw_line(Vector2(rect.position.x + 2.0, h_run_y + 1.0), Vector2(rect.end.x - 2.0, h_run_y + 1.0), Color(0.95, 0.80, 0.34, 0.55), 1.0)
			_detail.draw_line(Vector2(rect.position.x + 2.0, h_run_y + h_run_h - 1.0), Vector2(rect.end.x - 2.0, h_run_y + h_run_h - 1.0), Color(0.95, 0.80, 0.34, 0.55), 1.0)
			# Brass doorway threshold plates at left & right mouths
			_detail.draw_rect(Rect2(rect.position.x, rect.position.y + 1.0, 2.0, rect.size.y - 2.0), plate_col)
			_detail.draw_line(Vector2(rect.position.x + 2.0, rect.position.y + 1.0), Vector2(rect.position.x + 2.0, rect.end.y - 1.0), plate_edge, 1.0)
			_detail.draw_rect(Rect2(rect.end.x - 2.0, rect.position.y + 1.0, 2.0, rect.size.y - 2.0), plate_col)
			_detail.draw_line(Vector2(rect.end.x - 2.0, rect.position.y + 1.0), Vector2(rect.end.x - 2.0, rect.end.y - 1.0), plate_edge, 1.0)
		else:
			_detail.draw_rect(Rect2(rect.position.x, rect.position.y, 2.0, rect.size.y), ao_col)
			_detail.draw_rect(Rect2(rect.end.x - 2.0, rect.position.y, 2.0, rect.size.y), ao_col)
			# Ornamental dark-crimson velvet carpet runner with thin gold piping
			var v_run_h := maxf(rect.size.y - 4.0, 0.0)
			var v_run_x := rect.position.x + rect.size.x * 0.25
			var v_run_w := rect.size.x * 0.50
			_detail.draw_rect(Rect2(v_run_x, rect.position.y + 2.0, v_run_w, v_run_h), Color(0.46, 0.08, 0.14, 0.62))
			_detail.draw_line(Vector2(v_run_x + 1.0, rect.position.y + 2.0), Vector2(v_run_x + 1.0, rect.end.y - 2.0), Color(0.95, 0.80, 0.34, 0.55), 1.0)
			_detail.draw_line(Vector2(v_run_x + v_run_w - 1.0, rect.position.y + 2.0), Vector2(v_run_x + v_run_w - 1.0, rect.end.y - 2.0), Color(0.95, 0.80, 0.34, 0.55), 1.0)
			# Brass doorway threshold plates at top & bottom mouths
			_detail.draw_rect(Rect2(rect.position.x + 1.0, rect.position.y, rect.size.x - 2.0, 2.0), plate_col)
			_detail.draw_line(Vector2(rect.position.x + 1.0, rect.position.y + 2.0), Vector2(rect.end.x - 1.0, rect.position.y + 2.0), plate_edge, 1.0)
			_detail.draw_rect(Rect2(rect.position.x + 1.0, rect.end.y - 2.0, rect.size.x - 2.0, 2.0), plate_col)
			_detail.draw_line(Vector2(rect.position.x + 1.0, rect.end.y - 2.0), Vector2(rect.end.x - 1.0, rect.end.y - 2.0), plate_edge, 1.0)


func _draw_wall_frames() -> void:
	for f in _wall_frames:
		var pos: Vector2 = f["pos"]
		var theme: String = str(f["theme"])
		var fw := 14.0
		var fh := 16.0
		var outer := Rect2(pos - Vector2(fw * 0.5, fh * 0.5), Vector2(fw, fh))
		var inner := outer.grow(-2.0)
		var canvas_col := Color(0.28, 0.07, 0.12, 0.92)
		var emblem_col := Color(0.95, 0.80, 0.34, 0.88)
		if theme == "vip_blue":
			canvas_col = Color(0.08, 0.16, 0.36, 0.94)
			emblem_col = Color(0.72, 0.88, 1.0, 0.90)
		elif theme == "vault":
			canvas_col = Color(0.16, 0.20, 0.28, 0.96)
			emblem_col = Color(0.96, 0.84, 0.40, 0.95)
		elif theme == "entrance":
			canvas_col = Color(0.07, 0.24, 0.16, 0.92)
			emblem_col = Color(0.45, 0.98, 0.64, 0.88)
		elif theme == "exit":
			canvas_col = Color(0.06, 0.20, 0.30, 0.92)
			emblem_col = Color(0.42, 0.92, 1.0, 0.90)
		# Drop shadow, dark mahogany frame, gilt bevel & varied themed motif
		_detail.draw_rect(Rect2(outer.position + Vector2(1.0, 1.5), outer.size), Color(0.0, 0.0, 0.0, 0.32))
		_detail.draw_rect(outer, Color(0.22, 0.13, 0.06, 0.96))
		_detail.draw_rect(outer.grow(-0.5), Color(0.90, 0.74, 0.30, 0.86), false, 1.0)
		_detail.draw_rect(inner, canvas_col)
		var motif := absi(int(f["seed"])) % 3
		if motif == 0:
			var diamond := PackedVector2Array([
				pos + Vector2(0.0, -3.5),
				pos + Vector2(3.0, 0.0),
				pos + Vector2(0.0, 3.5),
				pos + Vector2(-3.0, 0.0),
			])
			_detail.draw_colored_polygon(diamond, emblem_col)
		elif motif == 1:
			_detail.draw_rect(Rect2(pos + Vector2(-3.5, -2.5), Vector2(7.0, 1.8)), emblem_col)
			_detail.draw_rect(Rect2(pos + Vector2(-2.5, 0.7), Vector2(5.0, 1.8)), Color(emblem_col.r, emblem_col.g, emblem_col.b, 0.78))
		else:
			_detail.draw_arc(pos, 3.0, 0.0, TAU, 14, emblem_col, 1.1)
			_detail.draw_circle(pos, 1.2, emblem_col)


func _draw_sconces() -> void:
	for s in _sconces:
		var pos: Vector2 = s["pos"]
		var phase: float = float(s["phase"])
		var theme: String = str(s["theme"])
		var flicker := 0.88 + 0.12 * sin(_time * 2.3 + phase)
		var glow_col := Color(1.0, 0.78, 0.36, 0.11 * flicker)
		var inner_col := Color(1.0, 0.86, 0.50, 0.17 * flicker)
		if theme == "vault":
			glow_col = Color(0.72, 0.90, 1.0, 0.10 * flicker)
			inner_col = Color(0.84, 0.96, 1.0, 0.16 * flicker)
		# Soft warm light pool wash across upper wall & top carpet edge
		_detail.draw_circle(pos + Vector2(0.0, 12.0), 28.0, glow_col)
		_detail.draw_circle(pos + Vector2(0.0, 4.0), 14.0, inner_col)
		# Crisp pixel brass sconce fixture
		_detail.draw_rect(Rect2(pos.x - 2.0, pos.y - 2.0, 4.0, 7.0), Color(0.68, 0.48, 0.18, 0.95))
		_detail.draw_rect(Rect2(pos.x - 3.0, pos.y - 3.0, 6.0, 3.0), Color(0.95, 0.80, 0.36, 0.98))
		_detail.draw_rect(Rect2(pos.x - 1.5, pos.y - 5.0, 3.0, 3.0), Color(1.0, 0.96, 0.80, 1.0))
