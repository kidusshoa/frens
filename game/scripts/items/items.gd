class_name Items
## Every item Fren can carry. Icons come from docs/art/accessories_sheet.png
## (cut into assets/ui/items/). Counts live in Game.inventory.

const DEFS := {
	"dagger": {
		"name": "Ancient Dagger", "kind": "weapon",
		"desc": "Old, notched, sharp enough. Best against beasts and augments.",
	},
	"rune_sword": {
		"name": "Sword of the Spirit", "kind": "weapon",
		"desc": "Which is the word of God. It cannot be pulled out by strength.",
	},
	"handgun": {
		"name": "Rusty Handgun", "kind": "weapon",
		"desc": "Taped together and still working. Uses bullets. Best against machines.",
	},
	"rifle": {
		"name": "Hunting Rifle", "kind": "weapon",
		"desc": "Long range, heavy hits, slow to reload. Uses heavy shells. Aim it in POV.",
	},
	"bullets": {
		"name": "Bullets", "kind": "ammo",
		"desc": "Handgun ammo, in someone's old leather pouch.",
	},
	"shells": {
		"name": "Heavy Shells", "kind": "ammo",
		"desc": "Big rounds for the rifle.",
	},
	"herbs": {
		"name": "Healing Herbs", "kind": "consumable",
		"desc": "Bitter bog herbs. Use one to heal (HERB / H).",
	},
	"cross": {
		"name": "Grandma's Cross", "kind": "keepsake",
		"desc": "\"When you can't find the words, hold it and talk to Him anyway.\"",
	},
}

## How much one pickup gives when a map doesn't say.
const DEFAULT_AMOUNT := {"bullets": 12, "shells": 4, "herbs": 1}


static func display_name(id: String) -> String:
	return DEFS[id].name if DEFS.has(id) else id


static func icon(id: String) -> Texture2D:
	return load("res://assets/ui/items/%s.png" % id) as Texture2D
