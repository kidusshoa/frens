extends Control
## Top-left status, center prompt, and short toasts. Built in code to keep the scene simple.

var _status := Label.new()
var _prompt := Label.new()
var _toast := Label.new()
var _crosshair := Label.new()
var _hp := "100/100"
var _weapon := "Dagger"
var _hidden := false
var _toast_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l in [_status, _prompt, _toast, _crosshair]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		add_child(l)
	_status.position = Vector2(20, 16)
	_status.add_theme_font_size_override("font_size", 20)

	# Full-width / full-screen labels with centered text, so long messages never clip.
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_top = 60
	_toast.add_theme_font_size_override("font_size", 28)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.offset_top = -260
	_prompt.offset_bottom = -220
	_prompt.add_theme_font_size_override("font_size", 22)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crosshair.text = "+"
	_crosshair.add_theme_font_size_override("font_size", 28)
	_crosshair.visible = false
	for l in [_prompt, _toast, _crosshair]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_connect_player.call_deferred()   # the Player's own _ready runs after ours


func _connect_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player:
		return
	player.hp_changed.connect(func(hp: int, mx: int) -> void: _hp = "%d/%d" % [hp, mx])
	player.combat.weapon_changed.connect(func(w: String) -> void: _weapon = w)
	player.hidden_changed.connect(func(h: bool) -> void: _hidden = h)
	player.cam_rig.view_changed.connect(func(pov: bool) -> void: _crosshair.visible = pov)
	Game.toast_requested.connect(_show_toast)


func _process(_delta: float) -> void:
	_status.text = "HP %s   |   %s   |   Frens freed: %d%s" % [_hp, _weapon, Game.freed_frens.size(),
			"   |   HIDDEN" if _hidden else ""]
	_prompt.text = Game.prompt_text


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)
