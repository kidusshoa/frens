@tool
class_name Enemy
extends CharacterBody3D
## One script for every enemy. Pick a kind, assign a model, tune numbers in the Inspector.
##   MACHINE  - robots, drones: weak to guns, melee barely scratches them
##   BEAST    - gene-forged animals: weak to melee, too fast to shoot well
##   ASCENDED - augmented humans: never killed. Melee breaks the augment and frees them.
## Animated models (<name>_animated.glb from tools/blender/rig_characters.py) play:
##   idle, walk, run, attack, hit, die  (+ kneel for Ascended). Flying enemies hover in code.

enum Kind { MACHINE, BEAST, ASCENDED }

const WEAKNESS := {
	Kind.MACHINE: {"melee": 0.25, "gun": 1.0},
	Kind.BEAST: {"melee": 1.0, "gun": 0.5},
	Kind.ASCENDED: {"melee": 1.0, "gun": 0.0},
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

var hp := 60.0
var radius := 0.5
var bar_height := 2.0      ## where the HUD draws this enemy's health bar (top of the model)
var _cooldown := 0.0
var _done := false
var _model_node: Node3D
var _anim: AnimationPlayer
var _busy_until := 0.0     ## attack / hit animation playing
var _hover_t := randf() * TAU


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("enemy")
	hp = max_hp
	_build_collision()
	if _model_node:
		_anim = _model_node.find_child("AnimationPlayer", true, false)
	if _anim:
		for n in ["idle", "walk", "run"]:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("idle")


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


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _done:
		return
	_cooldown -= delta
	var player := get_tree().get_first_node_in_group("player") as Player
	if not player:
		return

	var to := player.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	var move := Vector3.ZERO

	var sight := sight_range * (hidden_sight_factor if player.hidden else 1.0)
	if dist < sight:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), 6.0 * delta)
		if ranged:
			if dist > preferred_distance + 1.0:
				move = flat.normalized()
			elif dist < preferred_distance - 2.0:
				move = -flat.normalized()
			if _cooldown <= 0.0 and dist < preferred_distance + 4.0:
				_attack(player, true)
		else:
			if dist > attack_range + radius:
				move = flat.normalized()
			elif _cooldown <= 0.0:
				_attack(player, false)

	if _busy():
		move = Vector3.ZERO   # plant feet while swinging / flinching

	velocity.x = move.x * speed
	velocity.z = move.z * speed
	if not flies:
		velocity.y = 0.0 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()

	if flies and _model_node:   # hover bob, lean into movement
		_hover_t += delta * 2.5
		_model_node.position.y = sin(_hover_t) * 0.15
		_model_node.rotation.x = lerpf(_model_node.rotation.x, 0.25 if move != Vector3.ZERO else 0.0, 4.0 * delta)
	if not _busy():
		if move == Vector3.ZERO:
			_play("idle")
		else:
			_play("run" if speed > run_above_speed and _has("run") else "walk")


## Play the attack animation; the damage lands partway through it.
func _attack(player: Player, shoot: bool) -> void:
	_cooldown = attack_cooldown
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
		_anim.play(anim_name, 0.2)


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


## Called by the player's Combat. Returns false if this weapon can't hurt this enemy.
func hit(amount: float, weapon_type: String) -> bool:
	if _done:
		return false
	var mult: float = WEAKNESS[kind][weapon_type]
	if mult == 0.0:
		Game.toast("Not people. Use melee to break the augment and free them.")
		return false
	hp -= amount * mult
	if hp > 0.0 and not _busy() and _has("hit"):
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
	if kind == Kind.ASCENDED:
		# Freed, not killed: they kneel and the fight leaves them.
		Game.free_fren("ascended_" + str(get_instance_id()), display_name)
		collision_layer = 0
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
