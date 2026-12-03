class_name WorldMap
extends Control
## The region map. Corner minimap while playing; MAP (or M) opens the full map and pauses.
## The picture is a top-down snapshot of the real level, rendered once when the map loads,
## so it always matches the layout. Markers are live: Fren, caged/freed frens, prayer
## crosses, items still lying around, and the exits to other regions.

const MINI_SIZE := 180.0
const MINI_RANGE := 70.0        ## meters across the minimap
const SNAPSHOT_PX := 1024
const REGION_NAMES := {"lowtown": "Lowtown", "bog": "The Bog", "thornwood": "The Thornwood",
		"rust_flats": "The Rust Flats"}
const C_CAR := Color(0.55, 0.85, 0.95)

const C_FREN := Color(0.95, 0.25, 0.15)
const C_CAGED := Color(0.45, 1.0, 0.35)
const C_FREED := Color(0.55, 0.6, 0.55)
const C_PRAYER := Color(1.0, 0.82, 0.45)
const C_EXIT := Color(0.85, 0.9, 1.0)
const C_FRAME := Color(0.33, 0.3, 0.24)
const MAP_TINT := Color(1.0, 0.9, 0.72)

var open := false
var _tex: Texture2D
var _map_size := 200.0
var _region := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # stays usable while the game is paused
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snapshot.call_deferred()


# --- Snapshot ---------------------------------------------------------------

func _snapshot() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	_map_size = scene.get("map_size") if scene.get("map_size") != null else 200.0
	var key := scene.scene_file_path.get_file().get_basename()
	_region = REGION_NAMES.get(key, key.capitalize())
	await get_tree().process_frame   # let props instantiate their models

	var vp := SubViewport.new()
	vp.size = Vector2i(SNAPSHOT_PX, SNAPSHOT_PX)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = _map_size
	cam.far = 800.0
	cam.position = Vector3(0, 300, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)   # looking down, north (-Z) at the top
	var env := Environment.new()                # no fog or storm from above: a clear survey
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.75)
	env.ambient_light_energy = 1.0
	cam.environment = env
	vp.add_child(cam)
	add_child(vp)

	var hidden: Array[Node3D] = []   # keep moving things out of the picture
	for group in ["player", "enemy", "vehicle"]:
		for n in get_tree().get_nodes_in_group(group):
			if n is Node3D and n.visible:
				n.visible = false
				hidden.append(n)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.adjust_bcs(1.3, 1.15, 0.35)   # faded survey look; drawn with a warm tint (MAP_TINT)
	_tex = ImageTexture.create_from_image(img)
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true
	vp.queue_free()
	queue_redraw()


# --- Open / close -------------------------------------------------------------

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("map"):
		toggle()
	queue_redraw()


func toggle() -> void:
	open = not open
	get_tree().paused = open
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE


func _gui_input(event: InputEvent) -> void:
	# Tap anywhere on the open map to close it.
	if open and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		toggle()
		accept_event()


# --- Drawing --------------------------------------------------------------------

func _draw() -> void:
	if open:
		_draw_full()
	else:
		_draw_mini()


func _draw_mini() -> void:
	var p := _player()
	if p == null or _tex == null:
		return
	var rect := Rect2(Vector2(size.x - MINI_SIZE - 20, 110), Vector2(MINI_SIZE, MINI_SIZE))
	var center := Vector2(p.global_position.x, p.global_position.z)
	_draw_frame(rect, 5)
	_draw_map_area(rect, center, MINI_RANGE)
	_draw_markers(rect, center, MINI_RANGE, false)
	var font := get_theme_default_font()
	draw_string_outline(font, rect.position + Vector2(0, MINI_SIZE + 22), "MAP (M)", HORIZONTAL_ALIGNMENT_CENTER,
			MINI_SIZE, 14, 5, Color.BLACK)
	draw_string(font, rect.position + Vector2(0, MINI_SIZE + 22), "MAP (M)", HORIZONTAL_ALIGNMENT_CENTER,
			MINI_SIZE, 14, Color(0.9, 0.9, 0.85))


func _draw_full() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.02, 0.95))
	var side := minf(size.y - 120, size.x - 420)
	var rect := Rect2(Vector2((size.x - side) * 0.5 - 110, 70), Vector2(side, side))
	_draw_frame(rect, 10)
	if _tex:
		_draw_map_area(rect, Vector2.ZERO, _map_size)
		_draw_grid(rect)
		_draw_markers(rect, Vector2.ZERO, _map_size, true)
	var font := get_theme_default_font()
	_text(font, Vector2(rect.position.x, 48), _region.to_upper(), 30, Color(0.95, 0.9, 0.75), rect.size.x)
	_draw_legend(font, Vector2(rect.end.x + 40, rect.position.y + 10))
	_text(font, Vector2(0, size.y - 22), "Tap anywhere or press MAP to close", 16, Color(0.7, 0.7, 0.65), size.x)


