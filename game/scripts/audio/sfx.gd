class_name Sfx
## Plays a sound effect in the world. Sounds live in assets/audio/sfx (made by tools/audio/make_sfx.py).
##   Sfx.play_at(node, "gun_handgun")             3D, at the node's position
##   Sfx.play_at(node, "step", -12.0)             "step" picks a random step_1..step_4
## Each play gets a slight random pitch so repeats don't sound robotic.

const VARIANTS := {"step": 4}

static var _cache := {}


static func stream(sound: String) -> AudioStream:
	var file := sound
	if VARIANTS.has(sound):
		file = "%s_%d" % [sound, randi_range(1, VARIANTS[sound])]
	if not _cache.has(file):
		_cache[file] = load("res://assets/audio/sfx/%s.wav" % file)
	return _cache[file]


## `node` is untyped on purpose: delayed sounds may fire after their node is gone (then: silence).
static func play_at(node, sound: String, volume_db := 0.0, pitch := 1.0, pitch_jitter := 0.07) -> void:
	if not is_instance_valid(node) or not node is Node3D or not node.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.volume_db = volume_db
	p.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	p.unit_size = 8.0
	p.max_distance = 60.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	node.get_tree().current_scene.add_child(p)
	p.global_position = node.global_position + Vector3.UP * 0.8
	p.finished.connect(p.queue_free)
	p.play()
