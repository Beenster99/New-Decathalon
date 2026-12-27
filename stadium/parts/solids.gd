class_name Solids
extends Node3D
## What athletes and implements stand on, land on or hit. None of it is seen: Jolt uses it, and Ground draws the same shapes.

## The discus cage, open towards the field, as x and z from the middle of the circle.
const CAGE: Array[Vector3] = [Vector3(-3.4, 0, -6.8), Vector3(-5, 0, -3), Vector3(-5, 0, 1.4), Vector3(-3.1, 0, 4.5), Vector3(0, 0, 5.3),
	Vector3(3.1, 0, 4.5), Vector3(5, 0, 1.4), Vector3(5, 0, -3), Vector3(3.4, 0, -6.8)]
const CAGE_HEIGHT := 6.0
## The vault mat has two pieces more, beside the box.
const VAULT_SIDES: Array[Rect2] = [Rect2(-3.0, -0.6, 2.25, 1.8), Rect2(0.75, -0.6, 2.25, 1.8)]
const STOP_BOARD_DEGREES := 33.0     ## to each side
const STOP_BOARD_M := 0.112


func _ready() -> void:
	var middle := Vector3(TrackPlan.CENTRE_X, -0.5, (TrackPlan.FINISH_Z + TrackPlan.SOUTH_Z) / 2.0)
	solid(Vector3(400, 1, 400), middle, 1.0)
	_mat(TrackPlan.HIGH_JUMP, TrackPlan.HIGH_JUMP_MAT, TrackPlan.HIGH_JUMP_MAT_TOP)
	for mat: Rect2 in [TrackPlan.VAULT_MAT] + VAULT_SIDES:
		_mat(TrackPlan.POLE_VAULT, mat, TrackPlan.VAULT_MAT_TOP)
	for i in 7:
		var angle := deg_to_rad(lerpf(-STOP_BOARD_DEGREES, STOP_BOARD_DEGREES, i / 6.0))
		var way := Vector3(sin(angle), 0, -cos(angle)) * (TrackPlan.SHOT_RADIUS + STOP_BOARD_M / 2.0)
		solid(Vector3(0.24, 0.10, STOP_BOARD_M), TrackPlan.SHOT_CIRCLE + way + Vector3(0, 0.05, 0), 0.8, Basis(Vector3.UP, -angle))
	for i in CAGE.size() - 1:
		_wall(TrackPlan.DISCUS_CIRCLE + CAGE[i], TrackPlan.DISCUS_CIRCLE + CAGE[i + 1], CAGE_HEIGHT, 0.06)
	# The wall in front of the stands: two half circles and the straights between them.
	const PIECES := 24
	var last := Vector3.INF
	for i in PIECES * 2 + 3:
		var south := i > PIECES
		var angle := PI * (i - (1 if south else 0)) / PIECES
		var here := Vector3(TrackPlan.CENTRE_X + cos(angle) * TrackPlan.WALL_RADIUS, 0,
			(TrackPlan.SOUTH_Z if south else TrackPlan.FINISH_Z) - sin(angle) * TrackPlan.WALL_RADIUS)
		if i == PIECES * 2 + 2:
			here = Vector3(TrackPlan.CENTRE_X + TrackPlan.WALL_RADIUS, 0, TrackPlan.FINISH_Z)
		if last != Vector3.INF:
			_wall(last, here, 4.0, 0.3)
		last = here


func solid(size: Vector3, at: Vector3, friction := 0.8, turn := Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = friction
	body.transform = Transform3D(turn, at)
	body.add_child(shape)
	add_child(body)


func _mat(place: Transform3D, rect: Rect2, top: float) -> void:
	var middle := rect.get_center()
	solid(Vector3(rect.size.x, top, rect.size.y), place * Vector3(middle.x, top / 2.0, middle.y), 0.9)


func _wall(a: Vector3, b: Vector3, high: float, thick: float) -> void:
	var way := (b - a).normalized()
	solid(Vector3(a.distance_to(b) + 0.05, high, thick), (a + b) / 2.0 + Vector3(0, high / 2.0, 0), 0.8, Basis(way, Vector3.UP, way.cross(Vector3.UP)))