## Map picture for the square `rect`, centered on world point `center` (x, z), `meters` across.
func _draw_map_area(rect: Rect2, center: Vector2, meters: float) -> void:
	var px_per_m := float(SNAPSHOT_PX) / _map_size
	var src_center := Vector2(SNAPSHOT_PX, SNAPSHOT_PX) * 0.5 + center * px_per_m
	var src := Rect2(src_center - Vector2.ONE * meters * px_per_m * 0.5, Vector2.ONE * meters * px_per_m)
	# Clip to the picture (near the edges of the region, the minimap shows darkness).
	var full := Rect2(Vector2.ZERO, Vector2(SNAPSHOT_PX, SNAPSHOT_PX))
	var clipped := src.intersection(full)
	draw_rect(rect, Color(0.04, 0.04, 0.035))
	if clipped.size.x <= 0 or clipped.size.y <= 0:
		return
	var scale := rect.size.x / src.size.x
	var dst := Rect2(rect.position + (clipped.position - src.position) * scale, clipped.size * scale)
	draw_texture_rect_region(_tex, dst, clipped, MAP_TINT)


func _draw_frame(rect: Rect2, w: float) -> void:
	draw_rect(rect.grow(w), Color(0.08, 0.08, 0.07))
	draw_rect(rect.grow(w), C_FRAME, false, 3.0)
	draw_rect(rect.grow(2), Color(0.18, 0.2, 0.12), false, 2.0)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		draw_rect(Rect2(corner - Vector2.ONE * (w + 3), Vector2.ONE * (w + 3) * 2), C_FRAME)


func _draw_grid(rect: Rect2) -> void:
	var step := 25.0 / _map_size * rect.size.x
	var x := rect.position.x + fmod(rect.size.x * 0.5, step)
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(1, 1, 1, 0.05))
		x += step
	var y := rect.position.y + fmod(rect.size.y * 0.5, step)
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(1, 1, 1, 0.05))
		y += step
	_compass(rect.position + Vector2(rect.size.x - 34, 34))


func _compass(c: Vector2) -> void:
	draw_circle(c, 20, Color(0, 0, 0, 0.5))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -17), c + Vector2(6, 0), c + Vector2(-6, 0)]), C_FREN)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, 17), c + Vector2(6, 0), c + Vector2(-6, 0)]), C_FRAME)
	_text(get_theme_default_font(), c + Vector2(-20, -24), "N", 14, Color.WHITE, 40)


func _draw_markers(rect: Rect2, center: Vector2, meters: float, full: bool) -> void:
	var to_px := func(pos: Vector3) -> Vector2:
		return rect.get_center() + (Vector2(pos.x, pos.z) - center) / meters * rect.size.x
	var inside := func(v: Vector2) -> bool:
		return rect.grow(-4).has_point(v)
	var font := get_theme_default_font()
	var icon := 22.0 if full else 14.0

	for it in get_tree().get_nodes_in_group("map_item"):
		var v: Vector2 = to_px.call(it.global_position)
		if inside.call(v):
			draw_texture_rect(Items.icon(it.item), Rect2(v - Vector2.ONE * icon * 0.5, Vector2.ONE * icon), false)
	for pr in get_tree().get_nodes_in_group("map_prayer"):
		var v: Vector2 = to_px.call(pr.global_position)
		if inside.call(v):
			_cross(v, 9.0 if full else 6.0)
	for cg in get_tree().get_nodes_in_group("map_fren"):
		var v: Vector2 = to_px.call(cg.global_position)
		if inside.call(v):
			_fren_marker(v, cg.is_open(), 8.0 if full else 6.0)
	for ex in get_tree().get_nodes_in_group("map_exit"):
		var v: Vector2 = to_px.call(ex.global_position)
		v = v.clamp(rect.position + Vector2.ONE * 12, rect.end - Vector2.ONE * 12)
		_exit_marker(v, rect, full, font, ex.target_map)

	for car in get_tree().get_nodes_in_group("vehicle"):
		var v: Vector2 = to_px.call(car.global_position)
		if inside.call(v) and not car.driver:
			_car_marker(v, 1.0 if full else 0.7)

	var p := _player()
	if p:
		var v: Vector2 = to_px.call(p.global_position)
		var f := p.facing()
		_arrow(v, Vector2(f.x, f.z).normalized(), 12.0 if full else 9.0)


