class_name Player
extends CharacterBody3D
## Fren. Moves relative to the camera; double-jump comes from the Shoes of the Gospel of Peace.
## Animations come from fren_animated.glb (made by tools/blender/rig_fren.py).

signal hp_changed(hp: int, max_hp: int)
signal hidden_changed(hidden: bool)
signal damaged(amount: int)
signal died
signal respawned

const LOOPING := ["idle", "walk", "run", "hide", "sneak", "drive", "drive_left", "drive_right"]

@export var run_speed := 5.0
@export var sprint_multiplier := 1.35
@export var sneak_multiplier := 0.4
@export var walk_run_threshold := 3.2   ## m/s: below this the walk cycle plays, above it the run
@export var jump_velocity := 8.0
@export var gravity := 22.0
@export var turn_speed := 12.0
@export var max_hp := 100
@export var respawn_grace := 3.0   ## seconds of protection after getting up

var hp := 100
var hidden := false   ## crouched and sneaking: enemies see much less far
var _air_jumps := 0
var _action_until := 0.0   ## an attack animation owns the body until this time
var dead := false
var _invulnerable_until := 0.0
var _step_t := 0.0
var _was_on_floor := true
var driving := false          ## sitting in a car: the car moves, Fren rides along hidden
var vehicle: Node3D = null
var _layers := Vector2i.ZERO

@onready var visual: Node3D = $Visual
@onready var cam_rig: CameraRig = $CameraRig
@onready var combat: Combat = $Combat
@onready var anim: AnimationPlayer = visual.find_child("AnimationPlayer", true, false)


func _ready() -> void:
	add_to_group("player")
	hp = max_hp
	cam_rig.target = self
	cam_rig.view_changed.connect(func(pov: bool) -> void: visual.visible = not pov)
	if anim:
		for n in LOOPING:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	if driving:
		global_position = vehicle.global_position + Vector3.UP * 0.4
		velocity = Vector3.ZERO
		return
	if dead:
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := cam_rig.yaw_basis() * Vector3(input.x, 0, input.y)
	var speed := run_speed
	if hidden:
		speed *= sneak_multiplier
	elif Input.is_action_pressed("sprint"):
		speed *= sprint_multiplier

	if Input.is_action_just_pressed("hide"):
		set_hidden(not hidden)

	if is_on_floor():
		_air_jumps = 1 if Game.has_armor("shoes") else 0
	else:
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump"):
		if is_on_floor():
			velocity.y = jump_velocity
			set_hidden(false)
			_replay("jump")
		elif _air_jumps > 0:
			_air_jumps -= 1
			velocity.y = jump_velocity * 0.9
			_replay("jump")

	var accel := 40.0 if is_on_floor() else 12.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	var fall_speed := -velocity.y
	move_and_slide()
	_footsteps(delta, fall_speed)

	# Models face +Z. In POV, face where the camera looks; otherwise face movement.
	if cam_rig.pov:
		visual.rotation.y = cam_rig.yaw + PI
	elif dir.length() > 0.1 and not _in_action():
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(dir.x, dir.z), turn_speed * delta)

	if Input.is_action_just_pressed("emote"):
		_emote()
	if Input.is_action_just_pressed("heal"):
		use_herb()

	_update_animation()

	if global_position.y < -30:   # fell off the map
		die()
	if _now() < _invulnerable_until:   # blink while protected after getting up
		visual.visible = not cam_rig.pov and fmod(_now() * 8.0, 1.0) < 0.6
	elif not visual.visible and not cam_rig.pov:
		visual.visible = true


func _footsteps(delta: float, fall_speed: float) -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and fall_speed > 5.0:   # landing
		Sfx.play_at(self, "step", 0.0, 0.8)
		_step_t = 0.15
	_was_on_floor = on_floor
	var flat := Vector2(velocity.x, velocity.z).length()
	if not on_floor or flat < 0.5:
		_step_t = minf(_step_t, 0.08)   # first step comes quickly when starting to move
		return
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = 0.6 if hidden else (0.29 if flat > walk_run_threshold else 0.42)
		Sfx.play_at(self, "step", -16.0 if hidden else -7.0)


# --- Animation ------------------------------------------------------------

func _update_animation() -> void:
	if not anim or _in_action():
		return
	var flat := Vector2(velocity.x, velocity.z).length()
	var want := "idle"
	var rate := 1.0
	if not is_on_floor():
		want = "jump"
	elif hidden:
		want = "sneak" if flat > 0.3 else "hide"
		rate = clampf(flat / 1.2, 0.6, 1.6) if flat > 0.3 else 1.0
	elif flat > walk_run_threshold:
		want = "run"
		rate = flat / 5.0
	elif flat > 0.3:
		want = "walk"
		rate = flat / 2.2
	anim.speed_scale = rate
	if anim.assigned_animation != want:
		anim.play(want, 0.15)


