@tool
class_name Enemy
extends CharacterBody3D
## One script for every enemy. Pick a kind, assign a model, tune numbers in the Inspector.
##   MACHINE  - robots, drones: weak to guns, melee barely scratches them
##   BEAST    - gene-forged animals: weak to melee, too fast to shoot well
##   ASCENDED - augmented humans: never killed. Melee breaks the augment and frees them.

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

var hp := 60.0
var radius := 0.5
var _cooldown := 0.0
var _done := false
var _model_node: Node3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("enemy")
	hp = max_hp
	_build_collision()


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

	if dist < sight_range:
		rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), 6.0 * delta)
		if ranged:
			if dist > preferred_distance + 1.0:
				move = flat.normalized()
			elif dist < preferred_distance - 2.0:
				move = -flat.normalized()
			if _cooldown <= 0.0 and dist < preferred_distance + 4.0:
				_shoot_at(player)
		else:
			if dist > attack_range + radius:
				move = flat.normalized()
			elif _cooldown <= 0.0:
				_cooldown = attack_cooldown
				player.take_damage(attack_damage)

	velocity.x = move.x * speed
	velocity.z = move.z * speed
	if not flies:
		velocity.y = 0.0 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()


func _shoot_at(player: Player) -> void:
	_cooldown = attack_cooldown
	var from := global_position + Vector3.UP * radius
	var to := player.global_position + Vector3.UP * 0.6
	ModelUtil.tracer(get_tree().current_scene, from, to, Color(1, 0.2, 0.2))
	player.take_damage(attack_damage)


## Called by the player's Combat. Returns false if this weapon can't hurt this enemy.
func hit(amount: float, weapon_type: String) -> bool:
	if _done:
		return false
	var mult: float = WEAKNESS[kind][weapon_type]
	if mult == 0.0:
		Game.toast("Not people. Use melee to break the augment and free them.")
		return false
	hp -= amount * mult
	if _model_node:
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
	if kind == Kind.ASCENDED:
		# Freed, not killed: they kneel and the fight leaves them.
		Game.free_fren("ascended_" + str(get_instance_id()), display_name)
		var t := create_tween()
		t.tween_property(self, "rotation:x", -0.35, 0.6)
		collision_layer = 0
	else:
		var t := create_tween()
		t.tween_property(self, "scale", Vector3(1.2, 0.05, 1.2), 0.25)
		t.tween_callback(queue_free)
