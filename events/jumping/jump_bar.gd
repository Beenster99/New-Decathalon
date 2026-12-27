class_name JumpBar
extends Node3D
## Two uprights and the bar between them. The bar rests until the event says it was hit, and then Jolt drops it.
## The event decides every attempt by its own sums: nothing here is asked whether the bar fell.

const RISE_SPEED := 0.6         ## metres a second when the bar is moved to a new height
const BAR_RADIUS := 0.015
const BAR_SHOWN := 0.024         ## drawn a little thicker than it is, to be seen from the stands
const LAYER_EQUIPMENT := 4      ## physics layer 3
const COLLIDES_WITH := 1        ## the ground and the mats

var height := 0.0
var half_width := 2.0
var _bar: RigidBody3D
var _rests: Array[Node3D] = []
var _sign: Label3D
var _wanted := 0.0
var _shake := 0.0
var _down := false


func _init(half: float, post_height: float) -> void:
	half_width = half
	var white := JumpParts.material(Color(0.93, 0.94, 0.95), 0.4)
	var dark := JumpParts.material(Color(0.12, 0.14, 0.19), 0.6)
	var coral := JumpParts.material(Color(0.98, 0.33, 0.25), 0.45)
	for side: float in [-1.0, 1.0]:
		var x := side * (half + 0.09)
		JumpParts.box(self, Vector3(0.5, 0.05, 0.7), Vector3(x + side * 0.1, 0.025, 0), dark)
		JumpParts.rod(self, 0.035, post_height, Vector3(x, post_height / 2.0, 0), white)
		JumpParts.rod(self, 0.037, 0.12, Vector3(x, post_height - 0.06, 0), coral)
		var rest := Node3D.new()
		add_child(rest)
		_rests.append(rest)
		JumpParts.box(rest, Vector3(0.1, 0.1, 0.1), Vector3(x, -0.05, 0), dark)
		JumpParts.box(rest, Vector3(0.07, 0.012, 0.045), Vector3(side * (half - 0.015), -0.007, 0), dark)
	_sign = Label3D.new()
	_sign.font_size = 96
	_sign.pixel_size = 0.0028
	_sign.outline_size = 18
	_sign.modulate = Color(1.0, 0.86, 0.45)
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.position = Vector3(half + 0.5, 0.02, 0)
	_rests[1].add_child(_sign)
	_bar = RigidBody3D.new()
	var bright := JumpParts.material(Color(1.0, 0.36, 0.22), 0.5, 0.45)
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
	var bands := 9
	for i in bands:
		var piece := JumpParts.rod(_bar, BAR_SHOWN, half * 2.0 / bands, Vector3((i - (bands - 1) / 2.0) * half * 2.0 / bands, 0, 0), bright if i % 2 == 0 else white)
		piece.rotation.z = PI / 2.0
	add_child(_bar)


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


func step(delta: float) -> void:
	height = move_toward(height, _wanted, RISE_SPEED * delta)
	_shake = move_toward(_shake, 0.0, delta * 0.7)
	for rest in _rests:
		rest.position.y = height - BAR_RADIUS * 2.0
	_sign.text = "%.2f" % height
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
