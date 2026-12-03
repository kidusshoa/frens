extends Node
## Global game state (autoload "Game"): story progress, map travel, input bindings, UI messages.

signal frens_changed(count: int)
signal armor_changed
signal toast_requested(text: String)
signal inventory_changed
signal dialogue_requested(lines: Array)
signal dialogue_finished
signal noise_made(pos: Vector3, loudness: float)   ## gunshots, horns: enemies in earshot come to look

const ARMOR := ["shoes", "belt", "breastplate", "shield", "helmet", "sword"]

var freed_frens: Dictionary = {}   # id -> display name
var armor: Dictionary = {}          # piece -> true
var coins := 0
var inventory: Dictionary = {"dagger": 1}   # item id -> count (see Items.DEFS)
var collected: Dictionary = {}              # pickup keys already taken, so they stay gone
var flags: Dictionary = {}                 # one-time story beats already played
var checkpoint: Dictionary = {}             # {"map", "pos"}: last prayer or freed fren
var entry: Dictionary = {}                  # {"map", "pos"}: where Fren came into the current map
var prompt_text := ""               # contextual hint shown by the HUD
var _prompt_owner: Object = null
var use_label := ""                 # contextual USE button text (TALK, DRIVE...), "" = hidden
var _use_owner: Object = null
var dialogue_open := false
var skip_dialogue := false          # autotest: print lines instead of showing them
var arrive_driving := false         # the next map starts with Fren in his car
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


# --- Inventory ------------------------------------------------------------

func item_count(id: String) -> int:
	return inventory.get(id, 0)


func has_item(id: String) -> bool:
	return item_count(id) > 0


func add_item(id: String, amount := 1) -> void:
	inventory[id] = item_count(id) + amount
	inventory_changed.emit()


## Spend `amount` of an item. Returns false (and spends nothing) if there isn't enough.
func use_item(id: String, amount := 1) -> bool:
	if item_count(id) < amount:
		return false
	inventory[id] = item_count(id) - amount
	inventory_changed.emit()
	return true


# --- Prayer and respawn ---------------------------------------------------

## Prayer points (and freeing a fren) save here. When Fren falls, he gets up at the most
## recent one in the current map, or where he entered the map.
func set_checkpoint(pos: Vector3) -> void:
	checkpoint = {"map": get_tree().current_scene.scene_file_path, "pos": pos}


## Map calls this when Fren enters it (placed at a spawn marker).
func set_entry(pos: Vector3) -> void:
	entry = {"map": get_tree().current_scene.scene_file_path, "pos": pos}


func respawn_position() -> Vector3:
	var here := get_tree().current_scene.scene_file_path
	if checkpoint.get("map", "") == here:
		return checkpoint.pos
	if entry.get("map", "") == here:
		return entry.pos
	return Vector3(0, 1, 0)


# --- Maps -----------------------------------------------------------------

## Load another map; the player appears at Spawns/<spawn> (or Spawns/Default).
func travel(map_path: String, spawn: String = "") -> void:
	_pending_spawn = spawn
	get_tree().change_scene_to_file.call_deferred(map_path)


func take_spawn() -> String:
	var s := _pending_spawn
	_pending_spawn = ""
	return s


# --- Noise ----------------------------------------------------------------

## Something loud happened at `pos`; enemies within `loudness` meters investigate.
func make_noise(pos: Vector3, loudness: float) -> void:
	noise_made.emit(pos, loudness)


# --- Speech ---------------------------------------------------------------

## A story conversation: lines are [speaker, text] pairs. The game pauses and each line waits
## for a tap. `await Game.dialogue_finished` to continue after it.
func talk(lines: Array) -> void:
	if skip_dialogue:
		for l in lines:
			print("[dialogue] %s: %s" % [l[0], l[1]])
		dialogue_finished.emit.call_deferred()
		return
	dialogue_requested.emit(lines)


## The contextual USE button (TALK, DRIVE, GET OUT). Same owner rules as prompts.
func set_use(owner: Object, label: String) -> void:
	_use_owner = owner
	use_label = label


func clear_use(owner: Object) -> void:
	if _use_owner == owner:
		_use_owner = null
		use_label = ""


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
	_bind("attack", [KEY_J])
	_bind("swap_weapon", [KEY_Q])
	_bind("toggle_view", [KEY_V])
	_bind("emote", [KEY_E])
	_bind("hide", [KEY_C])
	_bind("heal", [KEY_H])
	_bind("map", [KEY_M, KEY_TAB])
	_bind("use", [KEY_F])
	_bind("advance", [KEY_ENTER, KEY_SPACE, KEY_E, KEY_F])   # next line of dialogue


func _bind(action: String, keys: Array, deadzone := 0.5) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
