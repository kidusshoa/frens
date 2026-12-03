class_name Bark
## Speech bubbles over characters' heads: short lines said in passing (enemies spotting Fren,
## freed frens saying thanks). Always face the camera, keep a readable size at any distance,
## and stay up long enough to read (longer lines stay longer).

const COLORS := {"enemy": Color(1.0, 0.45, 0.4), "fren": Color(0.6, 1.0, 0.5), "npc": Color(1.0, 0.95, 0.8)}


static func say(node: Node3D, text: String, height := 2.0, kind := "npc") -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var old := node.get_node_or_null("Bark")
	if old:
		old.free()
	var l := Label3D.new()
	l.name = "Bark"
	l.text = text
	l.position.y = height
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true                 # same size on screen near or far
	l.pixel_size = 0.0011
	l.font_size = 34
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.modulate = COLORS.get(kind, Color.WHITE)
	l.no_depth_test = true              # readable even behind a wall corner
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.width = 520
	l.render_priority = 10
	l.visibility_range_end = 50.0       # far-off chatter stays off screen
	node.add_child(l)
	var t := l.create_tween()
	t.tween_interval(clampf(1.6 + text.length() * 0.06, 2.5, 6.0))
	t.tween_property(l, "modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)
