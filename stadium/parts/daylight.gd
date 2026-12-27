class_name Daylight
extends Node3D
## The time of day: sun, sky, haze, floodlights and every lamp. Two days of sport run from morning into night.
## Landscape and roof cloth sit on render layer 2, so that floodlights fall only inside the ground.

const INSIDE := 1
const OUTSIDE := 2
const STANDS := 4      ## lit by the floodlights, but the lamps hang in front of them, so they throw no shadow

## When each event takes place, in the order they are held.
const EVENT_TIMES := {"100m": &"morning", "long_jump": &"day", "shot_put": &"day", "high_jump": &"golden", "400m": &"dusk",
	"110m_hurdles": &"morning", "discus": &"day", "pole_vault": &"golden", "javelin": &"dusk", "1500m": &"night"}

## sun: height and direction in degrees, colour, strength. flood: strength of the floodlights.
const TIMES := {
	&"morning": {"sun": [36.0, -14.0, Color(1.0, 0.92, 0.80), 1.7], "ambient": 0.9, "flood": 0.0, "lamps": 0.0, "stars": 0.0,
		"top": Color(0.10, 0.34, 0.68), "horizon": Color(0.74, 0.84, 0.90), "lit": Color(1.0, 0.96, 0.90), "shade": Color(0.62, 0.66, 0.74),
		"glow": Color(1.0, 0.80, 0.55), "haze": Color(0.72, 0.80, 0.86)},
	&"day": {"sun": [52.0, 24.0, Color(1.0, 0.97, 0.91), 1.8], "ambient": 0.95, "flood": 0.0, "lamps": 0.0, "stars": 0.0,
		"top": Color(0.08, 0.32, 0.72), "horizon": Color(0.70, 0.85, 0.95), "lit": Color(1.0, 0.99, 0.97), "shade": Color(0.66, 0.71, 0.80),
		"glow": Color(1.0, 0.90, 0.75), "haze": Color(0.72, 0.82, 0.90)},
	&"golden": {"sun": [19.0, -24.0, Color(1.0, 0.72, 0.44), 3.1], "ambient": 1.0, "flood": 0.12, "lamps": 0.15, "stars": 0.0,
		"top": Color(0.17, 0.30, 0.58), "horizon": Color(0.96, 0.74, 0.55), "lit": Color(1.0, 0.80, 0.60), "shade": Color(0.62, 0.52, 0.62),
		"glow": Color(1.0, 0.62, 0.30), "haze": Color(0.90, 0.72, 0.58)},
	&"dusk": {"sun": [5.0, -38.0, Color(1.0, 0.46, 0.30), 0.35], "ambient": 0.75, "flood": 0.75, "lamps": 0.8, "stars": 0.25,
		"top": Color(0.20, 0.29, 0.60), "horizon": Color(0.88, 0.62, 0.50), "lit": Color(0.95, 0.60, 0.48), "shade": Color(0.36, 0.32, 0.50),
		"glow": Color(1.0, 0.42, 0.22), "haze": Color(0.46, 0.36, 0.44)},
	&"night": {"sun": [40.0, 150.0, Color(0.60, 0.70, 1.0), 0.04], "ambient": 1.0, "flood": 1.0, "lamps": 1.0, "stars": 1.0,
		"top": Color(0.02, 0.035, 0.10), "horizon": Color(0.10, 0.13, 0.24), "lit": Color(0.14, 0.16, 0.25), "shade": Color(0.05, 0.06, 0.12),
		"glow": Color(0.25, 0.30, 0.45), "haze": Color(0.045, 0.06, 0.11)}}

## Four banks of floodlights, each a broad beam: height and direction in degrees, share of the light, throws shadows.
const BEAMS := [[52.0, 62.0, 0.48, true], [46.0, -112.0, 0.28, true], [50.0, 165.0, 0.14, false], [48.0, -20.0, 0.10, false]]

var time := &""
var grey := 0.0                 ## 0 clear to 1 a low, heavy sky
var _stadium: Node3D
var _beams: Array[DirectionalLight3D] = []
var _lenses := StandardMaterial3D.new()
var _halos := ShaderMaterial.new()


func build(stadium: Node3D, places: Array) -> void:
	_stadium = stadium
	for beam: Array in BEAMS:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-beam[0], beam[1], 0)
		light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		light.light_cull_mask = INSIDE | STANDS
		light.shadow_caster_mask = INSIDE
		light.light_color = Color(0.94, 0.97, 1.0)
		light.shadow_enabled = beam[3]
		light.shadow_blur = 1.6
		light.directional_shadow_max_distance = 90.0
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.visible = false
		add_child(light)
		_beams.append(light)
	_lamps(places)


func set_time(wanted: StringName) -> void:
	time = wanted if TIMES.has(wanted) else &"morning"
	_apply()


