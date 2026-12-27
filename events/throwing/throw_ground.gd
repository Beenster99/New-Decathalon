class_name ThrowGround
extends Node3D
## The landing side of a throw: sector lines, distance arcs, marker flags, and the measuring itself. Circles and runways
## belong to the stadium. This node stands in the middle of the circle, or on the javelin line, and throws go to -Z.

const WHITE := Color(0.96, 0.96, 0.94)
const GOLD := Color(1.0, 0.76, 0.2)
## Used until TrackPlan has a constant of the same name.
const PLACES := {
	"SHOT_CIRCLE": Vector3(-24, 0, -8), "DISCUS_CIRCLE": Vector3(-52, 0, -4), "JAVELIN_LINE": Vector3(-41.4, 0, -12)}

var apex := Vector3.ZERO        ## where the sector lines meet
var radius := 1.0               ## marks count from this far in front of the apex
var half_angle := 17.46         ## degrees
var _flags := {}
var _lead_arc := MeshInstance3D.new()
var _lead_label: Label3D


static func place(constant: String) -> Vector3:
	return (load("res://stadium/track_plan.gd") as Script).get_script_constant_map().get(constant, PLACES[constant])


## An arc every so many metres, and a number on some of them, counted back from the last.
func build(first_arc: int, last_arc: int, every: int, number_every: int) -> void:
	for side: float in [-1.0, 1.0]:
		var from := spot(0.0, side * half_angle)
		var to := spot(last_arc + every * 0.6, side * half_angle)
		var line := MeshInstance3D.new()
		line.mesh = PlaneMesh.new()
		line.mesh.size = Vector2(0.06 + last_arc * 0.0007, from.distance_to(to))
		line.material_override = _paint(WHITE)
		line.position = (from + to) / 2.0 + Vector3(0, 0.02, 0)
		line.rotation.y = -deg_to_rad(side * half_angle)
		add_child(line)
	for metres in range(first_arc, last_arc + 1, every):
		var numbered := (last_arc - metres) % number_every == 0
		# Seen from the circle, numbers along one line would hide each other, so each stands further out than the last,
		# at the end of its own arc, and is as much larger as it is further away.
		var out := half_angle + 2.5 + 4.2 * (metres - first_arc) / float(number_every) if numbered else half_angle
		var arc := MeshInstance3D.new()
		arc.mesh = _arc(metres, 0.03 + metres * 0.003, half_angle)
		arc.material_override = _paint(Color(WHITE, 0.75))
		add_child(arc)
		if not numbered:
			continue
		for side: float in [-1.0, 1.0]:
			var stem := MeshInstance3D.new()
			stem.mesh = _arc(metres, 0.03 + metres * 0.0008, side * out, side * half_angle)
			stem.material_override = _paint(Color(WHITE, 0.35))
			add_child(stem)
			var tall := (metres + radius + 5.0) * 0.03
			var label := _text(str(metres), tall / 96.0, WHITE)
			label.position = spot(metres, side * (out + 1.0)) + Vector3(0, tall * 0.55, 0)
			add_child(label)
	_lead_arc.material_override = _paint(GOLD)
	add_child(_lead_arc)
	_lead_label = _text("", 0.0032 + last_arc * 0.00008, GOLD)
	add_child(_lead_label)


## The place on the ground for a mark, at this many degrees to the right.
func spot(mark: float, side: float) -> Vector3:
	var a := deg_to_rad(side)
	return apex + Vector3(sin(a), 0, -cos(a)) * (mark + radius)


func measure(land: Vector3) -> float:
	return maxf(Vector2(land.x - apex.x, land.z - apex.z).length() - radius, 0.0)


func side_of(land: Vector3) -> float:
	return rad_to_deg(atan2(land.x - apex.x, -(land.z - apex.z)))


func is_inside(land: Vector3) -> bool:
	return absf(side_of(land)) < half_angle


## A thrower's best so far. The local player's flag is taller and carries the distance.
func set_flag(entrant_id: int, land: Vector3, colour: Color, text := "") -> void:
	if not _flags.has(entrant_id):
		var flag := Node3D.new()
		var tall := 1.5 if text != "" else 0.75
		var pole := MeshInstance3D.new()
		pole.mesh = CylinderMesh.new()
		pole.mesh.top_radius = 0.015
		pole.mesh.bottom_radius = 0.015
		pole.mesh.height = tall
		pole.material_override = _paint(WHITE)
		pole.position.y = tall / 2.0
		flag.add_child(pole)
		var cloth := MeshInstance3D.new()
		cloth.mesh = PrismMesh.new()
		cloth.mesh.size = Vector3(0.24, 0.38, 0.015) * (1.3 if text != "" else 1.0)
		cloth.rotation.z = -PI / 2
		cloth.position = Vector3(cloth.mesh.size.y / 2.0, tall - cloth.mesh.size.x / 2.0, 0)
		cloth.material_override = _paint(colour)
		flag.add_child(cloth)
		var label := _text("", 0.0035, WHITE)
		label.name = "Text"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = tall + 0.2
		flag.add_child(label)
		add_child(flag)
		_flags[entrant_id] = flag
	_flags[entrant_id].position = Vector3(land.x, 0, land.z)
	_flags[entrant_id].get_node("Text").text = text


func set_lead(mark: float, text: String) -> void:
	_lead_arc.mesh = _arc(mark, 0.06 + mark * 0.0035, half_angle)
	_lead_arc.position.y = 0.01
	_lead_label.text = text
	_lead_label.position = spot(mark, -half_angle * 0.6) + Vector3(0, 0.3, -0.1)


func _arc(mark: float, wide: float, right: float, left := -right) -> ArrayMesh:
	var strip := PackedVector3Array()
	for i in 41:
		var side := lerpf(left, right, i / 40.0)
		strip.append(spot(mark - wide / 2.0, side) + Vector3(0, 0.02, 0))
		strip.append(spot(mark + wide / 2.0, side) + Vector3(0, 0.02, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = strip
	var normals := PackedVector3Array()
	normals.resize(strip.size())
	normals.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = normals
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return out


static func _text(text: String, pixel: float, colour: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.outline_size = 18
	label.outline_modulate = Color(0.04, 0.07, 0.1, 0.85)
	label.pixel_size = pixel
	label.modulate = colour
	return label


static func _paint(colour: Color) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = colour
	out.roughness = 0.9
	out.cull_mode = BaseMaterial3D.CULL_DISABLED
	if colour.a < 1.0:
		out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return out
