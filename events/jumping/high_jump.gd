class_name HighJump
extends BarJump
## Run in, press to start the curve, press and hold to take off, let go for lift, and press again to arch over the bar.
## In the event's own space the bar is above z = 0 and the mat lies towards -Z. The run begins on
## the near side, straight at the mat, and then curves away from us towards the middle of the bar.

const START := Vector3(5.4, 0, 19.4)
const TURN_AT := 12.0           ## metres run at the best moment to start the curve
const TURN_SOONEST := 7.0       ## a press before this does nothing
const TURN_LATEST := 15.0       ## after which the curve starts by itself
const IDEAL_TURN := 0.96        ## radians turned by a good take-off
const TOE_X := 0.8              ## and every curve ends here, whenever it began
const MOST_TURN := 1.25
const TURN_COST := 0.055        ## lift lost for each metre that the curve starts early or late
const TOE_Z := 1.0              ## the best take-off is this far in front of the bar
const TOE_SOONEST := 3.5
const BEST_SPEED := 8.2
const HIPS_UP := 1.15
const G := 9.81
const ARCH_BEFORE := 0.08       ## the best arch comes this long before the bar
const NEED := Vector2(0.15, -0.07)   ## how far the hips must be above the bar: with no arch, and with a perfect one


func event_id() -> String: return "high_jump"
func venue_transform() -> Transform3D: return TrackPlan.HIGH_JUMP
func ground_under(at: Vector3) -> float: return TrackPlan.HIGH_JUMP_MAT_TOP if TrackPlan.HIGH_JUMP_MAT.has_point(Vector2(at.x, at.z)) else 0.0
func top_speed() -> float: return 8.6
func run_length() -> float: return 20.0
func hold_ideal() -> float: return 0.2
func hold_most() -> float: return 0.4
func second_moment() -> StringName: return &"arch"
func second_ideal(j: Jumper) -> float: return maxf(j.flight.cross - ARCH_BEFORE, 0.0) if j.flight.cross < NO_CROSSING else 0.5
func opening() -> float: return 1.45
func lift_range() -> Vector2: return Vector2(1.5, 6.5)


func heights() -> Array:
	var out := []
	for cm in range(125, 200, 5):
		out.append(cm / 100.0)
	for cm in range(200, 251, 3):
		out.append(cm / 100.0)
	return out


func build_venue() -> void:
	bar = JumpBar.new(2.0, 2.7)
	add_child(bar)
	bar.set_up(opening(), true)
	var spot := Node3D.new()
	spot.position = START - Vector3(0, 0, TURN_AT)
	add_child(spot)
	Flat.of(spot, _paint_spot, -60)
	var path := Node3D.new()
	add_child(path)
	Flat.of(path, _paint_path, -70)


## Where the best curve begins: a strip of tape on the ground.
func _paint_spot(on: Flat) -> void:
	if focus != null and focus.ease.curve:
		return
	JumpInk.straight(on, on.at(Vector3(0.55, 0, 0)), on.at(Vector3(-0.55, 0, 0)), 0.09, FlatStyle.SUN, 6)


## The way in, chalked on the ground: straight at first, then the curve.
func _paint_path(on: Flat) -> void:
	var end := TURN_AT + curve_radius(TURN_AT) * IDEAL_TURN
	var d := 0.0
	while d < end - 0.5:
		var dash := PackedVector2Array()
		for i in 4:
			dash.append(on.at(spot_after(d + 0.5 * i / 3.0, TURN_AT).pos))
		on.draw_polyline(dash, FlatStyle.LINE, on.px(0.06), true)
		d += 0.9


func _seat(index: int) -> Vector3:
	return Vector3(-3.6 - 1.1 * (index % 2), 0, 4.2 + 0.75 * index)


# --- The run ---

## Whoever starts the curve late has to turn more tightly to face the bar in time.
static func curve_radius(turned: float) -> float:
	return clampf((START.z - turned - TOE_Z) / sin(IDEAL_TURN), 3.5, 12.0)


static func spot_after(run: float, turned: float) -> Dictionary:
	if turned < 0.0 or run <= turned:
		return {"pos": START - Vector3(0, 0, run), "yaw": 0.0, "lean": 0.0}
	var radius := curve_radius(turned)
	var angle := minf((run - turned) / radius, MOST_TURN)
	var rest := run - turned - angle * radius
	var aside := (START.x - TOE_X) * (1.0 - cos(angle) + rest / radius * sin(angle)) / (1.0 - cos(IDEAL_TURN))
	var pos := START - Vector3(aside, 0, turned + radius * sin(angle) + rest * cos(angle))
	return {"pos": pos, "yaw": angle, "lean": 0.28 * smoothstep(0.0, 1.5, run - turned) * (1.0 - smoothstep(0.0, 1.0, rest))}


