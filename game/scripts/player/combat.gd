class_name Combat
extends Node3D
## Weapons, cycled with SWAP (only the ones Fren carries, see Game.inventory):
##   FISTS    - "fight" animation, jab + hook (two hits). Always available.
##   BLADE    - "sword" animation. The dagger, or the Sword of the Spirit once Fren has it.
##   HANDGUN  - "shoot" animation, uses bullets. Auto-aims in third person, screen center in POV.
##   RIFLE    - slow, long range, heavy hits, uses heavy shells. Best aimed in POV.
## Which works best depends on the enemy: see Enemy.WEAKNESS.

signal weapon_changed(weapon: String)

enum Weapon { FISTS, BLADE, HANDGUN, RIFLE }

@export var fist_damage := 12.0
@export var dagger_damage := 25.0
@export var sword_damage := 45.0
@export var melee_range := 1.8
@export var blade_reach := 0.5        ## extra reach with a blade
@export var gun_damage := 20.0
@export var gun_range := 35.0
@export var gun_cooldown := 0.35
@export var auto_aim_angle_deg := 40.0
@export var rifle_damage := 70.0
@export var rifle_range := 80.0
@export var rifle_cooldown := 1.1
@export var rifle_aim_angle_deg := 20.0

## Hand placement: grip offset along the hand bone (meters).
@export var grip_offset := Vector3(0, 0.06, 0)

const DAGGER := preload("res://assets/models/weapon_dagger.glb")
const SWORD := preload("res://assets/models/weapon_sword.glb")
const HANDGUN := preload("res://assets/models/weapon_handgun.glb")
const RIFLE := preload("res://assets/models/weapon_rifle.glb")

# Hit moments inside each animation (seconds from start, 30 fps source).
const FIGHT_HITS := [0.17, 0.5]
const SWORD_HITS := [0.33]

var weapon := Weapon.BLADE
var _busy_until := 0.0
var _blade_node: Node3D
var _gun_node: Node3D
var _rifle_node: Node3D
var _hand: BoneAttachment3D
var _blade_is_sword := false

@onready var player: Player = get_parent()


func _ready() -> void:
	if not _owned(weapon):
		weapon = Weapon.FISTS
	_attach_weapons.call_deferred()
	weapon_changed.emit.call_deferred(weapon_name())
	Game.inventory_changed.connect(_on_inventory_changed)
	Game.armor_changed.connect(_on_inventory_changed)


func _process(_delta: float) -> void:
	if player.driving or player.dead:
		return
	if Input.is_action_just_pressed("swap_weapon"):
		var w := weapon as int
		for _i in Weapon.size():
			w = (w + 1) % Weapon.size()
			if _owned(w):
				break
		weapon = w as Weapon
		_show_weapon()
		weapon_changed.emit(weapon_name())
	if Input.is_action_pressed("attack") and _now() >= _busy_until:
		match weapon:
			Weapon.FISTS:
				_melee("fight", fist_damage, melee_range, FIGHT_HITS)
			Weapon.BLADE:
				_melee("sword", sword_damage if _has_sword() else dagger_damage,
						melee_range + blade_reach, SWORD_HITS)
			Weapon.HANDGUN:
				_shoot(gun_damage, gun_range, gun_cooldown, auto_aim_angle_deg, "bullets", _gun_node)
			Weapon.RIFLE:
				_shoot(rifle_damage, rifle_range, rifle_cooldown, rifle_aim_angle_deg, "shells", _rifle_node)


func weapon_name() -> String:
	return "Fists" if weapon == Weapon.FISTS else Items.display_name(weapon_item())


## Item id of the weapon in hand ("" for fists), for the HUD icon.
func weapon_item() -> String:
	match weapon:
		Weapon.BLADE:
			return "rune_sword" if _has_sword() else "dagger"
		Weapon.HANDGUN:
			return "handgun"
		Weapon.RIFLE:
			return "rifle"
	return ""


## Ammo item the weapon in hand uses ("" for melee).
func ammo_item() -> String:
	return {Weapon.HANDGUN: "bullets", Weapon.RIFLE: "shells"}.get(weapon, "")


func _owned(w: int) -> bool:
	match w:
		Weapon.BLADE:
			return Game.has_item("dagger") or _has_sword()
		Weapon.HANDGUN:
			return Game.has_item("handgun")
		Weapon.RIFLE:
			return Game.has_item("rifle")
	return true


func _has_sword() -> bool:
	return Game.has_armor("sword") or Game.has_item("rune_sword")


