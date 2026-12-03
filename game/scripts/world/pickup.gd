@tool
class_name Pickup
extends Node3D
## An item lying in the world: its icon card floats and glows; walk into it to take it.
## Optionally shows a world model under the card (e.g. the rusty handgun diorama).
## Once taken it stays gone (Game.collected), even after Fren falls and gets up.

@export_enum("dagger", "rune_sword", "handgun", "rifle", "bullets", "shells", "herbs", "cross")
var item := "herbs":
	set(value):
		item = value
		_build()
@export var amount := 0   ## 0 = Items.DEFAULT_AMOUNT (or 1)
@export var model: PackedScene:
	set(value):
		model = value
		_build()
@export var pickup_radius := 1.4

const GLOW := {"weapon": Color(0.4, 0.95, 0.9), "ammo": Color(1.0, 0.75, 0.35),
		"consumable": Color(0.5, 1.0, 0.4), "keepsake": Color(1.0, 0.9, 0.7)}

var _card: Sprite3D
var _t := randf() * TAU


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if Game.collected.has(_key()):
		queue_free()
	else:
		add_to_group("map_item")


func _key() -> String:
	return get_tree().current_scene.scene_file_path + ":" + str(get_path())


func _build() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		c.queue_free()
	if model:
		add_child(model.instantiate())
	_card = Sprite3D.new()
	_card.texture = Items.icon(item)
	_card.pixel_size = 0.55 / 256.0
	_card.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_card.shaded = false
	_card.position.y = 1.1
	add_child(_card)
	var light := OmniLight3D.new()
	light.light_color = GLOW.get(Items.DEFS[item].kind, Color.WHITE)
	light.light_energy = 1.2
	light.omni_range = 3.0
	light.position.y = 1.1
	add_child(light)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not _card:
		return
	_t += delta
	_card.position.y = 1.1 + sin(_t * 2.0) * 0.08
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.global_position.distance_to(global_position) < pickup_radius:
		_take()


func _take() -> void:
	var n: int = amount if amount > 0 else Items.DEFAULT_AMOUNT.get(item, 1)
	var first := not Game.has_item(item)
	Game.add_item(item, n)
	Game.collected[_key()] = true
	var p := get_tree().get_first_node_in_group("player") as Node3D
	Sfx.play_at(p if p else self, "pickup", -4.0)
	remove_from_group("map_item")
	var def: Dictionary = Items.DEFS[item]
	if def.kind == "weapon" and first:
		Game.toast("Found the %s! SWAP to use it." % def.name)
	elif def.kind == "keepsake":
		Game.toast("%s. %s" % [def.name, def.desc])
	else:
		Game.toast("+%d %s" % [n, def.name])
	queue_free()
