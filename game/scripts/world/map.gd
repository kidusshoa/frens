extends Node3D
## Root script for every map. Places the player at the requested spawn point, and bakes the
## navigation mesh enemies path on (from every static collider in the map, in a thread).
## Each map needs: Spawns/Default (Marker3D) and a Player instance.

const CAR_SCENE := "res://scenes/vehicles/fren_car.tscn"

@export var map_name := "The Bog"
@export var map_size := 250.0   ## width of the (square, centered) region in meters, for the map screen

var nav_ready := false   ## enemies walk straight at things until the bake finishes

var _nav_mesh: NavigationMesh
var _nav_region: NavigationRegion3D


func _ready() -> void:
	var spawn_name := Game.take_spawn()
	var marker: Node3D = null
	if spawn_name != "":
		marker = get_node_or_null("Spawns/" + spawn_name)
	if marker == null:
		marker = get_node_or_null("Spawns/Default")
	var player := get_tree().get_first_node_in_group("player") as Player
	if marker and player:
		player.global_position = marker.global_position   # camera faces the marker's direction
		player.cam_rig.yaw = marker.global_rotation.y
	if player:
		Game.set_entry(player.global_position)
	if Game.arrive_driving and marker and player:
		_arrive_by_car(player, marker)
	Game.toast(map_name)
	_bake_navigation.call_deferred()


## Fren drove here: his car appears at the spawn, with him in it.
func _arrive_by_car(player: Player, marker: Node3D) -> void:
	Game.arrive_driving = false
	var car := load(CAR_SCENE).instantiate() as Vehicle
	add_child(car)
	car.global_position = marker.global_position + Vector3.UP * 0.3
	car.rotation.y = marker.global_rotation.y + PI   # spawn markers face away from the camera
	car.get_in.call_deferred(false)   # already sitting in it


func _bake_navigation() -> void:
	var nav_map := get_world_3d().navigation_map
	_nav_mesh = NavigationMesh.new()
	_nav_mesh.cell_size = 0.4
	_nav_mesh.cell_height = 0.25
	_nav_mesh.agent_radius = 0.8
	_nav_mesh.agent_height = 1.75
	_nav_mesh.agent_max_climb = 0.5
	_nav_mesh.agent_max_slope = 40.0
	_nav_mesh.region_min_size = 4.0
	_nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	_nav_mesh.geometry_collision_mask = 1
	NavigationServer3D.map_set_cell_size(nav_map, _nav_mesh.cell_size)
	NavigationServer3D.map_set_cell_height(nav_map, _nav_mesh.cell_height)
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(_nav_mesh, source, self)
	var started := Time.get_ticks_msec()
	NavigationServer3D.bake_from_source_geometry_data_async(_nav_mesh, source, func() -> void:
		_on_baked.call_deferred(started))


func _on_baked(started: int) -> void:
	if not is_inside_tree():
		return
	_nav_region = NavigationRegion3D.new()
	_nav_region.name = "Navigation"
	_nav_region.navigation_mesh = _nav_mesh
	add_child(_nav_region)
	nav_ready = true
	print("[nav] %s baked in %d ms (%d polygons)" % [map_name, Time.get_ticks_msec() - started,
			_nav_mesh.get_polygon_count()])
