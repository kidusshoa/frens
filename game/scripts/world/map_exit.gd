extends Area3D
## Walk into this area to travel to another map. Give it a CollisionShape3D child.

@export_file("*.tscn") var target_map := ""
@export var target_spawn := ""   ## Marker3D name under the target map's Spawns node
@export var needs_vehicle := false   ## too far to walk: only a car gets through
@export var on_foot_message := "Too far to walk. Find a ride."

var _told := 0


func _ready() -> void:
	add_to_group("map_exit")
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if target_map == "":
		return
	if body is Vehicle and body.driver:   # drive on through: the car comes along
		Game.arrive_driving = true
		Game.travel(target_map, target_spawn)
	elif body is Player and not body.driving:
		if not needs_vehicle:
			Game.travel(target_map, target_spawn)
		elif Time.get_ticks_msec() - _told > 4000:
			_told = Time.get_ticks_msec()
			Game.toast(on_foot_message)
