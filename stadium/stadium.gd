class_name Stadium
extends Node3D
## The stadium, built from TrackPlan when the game starts. Others may use:
##   get_tree().get_first_node_in_group("stadium")
##   show_on_screen(title, rows)   words on the big screen
##   set_time(name)                 morning, day, golden, dusk or night. Each event sets its own when it starts
##   set_weather(grey, rain)        each 0 to 1; only for the eye and ear. Tells Audio.cue(&"rain", {level})
##   set_quality(level)             0 for old computers, 1 usual, 2 best
##   crowd.excite(level, seconds), crowd.start_wave()
## The crowd also reacts by itself to the moments that every event sends to Audio.cue().

## How loud each moment is for the crowd: level 0 to 1, and seconds.
const REACTIONS := {&"gun": [0.55, 4.0], &"finish": [1.0, 7.0], &"landing": [0.6, 4.0], &"clearance": [0.85, 5.0], &"lead_change": [0.8, 5.0],
	&"release": [0.4, 3.0], &"take_off": [0.35, 2.0], &"foul": [0.0, 0.0]}

var bowl := Bowl.new()
var crowd := Crowd.new()
var trackside := Trackside.new()
var scenery := Scenery.new()
var daylight := Daylight.new()
var weather := Weather.new()
var _ground := ShaderMaterial.new()


func _ready() -> void:
	add_to_group("stadium")
	_lay_ground()
	for part: Node3D in [bowl, trackside, scenery, crowd]:
		add_child(part)
	bowl.build()
	trackside.build()
	scenery.build()
	crowd.build(bowl.seats, bowl.flag_places())
	add_child(daylight)
	daylight.build(self, bowl.light_places())
	add_child(weather)
	set_time(&"morning")
	_walls()
	show_on_screen(str(ProjectSettings.get_setting("application/config/name")).to_upper(), ["Welcome"])
	Audio.cued.connect(_on_cue)
	Net.event_starting.connect(_on_event_starting)


func show_on_screen(title: String, rows: Array = []) -> void:
	trackside.board.show_words(title, rows)


func set_time(time: StringName) -> void:
	daylight.set_time(time)


func set_quality(level: int) -> void:
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ssao_enabled = level > 0
	env.glow_enabled = level > 0
	crowd.set_share([0.55, 1.0, 1.0][level])
	($Sun as DirectionalLight3D).directional_shadow_max_distance = [60.0, 170.0, 220.0][level]
	($Sun as DirectionalLight3D).directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if level == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	daylight.set_quality(level)


func set_weather(grey: float, rain: float) -> void:
	daylight.set_grey(grey)
	weather.set_level(rain)
	crowd.set_rain(rain)
	_ground.set_shader_parameter("wetness", clampf(rain * 1.6, 0.0, 1.0))
	Audio.cue(&"rain", {"level": rain})


func set_rain(rain: float) -> void:
	set_weather(clampf(rain * 1.4, 0.0, 1.0), rain)


func _on_event_starting(event_id: String, options: Dictionary) -> void:
	set_time(Daylight.EVENT_TIMES.get(event_id, &"day"))
	var sky := Weather.pick(int(options.get("seed", 0)), event_id)
	set_weather(sky[0], sky[1])


func _on_cue(cue: StringName, _data: Dictionary) -> void:
	if cue == &"attempt_start":
		crowd.clap(9.0)
	if REACTIONS.has(cue):
		crowd.excite(REACTIONS[cue][0], REACTIONS[cue][1])


