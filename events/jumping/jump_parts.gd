class_name JumpParts
extends RefCounted
## Small builders for what the jumping events draw themselves.


static func material(colour: Color, rough := 0.85, glow := 0.0) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = rough
	if glow > 0.0:
		out.emission_enabled = true
		out.emission = colour
		out.emission_energy_multiplier = glow
	return out


static func box(parent: Node3D, size: Vector3, centre: Vector3, look: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _put(parent, mesh, centre, look)


static func rod(parent: Node3D, radius: float, length: float, centre: Vector3, look: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 1
	return _put(parent, mesh, centre, look)


static func _put(parent: Node3D, mesh: Mesh, centre: Vector3, look: Material) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = look
	out.position = centre
	parent.add_child(out)
	return out
