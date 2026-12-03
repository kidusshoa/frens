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


func _run() -> void:
	await _wait(90)
	await _shot("1_spawn")

	# walk forward for a second
	Input.action_press("move_forward")
	await _wait(60)
	Input.action_release("move_forward")
	print("[autotest] walked to ", _player().global_position)

	# free Brother Maige
	_player().global_position = Vector3(20, 0.2, -9.5)
	_player().cam_rig.yaw = 0.0
	await _wait(30)
	await _shot("2_maige_cage")
	await _tap("emote")
	await _wait(40)
	print("[autotest] freed: ", Game.freed_frens)
	await _shot("3_maige_freed")

	# POV
	await _tap("toggle_view")
	await _wait(10)
	print("[autotest] pov after toggle: ", _player().cam_rig.pov, " arm len: ", _player().cam_rig.arm.spring_length)
	await _shot("4_pov")
	await _tap("toggle_view")

	# fight a Sentinel with the gun
	_player().global_position = Vector3(0, 0.2, -16)
	_player().cam_rig.yaw = 0.0
	await _tap("swap_weapon")
	var sentinel := get_tree().current_scene.get_node("Enemies/Sentinel1") as Enemy
	print("[autotest] sentinel hp before: ", sentinel.hp)
	Input.action_press("attack")
	await _wait(90)
	await _shot("5_combat")
	Input.action_release("attack")
	print("[autotest] sentinel hp after: ", sentinel.hp if is_instance_valid(sentinel) else "destroyed",
			"  player hp: ", _player().hp)

	# travel to the Thornwood
	Game.travel("res://scenes/maps/thornwood.tscn", "FromBog")
	await _wait(120)
	await _shot("6_thornwood")
	print("[autotest] map: ", get_tree().current_scene.name, " player at ", _player().global_position)
	get_tree().quit()
