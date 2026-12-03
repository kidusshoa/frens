class_name DialogueBox
extends Control
## Story conversations, readable at the player's pace: a framed box at the bottom with the
## speaker's name, text that types itself out, and a blinking arrow. Tap (or E / Enter / Space)
## finishes the line, then goes to the next. The game is paused while it's open.
## Started with Game.talk([[speaker, text], ...]).

const CHARS_PER_SECOND := 45.0
const SPEAKER_COLORS := {
	"Fren": Color(1.0, 0.45, 0.3),
	"The Voice": Color(1.0, 0.85, 0.5),
	"The Feed": Color(0.4, 0.95, 0.9),
	"Brother Maige": Color(0.75, 0.55, 1.0),
	"Specs": Color(0.45, 0.9, 0.8),
	"Radio": Color(0.75, 0.75, 0.7),
}
const DEFAULT_COLOR := Color(0.55, 1.0, 0.45)   # freed frens

var _queue: Array = []
var _shown := 0.0
var _opened_frame := -1   ## the key that opened it (F = USE) must not also skip the first line
var _panel := PanelContainer.new()
var _name := Label.new()
var _text := Label.new()
var _hint := Label.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.045, 0.94)
	style.border_color = Color(0.33, 0.3, 0.24)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 16
	style.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(box)
	_name.add_theme_font_size_override("font_size", 22)
	_text.add_theme_font_size_override("font_size", 26)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.y = 72
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	for l in [_name, _text, _hint]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	Game.dialogue_requested.connect(_on_requested)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	var w := minf(size.x * 0.72, 980.0)
	_panel.position = Vector2((size.x - w) * 0.5, size.y - 220)
	_panel.size = Vector2(w, 180)


func _on_requested(lines: Array) -> void:
	_queue.append_array(lines)
	if not visible:
		visible = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		Game.dialogue_open = true
		get_tree().paused = true
		_opened_frame = Engine.get_process_frames()
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_close()
		return
	var line: Array = _queue.pop_front()
	_name.text = String(line[0])
	_name.add_theme_color_override("font_color", SPEAKER_COLORS.get(line[0], DEFAULT_COLOR))
	_text.text = String(line[1])
	_shown = 0.0
	_text.visible_characters = 0


func _close() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.dialogue_open = false
	get_tree().paused = false
	Game.dialogue_finished.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	var total := _text.get_total_character_count()
	if _shown < total:
		_shown += delta * CHARS_PER_SECOND
		_text.visible_characters = int(_shown)
		_hint.text = ""
	else:
		_text.visible_characters = -1
		var more := "next" if not _queue.is_empty() else "close"
		_hint.text = ("▼ tap to %s" % more) if fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.7 else ""
	if Input.is_action_just_pressed("advance") and Engine.get_process_frames() != _opened_frame:
		_advance()


func _gui_input(event: InputEvent) -> void:
	if visible and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		_advance()
		accept_event()


func _advance() -> void:
	if _shown < _text.get_total_character_count():
		_shown = _text.get_total_character_count()   # first tap: show the whole line
	else:
		_show_next()
