class_name Vehicle
extends CharacterBody3D
## A drivable car (arcade handling). Walk up to it and press USE (F / the gold button) to DRIVE.
##   forward / back   gas / brake, then reverse
##   left / right     steer (relative to the car, not the camera)
##   JUMP             handbrake: slows down and turns tighter (drifts)
##   HIT              horn (loud: nearby enemies come to look)
##   USE              GET OUT (only when slow)
## Running into machines and beasts hurts them; the Ascended are people, the car just stops.

@export var model: PackedScene
@export var model_yaw_deg := 90.0   ## turn the model so its front faces +Z
@export var model_scale := 1.3
@export var max_speed := 20.0
@export var reverse_speed := 6.0
@export var acceleration := 7.0
@export var braking := 22.0
@export var drag := 3.0
@export var steer_speed := 2.0        ## radians per second at full lock
@export var enter_radius := 3.5
@export var seat_offset := Vector3(0.0, 0.66, -0.12)   ## where the driver sits (car space, before lean)
@export var board_time := 0.45                       ## the hop into the seat

var speed := 0.0
var driver: Player = null
var _model_node: Node3D
var _pivot := Node3D.new()
var _steer := 0.0
var _half := Vector3.ONE   ## half extents of the car body
var _engine := AudioStreamPlayer3D.new()
var _bumped := {}          ## enemy id -> time, so one crash only hurts once
var _seat := Node3D.new()  ## rides on the leaning body, so Fren leans with the car
var _board_t := 1.0
var _board_from := Transform3D()


