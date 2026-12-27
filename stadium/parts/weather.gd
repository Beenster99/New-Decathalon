class_name Weather
extends Node3D
## Rain. It changes only what is seen and heard: marks are the same in any weather.

const DROPS := 2600

var level := 0.0
var _clock := 0.0
var _drops := MultiMeshInstance3D.new()
var _material := ShaderMaterial.new()


func _init() -> void:
	_material.shader = load("res://stadium/shaders/rain.gdshader")
	var quad := QuadMesh.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = quad
	many.instance_count = DROPS
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i in DROPS:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), (i + 0.5) / DROPS))
	many.custom_aabb = AABB(Vector3(-500, -10, -500), Vector3(1000, 200, 1000))
	_drops.multimesh = many
	_drops.material_override = _material
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.visible = false
	add_child(_drops)


func set_level(wanted: float) -> void:
	level = wanted
	_drops.visible = level > 0.0
	_material.set_shader_parameter("level", level)


func _process(delta: float) -> void:
	if level > 0.0:
		_clock += delta
		_material.set_shader_parameter("clock", _clock)


## What an event gets, from the contest's own seed, so that friends playing together see the same sky.
## Returns [how grey, how much rain].
static func pick(contest_seed: int, event_id: String) -> Array:
	var roll := absi(hash("%d sky %s" % [contest_seed, event_id])) % 100
	if roll < 12:
		return [1.0, 0.9]
	if roll < 20:
		return [0.75, 0.3]
	return [0.4, 0.0] if roll < 35 else [0.0, 0.0]
