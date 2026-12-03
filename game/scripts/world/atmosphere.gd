@tool
class_name Atmosphere
extends Node3D
## The world's dark-fantasy look (docs/art/world_mood.png), one node per map:
## storm sky, cold moonlight, ground fog, glow, and lightning that flashes the sky and the land.
## Builds its WorldEnvironment and lights in code; tune each region with the exports.

@export_group("Sky")
@export var horizon_warm := Color(0.62, 0.45, 0.24)
@export var horizon_sick := Color(0.32, 0.48, 0.28)
@export_range(0.0, 1.0) var cloud_cover := 0.68
@export var moon_direction := Vector3(0.3, 0.55, -0.78)   ## Godot space, points toward the moon
@export_range(0.0, 1.0) var skyline := 0.0     ## distant ruined city on the horizon
@export_range(0.0, 1.0) var treeline := 0.0    ## distant dead forest on the horizon
@export var spire_visible := true
@export_range(-180.0, 180.0) var spire_bearing_deg := 0.0   ## 0 = toward -Z (north), 90 = toward -X
@export_range(0.05, 0.9) var spire_height := 0.45

@export_group("Light")
@export var moon_color := Color(0.72, 0.78, 0.95)
@export var moon_energy := 0.75
@export var ambient_color := Color(0.38, 0.38, 0.48)
@export var ambient_energy := 0.75
@export var shadow_distance := 60.0

@export_group("Fog")
@export var fog_color := Color(0.14, 0.16, 0.14)
@export var fog_density := 0.018
@export_range(0.0, 1.0) var fog_sky_affect := 0.25

@export_group("Lightning")
@export var lightning := true
@export var lightning_interval := Vector2(5.0, 15.0)   ## seconds between strikes (random)

var environment: Environment
var _sky_mat: ShaderMaterial
var _moon: DirectionalLight3D
var _next_strike := 0.0


func _ready() -> void:
	_build()
	_next_strike = randf_range(2.0, lightning_interval.y)


func _build() -> void:
	for c in get_children():
		c.queue_free()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = preload("res://shaders/storm_sky.gdshader")
	_sky_mat.set_shader_parameter("horizon_warm", horizon_warm)
	_sky_mat.set_shader_parameter("horizon_sick", horizon_sick)
	_sky_mat.set_shader_parameter("cloud_cover", cloud_cover)
	_sky_mat.set_shader_parameter("moon_dir", moon_direction.normalized())
	_sky_mat.set_shader_parameter("skyline", skyline)
	_sky_mat.set_shader_parameter("treeline", treeline)
	_sky_mat.set_shader_parameter("spire", 1.0 if spire_visible else 0.0)
	# EYEDIR azimuth atan(x, z): north (-Z) is PI; bearing turns toward -X (west) as it grows.
	_sky_mat.set_shader_parameter("spire_azimuth", PI + deg_to_rad(spire_bearing_deg))
	_sky_mat.set_shader_parameter("spire_height", spire_height)

	var sky := Sky.new()
	sky.sky_material = _sky_mat
	# Incremental: the moving clouds refresh the (small) lighting cubemap over several frames,
	# much cheaper on phones than realtime. Ambient light is a flat color anyway.
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = ambient_color
	environment.ambient_light_energy = ambient_energy
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.1
	environment.glow_enabled = true
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.fog_enabled = true
	environment.fog_light_color = fog_color
	environment.fog_density = fog_density
	environment.fog_sky_affect = fog_sky_affect
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.85
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)

	_moon = DirectionalLight3D.new()
	_moon.light_color = moon_color
	_moon.light_energy = moon_energy
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = shadow_distance
	add_child(_moon)
	# Light shines from the moon toward the ground (the light looks down its -Z).
	_moon.basis = Basis.looking_at(-moon_direction.normalized(), Vector3.UP)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not lightning:
		return
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = randf_range(lightning_interval.x, lightning_interval.y)
		strike()


## A lightning strike: a double flicker in the clouds that briefly lights the whole land.
func strike() -> void:
	var a := randf() * TAU
	var dir := Vector3(cos(a), randf_range(0.15, 0.4), sin(a)).normalized()
	_sky_mat.set_shader_parameter("flash_dir", dir)
	var t := create_tween()
	t.tween_method(_set_flash, 0.0, 1.0, 0.05)
	t.tween_method(_set_flash, 1.0, 0.2, 0.08)
	t.tween_method(_set_flash, 0.2, 0.8, 0.05)
	t.tween_method(_set_flash, 0.8, 0.0, 0.5)


func _set_flash(v: float) -> void:
	_sky_mat.set_shader_parameter("flash", v)
	_moon.light_energy = moon_energy + v * 2.2
	environment.ambient_light_energy = ambient_energy + v * 0.8