func _ready() -> void:
	add_to_group("vehicle")
	add_child(_pivot)
	_seat.position = seat_offset
	_pivot.add_child(_seat)
	if model:
		_model_node = model.instantiate()
		_model_node.rotation.y = deg_to_rad(model_yaw_deg)
		_model_node.scale = Vector3.ONE * model_scale
		_pivot.add_child(_model_node)
	var box := ModelUtil.model_aabb(_pivot) if _model_node else AABB(Vector3(-1, 0, -2), Vector3(2, 1.5, 4))
	_half = box.size * 0.5
	# A capsule lying lengthwise: the rounded bottom rolls over curbs instead of snagging.
	var shape := CapsuleShape3D.new()
	shape.radius = minf(_half.x, _half.y) * 0.95
	shape.height = maxf(box.size.z, shape.radius * 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.rotation.x = PI / 2.0
	col.position = Vector3(box.get_center().x, shape.radius + 0.02, box.get_center().z)
	add_child(col)
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	_engine.stream = _loop(Sfx.stream("engine"))
	_engine.unit_size = 10.0
	_engine.max_distance = 70.0
	_engine.volume_db = -8.0
	_engine.position.y = 0.6
	add_child(_engine)


func _loop(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)
	return s


# --- Getting in and out ----------------------------------------------------

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player:
		return
	if driver:
		_place_driver(delta)
		Game.set_use(self, "GET OUT" if absf(speed) < 3.0 else "")
		if Input.is_action_just_pressed("use") and absf(speed) < 3.0:
			get_out()
		elif absf(speed) > 1.5 and speed > 0.0:   # camera swings in behind the car
			player.cam_rig.yaw = lerp_angle(player.cam_rig.yaw, rotation.y + PI, 2.0 * delta)
		return
	var near := not player.driving and not player.dead \
			and player.global_position.distance_to(global_position) < enter_radius + _half.z * 0.5
	if near:
		Game.set_use(self, "DRIVE")
		Game.set_prompt(self, "USE (F) to drive")
		if Input.is_action_just_pressed("use"):
			get_in()
	else:
		Game.clear_use(self)
		Game.clear_prompt(self)


## Fren's body sits in the seat and turns the wheel with the steering.
func _place_driver(delta: float) -> void:
	var seat := _seat.global_transform
	if _board_t < 1.0:   # hopping in: an arc from where he stood to the seat
		_board_t = minf(_board_t + delta / board_time, 1.0)
		var k := ease(_board_t, -1.8)
		seat = _board_from.interpolate_with(seat, k)
		seat.origin.y += sin(_board_t * PI) * 0.7
	driver.visual.global_transform = seat
	var anim := driver.anim
	if anim and _board_t >= 1.0:
		var want := "drive"
		if _steer > 0.3:
			want = "drive_left"
		elif _steer < -0.3:
			want = "drive_right"
		if anim.current_animation != want and anim.has_animation(want):
			anim.play(want, 0.25)


func get_in(hop := true) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player or driver:
		return
	driver = player
	_board_from = player.visual.global_transform
	_board_t = 0.0 if hop else 1.0
	player.enter_vehicle(self)
	Game.clear_prompt(self)
	Game.set_use(self, "GET OUT")
	_engine.play()
	Sfx.play_at(self, "horn", -14.0, 0.6)   # a little start-up blip


func get_out() -> void:
	if not driver:
		return
	var p := driver
	driver = null
	speed = 0.0
	_engine.stop()
	Game.clear_use(self)
	p.exit_vehicle(_exit_spot())


## Fren climbs out the left side, or wherever there's room.
func _exit_spot() -> Vector3:
	var b := global_basis
	var tries := [b.x * (_half.x + 0.9), -b.x * (_half.x + 0.9), -b.z * (_half.z + 1.0), b.z * (_half.z + 1.0)]
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	for offset: Vector3 in tries:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = Transform3D(Basis(), global_position + offset + Vector3.UP * 0.9)
		q.exclude = [get_rid()]
		if space.intersect_shape(q, 1).is_empty():
			return global_position + offset + Vector3.UP * 0.3
	return global_position + Vector3.UP * (_half.y * 2.0 + 0.5)   # on the roof, then


# --- Driving --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var throttle := 0.0
	var steer_in := 0.0
	var handbrake := false
	if driver:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		throttle = -input.y
		steer_in = -input.x
		handbrake = Input.is_action_pressed("jump")
		if Input.is_action_just_pressed("attack"):
			Sfx.play_at(self, "horn", -2.0, 1.0, 0.0)
			Game.make_noise(global_position, 30.0)

	if throttle > 0.0:
		speed += (acceleration if speed >= 0.0 else braking) * throttle * delta
	elif throttle < 0.0:
		speed -= (braking if speed > 0.0 else acceleration * 0.6) * -throttle * delta
	else:
		speed = move_toward(speed, 0.0, drag * delta)
	if handbrake:
		speed = move_toward(speed, 0.0, braking * 0.6 * delta)
	speed = clampf(speed, -reverse_speed, max_speed)

	_steer = move_toward(_steer, steer_in, 4.0 * delta)
	var grip := clampf(absf(speed) / 4.0, 0.0, 1.0)              # can't turn standing still
	var tight := 1.6 if handbrake else lerpf(1.0, 0.55, absf(speed) / max_speed)   # wider at speed
	rotation.y += _steer * steer_speed * grip * tight * signf(speed) * delta

	var fwd := global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	velocity.y = -1.0 if is_on_floor() else velocity.y - 25.0 * delta
	move_and_slide()
	_collide()

	# Body language: lean out of turns, nose up when speeding up.
	var lean := -_steer * clampf(speed / max_speed, -1.0, 1.0) * 0.07
	var pitch := -throttle * 0.02 if absf(speed) < max_speed * 0.9 else 0.0
	_pivot.rotation.z = lerpf(_pivot.rotation.z, lean, 5.0 * delta)
	_pivot.rotation.x = lerpf(_pivot.rotation.x, pitch, 5.0 * delta)
	if _engine.playing:
		_engine.pitch_scale = 0.7 + absf(speed) / max_speed * 1.1
	if global_position.y < -30.0 and driver:   # off the world: back to the road
		get_out()
		driver_fell()


func driver_fell() -> void:
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.die()


## Walls stop the car; enemies get hit.
func _collide() -> void:
	var fwd := global_basis.z
	var along := get_real_velocity().dot(fwd)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var other := c.get_collider()
		if other is Enemy and absf(speed) > 4.0:
			var id: int = other.get_instance_id()
			if Time.get_ticks_msec() - _bumped.get(id, -10000) > 800:
				_bumped[id] = Time.get_ticks_msec()
				if other.hit(absf(speed) * 4.0, "car"):
					Sfx.play_at(other, "hit_metal" if other.kind == Enemy.Kind.MACHINE else "hit_flesh", 0.0, 0.7)
				speed *= 0.6
		elif absf(c.get_normal().y) < 0.5 and absf(speed) > 7.0 and absf(along) < absf(speed) * 0.5:
			Sfx.play_at(self, "hit_metal", -4.0, 0.5)   # crunch
			Game.make_noise(global_position, 20.0)
	if absf(along) < absf(speed):   # blocked: lose the speed we couldn't use
		speed = along