func run_spot(j: Jumper) -> Dictionary:
	return spot_after(j.drive.distance, j.turn_d)


func ideal_toe(j: Jumper) -> float:
	var turned := j.turn_d if j.turn_d >= 0.0 else TURN_AT
	return turned + curve_radius(turned) * IDEAL_TURN


func _action_on_run(j: Jumper, at_s: float) -> void:
	if j.turn_d >= 0.0:
		super(j, at_s)
	elif j.drive.distance >= TURN_SOONEST and not j.ease.curve:
		var error := j.drive.distance + j.drive.speed * clampf(at_s - clock_s, -0.05, 0.05) - TURN_AT
		j.turn_d = TURN_AT + j.eased_m(error)


func expected_turn() -> float:
	return TURN_AT


func second_last(j: Jumper) -> float:
	return second_ideal(j) + ARCH_BEFORE - 0.01


func in_reach(j: Jumper) -> bool:
	return run_spot(j).pos.z < TOE_SOONEST


func run_step(j: Jumper) -> void:
	if j.turn_d < 0.0 and j.drive.distance > (TURN_AT if j.ease.curve else TURN_LATEST):
		j.turn_d = j.drive.distance


func too_late(j: Jumper) -> bool:
	var pos: Vector3 = run_spot(j).pos
	return pos.z < 0.4


## Whoever forgets to jump falls into the bar.
func missed_take_off(j: Jumper) -> void:
	_plant(j, clock_s)
	_lift_off(j, 0.0)


# --- The flight ---

func launch(j: Jumper) -> Dictionary:
	var spot := spot_after(j.toe_d, j.turn_d)
	var held := clampf(1.0 - pow((j.hold - hold_ideal()) / hold_ideal(), 2.0), 0.0, 1.0)
	var curve := 1.0 - TURN_COST * minf(absf(j.turn_d - TURN_AT), 3.0)
	var heading: float = spot.yaw * 0.62
	var up: float = 2.0 + 2.6 * j.plant_speed / BEST_SPEED * (0.45 + 0.55 * held) * curve
	# What is not turned into lift carries on forwards, so the best take-off spot is the same for everybody.
	var out := {"at": spot.pos, "yaw": spot.yaw, "arch": j.second, "up": up, "on": Vector3(-sin(heading), 0, -cos(heading)) * clampf(11.6 / up, 2.2, 4.5)}
	derive(out, j.height)
	return out


func derive(f: Dictionary, height: float) -> void:
	f.cross = f.at.z / -f.on.z
	f.quality = clampf(1.0 - absf(f.arch - (f.cross - ARCH_BEFORE)) / 0.28, 0.0, 1.0) if f.arch >= 0.0 else 0.0
	var over: float = _hips_at(f, f.cross) - height
	var beside: float = minf(_hips_at(f, f.cross - 0.13), _hips_at(f, f.cross + 0.13)) - height
	var need := lerpf(NEED.x, NEED.y, f.quality)
	f.spare = minf(over - need, beside - need + 0.1)
	var landing := TrackPlan.HIGH_JUMP_MAT_TOP + 0.2
	f.end = _falls_to(f, landing)
	if f.end < f.cross:   # came down in front of the bar
		f.spare = -1.0
		f.cross = NO_CROSSING
		f.end = _falls_to(f, 0.35)


static func _hips_at(f: Dictionary, t: float) -> float:
	return HIPS_UP + f.up * t - G * t * t / 2.0


static func _falls_to(f: Dictionary, y: float) -> float:
	return (f.up + sqrt(maxf(f.up * f.up + 2.0 * G * (HIPS_UP - y), 0.0))) / G


func body(f: Dictionary, t: float) -> Dictionary:
	var cross: float = f.cross if f.cross < NO_CROSSING else f.end * 0.7
	var share := t / cross
	var hips: Vector3 = f.at + f.on * t + Vector3(0, _hips_at(f, t), 0)
	var arch := smoothstep(0.0, 0.14, t - f.arch) if f.arch >= 0.0 else 0.0
	var after := clampf((t - cross) / maxf(f.end - cross, 0.01), 0.0, 1.0)
	# The back turns to the bar, then the head goes over first.
	var yaw := lerpf(f.yaw, PI, smoothstep(0.05, 0.95, share))
	var tilt := lerpf(0.0, 1.2, smoothstep(0.2, 1.0, share)) + 0.3 * arch + (0.5 - 0.3 * arch) * after
	var progress := lerpf(0.0, 0.32, clampf(share, 0.0, 1.0)) + 0.18 * arch
	return {"hips": hips, "basis": Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt), "move": &"hj_flight", "progress": lerpf(progress, 1.0, after)}


