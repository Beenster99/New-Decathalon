class_name Trackside
extends Node3D
## Things on and beside the track: kerb, numbers, finish arch, big screen, and the fixed parts of the field events.

const WHITE := Color(0.94, 0.94, 0.92)
const CORAL := Color(0.88, 0.40, 0.25)
const TEAL := Color(0.08, 0.32, 0.40)
const DARK := Color(0.09, 0.11, 0.15)

var board := BigScreen.new()
var _paint := MeshMaker.new()


func build() -> void:
	_kerb()
	_numbers()
	_arch()
	_screen()
	_mats()
	_throws()
	_paint.add_to(self, MeshMaker.painted(0.55))


## Something athletes and implements land on or hit.
func solid(size: Vector3, at: Vector3, friction := 0.8, bounce := 0.0, turn := Basis.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = friction
	body.physics_material_override.bounce = bounce
	body.transform = Transform3D(turn, at)
	body.add_child(shape)
	add_child(body)
	return body


func _kerb() -> void:
	var last := TrackPlan.on_track(-0.03, 0.0).origin
	const PIECES := 200
	for i in range(1, PIECES + 1):
		var now := TrackPlan.on_track(-0.03, -TrackPlan.LAP * i / PIECES).origin
		var along := (now - last).normalized()
		_paint.box(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), (now + last) / 2.0 + Vector3(0, 0.02, 0)), Vector3(now.distance_to(last) + 0.01, 0.06, 0.06), WHITE)
		last = now


func _numbers() -> void:
	for lane in range(1, TrackPlan.LANES + 1):
		_flat(str(lane), 1.0, Transform3D(Basis.IDENTITY, Vector3(TrackPlan.lane_x(lane), 0, 1.25)))
		_flat(str(lane), 1.0, Transform3D(Basis.IDENTITY, Vector3(TrackPlan.lane_x(lane), 0, TrackPlan.FINISH_Z + 1.4)))
		if lane > 1:
			var start := TrackPlan.on_lane(lane, 400.0)
			_flat(str(lane), 0.8, start.translated_local(Vector3(0, 0, 1.0)))
	for i in range(1, 10):
		# Wedges on the grass count off the straight.
		var at := Vector3(-TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0 - 1.1, 0, -i * 10.0)
		_paint.box(Transform3D(Basis(Vector3.RIGHT, -0.25), at + Vector3(0, 0.22, 0)), Vector3(0.95, 0.5, 0.10), TEAL)
		var text := _text(str(i * 10), 0.38, WHITE)
		text.transform = Transform3D(Basis(Vector3.RIGHT, -0.25), at + Vector3(0, 0.23, 0.056))


func _flat(text: String, height: float, at: Transform3D) -> void:
	var label := _text(text, height, WHITE)
	label.transform = at.translated_local(Vector3(0, 0.006, 0)) * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	label.shaded = true


