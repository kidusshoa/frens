class_name CameraRig
extends Node3D
## Two views: third-person orbit (default) and POV (first-person).
## Look input comes from touch drag (TouchControls adds to look_delta).

signal view_changed(pov: bool)

@export var distance := 4.5          ## third-person camera distance
@export var follow_height := 1.5     ## orbit pivot height above the player's feet
@export var eye_height := 1.0        ## POV eye height (Fren is 1.2 m tall)
@export var look_sensitivity := 0.006
@export var third_pitch_limits := Vector2(-1.1, 0.5)
@export var pov_pitch_limits := Vector2(-1.3, 1.3)

var target: Node3D
var yaw := 0.0
var pitch := -0.3
var pov := false
var look_delta := Vector2.ZERO

@onready var pivot: Node3D = $Pivot
@onready var arm: SpringArm3D = $Pivot/SpringArm3D
@onready var camera: Camera3D = $Pivot/SpringArm3D/Camera3D


func _ready() -> void:
	add_to_group("camera_rig")
	top_level = true   # don't inherit the player's rotation
	arm.spring_length = distance
	if get_parent() is CollisionObject3D:
		arm.add_excluded_object(get_parent().get_rid())


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_view"):
		set_pov(not pov)

	yaw -= look_delta.x * look_sensitivity
	var lim := pov_pitch_limits if pov else third_pitch_limits
	pitch = clampf(pitch - look_delta.y * look_sensitivity, lim.x, lim.y)
	look_delta = Vector2.ZERO

	if target:
		global_position = target.global_position + Vector3.UP * (eye_height if pov else follow_height)
	rotation = Vector3(0, yaw, 0)
	pivot.rotation.x = pitch


func set_pov(value: bool) -> void:
	pov = value
	arm.spring_length = 0.0 if pov else distance
	view_changed.emit(pov)


## Basis that only contains the camera's horizontal turn (for movement input).
func yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func forward() -> Vector3:
	return -camera.global_basis.z
