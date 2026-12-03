class_name Combat
extends Node3D
## Melee (dagger → Sword of the Spirit) and gun. Which one works depends on the enemy:
## see Enemy.WEAKNESS. Guns auto-aim in third person and shoot at the screen center in POV.

signal weapon_changed(weapon: String)

enum Weapon { MELEE, GUN }

@export var melee_damage := 25.0
@export var melee_range := 2.2
@export var melee_cooldown := 0.4
@export var gun_damage := 20.0
@export var gun_range := 35.0
@export var gun_cooldown := 0.25
@export var auto_aim_angle_deg := 40.0

var weapon := Weapon.MELEE
var _cooldown := 0.0

@onready var player: Player = get_parent()


func _ready() -> void:
	weapon_changed.emit.call_deferred(weapon_name())


func _process(delta: float) -> void:
	_cooldown -= delta
	if Input.is_action_just_pressed("swap_weapon"):
		weapon = Weapon.GUN if weapon == Weapon.MELEE else Weapon.MELEE
		weapon_changed.emit(weapon_name())
	if Input.is_action_pressed("attack") and _cooldown <= 0.0:
		if weapon == Weapon.MELEE:
			_melee()
		else:
			_shoot()


func weapon_name() -> String:
	return "Dagger" if weapon == Weapon.MELEE else "Handgun"


func _melee() -> void:
	_cooldown = melee_cooldown
	var origin := player.global_position + Vector3.UP * 0.6
	var fwd := player.cam_rig.forward() if player.cam_rig.pov else player.facing()
	fwd.y = 0
	fwd = fwd.normalized()
	for e in get_tree().get_nodes_in_group("enemy"):
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0
		if to.length() <= melee_range + e.radius and fwd.dot(to.normalized()) > 0.3:
			e.hit(melee_damage, "melee")
	# swipe feedback
	ModelUtil.tracer(get_tree().current_scene, origin - fwd.cross(Vector3.UP) * 0.8 + fwd,
			origin + fwd.cross(Vector3.UP) * 0.8 + fwd, Color(1, 1, 0.8))


func _shoot() -> void:
	_cooldown = gun_cooldown
	var space := player.get_world_3d().direct_space_state
	var from: Vector3
	var to: Vector3
	if player.cam_rig.pov:
		from = player.cam_rig.camera.global_position
		to = from + player.cam_rig.forward() * gun_range
	else:
		from = player.global_position + Vector3.UP * 0.8
		var target := _auto_aim_target(from)
		to = (target.global_position + Vector3.UP * target.radius) if target \
				else from + player.facing() * gun_range
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider is Enemy:
			hit.collider.hit(gun_damage, "gun")
	ModelUtil.tracer(get_tree().current_scene, from, to, Color(1, 0.85, 0.3))


func _auto_aim_target(from: Vector3) -> Enemy:
	var best: Enemy = null
	var best_dist := gun_range
	var fwd := player.cam_rig.forward()
	fwd.y = 0
	fwd = fwd.normalized()
	var min_dot := cos(deg_to_rad(auto_aim_angle_deg))
	for e in get_tree().get_nodes_in_group("enemy"):
		var to: Vector3 = e.global_position - from
		var flat := Vector3(to.x, 0, to.z)
		var d := flat.length()
		if d < best_dist and fwd.dot(flat.normalized()) >= min_dot:
			best = e
			best_dist = d
	return best
