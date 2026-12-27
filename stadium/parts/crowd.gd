class_name Crowd
extends Node3D
## Everyone in the stands. One mesh with a sitting, a standing and a cheering pose, moved by the graphics card.
## React with excite(). Nothing here touches the event, and every computer may show a different crowd.

const NEAR_M := 32.0             ## beyond this a simpler figure takes over
const FAR_M := 75.0              ## and beyond this the simplest
const FULLNESS := 0.86
const SHIRTS: Array[Color] = [Color("e8e4da"), Color("20262f"), Color("35506e"), Color("8c2f39"), Color("d9a441"), Color("4a6b4f"),
	Color("9a9fa6"), Color("c96f4a"), Color("6d4c7d"), Color("2e7f86"), Color("f2f2f0"), Color("b8c4cc"), Color("5a3d30"), Color("e3b7a0")]
const SUPPORT: Array[Color] = [Color("0f7c8a"), Color("ef7a4d"), Color("f6d365"), Color("fafafa"), Color("d13b4b"), Color("2b57a7")]

var _material := ShaderMaterial.new()
var _clock := 0.0
var _calm := 0.12
var _excited := 0.0
var _hold_s := 0.0
var _wave := -1.0
var _blocks: Array[MultiMeshInstance3D] = []
var _next_wave_s := 70.0
var _clap_s := 0.0
var _clapping := 0.0
var _beat := 0.0
var _shown := 0.0
var _cloth := ShaderMaterial.new()


func build(seats: Array, poles: Array) -> void:
	_material.shader = load("res://stadium/shaders/crowd.gdshader")
	var near := _person(2)
	var figures: Array = [[near, 0.0, NEAR_M], [_person(1), NEAR_M, FAR_M], [_person(0), FAR_M, 0.0]]
	var random := RandomNumberGenerator.new()
	random.seed = 10
	var data := {}
	var order := range(seats.size())
	for i in range(order.size() - 1, 0, -1):    # mixed, so that drawing fewer thins the crowd evenly
		var j := random.randi() % (i + 1)
		var held: int = order[i]
		order[i] = order[j]
		order[j] = held
	for which: int in order:
		var seat: Array = seats[which]
		if random.randf() > FULLNESS:
			continue
		var block: int = seat[3] / 4 * 4
		if not data.has(block):
			data[block] = PackedFloat32Array()
		# Supporters sit together in patches.
		var patch := sin(seat[0].x * 0.21 + block) * sin(seat[0].z * 0.17 + seat[0].y * 0.5)
		var shirt: Color = SUPPORT[(block / 4) % SUPPORT.size()] if patch > 0.45 and random.randf() < 0.75 else SHIRTS[random.randi() % SHIRTS.size()]
		shirt = shirt.srgb_to_linear() * random.randf_range(0.75, 1.1)
		var size := random.randf_range(0.92, 1.08)
		var n: Vector3 = seat[1]
		var turn := Basis(Vector3.UP, atan2(n.x, n.z) + random.randf_range(-0.16, 0.16)).scaled(Vector3(size, size, size))
		var p: Vector3 = seat[0]
		data[block].append_array([turn.x.x, turn.y.x, turn.z.x, p.x, turn.x.y, turn.y.y, turn.z.y, p.y, turn.x.z, turn.y.z, turn.z.z, p.z,
			shirt.r, shirt.g, shirt.b, 1.0, random.randf(), random.randf(), random.randf(), seat[2]])
	for block: int in data:
		for level: Array in figures:
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_colors = true
			m.use_custom_data = true
			m.mesh = level[0]
			m.instance_count = data[block].size() / 20
			m.buffer = data[block]
			var node := MultiMeshInstance3D.new()
			node.multimesh = m
			node.material_override = _material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_begin = level[1]
			node.visibility_range_end = level[2]
			add_child(node)
			_blocks.append(node)
	_flags(seats, poles, random)
	_staff(near, random)


## level 0 to 1 is how many get up, for this long. The loudest reaction wins until it is over.
func excite(level: float, seconds: float) -> void:
	if level >= _excited:
		_excited = level
		_hold_s = seconds


## The mood between reactions.
func set_calm(level: float) -> void:
	_calm = level


## Clapping overhead in time, faster and faster, as a run-up builds.
func clap(seconds: float) -> void:
	_clap_s = seconds
	_beat = 0.0


