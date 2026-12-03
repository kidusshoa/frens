extends Control
## Top-left status, center prompt, and short toasts. Built in code to keep the scene simple.

var _status := Label.new()
var _prompt := Label.new()
var _toast := Label.new()
var _crosshair := Label.new()
var _hp := 100
var _max_hp := 100
var _hp_shown := 100.0      ## the bar's trailing part: catches up with hp after a hit
var _flash := 0.0           ## red edges after a hit, 0..1
var _vignette := TextureRect.new()
var _fade := ColorRect.new()
var _weapon := "Dagger"
var _hidden := false
var _toast_tween: Tween
var _toast_queue: Array[String] = []
var _toast_busy := false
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
	_status.position = Vector2(276, 16)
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
	_build_effects()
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
	player.hp_changed.connect(func(hp: int, mx: int) -> void:
		_hp = hp
		_max_hp = mx)
	player.damaged.connect(func(_amount: int) -> void: _flash = 1.0)
	player.died.connect(func() -> void: create_tween().tween_property(_fade, "color:a", 0.85, 0.8))
	player.respawned.connect(func() -> void:
		_hp_shown = _hp
		create_tween().tween_property(_fade, "color:a", 0.0, 0.6))
	player.combat.weapon_changed.connect(func(w: String) -> void: _weapon = w)
	player.hidden_changed.connect(func(h: bool) -> void: _hidden = h)
	player.cam_rig.view_changed.connect(func(pov: bool) -> void: _crosshair.visible = pov)
	Game.toast_requested.connect(_show_toast)


func _process(_delta: float) -> void:
	_status.text = "%s   |   Frens freed: %d%s" % [_weapon, Game.freed_frens.size(),
			"   |   HIDDEN" if _hidden else ""]
	_prompt.text = Game.prompt_text
	_update_effects(_delta)
	_update_slots()


## Notices queue up instead of replacing each other, and each stays long enough to read.
func _show_toast(text: String) -> void:
	if text == _toast.text and _toast.modulate.a > 0.5 or _toast_queue.has(text):
		return
	_toast_queue.append(text)
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast_busy = false
		return
	_toast_busy = true
	var text: String = _toast_queue.pop_front()
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	# shorter when more are waiting, but never too short to read
	var hold := clampf(1.4 + text.length() * 0.045, 2.0, 4.5) * (0.7 if _toast_queue.size() > 1 else 1.0)
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_next_toast)



# --- Health -------------------------------------------------------------------

func _build_effects() -> void:
	# Red edges: a radial gradient, clear in the middle.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0.6, 0, 0, 0), Color(0.6, 0, 0, 0), Color(0.55, 0, 0, 0.85)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 1.25)   # radius 0.75: the corners and edges redden, the middle stays clear
	_vignette.texture = tex
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	move_child(_vignette, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


func _update_effects(delta: float) -> void:
	_flash = maxf(_flash - delta * 2.5, 0.0)
	var ratio := float(_hp) / maxf(_max_hp, 1)
	var low := 0.0
	if ratio < 0.3 and _hp > 0:   # low health: slow pulse
		low = 0.3 + 0.2 * sin(Time.get_ticks_msec() / 1000.0 * 5.0)
	_vignette.modulate.a = maxf(_flash * 0.7, low)
	_hp_shown = move_toward(_hp_shown, _hp, delta * 60.0) if _hp_shown > _hp else float(_hp)
	queue_redraw()


func _draw() -> void:
	_draw_hp_bar(Rect2(16, 14, 244, 26))
	_draw_enemy_bars()


func _draw_hp_bar(r: Rect2) -> void:
	var ratio := clampf(float(_hp) / maxf(_max_hp, 1), 0, 1)
	var trail := clampf(_hp_shown / maxf(_max_hp, 1), 0, 1)
	var col := Color(0.85, 0.15, 0.1).lerp(Color(0.95, 0.75, 0.2), clampf(ratio * 2.0, 0, 1)) \
			if ratio < 0.5 else Color(0.95, 0.75, 0.2).lerp(Color(0.35, 0.8, 0.3), (ratio - 0.5) * 2.0)
	draw_rect(r.grow(3), Color(0.08, 0.08, 0.07, 0.9))
	draw_rect(r.grow(3), Color(0.33, 0.3, 0.24), false, 2.0)
	var inner := r
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * trail, inner.size.y)), Color(1, 0.9, 0.8, 0.8))
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y)), col)
	draw_rect(Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y * 0.35)), Color(1, 1, 1, 0.15))
	for k in range(1, 10):   # segments every 10%
		var x := inner.position.x + inner.size.x * k / 10.0
		draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(0, 0, 0, 0.35), 1.0)
	var font := get_theme_default_font()
	var text := "%d / %d" % [_hp, _max_hp]
	draw_string_outline(font, Vector2(r.position.x, r.position.y + 19), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x,
			16, 5, Color.BLACK)
	draw_string(font, Vector2(r.position.x, r.position.y + 19), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16,
			Color.WHITE)


## Small bars over enemies that have been hurt (Ascended show their augment in cyan).
func _draw_enemy_bars() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or not _player:
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		var en := e as Enemy
		if en == null or en.hp >= en.max_hp or en.hp <= 0:
			continue
		var top := en.global_position + Vector3.UP * en.bar_height
		if cam.is_position_behind(top) or top.distance_to(_player.global_position) > 35.0:
			continue
		var c := cam.unproject_position(top)
		var w := 64.0
		var r := Rect2(c - Vector2(w * 0.5, 0), Vector2(w, 7))
		var ascended := en.kind == Enemy.Kind.ASCENDED
		draw_rect(r.grow(2), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(r.position, Vector2(w * en.hp / en.max_hp, r.size.y)),
				Color(0.3, 0.85, 1.0) if ascended else Color(0.9, 0.2, 0.15))
