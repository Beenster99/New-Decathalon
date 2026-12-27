class_name ThrowGround
extends Node3D
## The landing side of a throw: the measuring, the marker flags and the best line. The stadium draws circles, runway, cage,
## sector lines and distances. This node stands in the middle of the circle, or on the javelin line, and throws go to -Z.

const BELOW_ALL := -1200           ## painted on the grass, so under everything that stands on it

var apex := Vector3.ZERO           ## where the sector lines meet
var radius := 1.0                  ## marks count from this far in front of the apex
var half_angle := 17.46            ## degrees
var _flags := {}                   # entrant id -> Node3D
var _lead := 0.0
var _lead_text := ""


static func place(constant: String) -> Vector3:
	return (TrackPlan as Script).get_script_constant_map()[constant]


func _ready() -> void:
	Flat.of(self, _paint_lead, BELOW_ALL)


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
func set_flag(entrant_id: int, land: Vector3, colour: Color, nation: String, text := "") -> void:
	var old: Node3D = _flags.get(entrant_id)
	if old != null:
		old.queue_free()
	var path := "res://athletes/flags/%s.png" % nation
	var picture: Texture2D = load(path) if nation != "" and ResourceLoader.exists(path) else null
	var flag := Node3D.new()
	flag.position = Vector3(land.x, 0, land.z)
	add_child(flag)
	Flat.of(flag, ThrowInk.flag.bind(picture, colour, text), 1 if text != "" else 0)
	_flags[entrant_id] = flag


func set_lead(mark: float, text: String) -> void:
	_lead = mark
	_lead_text = text


func _paint_lead(on: Flat) -> void:
	if _lead <= 0.0:
		return
	var points := PackedVector2Array()
	for i in 25:
		points.append(on.at(spot(_lead, lerpf(-half_angle, half_angle, i / 24.0))))
	var broad := clampf(on.px(0.1), 5.0, 12.0)
	on.draw_polyline(points, FlatStyle.INK, broad + 4.0, true)
	on.draw_polyline(points, FlatStyle.SUN, broad, true)
	# Beside whichever part of the line is low on the picture, under the flags.
	var spot_for := points[0]
	for point in points:
		if absf(point.y - 930.0) < absf(spot_for.y - 930.0):
			spot_for = point
	ThrowInk.words(on, _lead_text, spot_for + Vector2(100, 12), 38.0, FlatStyle.SUN)
