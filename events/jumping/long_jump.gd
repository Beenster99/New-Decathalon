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
const TOO_LATE_M := 0.8
const G := 9.81
const PIT_END := 10.8

var _burst: SandBurst
var _dent: Node3D
var _mine: MarkFlag
var _lead: MarkFlag


func event_id() -> String: return "long_jump"
func venue_transform() -> Transform3D: return TrackPlan.LONG_JUMP
func top_speed() -> float: return 11.5
func kindness() -> float: return 0.62
func run_length() -> float: return 38.0
func ideal_toe(_j: Jumper) -> float: return run_length()
func too_late(j: Jumper) -> bool: return j.drive.distance > run_length() + TOO_LATE_M
func good_zone() -> Vector2: return Vector2(0.8, -0.24)
func hold_ideal() -> float: return 0.2
func hold_most() -> float: return 0.42
func second_moment() -> StringName: return &"reach"
func second_ideal(j: Jumper) -> float: return j.flight.end - REACH_BEFORE


func _eased_toe(j: Jumper, toe: float) -> float:
	if toe <= run_length():
		return toe
	# A foot a little over the line is put on it: a hand or a gamepad is always a touch late.
	var over := toe - run_length()
	return run_length() - over * j.ease.pull if over < maxf(Levels.late_m(j.level), j.ease.late * j.drive.speed + 0.3 if j.ease.late > 0.0 else 0.0) else toe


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
	_lead = MarkFlag.new(FlatStyle.LINE, 1.35)
	_mine = MarkFlag.new(FlatStyle.SUN, 0.95)
	_dent = Node3D.new()
	_burst = SandBurst.new()
	for part: Node3D in [_lead, _mine, _dent, _burst]:
		add_child(part)
	_dent.visible = false
	Flat.of(_dent, _paint_dent, -36)


## Heels first, then the body: two hollows with a little wall of sand beyond them.
func _paint_dent(on: Flat) -> void:
	JumpInk.shape(on, JumpInk.patch(on, Vector3(0, 0, -0.3), 0.46, 0.42, 4), FlatStyle.light(FlatStyle.SAND), 0.6)
	JumpInk.shape(on, JumpInk.patch(on, Vector3(0, 0, -0.27), 0.33, 0.29, 9), FlatStyle.shade(FlatStyle.SAND), 0.6)
	on.draw_colored_polygon(JumpInk.patch(on, Vector3(-0.04, 0, -0.33), 0.2, 0.15, 2), FlatStyle.shade(FlatStyle.shade(FlatStyle.SAND)))


func _mark_sand(mark: float) -> void:
	if mark < 2.0 or mark > PIT_END:
		return
	_dent.position = Vector3(0, 0, -mark)
	_dent.visible = true
	_dent.reset_physics_interpolation()
	_burst.start(Vector3(0, 0, -mark))


## Yellow is your best, white the best of anybody else.
func _move_lines() -> void:
	var lead := 0.0
	for j: Jumper in jumpers.values():
		if j != focus:
			lead = maxf(lead, j.best())
	_lead.put(lead)
	_mine.put(focus.best() if focus != null else 0.0)


func advance(delta: float) -> void:
	super(delta)
	_burst.step(delta)


# --- Screen ---

func hud(entrant_id: int) -> Dictionary:
	var out := super(entrant_id)
	var j: Jumper = jumpers.get(entrant_id)
	out.attempts = ATTEMPTS
	if _begun and shown == j and j.phase == Jumper.Phase.READY:
		out.title = "Attempt %d of %d" % [j.attempt, ATTEMPTS]
		out.hint = "1  Tap {step_left} {step_right} to run    2  Hold {action} at the white board    3  Let go to fly    4  {action} again before landing"
	return out


func run_meters(j: Jumper) -> Array:
	return [spot_meter("board", j.drive.distance, run_length(), 0.5, 0.0, "Board")]


func hold_text(j: Jumper) -> String:
	return "%d°" % roundi(rad_to_deg(j.flight.a))


## Well ahead of the runner, then closer for the board, the flight and the landing.
func view() -> Dictionary:
	var j := shown
	if j == null or j.phase in [Jumper.Phase.REST, Jumper.Phase.OVER]:
		return _seen_at(Vector3(0, 0, -3), 15.0, Vector2(0.5, 0.72))
	if not j.flight.is_empty() and j.phase >= Jumper.Phase.PLANT:
		var t := minf(_flight_time(j, clock_s), j.flight.end)
		var hips: Vector3 = body(j.flight, t).hips
		if j.phase == Jumper.Phase.DOWN:
			return _seen_at(Vector3(0, 0, hips.z - 0.4), 9.0, Vector2(0.46, 0.72))
		return _seen_at(Vector3(0, 0, hips.z), 11.5, Vector2(0.42, 0.72))
	var z := j.pivot.position.z
	var near := smoothstep(13.0, 1.0, z)
	return _seen_at(Vector3(0, 0, z), lerpf(17.5, 11.5, near), Vector2(lerpf(0.3, 0.42, near), 0.72))
