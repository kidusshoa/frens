extends Node
## Prologue beats for Lowtown, played once on the first arrival:
## the Feed dies, and a voice that isn't the Feed calls Fren by name.

const LINES := [
	["The Feed", "...and remember, citizen: you own nothing, you feel nothing, and it feels good, ma—"],
	["The Feed", "*kzzzt*"],
	["Fren", "...huh. It went quiet."],
	["Fren", "It's never quiet."],
	["The Voice", "Fren. Get up."],
	["Fren", "Who said that? That's not the Feed."],
	["The Voice", "The pods are empty. They took your frens. Go and find them."],
	["Fren", "Grandma's cross is still by the bed. Guess I'm taking that."],
]


func _ready() -> void:
	if Game.flags.has("prologue_seen"):
		return
	Game.flags["prologue_seen"] = true
	await get_tree().create_timer(1.2).timeout
	Game.talk(LINES)
	await Game.dialogue_finished
	Game.toast("Pick up the cross. Free the caged frens. MAP shows where they are.")
