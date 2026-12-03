extends OmniLight3D
## A failing street lamp: mostly on, with nervous dropouts.

var _base := 1.0
var _next := 0.0


func _ready() -> void:
	_base = light_energy


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	if randf() < 0.25:   # a quick stutter
		light_energy = _base * randf_range(0.0, 0.3)
		_next = randf_range(0.04, 0.15)
	else:
		light_energy = _base * randf_range(0.85, 1.0)
		_next = randf_range(0.2, 1.8)