func _text(text: String, height: float, colour: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 128
	label.pixel_size = height / 94.0    # capitals are about 94 pixels tall at this size
	label.outline_size = 0
	label.modulate = colour
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.double_sided = false
	add_child(label)
	return label


## The finish: a thin arch, leaning into the run, with a timing beam.
func _arch() -> void:
	var half := TrackPlan.LANES * TrackPlan.LANE_WIDTH / 2.0 + 0.95
	var z := TrackPlan.FINISH_Z - 0.6
	var before := Vector3.INF
	for i in 41:
		var angle := PI * i / 40.0
		var up := 5.6 * pow(sin(angle), 0.6) if i % 40 else 0.0
		var now := Vector3(-signf(cos(angle)) * pow(absf(cos(angle)), 0.6) * half, up, z - up * 0.10)
		if before != Vector3.INF:
			_paint.bar(before, now, 0.17, CORAL, 10, -1.0, false)
		before = now
	var beam := Vector3(0, 4.55, z - 0.45)
	_paint.box(Transform3D(Basis.IDENTITY, beam), Vector3(half * 1.50, 0.85, 0.16), DARK)
	for face: float in [1.0, -1.0]:
		var text := _text("FINISH", 0.5, Color(1.0, 0.93, 0.78))
		text.position = beam + Vector3(0, 0, 0.085 * face)
		text.rotation.y = 0.0 if face > 0.0 else PI
	for side: float in [-1.0, 1.0]:
		_paint.box(Transform3D(Basis.IDENTITY, Vector3(side * half, 0.15, z)), Vector3(0.6, 0.3, 0.9), DARK)
		_paint.bar(Vector3(side * (half - 0.05), 0, TrackPlan.FINISH_Z + 0.02), Vector3(side * (half - 0.05), 1.2, TrackPlan.FINISH_Z + 0.02), 0.05, WHITE)
		solid(Vector3(0.6, 3.0, 0.9), Vector3(side * half, 1.5, z))


func _screen() -> void:
	add_child(board)
	board.position = Vector3(TrackPlan.CENTRE_X, 14.6, TrackPlan.FINISH_Z - TrackPlan.WALL_RADIUS - 15.5)
	for x: float in [-9.0, 9.0]:
		_paint.bar(Vector3(TrackPlan.CENTRE_X + x, 0, board.position.z - 1.0), Vector3(TrackPlan.CENTRE_X + x * 0.8, 18.0, board.position.z - 0.9), 0.45, WHITE, 8)
	_paint.box(Transform3D(Basis.IDENTITY, board.position - Vector3(0, 0, 0.45)), Vector3(BigScreen.SIZE.x + 0.8, BigScreen.SIZE.y + 0.8, 0.8), DARK)
	_paint.box(Transform3D(Basis.IDENTITY, board.position + Vector3(0, BigScreen.SIZE.y / 2.0 + 0.7, -0.4)), Vector3(BigScreen.SIZE.x + 1.6, 0.35, 1.5), CORAL)


# Field events -----------------------------------------------------------------------------------------------------

## A landing mat with rounded edges. area is x and z in the event's own space, and top its height.
func _mat(event: Transform3D, area: Rect2, top: float, colour: Color, side_colour: Color) -> void:
	var middle := event * Vector3(area.get_center().x, 0, area.get_center().y)
	var size := Vector3(area.size.x, top, area.size.y)
	const EDGE := 0.07
	_paint.box(Transform3D(event.basis, middle + Vector3(0, (top - EDGE) / 2.0, 0)), size - Vector3(0, EDGE, 0), side_colour)
	_paint.box(Transform3D(event.basis, middle + Vector3(0, top - EDGE, 0)), Vector3(size.x - EDGE * 2.0, EDGE * 2.0, size.z - EDGE * 2.0), colour)
	for side: float in [-1.0, 1.0]:
		var x := side * (size.x / 2.0 - EDGE)
		var z := side * (size.z / 2.0 - EDGE)
		var y := Vector3(0, top - EDGE, 0)
		_paint.bar(middle + y + Vector3(x, 0, -size.z / 2.0 + EDGE), middle + y + Vector3(x, 0, size.z / 2.0 - EDGE), EDGE, WHITE, 8)
		_paint.bar(middle + y + Vector3(-size.x / 2.0 + EDGE, 0, z), middle + y + Vector3(size.x / 2.0 - EDGE, 0, z), EDGE, WHITE, 8)
	solid(size, middle + Vector3(0, top / 2.0, 0), 0.9)


func _mats() -> void:
	_mat(TrackPlan.HIGH_JUMP, TrackPlan.HIGH_JUMP_MAT, TrackPlan.HIGH_JUMP_MAT_TOP, CORAL, TEAL)
	_mat(TrackPlan.POLE_VAULT, TrackPlan.VAULT_MAT, TrackPlan.VAULT_MAT_TOP, CORAL, TEAL)
	for side: float in [-1.0, 1.0]:    # pieces beside the box
		_mat(TrackPlan.POLE_VAULT, Rect2(-3.0 if side < 0.0 else 0.75, -0.6, 2.25, 1.8), TrackPlan.VAULT_MAT_TOP, CORAL.lightened(0.12), TEAL)
	# The box slopes down to its back wall.
	var pv := TrackPlan.POLE_VAULT
	var low := -TrackPlan.VAULT_BOX_DEPTH
	var steel := Color(0.75, 0.77, 0.78)
	_paint.quad(pv * Vector3(-0.3, 0, 1), pv * Vector3(0.3, 0, 1), pv * Vector3(0.2, low, 0.08), pv * Vector3(-0.2, low, 0.08), steel)
	_paint.quad(pv * Vector3(-0.2, low, 0.08), pv * Vector3(0.2, low, 0.08), pv * Vector3(0.3, 0, 0), pv * Vector3(-0.3, 0, 0), steel.darkened(0.2))
	_paint.quad(pv * Vector3(-0.3, 0, 0), pv * Vector3(-0.3, 0, 1), pv * Vector3(-0.2, low, 0.08), pv * Vector3(-0.2, low, 0.08), steel.darkened(0.1))
	_paint.quad(pv * Vector3(0.3, 0, 1), pv * Vector3(0.3, 0, 0), pv * Vector3(0.2, low, 0.08), pv * Vector3(0.2, low, 0.08), steel.darkened(0.1))


func _throws() -> void:
	# Steel rims, a hand's breadth wide, level with the ground.
	for circle: Array in [[TrackPlan.SHOT_CIRCLE, TrackPlan.SHOT_RADIUS], [TrackPlan.DISCUS_CIRCLE, TrackPlan.DISCUS_RADIUS]]:
		for i in 48:
			var a := Vector3(cos(TAU * i / 48), 0, sin(TAU * i / 48))
			var b := Vector3(cos(TAU * (i + 1) / 48), 0, sin(TAU * (i + 1) / 48))
			var up := Vector3(0, 0.012, 0)
			_paint.quad(circle[0] + b * circle[1] + up, circle[0] + a * circle[1] + up, circle[0] + a * (circle[1] + 0.03) + up, circle[0] + b * (circle[1] + 0.03) + up, WHITE)
	# The shot's stop board follows the front of the circle.
	for i in 8:
		var angle := lerpf(-0.56, 0.56, (i + 0.5) / 8.0)
		var way := Vector3(sin(angle), 0, -cos(angle))
		_paint.box(Transform3D(Basis(Vector3.UP, -angle), TrackPlan.SHOT_CIRCLE + way * (TrackPlan.SHOT_RADIUS + 0.056) + Vector3(0, 0.05, 0)), Vector3(0.17, 0.10, 0.112), WHITE)
		if i % 2 == 0:
			solid(Vector3(0.34, 0.10, 0.112), TrackPlan.SHOT_CIRCLE + way * (TrackPlan.SHOT_RADIUS + 0.056) + Vector3(0, 0.05, 0), 0.8, 0.0, Basis(Vector3.UP, -angle))
	_cage()


## The discus cage, open towards the field.
func _cage() -> void:
	const HEIGHT := 6.0
	var corners: Array[Vector3] = [Vector3(-3.4, 0, -6.8), Vector3(-5, 0, -3), Vector3(-5, 0, 1.4), Vector3(-3.1, 0, 4.5), Vector3(0, 0, 5.3),
		Vector3(3.1, 0, 4.5), Vector3(5, 0, 1.4), Vector3(5, 0, -3), Vector3(3.4, 0, -6.8)]
	var net := MeshMaker.new()
	var along := 0.0
	for i in corners.size():
		var foot := TrackPlan.DISCUS_CIRCLE + corners[i]
		var top := foot + Vector3(0, HEIGHT, 0)
		_paint.bar(foot, top + Vector3(0, 0.25, 0), 0.055, WHITE, 8)
		_paint.box(Transform3D(Basis.IDENTITY, foot + Vector3(0, 0.06, 0)), Vector3(0.55, 0.12, 0.55), DARK)
		if i == 0:
			continue
		var last := TrackPlan.DISCUS_CIRCLE + corners[i - 1]
		var wide := last.distance_to(foot)
		# The net hangs in a slight curve.
		_paint.bar(last + Vector3(0, HEIGHT, 0), top, 0.03, WHITE, 5)
		net.quad(last + Vector3(0, 0.05, 0), foot + Vector3(0, 0.05, 0), top, last + Vector3(0, HEIGHT, 0), Color.WHITE,
			PackedVector2Array([Vector2(along, 0), Vector2(along + wide, 0), Vector2(along + wide, HEIGHT), Vector2(along, HEIGHT)]))
		along += wide
		var way := (foot - last).normalized()
		solid(Vector3(wide, HEIGHT, 0.06), (last + foot) / 2.0 + Vector3(0, HEIGHT / 2.0, 0), 0.9, 0.0, Basis(way, Vector3.UP, way.cross(Vector3.UP)))
	var material := ShaderMaterial.new()
	material.shader = load("res://stadium/shaders/net.gdshader")
	net.add_to(self, material, false)