func _replay(anim_name: String) -> void:
	if anim and anim.has_animation(anim_name) and not _in_action():
		anim.speed_scale = 1.0
		anim.play(anim_name, 0.08)
		anim.seek(0.0, true)


## Play a one-shot body animation (attacks). Returns its length in seconds.
func play_action(anim_name: String) -> float:
	if not anim or not anim.has_animation(anim_name):
		return 0.0
	var length := anim.get_animation(anim_name).length
	anim.speed_scale = 1.0
	anim.play(anim_name, 0.06)
	anim.seek(0.0, true)
	_action_until = _now() + length
	set_hidden(false)
	return length


func _in_action() -> bool:
	return _now() < _action_until


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- State ----------------------------------------------------------------

func set_hidden(value: bool) -> void:
	if hidden == value:
		return
	hidden = value
	hidden_changed.emit(hidden)


func facing() -> Vector3:
	return visual.global_basis.z


func face_toward(point: Vector3) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.01 and not cam_rig.pov:
		visual.rotation.y = atan2(d.x, d.z)


func take_damage(amount: int) -> void:
	if dead or _now() < _invulnerable_until:
		return
	hp = max(hp - amount, 0)
	hp_changed.emit(hp, max_hp)
	damaged.emit(amount)
	Sfx.play_at(self, "hurt", -3.0)
	var t := create_tween()
	visual.scale = Vector3.ONE * 0.85
	t.tween_property(visual, "scale", Vector3.ONE, 0.15)
	if hp == 0:
		die()


func heal(amount: int) -> void:
	if hp < max_hp:
		Sfx.play_at(self, "heal", -6.0)
	hp = min(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


## Fren falls, the screen fades, and he gets up nearby (no map reload): at the last place he
## prayed or freed a fren in this map, otherwise where he entered it.
func die() -> void:
	if dead:
		return
	if driving:
		vehicle.get_out()
	dead = true
	velocity = Vector3.ZERO
	set_hidden(false)
	died.emit()
	Game.toast("Fren fell... get up.")
	var t := create_tween()
	t.tween_property(visual, "rotation:x", -PI / 2.0, 0.35).set_ease(Tween.EASE_IN)
	t.tween_interval(1.6)
	t.tween_callback(_get_up)


func _get_up() -> void:
	global_position = Game.respawn_position()
	velocity = Vector3.ZERO
	visual.rotation.x = 0.0
	hp = max_hp
	hp_changed.emit(hp, max_hp)
	dead = false
	_invulnerable_until = _now() + respawn_grace
	respawned.emit()


# --- Driving --------------------------------------------------------------

## Called by Vehicle. Fren climbs into the seat (the car places his body there every frame and
## picks the steering animation); the camera pulls back and follows the car.
func enter_vehicle(v: Node3D) -> void:
	driving = true
	vehicle = v
	set_hidden(false)
	cam_rig.set_pov(false)
	visual.visible = true
	_layers = Vector2i(collision_layer, collision_mask)
	collision_layer = 0
	collision_mask = 0
	cam_rig.target = v
	cam_rig.arm.spring_length = 7.0
	cam_rig.follow_height = 1.9           # look down over the cargo, so Fren is seen at the wheel
	cam_rig.pitch = minf(cam_rig.pitch, -0.45)
	cam_rig.arm.add_excluded_object(v.get_rid())
	if anim:
		anim.speed_scale = 1.0
		anim.play("drive", 0.2)


func exit_vehicle(at: Vector3) -> void:
	driving = false
	var yaw: float = vehicle.rotation.y
	visual.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)   # back on his own feet
	cam_rig.arm.remove_excluded_object(vehicle.get_rid())
	vehicle = null
	global_position = at
	velocity = Vector3.ZERO
	collision_layer = _layers.x
	collision_mask = _layers.y
	visual.visible = true
	cam_rig.target = self
	cam_rig.arm.spring_length = cam_rig.distance
	cam_rig.follow_height = 1.5
	_replay("jump")   # hop down


## Eat a healing herb (HERB button / H).
func use_herb() -> void:
	if hp >= max_hp:
		Game.toast("Already feeling fine.")
	elif Game.use_item("herbs"):
		heal(35)
		Game.toast("Bitter... but better.")
	else:
		Game.toast("No herbs left.")


## A smug little hop. Laughter breaks the Feed's trance (cages listen for "emote").
func _emote() -> void:
	var t := create_tween()
	t.tween_property(visual, "position:y", 0.4, 0.15)
	t.tween_property(visual, "position:y", 0.0, 0.15)
