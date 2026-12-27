class_name VaultPole
extends Node3D
## The pole, drawn from its foot to the top hand and a little beyond. It keeps its length, so it bows when its ends are
## pushed together. The middle bows towards the pit, as it does when the lower hand pushes.

const PIECES := 14
const PAST_HAND := 0.12

var _pieces: Array[MeshInstance3D] = []


func _init() -> void:
	var body := JumpParts.material(Color(0.95, 0.75, 0.2), 0.35)
	var grip := JumpParts.material(Color(0.1, 0.11, 0.14), 0.9)
	for i in PIECES:
		_pieces.append(JumpParts.rod(self, 0.028, 1.0, Vector3.ZERO, grip if i >= PIECES - 3 else body))


func draw(foot: Vector3, hand: Vector3, length: float) -> void:
	var line := hand - foot
	var chord := line.length()
	var along := line / maxf(chord, 0.001)
	var bow := 2.0 * chord / PI * sqrt(maxf(length / maxf(chord, 0.001) - 1.0, 0.0))
	var out := Vector3(-0.35, along.z, -along.y).normalized()
	var last := foot
	for i in PIECES:
		var share := float(i + 1) / PIECES
		var next := foot + along * share * chord + out * bow * sin(share * PI)
		if i == PIECES - 1:
			next += (next - last).normalized() * PAST_HAND
		var step := next - last
		var up := step.normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
		_pieces[i].transform = Transform3D(Basis(side, up * (step.length() + 0.01), side.cross(up)), (last + next) / 2.0)
		last = next
