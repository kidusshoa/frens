@tool
class_name Enemy
extends CharacterBody3D
## One script for every enemy. Pick a kind, assign a model, tune numbers in the Inspector.
##   MACHINE  - robots, drones: weak to guns, melee barely scratches them
##   BEAST    - gene-forged animals: weak to melee, too fast to shoot well
##   ASCENDED - augmented humans: never killed. Melee breaks the augment and frees them.
##
## Behaviour (a small state machine):
##   IDLE / PATROL  stand guard or wander around home on the navigation mesh, looking ahead
##   ALERT          spotted Fren: "!", a spoken line, a short beat to turn
##   CHASE          path to Fren (ranged ones keep their distance and need a clear shot)
##   SEARCH         lost him: walk to where he was last seen (or a gunshot was heard), "?"
##   RETURN         give up and walk home; straying past the leash also sends them back
## Seeing Fren needs range, a field of view (unless already fighting) and a clear line of sight.
## Animated models (<name>_animated.glb) play idle, walk, run, attack, hit, die (+ kneel).

enum Kind { MACHINE, BEAST, ASCENDED }
enum State { IDLE, PATROL, ALERT, CHASE, SEARCH, RETURN }

const WEAKNESS := {
	Kind.MACHINE: {"melee": 0.25, "gun": 1.0, "car": 1.0},
	Kind.BEAST: {"melee": 1.0, "gun": 0.5, "car": 1.0},
	Kind.ASCENDED: {"melee": 1.0, "gun": 0.0, "car": 0.0},
}
## What they say out loud (speech bubbles). Keys: <event>_<kind>, fliers have their own.
const LINES := {
	"spot_machine": ["CITIZEN. RETURN TO YOUR POD.", "NON-COMPLIANCE DETECTED.", "UNSCHEDULED FROG. CORRECTING."],
	"spot_flier": ["SMILE. THE FEED IS WATCHING.", "YOU ARE BEING OBSERVED. FOR YOUR SAFETY."],
	"spot_beast": ["*GRRRAAAH*", "*snarls*"],
	"spot_ascended": ["Go back to sleep, little frog.", "You could have stayed comfy.", "The Spire sees you."],
	"lost_machine": ["TARGET LOST. SEARCHING.", "SCANNING..."],
	"lost_flier": ["TARGET LOST. SEARCHING."],
	"lost_ascended": ["Where did you go...?", "Come out, frog."],
	"home_machine": ["RESUMING PATROL."],
	"home_flier": ["RESUMING PATROL."],
	"freed": ["...where am I?", "What... what have I been doing?", "I can hear my own thoughts again."],
}

@export var display_name := "Sentinel"
@export var kind: Kind = Kind.MACHINE
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild_model()
@export var max_hp := 60.0
@export var speed := 3.0
@export var sight_range := 18.0
@export var attack_range := 1.8
@export var attack_damage := 10
@export var attack_cooldown := 1.2
@export var ranged := false          ## keeps distance and shoots (drones, robots)
@export var preferred_distance := 9.0
@export var flies := false           ## hovers at its placed height, no gravity
@export_range(0.0, 1.0) var hidden_sight_factor := 0.35  ## sight range multiplier when Fren is hidden
@export_range(0.0, 1.0) var attack_hit_point := 0.55  ## when in the attack animation the blow lands
@export var run_above_speed := 3.0   ## move speeds above this use the run animation
@export_enum("auto", "none", "bullets", "shells", "herbs") var drop := "auto"   ## auto: machines drop bullets, beasts herbs
@export_range(0.0, 1.0) var drop_chance := 0.6
@export_group("Behaviour")
@export var patrol_radius := 8.0     ## wanders this far from home (0 = stands guard)
@export var leash := 45.0            ## gives up a chase this far from home
@export_range(30.0, 360.0) var fov_deg := 150.0
@export_range(0.1, 1.0) var walk_speed_ratio := 0.4   ## patrol pace, relative to speed

