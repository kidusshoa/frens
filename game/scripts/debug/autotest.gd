extends Node
## Smoke test. Run:  Godot --path game -- --autotest <screenshot_dir>
## Plays a short scripted sequence and saves screenshots. Not used in normal play.

var out_dir := "user://autotest"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--autotest")
	if i + 1 < args.size():
		out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _wait(frames: int) -> void:
	for _f in frames:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("[autotest] shot ", name)


## Send real input events (they're delivered at the start of a frame, like a touch or key).
func _tap(action: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _wait(3)


func _teleport(pos: Vector3, yaw := 0.0) -> void:
	_player().global_position = pos
	_player().velocity = Vector3.ZERO
	_player().cam_rig.yaw = yaw
	await _wait(25)


func _run() -> void:
	await _lowtown_tour()
	await _bog_tour()
	get_tree().quit()


## The prologue map: wake up, items, prayer, a rescue, the rifle, lightning, walk out north.
func _lowtown_tour() -> void:
	# The prologue conversation: film it, then click through it like a player would.
	for _i in 600:
		if Game.dialogue_open:
			break
		await _wait(1)
	await get_tree().create_timer(1.5).timeout
	await _shot("L00_dialogue")
	var taps := 0
	while Game.dialogue_open and taps < 40:
		await _tap("advance")
		taps += 1
	print("[autotest] prologue closed after %d taps, paused: %s" % [taps, get_tree().paused])
	Game.skip_dialogue = true   # the rest of the story prints to the log instead
	await _wait(30)
	await _shot("L01_wake")
	await _teleport(_player().global_position, PI)   # look back at Pod Row
	await _shot("L02_pod_row")
	await _teleport(Vector3(0, 0.2, 52))
	await _shot("L03_main_street")
	await _teleport(Vector3(-5.5, 0.2, 17))            # walk onto the handgun and bullets
	await _teleport(Vector3(-5.5, 0.2, 14.5))
	print("[autotest] inventory: ", Game.inventory)
	await _shot("L04_handgun")
	await _teleport(Vector3(29, 0.2, -15))
	_player().take_damage(30)
	await _tap("emote")
	await _wait(20)
	print("[autotest] prayed: hp ", _player().hp, " checkpoint ", Game.checkpoint)
	await _shot("L05_prayer")
	await _teleport(Vector3(6, 0.2, -38))
	await _tap("emote")
	await _wait(30)
	print("[autotest] freed: ", Game.freed_frens)
	await _shot("L06_plaza")
	# Fren falls far from the start: he must get up at the last checkpoint (the freed fren), same map.
	await _teleport(Vector3(0, 0.2, -66))
	_player().take_damage(40)
	await _wait(8)
	await _shot("L12_hurt")
	_player().take_damage(500)
	await _wait(40)
	await _shot("L13_fallen")
	await get_tree().create_timer(2.5).timeout
	print("[autotest] got up at ", _player().global_position, " in ", get_tree().current_scene.name,
			" hp ", _player().hp, " (checkpoint ", Game.checkpoint.get("pos"), ")")
	await _shot("L14_got_up")
	await _teleport(Vector3(-18, 0.2, -55))
	await _teleport(Vector3(-21, 0.2, -52), PI * 0.75)
	for _i in 2:   # dagger -> handgun -> rifle
		await _tap("swap_weapon")
	print("[autotest] weapon: ", _player().combat.weapon_name(), " shells ", Game.item_count("shells"))
	await _tap("attack")
	await _wait(5)
	await _shot("L07_rifle")
	await _tap("map")   # full map, mid-run: some frens freed, some items taken
	await _wait(10)
	print("[autotest] map open: ", get_tree().paused)
	await _shot("L11_world_map")
	await _tap("map")
	await _wait(5)
	print("[autotest] map closed, paused: ", get_tree().paused)
	await _teleport(Vector3(0, 0.2, -66))
	var atmo := get_tree().current_scene.get_node("Atmosphere") as Atmosphere
	atmo.strike()
	await _wait(3)
	await _shot("L08_lightning_checkpoint")
	await _wait(60)
	await _teleport(Vector3(0, 0.2, 75), PI)
	await _shot("L09_spire_view")
	await _enemy_ai()
	await _drive_east()
	await _rust_flats_tour()
	await _drive_home()
	await _teleport(Vector3(0, 0.2, -150))   # walk out north
	await _teleport(Vector3(0, 0.2, -157))
	await _wait(60)
	print("[autotest] map after exit: ", get_tree().current_scene.name)
	await _shot("L10_bog_arrival")


func _enemy(path: String) -> Enemy:
	return get_tree().current_scene.get_node(path) as Enemy


func _car() -> Vehicle:
	return get_tree().get_first_node_in_group("vehicle") as Vehicle


func _car_to(pos: Vector3, yaw: float) -> void:
	var car := _car()
	car.global_position = pos
	car.rotation.y = yaw
	car.speed = 0.0
	car.velocity = Vector3.ZERO
	_player().cam_rig.yaw = yaw + PI
	await _wait(20)


## Patrols, sight, hearing: a Sentinel sees Fren in front of it, not behind a wall, and comes to a gunshot.
func _enemy_ai() -> void:
	print("[autotest] nav ready: ", get_tree().current_scene.nav_ready)
	var e := _enemy("Enemies/Sentinel5")   # the depot's first Sentinel
	print("[autotest] depot sentinel %s state %s at %s" % [e.display_name, Enemy.State.keys()[e.state], e.global_position])
	var fwd := Vector3(sin(e.rotation.y), 0, cos(e.rotation.y))
	await _teleport(e.global_position + fwd * 9.0 + Vector3.UP * 0.2, e.rotation.y)
	await get_tree().create_timer(0.8).timeout
	print("[autotest] in front of it: ", Enemy.State.keys()[e.state])
	await _shot("L15_enemy_alert")
	await get_tree().create_timer(1.5).timeout
	await _shot("L16_enemy_chase")
	# Out of sight, far away: it searches, then gives up and goes home.
	await _teleport(Vector3(60, 0.2, 60))
	await get_tree().create_timer(1.0).timeout
	print("[autotest] after vanishing: ", Enemy.State.keys()[e.state])
	# A gunshot pulls a calm Sentinel over to look.
	var m := _enemy("Enemies/Sentinel4")   # market
	print("[autotest] market sentinel before shot: ", Enemy.State.keys()[m.state])
	Game.make_noise(m.global_position + Vector3(20, 0, 0), 35.0)
	await _wait(5)
	print("[autotest] market sentinel after shot: ", Enemy.State.keys()[m.state])
	var start := m.global_position
	await get_tree().create_timer(2.0).timeout
	print("[autotest] it walked %.1f m toward the noise" % start.distance_to(m.global_position))


## The car: get in, drive, get out, get back in, and take the east highway to the Rust Flats.
func _drive_east() -> void:
	var car := _car()
	await _teleport(car.global_position + Vector3(3.0, 0.2, 0), -PI / 2.0)
	print("[autotest] use button: '%s'" % Game.use_label)
	await _tap("use")
	await _wait(10)
	print("[autotest] driving: ", _player().driving, " use: '%s'" % Game.use_label)
	await _shot("L17_car_in")
	Input.action_press("move_forward")
	await get_tree().create_timer(2.0).timeout
	Input.action_press("move_left")
	await get_tree().create_timer(0.6).timeout
	Input.action_release("move_left")
	print("[autotest] car speed %.1f at %s" % [car.speed, car.global_position])
	await _shot("L18_driving")
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await get_tree().create_timer(1.5).timeout
	Input.action_release("move_back")
	await _wait(30)
	await _tap("use")
	await _wait(10)
	print("[autotest] got out: driving ", _player().driving, " at ", _player().global_position)
	await _shot("L19_got_out")
	await _tap("use")
	await _wait(5)
	await _car_to(Vector3(146, 0.5, -30), PI / 2.0)   # on the highway, facing east
	Input.action_press("move_forward")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("move_forward")
	await _wait(120)
	print("[autotest] map after highway: ", get_tree().current_scene.name, " driving ", _player().driving)


func _rust_flats_tour() -> void:
	await get_tree().create_timer(1.0).timeout
	await _shot("R01_arrival")
	Input.action_press("move_forward")
	await get_tree().create_timer(2.5).timeout
	Input.action_release("move_forward")
	print("[autotest] flats car at ", _car().global_position)
	await _shot("R02_highway")
	await _car_to(Vector3(30, 0.5, -4), PI / 2.0)
	await _wait(30)
	await _shot("R03_junction_town")
	await _car_to(Vector3(130, 0.5, 0), PI / 2.0)
	await get_tree().create_timer(1.0).timeout
	await _shot("R04_camp_gate")
	await _tap("use")
	await _wait(10)
	await _teleport(Vector3(208.5, 0.2, 0), -PI / 2.0)
	await _tap("emote")
	await get_tree().create_timer(2.0).timeout
	print("[autotest] specs freed: ", Game.freed_frens.has("specs"), " flag ", Game.flags.has("met_specs"))
	await _shot("R05_specs")
	await _tap("map")
	await _wait(10)
	await _shot("R06_world_map")
	await _tap("map")
	await _wait(5)


func _drive_home() -> void:
	var car := _car()
	await _teleport(car.global_position + Vector3(0, 0.2, 3.5))
	await _tap("use")
	await _wait(5)
	await _car_to(Vector3(-226, 0.5, 0), -PI / 2.0)   # facing west, at the edge
	Input.action_press("move_forward")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("move_forward")
	await _wait(120)
	print("[autotest] back in: ", get_tree().current_scene.name, " driving ", _player().driving)
	await _shot("L20_home_by_car")
	await _tap("use")
	await _wait(10)


func _bog_tour() -> void:
	if get_tree().current_scene.name != "Bog":
		Game.travel("res://scenes/maps/bog.tscn")
		await _wait(60)
	# Same loadout as the original Bog test: dagger + handgun.
	Game.inventory = {"dagger": 1, "handgun": 1, "bullets": 99}
	Game.travel("res://scenes/maps/bog.tscn")
	await _wait(90)
	await _shot("01_idle")

	# Animations, filmed from the side: strafing right makes Fren face right of camera.
	_player().cam_rig.pitch = -0.15
	Input.action_press("move_right", 0.45)
	await _wait(40)
	await _shot("02_walk")
	Input.action_press("move_right", 1.0)
	await _wait(30)
	await _shot("03_run")
	await _tap("jump")
	await _wait(6)
	await _shot("04_jump")
	Input.action_release("move_right")
	await _wait(40)
	await _tap("hide")
	await _wait(25)
	await _shot("05_hide")
	Input.action_press("move_right", 1.0)
	await _wait(30)
	await _shot("06_sneak")
	Input.action_release("move_right")
	await _tap("hide")
	await _wait(20)

	# weapons (start with blade): sword swing, then gun, then fists
	await _tap("attack")
	await _wait(6)
	await _shot("07_sword")
	await _wait(30)
	await _tap("swap_weapon")
	await _wait(10)
	await _tap("attack")
	await _wait(1)
	await _shot("08_shoot")
	await _wait(30)
	await _tap("swap_weapon")
	await _wait(10)
	await _tap("attack")
	await _wait(9)
	await _shot("09_fight")
	await _wait(30)

	# free Brother Maige
	_player().global_position = Vector3(20, 0.2, -9.5)
	_player().cam_rig.yaw = 0.0
	await _wait(30)
	await _tap("emote")
	await _wait(40)
	print("[autotest] freed: ", Game.freed_frens)
	await _shot("10_maige_freed")

	# POV
	await _tap("toggle_view")
	await _wait(10)
	print("[autotest] pov: ", _player().cam_rig.pov)
	await _tap("toggle_view")

	# stealth: hidden Fren is not noticed by a Sentinel 10 m away
	await _tap("hide")
	_player().global_position = Vector3(0, 0.2, -16)
	_player().cam_rig.yaw = 0.0
	var sentinel := get_tree().current_scene.get_node("Enemies/Sentinel1") as Enemy
	var hp_before := _player().hp
	await _wait(90)
	print("[autotest] hidden near sentinel: player hp ", hp_before, " -> ", _player().hp)
	await _tap("hide")

	# fight the Sentinel with the gun (weapon is fists now: two swaps -> gun)
	await _tap("swap_weapon")
	await _tap("swap_weapon")
	print("[autotest] weapon: ", _player().combat.weapon_name(), "  sentinel hp before: ", sentinel.hp)
	Input.action_press("attack")
	await get_tree().create_timer(4.0).timeout
	await _shot("11_combat")
	Input.action_release("attack")
	print("[autotest] sentinel hp after: ", sentinel.hp if is_instance_valid(sentinel) else "destroyed",
			"  player hp: ", _player().hp)

	# rigged characters: a Gator-Hound attacking, and an Ascended Guard kneeling once melee
	# breaks the augment.
	var gator := get_tree().current_scene.get_node_or_null("Enemies/GatorHound") as Enemy
	_player().global_position = gator.global_position + Vector3(0, 0.2, 7)
	await _wait(70)
	print("[autotest] gator: ", gator.global_position if is_instance_valid(gator) else "gone", " anim ", gator._anim.current_animation if is_instance_valid(gator) and gator._anim else "-")
	await _shot("14_gator_attack")
	await _tap("swap_weapon")   # gun -> fists
	var guard := get_tree().current_scene.get_node("Enemies/AscendedGuard") as Enemy
	_player().global_position = guard.global_position + Vector3(0, 0.2, 2.0)   # it may have gone to look at the gunfight
	Input.action_press("attack")
	await get_tree().create_timer(9.0).timeout
	Input.action_release("attack")
	await _wait(30)
	print("[autotest] ascended guard freed: ", guard._done, " hp ", guard.hp, "/", guard.max_hp, " pos ", guard.global_position, " anim ", guard._anim.current_animation if guard._anim else "-")
	await _shot("15_ascended_kneel")

	# travel to the Thornwood
	Game.travel("res://scenes/maps/thornwood.tscn", "FromBog")
	await _wait(120)
	await _shot("12_thornwood")
	print("[autotest] map: ", get_tree().current_scene.name)
