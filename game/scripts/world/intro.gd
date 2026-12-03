extends Node
## Prologue beats for Lowtown, played once on the first arrival:
## the Feed dies, and a voice that isn't the Feed calls Fren by name.

const LINES := [
	[0.5, "...feels good man."],
	[3.5, "The Feed went quiet."],
	[6.5, "\"Fren. Get up.\""],
	[10.0, "The frens are gone from the pods. The Bog lies north. Find them."],
]


func _ready() -> void:
	if Game.flags.has("prologue_seen"):
		return
	Game.flags["prologue_seen"] = true
	for line in LINES:
		get_tree().create_timer(line[0]).timeout.connect(Game.toast.bind(line[1]))
