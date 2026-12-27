class_name JumpPlan
extends RefCounted
## Where the three jumping places are. The stadium's own plan decides; until it names a place, a stand-in is used and drawn.

const STAND_IN := {"LONG_JUMP": Vector3(-9.5, 0, -40), "HIGH_JUMP": Vector3(-30, 0, -50), "POLE_VAULT": Vector3(-9.5, 0, -40)}


static func has(place: String) -> bool:
	return (TrackPlan as Script).get_script_constant_map().has(place)


static func at(place: String) -> Transform3D:
	var known: Dictionary = (TrackPlan as Script).get_script_constant_map()
	return known[place] if known.has(place) else Transform3D(Basis(), STAND_IN[place])


static func material(colour: Color, rough := 0.85) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = rough
	return out


static func box(parent: Node3D, size: Vector3, centre: Vector3, colour: Color, solid := false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = material(colour)
	mesh.position = centre
	parent.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.position = centre
		body.add_child(shape)
		parent.add_child(body)
	return mesh
