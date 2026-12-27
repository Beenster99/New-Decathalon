class_name LongJump
extends JumpEvent
## Sprint, press and hold at the board, let go at the right angle, then press again to throw the heels forward.
## In the event's own space the foul line is z = 0 and the sand lies towards -Z.

const ATTEMPTS := 3
const START_ANGLE := 0.10        ## radians, for a tap
const ANGLE_RATE := 1.55         ## radians gained in a second of holding
const FREE_SPEED := 3.2          ## take-off speed is this much, and a share of the run-up, less the cost of a steep angle
const KEPT_SPEED := 0.64
const STEEP_COST := 0.7
const HIPS_UP := 1.12
const HIPS_DOWN := 0.5
const REACH := Vector2(0.42, 0.75)   ## heels ahead of the hips: with no second press, and with a perfect one
const REACH_BEFORE := 0.18       ## the best second press comes this long before landing
const G := 9.81
const PIT_END := 10.8

var _spray: CPUParticles3D
var _dent: MeshInstance3D
var _best_line: MeshInstance3D
var _lead_line: MeshInstance3D


func event_id() -> String: return "long_jump"
func venue_transform() -> Transform3D: return TrackPlan.LONG_JUMP
func run_length() -> float: return 38.0
func ideal_toe(_j: Jumper) -> float: return run_length()
func hold_ideal() -> float: return 0.2
func hold_most() -> float: return 0.42
func second_moment() -> StringName: return &"reach"
func second_ideal(j: Jumper) -> float: return j.flight.end - REACH_BEFORE


## Far from the board a press does nothing, so that a slip costs no attempt.
func _action_on_run(j: Jumper, at_s: float) -> void:
	if run_length() - j.drive.distance < 5.0:
		_plant(j, at_s)


func launch(j: Jumper) -> Dictionary:
	var angle := START_ANGLE + ANGLE_RATE * j.hold
	var out := {"z": run_length() - j.toe_d, "a": angle, "u": (FREE_SPEED + KEPT_SPEED * j.plant_speed) * (1.0 - STEEP_COST * angle * angle), "q": 0.0, "k": 1.0, "stand": j.stand}
	out.end = air_time(out)
	if j.second >= 0.0:
		out.q = clampf(1.0 - absf(j.second - (out.end - REACH_BEFORE)) / 0.3, 0.0, 1.0)
	return out


static func air_time(flight: Dictionary) -> float:
	var up: float = flight.u * sin(flight.a)
	return (up + sqrt(up * up + 2.0 * G * (HIPS_UP - HIPS_DOWN))) / G


## From the foul line to the nearest mark in the sand.
static func distance(flight: Dictionary) -> float:
	return -flight.z + 0.1 + flight.k * flight.u * cos(flight.a) * air_time(flight) + lerpf(REACH.x, REACH.y, flight.q)


func body(flight: Dictionary, t: float) -> Dictionary:
	var share := clampf(t / flight.end, 0.0, 1.0)
	var hips := Vector3(0, HIPS_UP + flight.u * sin(flight.a) * t - G * t * t / 2.0, flight.z - 0.1 * minf(1.0, t * 10.0) - flight.k * flight.u * cos(flight.a) * t)
	var lean := lerpf(-0.05, 0.12, smoothstep(0.0, 0.5, share)) - 0.25 * smoothstep(0.6, 1.0, share)
	return {"hips": hips, "basis": Basis(Vector3.RIGHT, lean), "move": &"lj_flight", "progress": share}


func landed(flight: Dictionary, s: float, last: Dictionary) -> Dictionary:
	# The move keeps the feet on the ground from here on, so the figure comes down to stand on the sand. The hips slide on
	# towards the heels, sit, and rise.
	var reach := lerpf(REACH.x, REACH.y, flight.q)
	var hips: Vector3 = last.hips
	hips.z -= reach * smoothstep(0.0, 0.35, s)
	hips.y = lerpf(hips.y, flight.stand, smoothstep(0.0, 0.14, s))
	return {"hips": hips, "basis": (last.basis as Basis).slerp(Basis.IDENTITY, smoothstep(0.0, 0.14, s)), "move": &"lj_land", "progress": clampf(s / 1.6, 0.0, 1.0)}


func next_attempt(j: Jumper) -> bool:
	if j.marks.size() >= ATTEMPTS:
		return false
	j.attempt = j.marks.size() + 1
	j.enter(Jumper.Phase.READY, clock_s)
	_dent.visible = false
	return true


func touch_down(j: Jumper) -> void:
	var mark := distance(j.flight)
	_mark_sand(mark)
	if j.kind == "rival":
		end_attempt(j, mark, OK, "", Scoring.mark_text(event_id(), Scoring.rounded(event_id(), mark)), "")
	elif j.flight.z < 0.0:
		end_attempt(j, 0.0, FOUL, "over_line", "Foul", "%d cm over the line" % ceili(-j.flight.z * 100.0))
	elif mark < 2.0:
		end_attempt(j, 0.0, FOUL, "short", "No mark", "The jump did not reach the sand")
	else:
		var shown_mark := Scoring.mark_text(event_id(), Scoring.rounded(event_id(), mark))
		end_attempt(j, mark, OK, "", shown_mark, "Took off %d cm behind the line, at %d degrees" % [roundi(j.flight.z * 100.0), roundi(rad_to_deg(j.flight.a))])
	_move_lines()


func attempt_applied(_j: Jumper) -> void:
	_move_lines()


func remote_flight(j: Jumper, t: float) -> void:
	if t >= j.flight.end and not j.judged:
		j.judged = true
		_mark_sand(distance(j.flight))


# --- Rivals ---

func _rival_mark(j: Jumper, attempt: int) -> float:
	return Rivals.mark(j.rival, event_id(), contest_seed, difficulty, attempt)