var hp := 60.0
var radius := 0.5
var bar_height := 2.0      ## where the HUD draws this enemy's health bar (top of the model)
var state := State.IDLE
var _cooldown := 0.0
var _done := false
var _model_node: Node3D
var _anim: AnimationPlayer
var _agent: NavigationAgent3D
var _busy_until := 0.0     ## attack / hit animation playing
var _hover_t := randf() * TAU
var _home := Vector3.ZERO
var _goal := Vector3.ZERO
var _last_seen := Vector3.ZERO
var _state_until := 0.0
var _sees := false
var _next_sight_check := 0.0
var _next_look := 0.0
var _safe_velocity := Vector3.ZERO
var _stuck_t := 0.0
var _indicator: Label3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("enemy")
	hp = max_hp
	_home = global_position
	_build_collision()
	if _model_node:
		_anim = _model_node.find_child("AnimationPlayer", true, false)
	if _anim:
		for n in ["idle", "walk", "run"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("idle")
	if not flies:
		_agent = NavigationAgent3D.new()
		_agent.path_desired_distance = 0.8
		_agent.target_desired_distance = 1.0
		_agent.radius = radius
		_agent.height = bar_height
		_agent.avoidance_enabled = true
		_agent.max_speed = speed
		_agent.neighbor_distance = 6.0
		_agent.velocity_computed.connect(func(v: Vector3) -> void: _safe_velocity = v)
		add_child(_agent)
	_indicator = Label3D.new()
	_indicator.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_indicator.fixed_size = true
	_indicator.pixel_size = 0.0016
	_indicator.font_size = 48
	_indicator.outline_size = 14
	_indicator.no_depth_test = true
	_indicator.position.y = bar_height + 0.15
	_indicator.visibility_range_end = 45.0   # only nearby enemies show "!" / "?"
	add_child(_indicator)
	Game.noise_made.connect(_on_noise)
	_enter(State.PATROL if patrol_radius > 0.0 else State.IDLE, randf_range(0.5, 3.0))


func _rebuild_model() -> void:
	if _model_node:
		_model_node.queue_free()
		_model_node = null
	if model:
		_model_node = model.instantiate()
		add_child(_model_node)   # not owned: never saved into the .tscn


func _build_collision() -> void:
	if not _model_node:
		return
	var box := ModelUtil.model_aabb(_model_node)
	radius = clampf(maxf(box.size.x, box.size.z) * 0.35, 0.3, 4.0)
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(box.size.y, radius * 2.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = box.position.y + box.size.y * 0.5
	add_child(col)
	bar_height = box.end.y + 0.35


# --- Brain -------------------------------------------------------------------------

func _enter(s: State, hold := 0.0) -> void:
	state = s
	_state_until = _now() + hold
	_stuck_t = 0.0
	match s:
		State.PATROL:
			_goal = _patrol_point()
		State.RETURN:
			_goal = _home
	_indicator.text = {State.ALERT: "!", State.CHASE: "!", State.SEARCH: "?"}.get(s, "")
	_indicator.modulate = Color(1, 0.3, 0.2) if s in [State.ALERT, State.CHASE] else Color(1, 0.85, 0.3)


func _patrol_point() -> Vector3:
	var a := randf() * TAU
	var p := _home + Vector3(cos(a), 0, sin(a)) * randf_range(patrol_radius * 0.3, patrol_radius)
	if _agent and _nav_ready():
		p = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
	return p


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _done:
		return
	_cooldown -= delta
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player:
		return
	_update_sight(player)

	var to_player := player.global_position - global_position
	var flat_to := Vector3(to_player.x, 0, to_player.z)
	var dist := flat_to.length()
	var move_to := Vector3.INF      # where we're walking (INF = stand still)
	var pace := speed * walk_speed_ratio
	var face := Vector3.INF         # what we look at while standing

	match state:
		State.IDLE:
			if _sees:
				_spotted(player)
			elif _now() > _state_until and patrol_radius > 0.0:
				_enter(State.PATROL)
			elif _now() > _state_until:   # guards glance around
				_turn_to = rotation.y + randf_range(-1.2, 1.2)
				_state_until = _now() + randf_range(2.0, 4.0)
		State.PATROL:
			if _sees:
				_spotted(player)
			elif _flat_dist(_goal) < 1.2 or _stuck_t > 2.0:
				_enter(State.IDLE, randf_range(1.5, 4.0))
			else:
				move_to = _goal
		State.ALERT:
			face = player.global_position
			if _now() > _state_until:
				_enter(State.CHASE)
		State.CHASE:
			pace = speed
			if global_position.distance_to(_home) > leash:
				_say("home")
				_enter(State.RETURN)
			elif not _sees:
				_say("lost")
				_enter(State.SEARCH, 8.0)
				_goal = _last_seen
			elif ranged:
				face = player.global_position
				if dist > preferred_distance + 1.5:
					move_to = player.global_position
				elif dist < preferred_distance - 3.0:   # too close: back off
					move_to = global_position - flat_to.normalized() * 3.0
				if _cooldown <= 0.0 and dist < preferred_distance + 5.0:
					_attack(player, true)
			else:
				face = player.global_position
				if dist > attack_range + radius:
					move_to = player.global_position
				elif _cooldown <= 0.0:
					_attack(player, false)
		State.SEARCH:
			pace = speed * 0.7
			if _sees:
				_enter(State.CHASE)
			elif _flat_dist(_goal) > 1.5 and _stuck_t < 2.0:
				move_to = _goal
			elif _now() > _state_until:
				_say("home")
				_enter(State.RETURN)
			elif _now() > _next_look:   # look around where he vanished
				_turn_to = rotation.y + randf_range(-1.8, 1.8)
				_next_look = _now() + 1.2
		State.RETURN:
			if _sees:
				_spotted(player)
			elif _flat_dist(_home) < 1.5 or _stuck_t > 3.0:
				_enter(State.PATROL if patrol_radius > 0.0 else State.IDLE, 1.0)
			else:
				move_to = _home

	if _busy():
		move_to = Vector3.INF   # plant feet while swinging / flinching
	_move(delta, move_to, pace, face)


var _turn_to := NAN   # a glance around (idle / search), eased into


func _spotted(player: Player) -> void:
	_last_seen = player.global_position
	_say("spot")
	_enter(State.ALERT, 0.55)


## Shots are loud: anyone in earshot comes to look (unless already fighting).
func _on_noise(pos: Vector3, loudness: float) -> void:
	if _done or state in [State.ALERT, State.CHASE]:
		return
	if global_position.distance_to(pos) < loudness:
		_last_seen = pos
		_enter(State.SEARCH, 8.0)
		_goal = pos


func _update_sight(player: Player) -> void:
	if _now() < _next_sight_check:
		return
	_next_sight_check = _now() + 0.15
	_sees = _can_see(player)
	if _sees:
		_last_seen = player.global_position


func _can_see(player: Player) -> bool:
	if player.dead:
		return false
	var to := player.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	var sight := sight_range * (hidden_sight_factor if player.hidden else 1.0)
	if player.driving:
		sight *= 0.6   # a car is gone before they can react
	if dist > sight:
		return false
	var engaged := state in [State.ALERT, State.CHASE]
	if not engaged and dist > 3.0:
		var fwd := Vector3(sin(rotation.y), 0, cos(rotation.y))
		if fwd.dot(flat.normalized()) < cos(deg_to_rad(fov_deg * 0.5)):
			return false
	var eye := global_position + Vector3.UP * clampf(bar_height * 0.75, 0.5, 2.5)
	var q := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 0.6)
	q.exclude = [get_rid()]
	var hit_info := get_world_3d().direct_space_state.intersect_ray(q)
	return hit_info.is_empty() or hit_info.collider == player or hit_info.collider is Enemy \
			or hit_info.collider is Vehicle


# --- Movement -------------------------------------------------------------------------

func _move(delta: float, move_to: Vector3, pace: float, face: Vector3) -> void:
	var desired := Vector3.ZERO
	var use_nav := _agent != null and _nav_ready()
	if move_to != Vector3.INF and _flat_dist(move_to) > 0.4:
		var next := move_to
		if use_nav:
			if _agent.target_position.distance_to(move_to) > 0.8:   # don't re-path every frame
				_agent.target_position = move_to
			next = _agent.get_next_path_position()
		var d := next - global_position
		d.y = 0
		if d.length() > 0.05:
			desired = d.normalized() * pace
	if use_nav:
		_agent.max_speed = pace
		_agent.velocity = desired   # avoidance answers through velocity_computed
		if desired != Vector3.ZERO and _safe_velocity.length() > 0.05:
			desired = _safe_velocity

	var accel := (16.0 if kind == Kind.BEAST else 9.0) * maxf(pace, 1.0) * delta
	velocity.x = move_toward(velocity.x, desired.x, accel)
	velocity.z = move_toward(velocity.z, desired.z, accel)
	if flies:
		velocity.y = (_home.y - global_position.y) * 2.0
	else:
		velocity.y = 0.0 if is_on_floor() else velocity.y - 22.0 * delta
	var before := global_position
	move_and_slide()

	var flat_v := Vector2(velocity.x, velocity.z)
	# stuck: trying to move but not getting anywhere
	if desired != Vector3.ZERO and Vector2(global_position.x - before.x, global_position.z - before.z).length() < pace * delta * 0.25:
		_stuck_t += delta
	else:
		_stuck_t = maxf(_stuck_t - delta, 0.0)

	# Turn smoothly: at the target while standing and fighting, else along the movement.
	var target_yaw := NAN
	if face != Vector3.INF and flat_v.length() < pace * 0.8:
		var f := face - global_position
		target_yaw = atan2(f.x, f.z)
	elif flat_v.length() > 0.3:
		target_yaw = atan2(velocity.x, velocity.z)
		_turn_to = NAN
	elif not is_nan(_turn_to):
		target_yaw = _turn_to
	if not is_nan(target_yaw):
		rotation.y = lerp_angle(rotation.y, target_yaw, (10.0 if state == State.CHASE else 4.0) * delta)

	if flies and _model_node:   # hover bob, lean into movement
		_hover_t += delta * 2.5
		_model_node.position.y = sin(_hover_t) * 0.15
		_model_node.rotation.x = lerpf(_model_node.rotation.x, clampf(flat_v.length() * 0.08, 0.0, 0.3), 4.0 * delta)
	if not _busy():
		_animate(flat_v.length())


## Walk / run cycles play at the speed the body actually moves, so feet don't skate.
func _animate(v: float) -> void:
	if not _anim:
		return
	if v < 0.25:
		_anim.speed_scale = 1.0
		_play("idle")
	elif v > run_above_speed and _has("run"):
		_anim.speed_scale = clampf(v / speed, 0.6, 1.4)
		_play("run")
	else:
		_anim.speed_scale = clampf(v / maxf(minf(speed, run_above_speed) * 0.8, 0.5), 0.5, 1.5)
		_play("walk")


func _nav_ready() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get("nav_ready") == true


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _say(event: String) -> void:
	var who: String = "flier" if flies else String(Kind.keys()[kind]).to_lower()
	var key := event + "_" + who
	if LINES.has(key) and randf() < (1.0 if event == "spot" else 0.6):
		Bark.say(self, LINES[key].pick_random(), bar_height + 0.5, "enemy")


## Play the attack animation; the damage lands partway through it.
func _attack(player: Player, shoot: bool) -> void:
	_cooldown = attack_cooldown
	if _anim:
		_anim.speed_scale = 1.0
	var length := _play_once("attack")
	var delay := length * attack_hit_point if length > 0.0 else 0.0
	if not shoot:   # wind-up whoosh; beasts are heavier and lower
		get_tree().create_timer(maxf(delay - 0.12, 0.0)).timeout.connect(
				Sfx.play_at.bind(self, "swing_punch", -2.0, 0.7 if kind == Kind.BEAST else 0.9))
	_busy_until = _now() + length
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if _done or not is_instance_valid(player):
		return
	if shoot:
		if not _sees:   # he ducked behind cover during the wind-up
			return
		var from := global_position + Vector3.UP * radius * 1.5
		var to := player.global_position + Vector3.UP * 0.6
		ModelUtil.tracer(get_tree().current_scene, from, to, Color(1, 0.2, 0.2))
		Sfx.play_at(self, "enemy_laser", -4.0, 1.3 if flies else 1.0)
		player.take_damage(attack_damage)
	elif global_position.distance_to(player.global_position) <= attack_range + radius + 0.8:
		player.take_damage(attack_damage)   # only if Fren didn't dodge away


# --- Animation ------------------------------------------------------------

func _has(anim_name: String) -> bool:
	return _anim != null and _anim.has_animation(anim_name)


func _play(anim_name: String) -> void:
	if _has(anim_name) and _anim.assigned_animation != anim_name:
		_anim.play(anim_name, 0.25)


func _play_once(anim_name: String) -> float:
	if not _has(anim_name):
		return 0.0
	_anim.play(anim_name, 0.1)
	_anim.seek(0.0, true)
	return _anim.get_animation(anim_name).length


func _busy() -> bool:
	return _now() < _busy_until


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Called by the player's Combat (and the car). Returns false if this can't hurt this enemy.
func hit(amount: float, weapon_type: String) -> bool:
	if _done:
		return false
	var mult: float = WEAKNESS[kind][weapon_type]
	if mult == 0.0:
		if weapon_type == "gun":
			Game.toast("Not people. Use melee to break the augment and free them.")
		return false
	hp -= amount * mult
	if state != State.CHASE:   # hurt from behind: turn and fight
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p:
			_last_seen = p.global_position
		_enter(State.CHASE)
	if hp > 0.0 and not _busy() and _has("hit"):
		_anim.speed_scale = 1.0
		_busy_until = _now() + _play_once("hit")
	elif _model_node and not _has("hit"):
		var t := create_tween()
		_model_node.scale = Vector3.ONE * (0.9 if mult >= 1.0 else 0.97)
		t.tween_property(_model_node, "scale", Vector3.ONE, 0.12)
	if mult < 0.5:
		Game.toast("Barely a scratch...")
	if hp <= 0.0:
		_defeat()
	return true


func _defeat() -> void:
	_done = true
	remove_from_group("enemy")
	velocity = Vector3.ZERO
	_indicator.text = ""
	if _anim:
		_anim.speed_scale = 1.0
	if _agent:
		_agent.avoidance_enabled = false
	if kind == Kind.ASCENDED:
		# Freed, not killed: they kneel and the fight leaves them.
		Game.free_fren("ascended_" + str(get_instance_id()), display_name)
		collision_layer = 0
		Bark.say(self, LINES["freed"].pick_random(), bar_height + 0.4, "fren")
		if _has("kneel"):
			_play_once("kneel")
		else:
			create_tween().tween_property(self, "rotation:x", -0.35, 0.6)
		return
	_drop_loot()
	var fall := _play_once("die")
	collision_layer = 0
	var t := create_tween()
	if fall > 0.0:
		t.tween_interval(fall + 1.5)   # lie there a moment
		t.tween_property(self, "scale", Vector3(1, 0.01, 1), 0.4)
	else:
		t.tween_property(self, "scale", Vector3(1.2, 0.05, 1.2), 0.25)
	t.tween_callback(queue_free)


func _drop_loot() -> void:
	var item := drop
	if item == "auto":
		item = {Kind.MACHINE: "bullets", Kind.BEAST: "herbs"}.get(kind, "none")
	if item == "none" or randf() > drop_chance:
		return
	var p := Pickup.new()
	p.item = item
	get_parent().add_child(p)
	p.global_position = global_position
