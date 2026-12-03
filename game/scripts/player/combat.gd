class_name Combat
extends Node3D
## Three weapons, cycled with SWAP:
##   FISTS  - "fight" animation, jab + hook (two hits)
##   BLADE  - "sword" animation. The dagger, or the Sword of the Spirit once Fren has it.
##   GUN    - "shoot" animation. Auto-aims in third person, shoots at screen center in POV.
## Which works best depends on the enemy: see Enemy.WEAKNESS.

signal weapon_changed(weapon: String)

enum Weapon { FISTS, BLADE, GUN }

@export var fist_damage := 12.0
@export var dagger_damage := 25.0
@export var sword_damage := 45.0
@export var melee_range := 1.8
@export var blade_reach := 0.5        ## extra reach with a blade
@export var gun_damage := 20.0
@export var gun_range := 35.0
@export var gun_cooldown := 0.35
@export var auto_aim_angle_deg := 40.0

## Hand placement: grip offset along the hand bone (meters).
@export var grip_offset := Vector3(0, 0.06, 0)

const DAGGER := preload("res://assets/models/weapon_dagger.glb")
const SWORD := preload("res://assets/models/weapon_sword.glb")
const HANDGUN := preload("res://assets/models/weapon_handgun.glb")

# Hit moments inside each animation (seconds from start, 30 fps source).
const FIGHT_HITS := [0.17, 0.5]
const SWORD_HITS := [0.33]

var weapon := Weapon.BLADE
var _busy_until := 0.0
var _blade_node: Node3D
var _gun_node: Node3D

@onready var player: Player = get_parent()


func _ready() -> void:
	_attach_weapons.call_deferred()
	weapon_changed.emit.call_deferred(weapon_name())


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("swap_weapon"):
		weapon = ((weapon + 1) % Weapon.size()) as Weapon
		_show_weapon()
		weapon_changed.emit(weapon_name())
	if Input.is_action_pressed("attack") and _now() >= _busy_until:
		match weapon:
			Weapon.FISTS:
				_melee("fight", fist_damage, melee_range, FIGHT_HITS)
			Weapon.BLADE:
				_melee("sword", sword_damage if _has_sword() else dagger_damage,
						melee_range + blade_reach, SWORD_HITS)
			Weapon.GUN:
				_shoot()


func weapon_name() -> String:
	match weapon:
		Weapon.FISTS:
			return "Fists"
		Weapon.BLADE:
			return "Sword of the Spirit" if _has_sword() else "Dagger"
	return "Handgun"


func _has_sword() -> bool:
	return Game.has_armor("sword")


# --- Weapons in hand ------------------------------------------------------

func _attach_weapons() -> void:
	var skel := player.visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skel or skel.find_bone("hand.R") == -1:
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand.R"
	skel.add_child(hand)
	# Weapon models: grip at origin, blade/barrel along +Z, up +Y.
	# Hand bone: +Y runs along the arm to the fingers, +Z is up, -X is forward (in T-pose).
	_blade_node = ((SWORD if _has_sword() else DAGGER).instantiate()) as Node3D
	_blade_node.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), grip_offset)
	hand.add_child(_blade_node)
	_gun_node = HANDGUN.instantiate() as Node3D
	_gun_node.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), grip_offset)
	hand.add_child(_gun_node)
	_show_weapon()


func _show_weapon() -> void:
	if _blade_node:
		_blade_node.visible = weapon == Weapon.BLADE
		_gun_node.visible = weapon == Weapon.GUN


# --- Attacks --------------------------------------------------------------

func _melee(anim_name: String, damage: float, reach: float, hit_times: Array) -> void:
	var target := _nearest_enemy(reach + 1.5, 90.0)
	if target:
		player.face_toward(target.global_position)
	var length := player.play_action(anim_name)
	_busy_until = _now() + maxf(length, 0.3)
	for t in hit_times:
		get_tree().create_timer(t).timeout.connect(_melee_hit.bind(damage, reach))


func _melee_hit(damage: float, reach: float) -> void:
	var fwd := player.cam_rig.forward() if player.cam_rig.pov else player.facing()
	fwd.y = 0
	fwd = fwd.normalized()
	var origin := player.global_position + Vector3.UP * 0.6
	for e in get_tree().get_nodes_in_group("enemy"):
		var to: Vector3 = e.global_position - player.global_position
		to.y = 0
		if to.length() <= reach + e.radius and fwd.dot(to.normalized()) > 0.3:
			e.hit(damage, "melee")
	var side := fwd.cross(Vector3.UP) * 0.7
	ModelUtil.tracer(get_tree().current_scene, origin - side + fwd, origin + side + fwd, Color(1, 1, 0.8))


func _shoot() -> void:
	_busy_until = _now() + gun_cooldown
	var space := player.get_world_3d().direct_space_state
	var from: Vector3
	var to: Vector3
	if player.cam_rig.pov:
		from = player.cam_rig.camera.global_position
		to = from + player.cam_rig.forward() * gun_range
	else:
		from = player.global_position + Vector3.UP * 0.8
		var target := _nearest_enemy(gun_range, auto_aim_angle_deg, true)
		if target:
			player.face_toward(target.global_position)
			to = target.global_position + Vector3.UP * target.radius
		else:
			to = from + player.facing() * gun_range
	player.play_action("shoot")
	if _gun_node:   # shots come out of the barrel
		from = _gun_node.global_position + _gun_node.global_basis.z * 0.18 + _gun_node.global_basis.y * 0.05
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider is Enemy:
			hit.collider.hit(gun_damage, "gun")
	ModelUtil.tracer(get_tree().current_scene, from, to, Color(1, 0.85, 0.3))


## Nearest enemy within range and within angle of the camera direction (or Fren's facing).
func _nearest_enemy(max_dist: float, angle_deg: float, use_camera := false) -> Enemy:
	var best: Enemy = null
	var best_dist := max_dist
	var fwd := player.cam_rig.forward() if use_camera else player.facing()
	fwd.y = 0
	fwd = fwd.normalized()
	var min_dot := cos(deg_to_rad(angle_deg))
	for e in get_tree().get_nodes_in_group("enemy"):
		var to: Vector3 = e.global_position - player.global_position
		var flat := Vector3(to.x, 0, to.z)
		var d := flat.length()
		if d < best_dist and (d < 0.01 or fwd.dot(flat.normalized()) >= min_dot):
			best = e
			best_dist = d
	return best


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
