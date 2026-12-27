class_name Scenery
extends Node3D
## What shows over the low ends of the bowl: a harbour town on green hills, trees around the ground, and the sea.

const MIDDLE := Vector3(TrackPlan.CENTRE_X, 0, (TrackPlan.FINISH_Z + TrackPlan.SOUTH_Z) / 2.0)

var material := ShaderMaterial.new()
var _noise := FastNoiseLite.new()


func build() -> void:
	material.shader = load("res://stadium/shaders/scenery.gdshader")
	material.set_shader_parameter("detail", load("res://stadium/textures/ground.png"))
	_noise.seed = 7
	_noise.frequency = 0.0021
	_noise.fractal_octaves = 4
	_hills()
	_sea()
	_town()
	_trees()
	for node: VisualInstance3D in get_children():
		node.layers = Daylight.OUTSIDE


## Height of the land. Flat around the stadium, rising inland, falling to the sea in the west.
func height(x: float, z: float) -> float:
	var out := Vector2(x - MIDDLE.x, z - MIDDLE.z)
	var far := out.length()
	var inland := smoothstep(-0.75, -0.25, out.x / maxf(far, 1.0))
	var rise := smoothstep(170.0, 900.0, far)
	var hill := (0.35 + 0.75 * (_noise.get_noise_2d(x, z) + 0.45)) * 210.0 * rise + 60.0 * smoothstep(900.0, 2400.0, far)
	return lerpf(-14.0 * smoothstep(200.0, 330.0, far), hill, inland) - 0.35


func _hills() -> void:
	var land := MeshMaker.new()
	const ROUND := 144
	var rings := [60.0, 110, 150, 190, 240, 300, 370, 450, 540, 640, 760, 900, 1080, 1300, 1600, 2000, 2500]
	for r in rings.size() - 1:
		for i in ROUND:
			var p: Array[Vector3] = []
			var n := PackedVector3Array()
			for corner: Array in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
				var angle: float = TAU * corner[1] / ROUND
				var at := MIDDLE + Vector3(cos(angle), 0, -sin(angle)) * float(rings[corner[0]])
				p.append(Vector3(at.x, height(at.x, at.z), at.z))
				var e := 6.0
				n.append(Vector3(height(at.x - e, at.z) - height(at.x + e, at.z), 2.0 * e, height(at.x, at.z - e) - height(at.x, at.z + e)).normalized())
			var tone := _noise.get_noise_2d(p[0].x * 3.0 + 900.0, p[0].z * 3.0)
			var colour := Color(0.24, 0.33, 0.15).lerp(Color(0.13, 0.22, 0.12), smoothstep(-0.12, 0.10, tone))
			colour = colour.lerp(Color(0.46, 0.42, 0.24), smoothstep(0.14, 0.30, tone))
			var u := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
			land.quad(p[0], p[3], p[2], p[1], colour, u, u, PackedVector3Array([n[0], n[3], n[2], n[1]]))
	land.add_to(self, material, false)


