extends Node3D
## Root script for every map. Places the player at the requested spawn point.
## Each map needs: Spawns/Default (Marker3D) and a Player instance.

@export var map_name := "The Bog"
@export var map_size := 250.0   ## width of the (square, centered) region in meters, for the map screen


func _ready() -> void:
	var spawn_name := Game.take_spawn()
	var marker: Node3D = null
	if spawn_name != "":
		marker = get_node_or_null("Spawns/" + spawn_name)
	if marker == null:
		marker = get_node_or_null("Spawns/Default")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var respawn = Game.take_position()
	if respawn != null and player:
		player.global_position = respawn
		return
	if marker and player:
		player.global_position = marker.global_position   # camera faces the marker's direction
		player.cam_rig.yaw = marker.global_rotation.y
	Game.toast(map_name)
