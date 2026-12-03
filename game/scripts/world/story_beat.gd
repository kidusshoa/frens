extends Node
## A conversation that plays once, the first time Fren arrives in a map (Game.flags[flag]).

@export var flag := ""
@export var delay := 1.5
@export var lines: Array = []   ## [speaker, text] pairs
@export var after_toast := ""   ## a short objective shown when the conversation closes


func _ready() -> void:
	if flag == "" or Game.flags.has(flag) or lines.is_empty():
		return
	Game.flags[flag] = true
	await get_tree().create_timer(delay).timeout
	Game.talk(lines)
	await Game.dialogue_finished
	if after_toast != "":
		Game.toast(after_toast)