func landed(f: Dictionary, s: float, last: Dictionary) -> Dictionary:
	var hips: Vector3 = last.hips
	var on_mat := hips.y > 0.6
	hips.y = lerpf(hips.y, (TrackPlan.HIGH_JUMP_MAT_TOP if on_mat else 0.0) + 0.14, smoothstep(0.0, 0.3, s)) + 0.05 * sin(minf(s, 0.6) / 0.6 * PI) * (1.0 if on_mat else 0.0)
	hips += f.on * 0.12 * smoothstep(0.0, 0.5, s)
	return {"hips": hips, "basis": (last.basis as Basis).slerp(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, PI / 2.0), smoothstep(0.0, 0.5, s)),
		"move": &"hj_land", "progress": clampf(s / 1.2, 0.0, 1.0)}


func rival_run(j: Jumper) -> void:
	j.turn_d = TURN_AT
	j.plant_speed = clampf(5.0 + 4.2 * (j.height - 1.4), 4.5, 8.4)
	j.toe_d = ideal_toe(j)
	j.hold = hold_ideal()
	j.second = -1.0
	j.second = second_ideal_of(launch(j))


static func second_ideal_of(f: Dictionary) -> float:
	return f.cross - ARCH_BEFORE


## What cost the most, in words.
func advice(j: Jumper) -> String:
	var f := j.flight
	var away: float = f.at.z - TOE_Z
	if away > 0.35:
		return "Took off too far from the bar"
	if away < -0.35:
		return "Took off too close to the bar"
	if f.quality < 0.4:
		return "Press again just before the bar to arch over it"
	if j.hold < hold_ideal() - 0.08:
		return "Hold the take-off a little longer"
	if j.hold > hold_ideal() + 0.08:
		return "Let go of the take-off sooner"
	if absf(j.turn_d - TURN_AT) > 1.0:
		return "Start the curve %s" % ("later" if j.turn_d < TURN_AT else "sooner")
	if j.plant_speed < 6.5:
		return "Run in faster"
	return "%d cm short" % maxi(1, ceili(-f.spare * 100.0))


# --- Playing by itself ---

func auto_run(j: Jumper) -> void:
	if j.turn_d < 0.0:
		if j.drive.distance >= TURN_AT + j.auto.turn and not j.ease.curve:
			press(j.id, &"action", clock_s)
	elif j.drive.distance >= ideal_toe(j) - (j.auto.short - 0.12) * 0.4:
		press(j.id, &"action", clock_s)


# --- Screen ---

func how_to() -> String:
	if focus != null and focus.ease.curve:
		return "1  Tap {step_left} {step_right} to run    2  Hold {action} at the yellow mark    3  Let go to rise    4  {action} again over the bar"
	return "1  Tap {step_left} {step_right}    2  {action} at the line to curve    3  Hold {action} at the yellow mark    4  Let go    5  {action} over the bar"


func run_cue(j: Jumper) -> String:
	return spot_cue(j, TURN_AT, "{action} to curve") if j.turn_d < 0.0 and not j.ease.curve else super(j)


func run_meters(j: Jumper) -> Array:
	if j.turn_d < 0.0 and not j.ease.curve:
		return [spot_meter("turn", j.drive.distance, TURN_AT, 0.6, 0.6, "Curve", 8.0)]
	return [spot_meter("take_off", j.drive.distance, ideal_toe(j), 0.25, 0.25, "Take off", 7.0)]


func view() -> Dictionary:
	var j := shown
	if j == null or j.phase in [Jumper.Phase.CHOOSE, Jumper.Phase.REST, Jumper.Phase.OVER]:
		return _seen_at(Vector3(0.6, 0, 0.8), 12.5, Vector2(0.5, 0.7))
	if not j.flight.is_empty() and j.phase >= Jumper.Phase.PLANT:
		return _seen_at(Vector3(0, 0, -0.5), 11.0, Vector2(0.5, 0.7))
	# Far enough back to see the whole curve, and it never follows the step away from us, so that the curve shows.
	var z := j.pivot.position.z
	var near := smoothstep(11.0, 5.0, z)
	var close := smoothstep(4.0, 1.5, z)
	return _seen_at(Vector3(lerpf(2.4, 0.4, close), 0, lerpf(z, 3.0, near) if close <= 0.0 else lerpf(3.0, -0.2, close)), lerpf(lerpf(16.0, 14.5, near), 11.5, close), Vector2(lerpf(0.3, 0.5, near), 0.72))
