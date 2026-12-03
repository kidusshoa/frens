@tool
class_name StaticProp
extends Node3D
## Place any optimized model in a map: set `model`, move/rotate/scale this node.
## At runtime a box collider is generated from the model's bounds.

@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
@export var collision := true
@export_range(0.1, 1.0) var collision_shrink := 0.8  ## forgiving: player can brush past edges

var _model_node: Node3D


func _ready() -> void:
	if Engine.is_editor_hint() or not collision or not _model_node:
		return
	var box := ModelUtil.model_aabb(_model_node)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(box.size.x * collision_shrink, box.size.y, box.size.z * collision_shrink)
	col.shape = shape
	col.position = box.get_center()
	body.add_child(col)
	add_child(body)


func _rebuild() -> void:
	if _model_node:
		_model_node.queue_free()
		_model_node = null
	if model:
		_model_node = model.instantiate()
		add_child(_model_node)
