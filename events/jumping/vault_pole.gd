class_name VaultPole
extends Node3D
## The pole, from its foot to the top hand and a little beyond. It keeps its length, so it bows when its ends are pushed
## together. The middle bows towards the pit, as it does when the lower hand pushes. Its joints are nodes, so that a replay
## can put them back.

const PIECES := 16
const PAST_HAND := 0.14
const BROAD := 0.05

var _joints: Array[Node3D] = []


func _init() -> void:
	for i in PIECES + 1:
		var joint := Node3D.new()
		add_child(joint)
		_joints.append(joint)
	Flat.of(self, _paint, -2)


func draw(foot: Vector3, hand: Vector3, length: float) -> void:
	var line := hand - foot
	var chord := line.length()
	var along := line / maxf(chord, 0.001)
	var bow := 2.0 * chord / PI * sqrt(maxf(length / maxf(chord, 0.001) - 1.0, 0.0))
	var out := Vector3(0, along.z, -along.y).normalized()
	var last := foot
	for i in PIECES + 1:
		var share := float(i) / PIECES
		var next := foot + along * share * chord + out * bow * sin(share * PI)
		if i == PIECES:
			next += (next - last).normalized() * PAST_HAND
		JumpInk.put(_joints[i], Transform3D(Basis(), next))
		last = next


func _paint(on: Flat) -> void:
	var points := PackedVector2Array()
	for joint in _joints:
		points.append(on.at(JumpInk.smooth(joint).origin))
	JumpInk.rod(on, points, BROAD, FlatStyle.SUN)
	# Tape where the hands go, and a rubber foot.
	JumpInk.rod(on, points.slice(PIECES - 3), BROAD, FlatStyle.INK.lerp(FlatStyle.TEAL, 0.25))
	on.draw_circle(points[0], on.px(0.045), FlatStyle.INK, true, -1.0, true)