func _sea() -> void:
	var water := MeshInstance3D.new()
	water.mesh = PlaneMesh.new()
	water.mesh.size = Vector2(3000, 5000)
	water.position = MIDDLE + Vector3(-1650, -6, 0)
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.08, 0.22, 0.30)
	blue.roughness = 0.12
	water.material_override = blue
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _town() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 21
	var houses := MeshMaker.new()
	var walls: Array[Color] = [Color("d9d2c2"), Color("cfae8c"), Color("d8c7a8"), Color("b9c4c4"), Color("cf9d86"), Color("e0dccf")]
	for i in 620:
		# Thickest beyond the finish, thinning out to both sides.
		var angle := deg_to_rad(90.0 + random.randfn(0.0, 40.0))
		var far := 215.0 + absf(random.randfn(0.0, 190.0))
		var at := MIDDLE + Vector3(cos(angle), 0, -sin(angle)) * far
		at.y = height(at.x, at.z)
		if at.y < -1.0:
			continue
		var size := Vector3(random.randf_range(8, 15), random.randf_range(5, 10), random.randf_range(7, 10))
		var turn := Basis(Vector3.UP, angle + PI / 2.0 + random.randf_range(-0.35, 0.35) + (PI / 2.0 if random.randf() < 0.3 else 0.0))
		var wall: Color = walls[random.randi() % walls.size()]
		var place := Transform3D(turn, at + Vector3(0, size.y / 2.0 - 2.0, 0))
		houses.box(place, size, wall.srgb_to_linear())
		var h := size / 2.0
		var peak := size.z * random.randf_range(0.28, 0.45)
		var roof := Color("9c4a32").lerp(Color("6d3b33"), random.randf()).srgb_to_linear()
		var e := 0.5
		var a := place * Vector3(-h.x - e, h.y, h.z + e)
		var b := place * Vector3(h.x + e, h.y, h.z + e)
		var c := place * Vector3(h.x + e, h.y, -h.z - e)
		var d := place * Vector3(-h.x - e, h.y, -h.z - e)
		var r0 := place * Vector3(-h.x - e, h.y + peak, 0)
		var r1 := place * Vector3(h.x + e, h.y + peak, 0)
		houses.quad(a, b, r1, r0, roof)
		houses.quad(c, d, r0, r1, roof)
		houses.quad(b, c, r1, r1, wall.srgb_to_linear())
		houses.quad(d, a, r0, r0, wall.srgb_to_linear())
		for w in range(-1, 2):    # windows on both long sides
			for side: float in [-1.0, 1.0]:
				houses.box(Transform3D(turn, place * Vector3(w * size.x * 0.28, h.y * 0.35, side * h.z)), Vector3(1.1, 1.5, 0.15), Color(0.03, 0.04, 0.05, 0.0 if random.randf() < 0.45 else 0.97))
	houses.add_to(self, material, false)


func _trees() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 5
	var places: Array[Transform3D] = []
	for i in 2600:
		var angle := random.randf() * TAU
		var far := 128.0 + absf(random.randfn(0.0, 1.0)) * (60.0 if i < 900 else 420.0)
		var at := MIDDLE + Vector3(cos(angle), 0, -sin(angle)) * far
		var along := absf(at.x - MIDDLE.x)
		if along > 60.0 and absf(at.z - MIDDLE.z) < 90.0 and far < 150.0:
			continue
		at.y = height(at.x, at.z)
		if at.y < -2.0:
			continue
		var size := random.randf_range(0.7, 1.35)
		places.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(size, size * random.randf_range(0.9, 1.35), size)), at))
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.use_colors = true
	trees.mesh = _tree()
	trees.instance_count = places.size()
	for i in places.size():
		trees.set_instance_transform(i, places[i])
		var tone := random.randf()
		trees.set_instance_color(i, Color(lerpf(0.75, 1.35, tone), lerpf(0.85, 1.15, random.randf()), lerpf(0.7, 1.0, tone)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = trees
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## A trunk and a few lumpy clouds of leaves, darker underneath.
static func _tree() -> ArrayMesh:
	var tree := MeshMaker.new()
	tree.bar(Vector3(0, -1, 0), Vector3(0, 4, 0), 0.32, Color(0.10, 0.07, 0.05), 5, 0.2)
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for lump: Array in [[Vector3(0, 6.4, 0), 2.9], [Vector3(1.7, 5.0, 0.6), 2.1], [Vector3(-1.5, 5.2, -0.9), 2.2], [Vector3(0.1, 4.8, 1.7), 1.9]]:
		const SIDES := 8
		const RINGS := 5
		var points := {}
		for r in RINGS + 1:
			for s in SIDES:
				var up := PI * r / RINGS
				var angle := TAU * s / SIDES
				var way := Vector3(sin(up) * cos(angle), -cos(up), sin(up) * sin(angle))
				var bump := random.randf_range(0.82, 1.14) if r > 0 and r < RINGS else 1.0
				points[Vector2i(r, s)] = [lump[0] + way * lump[1] * bump, way]
		for r in RINGS:
			for s in SIDES:
				var a: Array = points[Vector2i(r, s)]
				var b: Array = points[Vector2i(r, (s + 1) % SIDES)]
				var c: Array = points[Vector2i(r + 1, (s + 1) % SIDES)]
				var d: Array = points[Vector2i(r + 1, s)]
				var colour := Color(0.055, 0.105, 0.04).lerp(Color(0.13, 0.20, 0.07), (r + 0.5) / RINGS)
				var u := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
				tree.quad(b[0], a[0], d[0], c[0], colour, u, u, PackedVector3Array([b[1], a[1], d[1], c[1]]))
	return tree.mesh()
