extends Node
## Global game state (autoload "Game"): story progress, map travel, input bindings, UI messages.

signal frens_changed(count: int)
signal armor_changed
signal toast_requested(text: String)

const ARMOR := ["shoes", "belt", "breastplate", "shield", "helmet", "sword"]

var freed_frens: Dictionary = {}   # id -> display name
var armor: Dictionary = {}          # piece -> true
var coins := 0
var prompt_text := ""               # contextual hint shown by the HUD
var _prompt_owner: Object = null
var _pending_spawn := ""


func _ready() -> void:
	_setup_input()
	# PROTOTYPE: Brother Maige gives the Shoes in Act I; granted up front for now.
	armor["shoes"] = true
	if "--autotest" in OS.get_cmdline_user_args():
		add_child(load("res://scripts/debug/autotest.gd").new())


# --- Progress -------------------------------------------------------------

func has_armor(piece: String) -> bool:
	return armor.has(piece)


func give_armor(piece: String) -> void:
	armor[piece] = true
	armor_changed.emit()
	toast("Armor of God: " + piece.capitalize())


func free_fren(id: String, display_name: String) -> void:
	if freed_frens.has(id):
		return
	freed_frens[id] = display_name
	frens_changed.emit(freed_frens.size())
	toast("You freed " + display_name + "!")


# --- Maps -----------------------------------------------------------------

## Load another map; the player appears at Spawns/<spawn> (or Spawns/Default).
func travel(map_path: String, spawn: String = "") -> void:
	_pending_spawn = spawn
	get_tree().change_scene_to_file.call_deferred(map_path)


func take_spawn() -> String:
	var s := _pending_spawn
	_pending_spawn = ""
	return s


# --- UI messages ----------------------------------------------------------

func toast(text: String) -> void:
	toast_requested.emit(text)


func set_prompt(owner: Object, text: String) -> void:
	_prompt_owner = owner
	prompt_text = text


func clear_prompt(owner: Object) -> void:
	if _prompt_owner == owner:
		_prompt_owner = null
		prompt_text = ""


# --- Input ----------------------------------------------------------------
# Actions are defined here (readable) instead of in project.godot.
# Touch controls press these same actions, so gameplay code only reads actions.

func _setup_input() -> void:
	_bind("move_forward", [KEY_W, KEY_UP], 0.1)
	_bind("move_back", [KEY_S, KEY_DOWN], 0.1)
	_bind("move_left", [KEY_A, KEY_LEFT], 0.1)
	_bind("move_right", [KEY_D, KEY_RIGHT], 0.1)
	_bind("sprint", [KEY_SHIFT])
	_bind("jump", [KEY_SPACE])
	_bind("attack", [KEY_J, KEY_ENTER])
	_bind("swap_weapon", [KEY_Q])
	_bind("toggle_view", [KEY_V])
	_bind("emote", [KEY_E])
	_bind("hide", [KEY_C])


func _bind(action: String, keys: Array, deadzone := 0.5) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