func _fren_marker(v: Vector2, freed: bool, r: float) -> void:
	if freed:
		draw_circle(v, r, C_FREED)
		draw_polyline(PackedVector2Array([v + Vector2(-r * 0.5, 0), v + Vector2(-r * 0.1, r * 0.4), v + Vector2(r * 0.55, -r * 0.45)]),
				Color.BLACK, 2.0)
	else:
		draw_circle(v, r + 2, Color.BLACK)
		draw_circle(v, r, C_CAGED)
		draw_rect(Rect2(v + Vector2(-1.5, -r * 0.6), Vector2(3, r * 0.75)), Color.BLACK)
		draw_rect(Rect2(v + Vector2(-1.5, r * 0.3), Vector2(3, 3)), Color.BLACK)


func _car_marker(v: Vector2, k: float) -> void:
	draw_rect(Rect2(v - Vector2(10, 6) * k - Vector2.ONE * 2, Vector2(20, 12) * k + Vector2.ONE * 4), Color.BLACK)
	draw_rect(Rect2(v - Vector2(10, 6) * k, Vector2(20, 12) * k), C_CAR)
	for wx in [-6.0, 6.0]:
		draw_circle(v + Vector2(wx, 6) * k, 3.0 * k, Color.BLACK)


func _cross(v: Vector2, r: float) -> void:
	for pass_i in 2:
		var w := 6.0 if pass_i == 0 else 3.0
		var c := Color.BLACK if pass_i == 0 else C_PRAYER
		draw_line(v + Vector2(0, -r), v + Vector2(0, r), c, w)
		draw_line(v + Vector2(-r * 0.6, -r * 0.35), v + Vector2(r * 0.6, -r * 0.35), c, w)


func _arrow(v: Vector2, dir: Vector2, r: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([v + dir * r, v - dir * r * 0.6 + side * r * 0.7, v - dir * r * 0.25,
			v - dir * r * 0.6 - side * r * 0.7])
	draw_colored_polygon(pts, C_FREN)
	pts.append(pts[0])
	draw_polyline(pts, Color.BLACK, 2.0)


func _exit_marker(v: Vector2, rect: Rect2, full: bool, font: Font, target: String) -> void:
	var out := (v - rect.get_center()).normalized()
	var r := 10.0 if full else 7.0
	var side := Vector2(-out.y, out.x)
	draw_colored_polygon(PackedVector2Array([v + out * r, v - out * r * 0.5 + side * r, v - out * r * 0.5 - side * r]), C_EXIT)
	if full:
		var name: String = REGION_NAMES.get(target.get_file().get_basename(), target.get_file().get_basename())
		var at := v - out * 30 - Vector2(60, -5)
		_text(font, at, "to " + name, 15, C_EXIT, 120)


func _draw_legend(font: Font, at: Vector2) -> void:
	var rows := [["fren", "Fren"], ["caged", "Caged fren"], ["freed", "Freed fren"], ["prayer", "Prayer cross"],
			["item", "Item"], ["car", "Car"], ["exit", "Way out"]]
	var y := at.y
	_text(font, Vector2(at.x, y), "LEGEND", 18, Color(0.95, 0.9, 0.75), 200, HORIZONTAL_ALIGNMENT_LEFT)
	y += 34
	for row in rows:
		var c := Vector2(at.x + 10, y - 6)
		match row[0]:
			"fren": _arrow(c, Vector2.UP, 10)
			"caged": _fren_marker(c, false, 8)
			"freed": _fren_marker(c, true, 8)
			"prayer": _cross(c, 9)
			"item": draw_texture_rect(Items.icon("herbs"), Rect2(c - Vector2.ONE * 11, Vector2.ONE * 22), false)
			"car": _car_marker(c, 0.9)
			"exit": draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10), c + Vector2(9, 6), c + Vector2(-9, 6)]), C_EXIT)
		_text(font, Vector2(at.x + 32, y), row[1], 16, Color(0.85, 0.85, 0.8), 200, HORIZONTAL_ALIGNMENT_LEFT)
		y += 32
	var cages := get_tree().get_nodes_in_group("map_fren")
	var freed := cages.filter(func(c: Node) -> bool: return c.is_open()).size()
	y += 14
	_text(font, Vector2(at.x, y), "Frens freed here: %d / %d" % [freed, cages.size()], 16, C_CAGED, 260,
			HORIZONTAL_ALIGNMENT_LEFT)
	_text(font, Vector2(at.x, y + 26), "Frens freed in all: %d" % Game.freed_frens.size(), 16, Color(0.85, 0.85, 0.8),
			260, HORIZONTAL_ALIGNMENT_LEFT)


func _text(font: Font, at: Vector2, s: String, px: int, c: Color, width: float,
		align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string_outline(font, at, s, align, width, px, 5, Color.BLACK)
	draw_string(font, at, s, align, width, px, c)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player
