extends Area3D
## Walk into this area to travel to another map. Give it a CollisionShape3D child.

@export_file("*.tscn") var target_map := ""
@export var target_spawn := ""   ## Marker3D name under the target map's Spawns node


func _ready() -> void:
	add_to_group("map_exit")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and target_map != "":
		Game.travel(target_map, target_spawn)