func set_quality(level: int) -> void:
	for i in _beams.size():
		_beams[i].shadow_enabled = BEAMS[i][3] and (level > 0 or i == 0)
		_beams[i].directional_shadow_max_distance = [45.0, 90.0, 140.0][level]
		_beams[i].directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


## How grey the sky is, 0 to 1. The lamps come on when it is dull.
func set_grey(level: float) -> void:
	grey = level
	_apply()


func _apply() -> void:
	var now: Dictionary = TIMES[time]
	var sun: DirectionalLight3D = _stadium.get_node("Sun")
	sun.rotation_degrees = Vector3(-now.sun[0], now.sun[1], 0)
	sun.light_color = now.sun[2].lerp(Color(0.8, 0.85, 0.9), grey * 0.7)
	sun.light_energy = now.sun[3] * lerpf(1.0, 0.22, grey)
	sun.shadow_enabled = now.sun[3] > 0.1
	sun.light_angular_distance = lerpf(0.5, 5.0, grey)
	var flood: float = maxf(now.flood, 0.45 * grey)
	for i in _beams.size():
		_beams[i].light_energy = 1.8 * flood * BEAMS[i][2]
		_beams[i].visible = flood > 0.2
	_lenses.emission_energy_multiplier = lerpf(0.0, 7.0, flood)
	_halos.set_shader_parameter("strength", flood)
	var env: Environment = (_stadium.get_node("WorldEnvironment") as WorldEnvironment).environment
	env.ambient_light_energy = now.ambient * lerpf(1.0, 1.15, grey)
	env.glow_intensity = lerpf(0.35, 0.65, flood)
	var sky := env.sky.sky_material as ShaderMaterial
	var dull: Color = Color(0.52, 0.57, 0.62) * (now.horizon.get_luminance() * 1.1)
	sky.set_shader_parameter("top", now.top.lerp(dull * 0.85, grey * 0.9))
	sky.set_shader_parameter("horizon", now.horizon.lerp(dull * 1.1, grey * 0.9))
	sky.set_shader_parameter("below", now.horizon * 0.4)
	sky.set_shader_parameter("cloud_lit", now.lit.lerp(dull * 1.15, grey * 0.9))
	sky.set_shader_parameter("cloud_shade", now.shade.lerp(dull * 0.7, grey * 0.9))
	sky.set_shader_parameter("sun_glow", now.glow * (1.0 - grey))
	sky.set_shader_parameter("cloud_cover", lerpf(0.27, 0.95, grey))
	sky.set_shader_parameter("stars", now.stars * (1.0 - grey))
	var scenery: ShaderMaterial = _stadium.scenery.material
	scenery.set_shader_parameter("haze", now.haze.lerp(dull, grey * 0.9))
	scenery.set_shader_parameter("haze_to", lerpf(2600.0, 1100.0, grey))
	scenery.set_shader_parameter("lamps", maxf(now.lamps, grey * 0.4))
	_stadium.bowl.cloth.set_shader_parameter("lit", flood)
	_stadium.crowd.set_flashes(now.lamps)


## Banks of lamps under the front edge of the roof, with a soft halo round each.
func _lamps(places: Array) -> void:
	var housing := MeshMaker.new()
	var lenses := MeshMaker.new()
	var halos := MeshMaker.new()
	for place: Array in places:
		var at: Vector3 = place[0]
		var inwards: Vector3 = (place[1] + Vector3(0, -0.75, 0)).normalized()
		var side := inwards.cross(Vector3.UP).normalized()
		var turn := Basis(side, side.cross(inwards).normalized(), -inwards)
		housing.box(Transform3D(turn, at), Vector3(3.3, 0.9, 0.3), Color(0.2, 0.21, 0.23))
		for i in 6:
			for j in 2:
				var c := at + turn * Vector3((i - 2.5) * 0.52, (j - 0.5) * 0.42, -0.17)
				var x := turn.x * 0.21
				var y := turn.y * 0.17
				lenses.quad(c + x - y, c - x - y, c - x + y, c + x + y)
		var one := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		halos.quad(at + inwards * 0.4, at + inwards * 0.4, at + inwards * 0.4, at + inwards * 0.4, Color.WHITE, one, one, PackedVector3Array([inwards, inwards, inwards, inwards]))
	housing.add_to(self, MeshMaker.painted(0.5, 0.4), false)
	_lenses.albedo_color = Color(0.75, 0.78, 0.80)
	_lenses.roughness = 0.2
	_lenses.emission_enabled = true
	_lenses.emission = Color(0.93, 0.97, 1.0)
	lenses.add_to(self, _lenses, false)
	_halos.shader = load("res://stadium/shaders/halo.gdshader")
	var node := halos.add_to(self, _halos, false)
	node.extra_cull_margin = 12.0