func _lay_ground() -> void:
	const HALF := TrackPlan.WALL_RADIUS + 1.0
	var middle := Vector3(TrackPlan.CENTRE_X, 0, (TrackPlan.FINISH_Z + TrackPlan.SOUTH_Z) / 2.0)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(HALF * 2.0, HALF * 2.0 + TrackPlan.STRAIGHT)
	floor_mesh.position = middle
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.shader = load("res://stadium/shaders/ground.gdshader")
	floor_mesh.material_override = _ground
	add_child(floor_mesh)
	var give := func(key: String, value: Variant) -> void: _ground.set_shader_parameter(key, value)
	give.call("detail", load("res://stadium/textures/ground.png"))
	give.call("middle", Vector4(TrackPlan.CENTRE_X, TrackPlan.FINISH_Z, TrackPlan.SOUTH_Z, TrackPlan.BEND_RADIUS))
	give.call("lanes", Vector4(TrackPlan.LANES, TrackPlan.LANE_WIDTH, TrackPlan.LINE, TrackPlan.WALL_RADIUS))
	give.call("chute", Vector2(TrackPlan.CHUTE_END_Z, TrackPlan.RUN_OFF_Z))
	var lines := track_lines()
	give.call("track_line_count", lines.size())
	lines.resize(24)
	give.call("track_lines", lines)
	var lj := TrackPlan.LONG_JUMP.origin
	var pv := TrackPlan.POLE_VAULT.origin
	give.call("long_jump", Vector4(lj.x, lj.z, TrackPlan.RUNWAY_WIDTH / 2.0, TrackPlan.JUMP_RUNWAY_M))
	give.call("vault", Vector4(pv.x, pv.z, TrackPlan.RUNWAY_WIDTH / 2.0, TrackPlan.JUMP_RUNWAY_M + TrackPlan.VAULT_BOX_M))
	give.call("high_jump", Vector2(TrackPlan.HIGH_JUMP.origin.x, TrackPlan.HIGH_JUMP.origin.z))
	give.call("sand", Vector4(lj.x + TrackPlan.SAND.position.x, lj.z + TrackPlan.SAND.position.y, lj.x + TrackPlan.SAND.end.x, lj.z + TrackPlan.SAND.end.y))
	give.call("javelin", Vector4(TrackPlan.JAVELIN_LINE.x, TrackPlan.JAVELIN_LINE.z, TrackPlan.JAVELIN_RUNWAY_WIDTH / 2.0, TrackPlan.JAVELIN_RUNWAY_M))
	give.call("javelin_arc", TrackPlan.JAVELIN_ARC_RADIUS)
	give.call("shot", Vector4(TrackPlan.SHOT_CIRCLE.x, TrackPlan.SHOT_CIRCLE.z, TrackPlan.SHOT_RADIUS, deg_to_rad(TrackPlan.SECTOR_DEGREES[&"shot"] / 2.0)))
	give.call("discus", Vector4(TrackPlan.DISCUS_CIRCLE.x, TrackPlan.DISCUS_CIRCLE.z, TrackPlan.DISCUS_RADIUS, deg_to_rad(TrackPlan.SECTOR_DEGREES[&"discus"] / 2.0)))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(400, 1, 400)
	body.add_child(shape)
	body.position = middle + Vector3(0, -0.5, 0)
	add_child(body)


## Start and finish lines as (x, z) pairs, each lying on the left of its own direction.
static func track_lines() -> PackedVector4Array:
	var out := PackedVector4Array()
	var half := TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0
	for z: float in [0.0, TrackPlan.FINISH_Z, TrackPlan.HURDLES_START_Z]:
		out.append(Vector4(half + TrackPlan.LINE, z, -half, z))
	for lane in range(2, TrackPlan.LANES + 1):
		var at := TrackPlan.on_lane(lane, 400.0)
		var a := at * Vector3(TrackPlan.LANE_WIDTH / 2.0, 0, 0)
		var b := at * Vector3(-TrackPlan.LANE_WIDTH / 2.0, 0, 0)
		out.append(Vector4(a.x, a.z, b.x, b.z))
	var before := Vector3.INF
	for i in 11:    # the curved 1500 m start
		var from_kerb := lerpf(0.0, TrackPlan.LANES * TrackPlan.LANE_WIDTH, i / 10.0)
		var now := TrackPlan.on_track(from_kerb, 300.0 - TrackPlan.mass_start_shift(from_kerb)).origin
		if before != Vector3.INF:
			out.append(Vector4(now.x, now.z, before.x, before.z))
		before = now
	return out


func _walls() -> void:
	for i in bowl.stations.size():
		var a := bowl.point(i, TrackPlan.WALL_RADIUS, 0)
		var b := bowl.point(i + 1, TrackPlan.WALL_RADIUS, 0)
		var along := (b - a).normalized()
		trackside.solid(Vector3(a.distance_to(b) + 0.05, 4.0, 0.3), (a + b) / 2.0 + Vector3(0, 2.0, 0), 0.6, 0.1, Basis(along, Vector3.UP, along.cross(Vector3.UP)))