func _on_inventory_changed() -> void:
	if _hand and _has_sword() != _blade_is_sword:   # the Sword replaces the dagger in hand
		_blade_node.queue_free()
		_attach_blade()
		_show_weapon()
	weapon_changed.emit(weapon_name())


# --- Weapons in hand ------------------------------------------------------

func _attach_weapons() -> void:
	var skel := player.visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if not skel or skel.find_bone("hand.R") == -1:
		return
	_hand = BoneAttachment3D.new()
	_hand.bone_name = "hand.R"
	skel.add_child(_hand)
	_attach_blade()
	# Guns: grip at origin, barrel along +Z, up +Y.
	var gun_basis := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
	_gun_node = HANDGUN.instantiate() as Node3D
	_gun_node.transform = Transform3D(gun_basis, grip_offset)
	_hand.add_child(_gun_node)
	_rifle_node = RIFLE.instantiate() as Node3D
	_rifle_node.transform = Transform3D(gun_basis, grip_offset)
	_hand.add_child(_rifle_node)
	_show_weapon()


## Weapon models: grip at origin, blade along +Z, up +Y.
## Hand bone: +Y runs along the arm to the fingers, +Z is up, -X is forward (in T-pose).
func _attach_blade() -> void:
	_blade_is_sword = _has_sword()
	_blade_node = ((SWORD if _blade_is_sword else DAGGER).instantiate()) as Node3D
	_blade_node.transform = Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), grip_offset)
	_hand.add_child(_blade_node)


func _show_weapon() -> void:
	if _blade_node:
		_blade_node.visible = weapon == Weapon.BLADE
		_gun_node.visible = weapon == Weapon.HANDGUN
		_rifle_node.visible = weapon == Weapon.RIFLE


# --- Attacks --------------------------------------------------------------

func _melee(anim_name: String, damage: float, reach: float, hit_times: Array) -> void:
	var target := _nearest_enemy(reach + 1.5, 90.0)
	if target:
		player.face_toward(target.global_position)
	var length := player.play_action(anim_name)
	_busy_until = _now() + maxf(length, 0.3)
	var swing := "swing_sword" if anim_name == "sword" else "swing_punch"
	for t in hit_times:
		# the whoosh starts just before the blow lands
		get_tree().create_timer(maxf(t - 0.08, 0.0)).timeout.connect(Sfx.play_at.bind(player, swing, -4.0))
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
			if e.hit(damage, "melee"):
				_impact_sound(e)
	var side := fwd.cross(Vector3.UP) * 0.7
	ModelUtil.tracer(get_tree().current_scene, origin - side + fwd, origin + side + fwd, Color(1, 1, 0.8))


func _shoot(damage: float, max_range: float, cooldown: float, aim_angle: float, ammo: String,
		muzzle: Node3D) -> void:
	_busy_until = _now() + cooldown
	if not Game.use_item(ammo):
		_busy_until = _now() + 0.6
		Sfx.play_at(player, "gun_empty", -6.0)
		Game.toast("Out of %s." % Items.display_name(ammo).to_lower())
		return
	Sfx.play_at(player, "gun_rifle" if ammo == "shells" else "gun_handgun", -2.0)
	Game.make_noise(player.global_position, 55.0 if ammo == "shells" else 35.0)
	var space := player.get_world_3d().direct_space_state
	var from: Vector3
	var to: Vector3
	if player.cam_rig.pov:
		from = player.cam_rig.camera.global_position
		to = from + player.cam_rig.forward() * max_range
	else:
		from = player.global_position + Vector3.UP * 0.8
		var target := _nearest_enemy(max_range, aim_angle, true)
		if target:
			player.face_toward(target.global_position)
			to = target.global_position + Vector3.UP * target.radius
		else:
			to = from + player.facing() * max_range
	player.play_action("shoot")
	if muzzle:   # shots come out of the barrel
		var length := 0.18 if muzzle == _gun_node else 0.75
		from = muzzle.global_position + muzzle.global_basis.z * length + muzzle.global_basis.y * 0.05
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		to = hit.position
		if hit.collider is Enemy:
			if hit.collider.hit(damage, "gun"):
				_impact_sound(hit.collider)
	ModelUtil.tracer(get_tree().current_scene, from, to, Color(1, 0.85, 0.3))


func _impact_sound(e: Enemy) -> void:
	Sfx.play_at(e, "hit_metal" if e.kind == Enemy.Kind.MACHINE else "hit_flesh", -4.0)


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