## How many of the crowd are drawn, 0 to 1. Fewer is quicker on an old computer.
func set_share(share: float) -> void:
	for node in _blocks:
		node.multimesh.visible_instance_count = int(node.multimesh.instance_count * share)


## Hoods up, 0 to 1.
func set_rain(level: float) -> void:
	_material.set_shader_parameter("rain", level)


## Camera flashes in the stands after dark, 0 to 1.
func set_flashes(level: float) -> void:
	_material.set_shader_parameter("flashes", level)


## Send a wave once round the ground.
func start_wave() -> void:
	_wave = 0.0


func _process(delta: float) -> void:
	_clock += delta
	_hold_s -= delta
	if _hold_s < 0.0:
		_excited = move_toward(_excited, 0.0, delta * 0.35)
	if _wave >= 0.0:
		_wave += delta / 22.0
		if _wave > 1.0:
			_wave = -1.0
	_next_wave_s -= delta
	if _next_wave_s < 0.0:    # when nothing much is happening they amuse themselves
		_next_wave_s = 110.0
		if _excited < 0.1 and _clap_s <= 0.0:
			start_wave()
	_clap_s = maxf(_clap_s - delta, 0.0)
	_clapping = move_toward(_clapping, 1.0 if _clap_s > 0.0 else 0.0, delta * 1.2)
	_beat += delta * lerpf(3.0, 1.5, clampf(_clap_s / 8.0, 0.0, 1.0))
	_material.set_shader_parameter("clapping", _clapping)
	_material.set_shader_parameter("beat_at", _beat)
	_shown = move_toward(_shown, maxf(_calm, _excited), delta * 1.6)
	for m: ShaderMaterial in [_material, _cloth]:
		m.set_shader_parameter("excitement", _shown)
		m.set_shader_parameter("clock", _clock)
	_material.set_shader_parameter("wave_at", _wave)


## Flags held up in the crowd, and larger ones on poles along the low ends.
func _flags(seats: Array, poles: Array, random: RandomNumberGenerator) -> void:
	var cloth := MeshMaker.new()
	const ACROSS := 8
	for i in ACROSS:
		var a := float(i) / ACROSS
		var b := float(i + 1) / ACROSS
		for up in 2:
			var low := up * 0.5
			cloth.quad(Vector3(a * 1.2, 1.1 + low * 0.8, 0), Vector3(b * 1.2, 1.1 + low * 0.8, 0), Vector3(b * 1.2, 1.5 + low * 0.8, 0), Vector3(a * 1.2, 1.5 + low * 0.8, 0), Color.WHITE,
				PackedVector2Array([Vector2(a, 1.0 - low), Vector2(b, 1.0 - low), Vector2(b, 0.5 - low), Vector2(a, 0.5 - low)]),
				PackedVector2Array([Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT]))
	cloth.bar(Vector3.ZERO, Vector3(0, 1.95, 0), 0.02, Color.WHITE, 4)
	var places: Array = []
	for i in 260:
		var seat: Array = seats[random.randi() % seats.size()]
		places.append([Transform3D(Basis(Vector3.UP, atan2(seat[1].x, seat[1].z) + random.randf_range(-0.5, 0.5)), seat[0] + Vector3(0.25, 0.75, 0)), 0.0])
	for pole: Vector3 in poles:
		places.append([Transform3D(Basis(Vector3.UP, 0.5).scaled(Vector3(2.6, 2.6, 2.6)), pole), 1.0])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = cloth.mesh()
	many.instance_count = places.size()
	for i in places.size():
		var first := random.randi() % SUPPORT.size()
		var own := random.randf_range(0.01, 0.99)
		if own > 0.5 and own < 0.75:    # a disc on a plain field: never on white, where it would be a real flag
			first = [0, 1, 5][random.randi() % 3]
		var second := SUPPORT[(first + 1 + random.randi() % (SUPPORT.size() - 1)) % SUPPORT.size()].srgb_to_linear()
		if own > 0.5 and own < 0.75:
			second = SUPPORT[3].srgb_to_linear()
		many.set_instance_transform(i, places[i][0])
		many.set_instance_color(i, SUPPORT[first].srgb_to_linear())
		many.set_instance_custom_data(i, Color(second.r, second.g, second.b, places[i][1] + own))
	_cloth.shader = load("res://stadium/shaders/flag.gdshader")
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _cloth
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.name = "Flags"
	add_child(node)


