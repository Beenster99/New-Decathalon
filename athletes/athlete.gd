class_name Athlete
extends Node3D
## Stage 0 stand-in: a plain jointed figure. Owned by the athletes thread from stage 1, which keeps pose() and set_look().
## The origin is on the ground between the feet, and the figure faces -Z.

const STRIDE_M := 4.4        ## metres for a left and a right step at full speed

var _kit := StandardMaterial3D.new()
var _skin := StandardMaterial3D.new()
var _hips := Node3D.new()
var _chest := Node3D.new()
var _joints := {}


func _ready() -> void:
	set_look({})
	_hips.position.y = 0.95
	add_child(_hips)
	_hips.add_child(_chest)
	_limb(_chest, 0.155, 0.62, Vector3(0, 0.3, 0), _kit)
	var head := MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.115
	head.mesh.height = 0.27
	head.material_override = _skin
	head.position.y = 0.76
	_chest.add_child(head)
	for side: String in ["l", "r"]:
		var s := -1.0 if side == "l" else 1.0
		var hip := _joint(_hips, "hip_" + side, Vector3(s * 0.1, 0, 0))
		_limb(hip, 0.08, 0.5, Vector3(0, -0.23, 0), _kit)
		var knee := _joint(hip, "knee_" + side, Vector3(0, -0.46, 0))
		_limb(knee, 0.055, 0.5, Vector3(0, -0.22, 0), _skin)
		_limb(knee, 0.045, 0.24, Vector3(0, -0.45, -0.06), _kit).rotation.x = PI / 2
		var shoulder := _joint(_chest, "shoulder_" + side, Vector3(s * 0.2, 0.52, 0))
		_limb(shoulder, 0.05, 0.34, Vector3(0, -0.14, 0), _skin)
		var elbow := _joint(shoulder, "elbow_" + side, Vector3(0, -0.29, 0))
		_limb(elbow, 0.04, 0.32, Vector3(0, -0.13, 0), _skin)


## Colours for now: {skin: Color, kit: Color}. More keys come with the finished athlete; unknown ones are ignored.
func set_look(look: Dictionary) -> void:
	_kit.albedo_color = look.get("kit", Color(0.95, 0.35, 0.16))
	_skin.albedo_color = look.get("skin", Color(0.55, 0.36, 0.25))


## move is "stand", "set" or "run" today; every event thread adds its own names to INTERFACES.md.
## progress is what drives the movement, for a run the metres covered, so that every computer draws the same step.
func pose(move: StringName, progress: float, speed: float) -> void:
	if not is_node_ready():
		await ready
	match move:
		&"run":
			var effort := clampf(speed / 11.0, 0.0, 1.0)
			var phase := progress / lerpf(1.6, STRIDE_M, effort) * TAU
			_hips.position.y = 0.95 + 0.035 * effort * absf(sin(phase))
			_hips.rotation.x = 0.0
			_chest.rotation = Vector3(lerpf(-0.45, -0.1, effort), 0.12 * sin(phase), 0)
			for side: String in ["l", "r"]:
				var p := phase + (PI if side == "r" else 0.0)
				var swing := sin(p)
				_turn("hip_" + side, lerpf(0.3, 0.85, effort) * swing + 0.2 * effort)
				_turn("knee_" + side, -(0.25 + lerpf(0.5, 1.5, effort) * maxf(0.0, cos(p))))
				_turn("shoulder_" + side, -lerpf(0.4, 0.95, effort) * swing)
				_turn("elbow_" + side, 1.5)
		&"set":
			_hips.position.y = 0.78
			_chest.rotation = Vector3(-1.45, 0, 0)
			_turn("hip_l", 1.05)
			_turn("knee_l", -1.35)
			_turn("hip_r", 0.1)
			_turn("knee_r", -0.95)
			for side: String in ["l", "r"]:
				_turn("shoulder_" + side, 1.5)
				_turn("elbow_" + side, 0.05)
		_:
			_hips.position.y = 0.95
			_chest.rotation = Vector3.ZERO
			for joint: String in _joints:
				_turn(joint, 0.12 if joint.begins_with("elbow") else 0.0)


func _turn(joint: String, angle: float) -> void:
	_joints[joint].rotation.x = angle


func _joint(parent: Node3D, joint_name: String, at: Vector3) -> Node3D:
	var out := Node3D.new()
	out.position = at
	parent.add_child(out)
	_joints[joint_name] = out
	return out


func _limb(parent: Node3D, radius: float, length: float, at: Vector3, material: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = CapsuleMesh.new()
	out.mesh.radius = radius
	out.mesh.height = length
	out.material_override = material
	out.position = at
	parent.add_child(out)
	return out
