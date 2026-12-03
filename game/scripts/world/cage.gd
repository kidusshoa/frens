extends Node3D
## A caged fren. Stand close and emote: laughter breaks the Feed's trance and the cage opens.
## Children: "Cage" (iron cage model, removed on open) and "Prisoner" (the fren, hidden until freed).

@export var fren_id := "bog_fren_1"
@export var display_name := "a fren"
@export var free_radius := 4.0
## What the fren says when freed: [speaker, text] pairs played as a conversation (the story),
## or empty for a short thank-you over their head.
@export var freed_lines: Array = []
@export var story_flag := ""   ## set in Game.flags after the conversation (e.g. "heard_rust_flats")

const THANKS := ["Feels... good, man. For real this time.", "I can think again. Thank you, fren.",
		"The Feed is so loud. And now it's so quiet.", "You came back for us?"]

var _open := false


func _ready() -> void:
	add_to_group("map_fren")
	if Game.freed_frens.has(fren_id):
		_open_cage(false)


func _process(_delta: float) -> void:
	if _open:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.global_position.distance_to(global_position) < free_radius:
		Game.set_prompt(self, "EMOTE to snap " + display_name + " out of the Feed")
		if Input.is_action_just_pressed("emote"):
			_open_cage(true)
	else:
		Game.clear_prompt(self)


func is_open() -> bool:
	return _open


func _open_cage(announce: bool) -> void:
	_open = true
	Game.clear_prompt(self)
	var cage := get_node_or_null("Cage")
	if cage:
		cage.queue_free()
	var fren := get_node_or_null("Prisoner") as Node3D
	if fren:
		fren.visible = true
		if announce:   # a happy hop out of the cage
			var t := create_tween()
			t.tween_property(fren, "position:y", 0.8, 0.2)
			t.tween_property(fren, "position:y", 0.0, 0.25)
	if announce:
		Game.free_fren(fren_id, display_name)
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p:
			Game.set_checkpoint(p.global_position)   # if Fren falls later, he gets up here
		if fren:
			Bark.say(fren, THANKS.pick_random(), 1.7, "fren")
		if not freed_lines.is_empty():
			await get_tree().create_timer(1.2).timeout   # let the hop land first
			Game.talk(freed_lines)
			await Game.dialogue_finished
			if story_flag != "":
				Game.flags[story_flag] = true
	if fren is Npc and not freed_lines.is_empty():
		fren.lines = freed_lines   # talk to them again to hear it again
