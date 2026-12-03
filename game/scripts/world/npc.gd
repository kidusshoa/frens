@tool
class_name Npc
extends StaticProp
## A friendly character (Brother Maige, Specs, freed frens).
## Loops `idle_anim`, plays `near_anim` while Fren is close, and `cheer_anim`
## for a moment whenever a fren is freed. Missing animations are simply skipped.

@export var idle_anim := "idle"
@export var near_anim := "talk"
@export var cheer_anim := "cheer"
@export var near_radius := 4.0
@export var face_player := true
@export var speaker := ""             ## name shown in the dialogue box
## What they say when Fren TALKs to them: [speaker, text] pairs. Empty = nothing to say.
@export var lines: Array = []

var _anim: AnimationPlayer
var _cheer_until := 0.0


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint() or not _model_node:
		return
	_anim = _model_node.find_child("AnimationPlayer", true, false)
	if _anim:
		for n in _anim.get_animation_list():
			_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	Game.frens_changed.connect(func(_count: int) -> void: _cheer_until = _now() + 3.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not is_visible_in_tree():
		Game.clear_use(self)
		return
	var p := get_tree().get_first_node_in_group("player") as Player
	var near := p != null and not p.driving and p.global_position.distance_to(global_position) < near_radius
	if near and not lines.is_empty():
		Game.set_use(self, "TALK")
		if Input.is_action_just_pressed("use") and not Game.dialogue_open:
			Game.talk(lines)
	else:
		Game.clear_use(self)
	if not _anim:
		return
	if near and face_player:
		var d := p.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 4.0 * delta)
	var want := idle_anim
	if _now() < _cheer_until and _anim.has_animation(cheer_anim):
		want = cheer_anim
	elif near and _anim.has_animation(near_anim):
		want = near_anim
	if _anim.assigned_animation != want and _anim.has_animation(want):
		_anim.play(want, 0.3)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
