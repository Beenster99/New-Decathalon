class_name Crowd
extends Node3D
## Everyone in the stands. One mesh with a sitting, a standing and a cheering pose, moved by the graphics card.
## React with excite(). Nothing here touches the event, and every computer may show a different crowd.

const NEAR_M := 38.0             ## beyond this a simpler figure takes over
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


func build(seats: Array, blocks: int) -> void:
	_material.shader = load("res://stadium/shaders/crowd.gdshader")
	var near := _person(true)
	var far := _person(false)
	var random := RandomNumberGenerator.new()
	random.seed = 10
	var data := {}
	for seat: Array in seats:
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
		var many := MultiMesh.new()
		var simple := MultiMesh.new()
		for m: MultiMesh in [many, simple]:
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_colors = true
			m.use_custom_data = true
			m.mesh = near if m == many else far
			m.instance_count = data[block].size() / 20
			m.buffer = data[block]
			var node := MultiMeshInstance3D.new()
			node.multimesh = m
			node.material_override = _material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m == many:
				node.visibility_range_end = NEAR_M
			else:
				node.visibility_range_begin = NEAR_M
			add_child(node)
	assert(blocks > 0)


## level 0 to 1 is how many get up, for this long. The loudest reaction wins until it is over.
func excite(level: float, seconds: float) -> void:
	if level >= _excited:
		_excited = level
		_hold_s = seconds


## The mood between reactions.
func set_calm(level: float) -> void:
	_calm = level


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
	var now: float = _material.get_shader_parameter("excitement") if _material.get_shader_parameter("excitement") != null else 0.0
	_material.set_shader_parameter("excitement", move_toward(now, maxf(_calm, _excited), delta * 1.6))
	_material.set_shader_parameter("clock", _clock)
	_material.set_shader_parameter("wave_at", _wave)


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


static func _person(detailed: bool) -> ArrayMesh:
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
		rings: Array, sizes: Array, sides: int, part: int) -> void:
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
	for s in range(1, sides - 1):
		var last := first + (rings.size() - 1) * sides
		index.append_array([last, last + s, last + s + 1])
		index.append_array([first, first + s + 1, first + s])