func rival_interest(j: Jumper) -> float:
	return _rival_mark(j, j.marks.size() + 1)


func prepare_rival(j: Jumper) -> bool:
	if focus == null or j.marks.size() >= focus.attempt:
		return false
	var mark := _rival_mark(j, j.marks.size() + 1)
	j.attempt = j.marks.size() + 1
	aim(j, mark)
	return true


## A jump that measures exactly this mark.
func aim(j: Jumper, mark: float) -> void:
	j.plant_speed = clampf(7.4 + (mark - 5.5) / 0.7, 4.0, 11.5)
	j.toe_d = run_length() - 0.04 - 0.02 * (hash(j.id * 31 + j.attempt) % 10)
	j.hold = hold_ideal()
	j.second = 0.0
	j.flight = launch(j)
	j.flight.q = 0.7
	var free: float = distance(j.flight) - j.flight.u * cos(j.flight.a) * j.flight.end
	j.flight.k = (mark + 0.003 - free) / (j.flight.u * cos(j.flight.a) * j.flight.end)


func settle_rivals(all: bool) -> void:
	var rounds := ATTEMPTS if focus == null or focus.phase == Jumper.Phase.OVER else focus.attempt
	if not all:
		return
	for j: Jumper in jumpers.values():
		if j.kind != "rival":
			continue
		while j.marks.size() < rounds:
			_write(j, _rival_mark(j, j.marks.size() + 1), OK)
		if rounds == ATTEMPTS:
			record(j.id, j.best())
	_move_lines()


# --- Drawing ---

func build_venue() -> void:
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.one_shot = true
	_spray.amount = 160
	_spray.lifetime = 0.9
	_spray.explosiveness = 0.95
	_spray.direction = Vector3(0, 0.8, -1)
	_spray.spread = 42.0
	_spray.initial_velocity_min = 1.2
	_spray.initial_velocity_max = 4.6
	_spray.gravity = Vector3(0, -9.81, 0)
	_spray.scale_amount_min = 0.4
	_spray.scale_amount_max = 1.3
	_spray.mesh = SphereMesh.new()
	_spray.mesh.radius = 0.014
	_spray.mesh.height = 0.028
	_spray.mesh.radial_segments = 6
	_spray.mesh.rings = 3
	_spray.mesh.material = JumpParts.material(Color(0.88, 0.78, 0.56))
	add_child(_spray)
	_dent = MeshInstance3D.new()
	_dent.mesh = CylinderMesh.new()
	_dent.mesh.top_radius = 0.3
	_dent.mesh.bottom_radius = 0.3
	_dent.mesh.height = 0.006
	_dent.material_override = JumpParts.material(Color(0.62, 0.5, 0.31))
	_dent.visible = false
	add_child(_dent)
	_best_line = _line(Color(1.0, 0.55, 0.15))
	_lead_line = _line(Color(0.35, 0.8, 1.0))


func _line(colour: Color) -> MeshInstance3D:
	var out := JumpParts.box(self, Vector3(3.0, 0.012, 0.035), Vector3.ZERO, JumpParts.material(colour, 0.6, 1.0))
	out.visible = false
	return out


func _mark_sand(mark: float) -> void:
	if mark < 2.0 or mark > PIT_END:
		return
	_dent.position = Vector3(0, 0.012, -mark - 0.28)
	_dent.scale = Vector3(0.75, 1, 1.0)
	_dent.visible = true
	_spray.position = Vector3(0, 0.05, -mark)
	_spray.restart()


## Orange is your best, blue the best of anybody else.
func _move_lines() -> void:
	var lead := 0.0
	for j: Jumper in jumpers.values():
		if j != focus:
			lead = maxf(lead, j.best())
	var mine := focus.best() if focus != null else 0.0
	for pair: Array in [[_best_line, mine], [_lead_line, lead]]:
		pair[0].visible = pair[1] > 2.0
		pair[0].position = Vector3(0, 0.012, -pair[1])


# --- Screen ---

func hud(entrant_id: int) -> Dictionary:
	var out := super(entrant_id)
	var j: Jumper = jumpers.get(entrant_id)
	out.attempts = ATTEMPTS
	if _begun and shown == j and j.phase == Jumper.Phase.READY:
		out.title = "Attempt %d of %d" % [j.attempt, ATTEMPTS]
		out.hint = "Tap Left and Right to run. Hold the action key at the white board, let go to rise, and press again to land"
	return out


func run_meters(j: Jumper) -> Array:
	return [spot_meter("board", j.drive.distance, run_length(), 0.5, 0.0, "Board")]


func hold_text(j: Jumper) -> String:
	return "%d°" % roundi(rad_to_deg(j.flight.a))


func camera() -> Dictionary:
	var j := shown
	if j == null:
		return _seen_from(Vector3(8, 3, 2), Vector3(0, 0.8, -5), 50.0)
	var z := j.pivot.position.z
	if not j.flight.is_empty():
		z = body(j.flight, minf(_flight_time(j, clock_s), j.flight.end)).hips.z
		if j.phase == Jumper.Phase.DOWN:
			return _seen_from(Vector3(4.2, 1.7, z - 2.6), Vector3(0, 0.55, z - 0.2), 46.0)
		return _seen_from(Vector3(6.2, 1.5, z - 0.8), Vector3(0, 1.15, z - 0.9), 50.0)
	# From behind the shoulder on the run to square on at the board.
	var near := smoothstep(16.0, 2.0, z)
	return _seen_from(Vector3(lerpf(3.0, 6.2, near), lerpf(2.1, 1.5, near), z + lerpf(4.6, -0.8, near)), Vector3(0, 1.1, z - lerpf(4.0, 0.9, near)), 50.0)
