class_name Stadium
extends Node3D
## Stage 0 stand-in: a plain straight, grass, low walls and evening sun. Owned by the stadium thread from stage 1.

const LINE := 0.05


func _ready() -> void:
	var width := TrackPlan.LANES * TrackPlan.LANE_WIDTH
	_slab(Vector3(400, 0.4, 400), Vector3(0, -0.22, -50), Color(0.13, 0.3, 0.16))
	_slab(Vector3(width + 1.0, 0.1, 150), Vector3(0, -0.05, -55), Color(0.09, 0.3, 0.42))
	for i in TrackPlan.LANES + 1:
		_paint(Vector2(LINE, 135), Vector2((i - TrackPlan.LANES / 2.0) * TrackPlan.LANE_WIDTH, -55))
	for z: float in [0.0, -100.0]:
		_paint(Vector2(width, LINE if z == 0.0 else 0.12), Vector2(0, z))
	for i in range(1, 10):
		_board(Vector3(-width / 2 - 1.4, 0.45, -i * 10.0), str(i * 10))
	for i in TrackPlan.LANES:
		var number := _label(str(i + 1), 160, Vector3(TrackPlan.lane_x(i + 1), 0.012, 1.6))
		number.rotation_degrees.x = -90
	for side: float in [-1.0, 1.0]:
		_slab(Vector3(0.3, 3.2, 0.3), Vector3(side * (width / 2 + 0.5), 1.6, -100), Color(0.9, 0.9, 0.88))
		_slab(Vector3(0.4, 1.1, 170), Vector3(side * (width / 2 + 9), 0.55, -55), Color(0.93, 0.62, 0.2))
	_slab(Vector3(width + 1.3, 0.7, 0.3), Vector3(0, 3.4, -100), Color(0.93, 0.62, 0.2))
	_label("FINISH", 110, Vector3(0, 3.4, -99.83))
	_slab(Vector3(40, 9, 1), Vector3(0, 4.5, -140), Color(0.2, 0.24, 0.32))


func _slab(size: Vector3, at: Vector3, colour: Color) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = _material(colour)
	body.add_child(shape)
	body.add_child(mesh)
	body.position = at
	add_child(body)


func _paint(size: Vector2, at: Vector2) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = PlaneMesh.new()
	mesh.mesh.size = size
	mesh.material_override = _material(Color(0.95, 0.95, 0.95))
	mesh.position = Vector3(at.x, 0.008, at.y)
	add_child(mesh)


func _board(at: Vector3, text: String) -> void:
	_slab(Vector3(1.0, 0.7, 0.12), at, Color(0.95, 0.95, 0.93))
	var label := _label(text, 90, at + Vector3(0, 0, 0.07))
	label.modulate = Color(0.08, 0.12, 0.2)


func _label(text: String, size: int, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = 0
	label.position = at
	add_child(label)
	return label


static func _material(colour: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = 0.85
	return out