## Officials and photographers, outside the track and against the wall, where no race or camera goes.
func _staff(figure: ArrayMesh, random: RandomNumberGenerator) -> void:
	var places: Array = []
	for i in 9:    # photographers beyond the finish
		places.append([TrackPlan.on_track(TrackPlan.WALL_RADIUS - TrackPlan.BEND_RADIUS - 1.6 - random.randf(), -14.0 - i * 2.4 - random.randf()).origin, Color("20262f")])
	for i in 14:   # officials all the way round
		places.append([TrackPlan.on_track(TrackPlan.WALL_RADIUS - TrackPlan.BEND_RADIUS - 1.3, -50.0 - i * 24.0).origin, SUPPORT[1]])
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = figure
	many.instance_count = places.size()
	for i in places.size():
		var at: Vector3 = places[i][0]
		var out := at - Vector3(TrackPlan.CENTRE_X, 0, clampf(at.z, TrackPlan.FINISH_Z, TrackPlan.SOUTH_Z))
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, atan2(out.x, out.z) + random.randf_range(-0.5, 0.5)), at))
		many.set_instance_color(i, (places[i][1] as Color).srgb_to_linear())
		many.set_instance_custom_data(i, Color(random.randf(), random.randf(), random.randf(), 2.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _material
	node.name = "Staff"
	add_child(node)


# The figure -------------------------------------------------------------------------------------------------------

## Joints for a pose. The figure faces -Z, which is towards the track, and its feet are at the front of the seat.
static func _joints(pose: int) -> Dictionary:
	var hip := Vector3(0, 0.50, 0.05) if pose == 0 else Vector3(0, 0.88, -0.02)
	var lean := Vector3(0, 0.46, -0.05) if pose == 0 else Vector3(0, 0.50, 0.0)
	var neck := hip + lean
	var out := {"hip": hip, "neck": neck, "head": neck + Vector3(0, 0.17, -0.02)}
	for s: float in [-1.0, 1.0]:
		var key := "l" if s < 0.0 else "r"
		var shoulder := neck + Vector3(s * 0.19, -0.05, 0)
		out["shoulder_" + key] = shoulder
		if pose == 2:
			out["elbow_" + key] = shoulder + Vector3(s * 0.12, 0.24, -0.06)
			out["hand_" + key] = shoulder + Vector3(s * 0.09, 0.52, -0.08)
		elif pose == 1:
			out["elbow_" + key] = shoulder + Vector3(s * 0.05, -0.27, -0.03)
			out["hand_" + key] = shoulder + Vector3(s * -0.03, -0.33, -0.25)
		else:
			out["elbow_" + key] = shoulder + Vector3(s * 0.05, -0.27, -0.03)
			out["hand_" + key] = shoulder + Vector3(s * -0.05, -0.36, -0.27)
		out["thigh_" + key] = hip + Vector3(s * 0.09, -0.02, 0)
		out["knee_" + key] = Vector3(s * 0.11, 0.47, -0.34) if pose == 0 else Vector3(s * 0.10, 0.46, -0.05)
		out["foot_" + key] = Vector3(s * 0.11, 0.06, -0.30) if pose == 0 else Vector3(s * 0.10, 0.06, -0.02)
	return out


## detail 2 is close by, 1 in the middle distance and 0 far off, where a person is a few pixels.
static func _person(detail: int) -> ArrayMesh:
	var detailed := detail == 2
	var poses: Array[PackedVector3Array] = []
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for pose in 3:
		var j := _joints(pose)
		var points := PackedVector3Array()
		normals.clear()
		uv.clear()
		index.clear()
		if detail == 0:
			_tube(points, normals, uv, index, [j.hip - Vector3(0, 0.08, 0), j.neck], [Vector2(0.17, 0.12), Vector2(0.20, 0.11)], 3, 1)
			_tube(points, normals, uv, index, [j.neck, j.head], [Vector2(0.06, 0.07), Vector2(0.095, 0.11)], 3, 0)
			_tube(points, normals, uv, index, [j.head, j.head + Vector3(0, 0.125, 0.008)], [Vector2(0.10, 0.115), Vector2(0.05, 0.06)], 3, 3)
			for key: String in ["l", "r"]:
				_tube(points, normals, uv, index, [j["shoulder_" + key], j["hand_" + key]], [Vector2(0.055, 0.055), Vector2(0.045, 0.045)], 3, 1, false)
			_tube(points, normals, uv, index, [j.hip, (j.foot_l + j.foot_r) / 2.0], [Vector2(0.17, 0.10), Vector2(0.14, 0.07)], 3, 2, false)
			poses.append(points)
			continue
		var sides := 6 if detailed else 4
		var limb := 4 if detailed else 3
		_tube(points, normals, uv, index, [j.hip - Vector3(0, 0.08, 0), j.hip + (j.neck - j.hip) * 0.3, j.neck - Vector3(0, 0.07, 0), j.neck + Vector3(0, 0.02, 0)],
			[Vector2(0.17, 0.12), Vector2(0.155, 0.11), Vector2(0.205, 0.115), Vector2(0.07, 0.06)], sides, 1)
		_tube(points, normals, uv, index, [j.neck, j.head - Vector3(0, 0.10, 0), j.head + Vector3(0, 0.01, 0)],
			[Vector2(0.05, 0.05), Vector2(0.065, 0.07), Vector2(0.082, 0.098)], sides, 0)
		_tube(points, normals, uv, index, [j.head + Vector3(0, 0.0, 0.006), j.head + Vector3(0, 0.07, 0.008), j.head + Vector3(0, 0.125, 0.008)],
			[Vector2(0.088, 0.103), Vector2(0.078, 0.092), Vector2(0.02, 0.025)], sides, 3)
		for key: String in ["l", "r"]:
			if detailed:
				_tube(points, normals, uv, index, [j["shoulder_" + key], j["elbow_" + key]], [Vector2(0.055, 0.055), Vector2(0.042, 0.042)], limb, 1)
				_tube(points, normals, uv, index, [j["elbow_" + key], j["hand_" + key]], [Vector2(0.038, 0.038), Vector2(0.034, 0.034)], limb, 0)
				_tube(points, normals, uv, index, [j["knee_" + key], j["foot_" + key]], [Vector2(0.06, 0.06), Vector2(0.045, 0.05)], limb, 2)
				_tube(points, normals, uv, index, [j["foot_" + key] + Vector3(0, -0.03, 0.06), j["foot_" + key] + Vector3(0, -0.03, -0.17)], [Vector2(0.045, 0.04), Vector2(0.04, 0.03)], limb, 4)
			else:
				_tube(points, normals, uv, index, [j["shoulder_" + key], j["hand_" + key]], [Vector2(0.055, 0.055), Vector2(0.04, 0.04)], limb, 1)
			_tube(points, normals, uv, index, [j["thigh_" + key], j["knee_" + key] if detailed else j["foot_" + key]], [Vector2(0.085, 0.085), Vector2(0.062, 0.062)], limb, 2)
		poses.append(points)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = poses[0]
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = index
	for i in 2:
		var custom := PackedFloat32Array()
		for p in poses[i + 1]:
			custom.append_array([p.x, p.y, p.z, 0.0])
		arrays[Mesh.ARRAY_CUSTOM0 + i] = custom
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	out.custom_aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 2.1, 1.2))
	return out


## Rings joined into a tube with closed ends.
static func _tube(points: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array, index: PackedInt32Array,
		rings: Array, sizes: Array, sides: int, part: int, closed := true) -> void:
	var along: Vector3 = (rings[-1] - rings[0]).normalized()
	var across := Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.BACK
	var deep := across.cross(along).normalized()
	across = along.cross(deep).normalized()
	var first := points.size()
	for r in rings.size():
		for s in sides:
			var angle := TAU * (s + 0.5) / sides
			var way: Vector3 = across * cos(angle) * sizes[r].x + deep * sin(angle) * sizes[r].y
			points.append(rings[r] + way)
			normals.append(way.normalized())
			uv.append(Vector2(part, clampf(rings[r].y, 0.0, 1.0)))
	for r in rings.size() - 1:
		for s in sides:
			var a := first + r * sides + s
			var b := first + r * sides + (s + 1) % sides
			index.append_array([a, b, a + sides, b, b + sides, a + sides])
	for s in range(1, sides - 1 if closed else 1):
		var last := first + (rings.size() - 1) * sides
		index.append_array([last, last + s, last + s + 1])
		index.append_array([first, first + s + 1, first + s])
