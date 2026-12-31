class_name JumpBar
extends Node3D
## Two uprights and the bar between them. The bar rests until the event says it was hit, and then Jolt drops it.
## The event decides every attempt by its own sums: nothing here is asked whether the bar fell.

const RISE_SPEED := 0.6         ## metres a second when the bar is moved to a new height
const BAR_RADIUS := 0.015
const SHOWN := 0.05             ## drawn thicker than it is, to be seen
const OBLIQUE := 0.27           ## seen from the side the bar points at us. Its near end is drawn this much to the left
                                ## for each metre, which opens it up to the eye
const BANDS := 5                ## on each half
const LAYER_EQUIPMENT := 4      ## physics layer 3
const COLLIDES_WITH := 1        ## the ground and the mats

var height := 0.0
var half_width := 2.0
var post_height := 2.7
var _bar: RigidBody3D
var _rest := Node3D.new()       ## at the height of the pegs
var _wanted := 0.0
var _shake := 0.0
var _down := false


func _init(half: float, high: float) -> void:
	half_width = half
	post_height = high
	add_child(_rest)
	_bar = RigidBody3D.new()
	_bar.mass = 2.0
	_bar.freeze = true
	_bar.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	_bar.collision_layer = LAYER_EQUIPMENT
	_bar.collision_mask = COLLIDES_WITH
	_bar.continuous_cd = true
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = BAR_RADIUS
	shape.shape.height = half * 2.0
	shape.rotation.z = PI / 2.0
	_bar.add_child(shape)
	add_child(_bar)
	Flat.of(self, _paint_plate, -60)
	var post := roundi(half * 20.0) + 2   # by their depth, so that whoever runs a curve passes on the right side of each
	Flat.of(self, _paint_post.bind(-1.0), -post)
	Flat.of(self, _paint_bar.bind(-1.0), -14)
	Flat.of(self, _paint_bar.bind(1.0), 14)
	Flat.of(self, _paint_post.bind(1.0), post)


## Back on its rests at this height. It slides there unless at_once is true.
func set_up(at_height: float, at_once := false) -> void:
	_wanted = at_height
	if at_once or height == 0.0:
		height = at_height
	_down = false
	_shake = 0.0
	_bar.freeze = true
	_bar.linear_velocity = Vector3.ZERO
	_bar.angular_velocity = Vector3.ZERO
	step(0.0)
	_bar.reset_physics_interpolation()
	if at_once:
		_rest.reset_physics_interpolation()


func step(delta: float) -> void:
	height = move_toward(height, _wanted, RISE_SPEED * delta)
	_shake = move_toward(_shake, 0.0, delta * 0.7)
	_rest.position.y = height
	if not _down:
		_bar.transform = Transform3D(Basis(Vector3.BACK, 0.02 * _shake * sin(_shake * 90.0)),
			Vector3(0, height - BAR_RADIUS + 0.012 * _shake * absf(sin(_shake * 70.0)), 0))


## Hit by a body moving at this speed, this far along from the middle.
func knock(speed: Vector3, at_x: float) -> void:
	if _down:
		return
	_down = true
	_bar.freeze = false
	_bar.linear_velocity = speed * 0.55 + Vector3(0, 0.5, 0)
	_bar.angular_velocity = Vector3(1.5, -at_x * 1.4, at_x * 1.1)


func brush() -> void:
	_shake = 1.0


func is_down() -> bool:
	return _down


func bar_height() -> float:
	return _bar.position.y


# --- The picture ---

## A place across the bar's line, opened up for the eye. y and z as they are.
func _seen(on: Flat, at: Vector3) -> Vector2:
	return on.at(at + Vector3(0, 0, at.x * OBLIQUE))


func _paint_post(on: Flat, side: float) -> void:
	var x := side * (half_width + 0.09)
	var foot := _seen(on, Vector3(x, 0, 0))
	var w := on.px(0.34)
	var h := on.px(0.09)
	JumpInk.shape(on, PackedVector2Array([foot + Vector2(-w, h), foot + Vector2(w, h), foot + Vector2(w * 0.55, -h), foot + Vector2(-w * 0.55, -h)]), FlatStyle.TEAL)
	JumpInk.straight(on, _seen(on, Vector3(x, 0.05, 0)), _seen(on, Vector3(x, post_height, 0)), 0.06, FlatStyle.LINE, 2 if side > 0.0 else 7)
	# A coral mark every half metre, and a coral top.
	for i in range(1, int(post_height / 0.5)):
		var y := i * 0.5
		on.draw_line(_seen(on, Vector3(x, y, 0)) - Vector2(on.px(0.03), 0), _seen(on, Vector3(x, y, 0)) + Vector2(on.px(0.03), 0), FlatStyle.CORAL, on.px(0.03), true)
	JumpInk.straight(on, _seen(on, Vector3(x, post_height - 0.12, 0)), _seen(on, Vector3(x, post_height, 0)), 0.075, FlatStyle.CORAL)
	# The peg that the bar lies on.
	var peg := _seen(on, Vector3(x, JumpInk.smooth(_rest).origin.y - 0.07, 0))
	JumpInk.straight(on, peg, _seen(on, Vector3(side * (half_width - 0.05), JumpInk.smooth(_rest).origin.y - 0.07, 0)), 0.045, FlatStyle.TEAL)


func _paint_bar(on: Flat, side: float) -> void:
	var lies := JumpInk.smooth(_bar)
	var points := PackedVector2Array()
	for i in BANDS + 1:
		points.append(_seen(on, lies * Vector3(side * half_width * i / BANDS, 0, 0)))
	on.draw_polyline(points, FlatStyle.INK, on.px(SHOWN + FlatStyle.CONTOUR_M * 1.6), true)
	on.draw_circle(points[-1], on.px(SHOWN / 2.0 + FlatStyle.CONTOUR_M * 0.8), FlatStyle.INK, true, -1.0, true)
	for i in BANDS:
		on.draw_line(points[i], points[i + 1], FlatStyle.SUN if i % 2 == 0 else FlatStyle.LINE, on.px(SHOWN), true)


## The height on a small board on the ground, on the far side of the run-up.
func _paint_plate(on: Flat) -> void:
	var foot := on.at(Vector3(-half_width - 1.2, 0, 2.4))
	var w := on.px(0.44)
	var h := on.px(0.23)
	var middle := foot - Vector2(0, on.px(0.42))
	JumpInk.straight(on, foot + Vector2(-w * 0.6, 0), middle + Vector2(-w * 0.4, 0), 0.04, FlatStyle.TEAL)
	JumpInk.straight(on, foot + Vector2(w * 0.6, 0), middle + Vector2(w * 0.4, 0), 0.04, FlatStyle.TEAL)
	JumpInk.shape(on, PackedVector2Array([middle + Vector2(-w, -h), middle + Vector2(w, -h * 0.94), middle + Vector2(w * 0.98, h), middle + Vector2(-w * 1.01, h * 0.96)]), FlatStyle.INK)
	JumpInk.words(on, "%.2f" % JumpInk.smooth(_rest).origin.y, middle, 0.3, FlatStyle.SUN, "strong")
