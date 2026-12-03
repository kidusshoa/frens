extends Control
## Multi-touch controls drawn in code (no textures needed yet).
## Left 40% of the screen: floating move stick. Elsewhere: drag to look. Buttons on the right.
## Everything presses regular input actions, so keyboard and touch share the same gameplay code.
## On desktop, the mouse emulates touch (project setting), so you can test with clicks.

const STICK_RADIUS := 80.0

## anchor: "br" = offset from bottom-right corner, "tr" = from top-right
var buttons := [
	{"action": "jump", "label": "JUMP", "anchor": "br", "pos": Vector2(-100, -110), "r": 58.0},
	{"action": "attack", "label": "HIT", "anchor": "br", "pos": Vector2(-230, -80), "r": 52.0},
	{"action": "swap_weapon", "label": "SWAP", "anchor": "br", "pos": Vector2(-110, -240), "r": 40.0},
	{"action": "emote", "label": "EMOTE", "anchor": "br", "pos": Vector2(-235, -205), "r": 40.0},
	{"action": "sprint", "label": "RUN", "anchor": "br", "pos": Vector2(-340, -60), "r": 36.0},
	{"action": "hide", "label": "HIDE", "anchor": "br", "pos": Vector2(-345, -165), "r": 36.0},
	{"action": "heal", "label": "HERB", "anchor": "br", "pos": Vector2(-350, -265), "r": 34.0},
	{"action": "toggle_view", "label": "VIEW", "anchor": "tr", "pos": Vector2(-60, 60), "r": 34.0},
	{"action": "map", "label": "MAP", "anchor": "tr", "pos": Vector2(-140, 60), "r": 34.0},
	# Contextual: only shown when there's something to use (label from Game.use_label).
	{"action": "use", "label": "", "anchor": "br", "pos": Vector2(-475, -150), "r": 46.0},
]

var _stick_finger := -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _look_fingers := {}
var _button_fingers := {}   # finger index -> action


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # so the MAP button still works while the map pauses the game
	resized.connect(queue_redraw)


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	event = make_input_local(event)
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_down(event.index, event.position)
		else:
			_on_up(event.index)
	else:
		_on_drag(event.index, event.position, event.relative)


func _on_down(i: int, pos: Vector2) -> void:
	if get_tree().paused:   # only MAP works while the map is open
		var m: Dictionary = buttons.filter(func(b: Dictionary) -> bool: return b.action == "map")[0]
		if pos.distance_to(_center(m)) <= m.r:
			_button_fingers[i] = "map"
			Input.action_press("map")
		return
	for b in buttons:
		if _shown(b) and pos.distance_to(_center(b)) <= b.r:
			_button_fingers[i] = b.action
			Input.action_press(b.action)
			queue_redraw()
			return
	if pos.x < size.x * 0.4 and _stick_finger == -1:
		_stick_finger = i
		_stick_origin = pos
		_stick_pos = pos
	else:
		_look_fingers[i] = true
	queue_redraw()


func _on_up(i: int) -> void:
	if _button_fingers.has(i):
		Input.action_release(_button_fingers[i])
		_button_fingers.erase(i)
	elif i == _stick_finger:
		_stick_finger = -1
		_set_move(Vector2.ZERO)
	_look_fingers.erase(i)
	queue_redraw()


func _on_drag(i: int, pos: Vector2, rel: Vector2) -> void:
	if i == _stick_finger:
		_stick_pos = pos
		_set_move((pos - _stick_origin).limit_length(STICK_RADIUS) / STICK_RADIUS)
		queue_redraw()
	elif _look_fingers.has(i):
		var rig := get_tree().get_first_node_in_group("camera_rig") as CameraRig
		if rig:
			rig.look_delta += rel


func _set_move(v: Vector2) -> void:
	_axis("move_left", "move_right", v.x)
	_axis("move_forward", "move_back", v.y)


func _axis(neg: String, pos: String, value: float) -> void:
	Input.action_release(neg)
	Input.action_release(pos)
	if value < 0.0:
		Input.action_press(neg, -value)
	elif value > 0.0:
		Input.action_press(pos, value)


func _center(b: Dictionary) -> Vector2:
	var corner := {"br": Vector2(size.x, size.y), "tr": Vector2(size.x, 0), "bc": Vector2(size.x * 0.5, size.y)}
	return corner[b.anchor] + b.pos


func _shown(b: Dictionary) -> bool:
	return b.action != "use" or Game.use_label != ""


var _last_use_label := ""
var _driving := false
const DRIVING_LABELS := {"jump": "BRAKE", "attack": "HORN"}


func _process(_delta: float) -> void:
	visible = not Game.dialogue_open   # the conversation box takes the taps
	var p := get_tree().get_first_node_in_group("player") as Player
	var driving := p != null and p.driving
	if Game.use_label != _last_use_label or driving != _driving:
		_last_use_label = Game.use_label
		_driving = driving
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	# move stick (ghost when idle)
	var base := _stick_origin if _stick_finger != -1 else Vector2(150, size.y - 150)
	var knob := _stick_pos if _stick_finger != -1 else base
	draw_circle(base, STICK_RADIUS, Color(1, 1, 1, 0.12))
	draw_arc(base, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(base + (knob - base).limit_length(STICK_RADIUS), 32, Color(1, 1, 1, 0.4))
	# buttons
	for b in buttons:
		if not _shown(b):
			continue
		var held: bool = _button_fingers.values().has(b.action)
		var c := _center(b)
		var use: bool = b.action == "use"
		var fill := Color(0.95, 0.75, 0.25, 0.75 if held else 0.55) if use else Color(0.2, 0.75, 0.3, 0.55 if held else 0.3)
		draw_circle(c, b.r, fill)
		draw_arc(c, b.r, 0, TAU, 40, Color(1, 1, 1, 0.6), 2.0)
		var label: String = Game.use_label if use else DRIVING_LABELS.get(b.action, b.label) if _driving else b.label
		var fs := 18 if use else 16
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w / 2.0, fs * 0.35), label,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK if use else Color.WHITE)
