class_name ModelUtil
## Small static helpers shared by props, enemies and combat.


## Combined bounding box of every mesh under `root`, in root's local space.
static func model_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var xf := _relative_transform(root, mi)
		var box: AABB = xf * mi.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n and n != root:
		if n is Node3D:
			xf = n.transform * xf
		n = n.get_parent()
	return xf


## A short-lived line (gun shots, melee swipes, enemy fire).
static func tracer(parent: Node, from: Vector3, to: Vector3, color: Color, life := 0.06) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	mesh.surface_add_vertex(from)
	mesh.surface_add_vertex(to)
	mesh.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	parent.get_tree().create_timer(life).timeout.connect(mi.queue_free)
