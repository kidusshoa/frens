class_name Player
extends CharacterBody3D
## Fren. Moves relative to the camera; double-jump comes from the Shoes of the Gospel of Peace.

signal hp_changed(hp: int, max_hp: int)

@export var run_speed := 6.5
@export var sprint_multiplier := 1.35
@export var jump_velocity := 8.0
@export var gravity := 22.0
@export var turn_speed := 12.0
@export var max_hp := 100

var hp := 100
var _air_jumps := 0

@onready var visual: Node3D = $Visual
@onready var cam_rig: CameraRig = $CameraRig
@onready var combat: Combat = $Combat


func _ready() -> void:
	add_to_group("player")
	hp = max_hp
	cam_rig.target = self
	cam_rig.view_changed.connect(func(pov: bool) -> void: visual.visible = not pov)
	hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := cam_rig.yaw_basis() * Vector3(input.x, 0, input.y)
	var speed := run_speed * (sprint_multiplier if Input.is_action_pressed("sprint") else 1.0)

	if is_on_floor():
		_air_jumps = 1 if Game.has_armor("shoes") else 0
	else:
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump"):
		if is_on_floor():
			velocity.y = jump_velocity
		elif _air_jumps > 0:
			_air_jumps -= 1
			velocity.y = jump_velocity * 0.9

	var accel := 40.0 if is_on_floor() else 12.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	move_and_slide()

	# Models face +Z. In POV, face where the camera looks; otherwise face movement.
	if cam_rig.pov:
		visual.rotation.y = cam_rig.yaw + PI
	elif dir.length() > 0.1:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), turn_speed * delta)

	if Input.is_action_just_pressed("emote"):
		_emote()

	if global_position.y < -30:   # fell off the map
		die()


func facing() -> Vector3:
	return visual.global_basis.z


func take_damage(amount: int) -> void:
	hp = max(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	var t := create_tween()
	visual.scale = Vector3.ONE * 0.85
	t.tween_property(visual, "scale", Vector3.ONE, 0.15)
	if hp == 0:
		die()


func heal(amount: int) -> void:
	hp = min(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


func die() -> void:
	Game.toast("Fren fell... get up.")
	get_tree().reload_current_scene.call_deferred()


## A smug little hop-and-spin. Laughter breaks the Feed's trance (cages listen for "emote").
func _emote() -> void:
	var t := create_tween()
	t.tween_property(visual, "position:y", 0.4, 0.15)
	t.parallel().tween_property(visual, "rotation:y", visual.rotation.y + TAU, 0.4)
	t.tween_property(visual, "position:y", 0.0, 0.15)
