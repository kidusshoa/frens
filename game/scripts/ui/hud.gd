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
var _player: Player
# Item row under the status line: weapon in hand (+ ammo), herbs, keepsake.
var _slots := HBoxContainer.new()
var _weapon_slot: TextureRect
var _weapon_count: Label
var _herb_slot: TextureRect
var _herb_count: Label
var _cross_slot: TextureRect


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
	_build_slots()
	_connect_player.call_deferred()   # the Player's own _ready runs after ours


func _build_slots() -> void:
	_slots.position = Vector2(16, 48)
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots.add_theme_constant_override("separation", 8)
	add_child(_slots)
	var w := _slot(76)
	_weapon_slot = w[0]
	_weapon_count = w[1]
	var h := _slot(56)
	_herb_slot = h[0]
	_herb_count = h[1]
	_herb_slot.texture = Items.icon("herbs")
	_cross_slot = _slot(56)[0]
	_cross_slot.texture = Items.icon("cross")


## An icon with a count in its bottom-right corner. Returns [TextureRect, Label].
func _slot(px: int) -> Array:
	var r := TextureRect.new()
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.offset_right = -6
	l.offset_bottom = -2
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	r.add_child(l)
	_slots.add_child(r)
	return [r, l]


func _update_slots() -> void:
	if not _player:
		return
	var w := _player.combat.weapon_item()
	_weapon_slot.texture = Items.icon(w) if w != "" else null
	var ammo := _player.combat.ammo_item()
	_weapon_count.text = str(Game.item_count(ammo)) if ammo != "" else ("" if w != "" else "FISTS")
	_herb_slot.visible = Game.has_item("herbs")
	_herb_count.text = str(Game.item_count("herbs"))
	_cross_slot.visible = Game.has_item("cross")


func _connect_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player:
		return
	_player = player
	player.hp_changed.connect(func(hp: int, mx: int) -> void: _hp = "%d/%d" % [hp, mx])
	player.combat.weapon_changed.connect(func(w: String) -> void: _weapon = w)
	player.hidden_changed.connect(func(h: bool) -> void: _hidden = h)
	player.cam_rig.view_changed.connect(func(pov: bool) -> void: _crosshair.visible = pov)
	Game.toast_requested.connect(_show_toast)


func _process(_delta: float) -> void:
	_status.text = "HP %s   |   %s   |   Frens freed: %d%s" % [_hp, _weapon, Game.freed_frens.size(),
			"   |   HIDDEN" if _hidden else ""]
	_prompt.text = Game.prompt_text
	_update_slots()


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)
