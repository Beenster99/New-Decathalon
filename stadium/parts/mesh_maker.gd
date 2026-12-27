class_name MeshMaker
extends RefCounted
## Collects flat pieces and turns them into one mesh. Corners go anticlockwise as seen from the front.

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _colours := PackedColorArray()
var _index := PackedInt32Array()


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour := Color.WHITE,
		uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]),
		uv2 := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]),
		normals := PackedVector3Array()) -> void:
	var first := _points.size()
	_points.append_array([a, b, c, d])
	if normals.is_empty():
		var flat := (c - a).cross(d - b).normalized()
		_normals.append_array([flat, flat, flat, flat])
	else:
		_normals.append_array(normals)
	_uv.append_array(uv)
	_uv2.append_array(uv2)
	_colours.append_array([colour, colour, colour, colour])
	_index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])


func box(at: Transform3D, size: Vector3, colour := Color.WHITE) -> void:
	var h := size / 2.0
	var p: Array[Vector3] = []
	for i in 8:
		p.append(at * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for face: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
		quad(p[face[0]], p[face[1]], p[face[2]], p[face[3]], colour)


## A round bar from one point to another. sides 6 is enough for anything thinner than an arm.
func bar(from: Vector3, to: Vector3, radius: float, colour := Color.WHITE, sides := 6, end_radius := -1.0, closed := true) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(along)
	var r2 := radius if end_radius < 0.0 else end_radius
	for i in sides:
		var a := side * cos(TAU * i / sides) + up * sin(TAU * i / sides)
		var b := side * cos(TAU * (i + 1) / sides) + up * sin(TAU * (i + 1) / sides)
		quad(from + a * radius, from + b * radius, to + b * r2, to + a * r2, colour,
			PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]),
			PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]), PackedVector3Array([a, b, b, a]))
		if closed:
			quad(to, to + a * r2, to + b * r2, to, colour)


func is_empty() -> bool:
	return _points.is_empty()


func mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_COLOR] = _colours
	arrays[Mesh.ARRAY_INDEX] = _index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


func add_to(parent: Node3D, material: Material, shadows := true) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh()
	out.material_override = material
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(out)
	return out


## A plain material that takes its colour from the pieces.
static func painted(roughness := 0.8, metal := 0.0, both_sides := false) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.vertex_color_use_as_albedo = true
	out.vertex_color_is_srgb = true
	out.roughness = roughness
	out.metallic = metal
	if both_sides:
		out.cull_mode = BaseMaterial3D.CULL_DISABLED
	return out
