@tool
class_name PrayerPoint
extends StaticProp
## A cross or shrine where Fren can pray (EMOTE nearby): he is healed, and if he falls
## he gets up here. Story rule: God is not a power-up; prayer heals and saves, nothing more.
## A small warm light keeps it findable in the dark.

@export var pray_radius := 3.5
@export var light_color := Color(1.0, 0.75, 0.4)

var _light: OmniLight3D


func _ready() -> void:
	super._ready()
	if not Engine.is_editor_hint():
		add_to_group("map_prayer")
	_light = OmniLight3D.new()
	_light.light_color = light_color
	_light.light_energy = 1.5
	_light.omni_range = 6.0
	_light.position.y = 1.5
	add_child(_light)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	if p and p.global_position.distance_to(global_position) < pray_radius:
		Game.set_prompt(self, "EMOTE to pray")
		if Input.is_action_just_pressed("emote"):
			_pray(p)
	else:
		Game.clear_prompt(self)


func _pray(p: Player) -> void:
	p.heal(p.max_hp)
	Game.set_checkpoint(p.global_position)
	Game.toast("Peace be with you.  (Healed. You'll get up here.)")
	var t := create_tween()
	t.tween_property(_light, "light_energy", 6.0, 0.3)
	t.tween_property(_light, "light_energy", 1.5, 1.2)
