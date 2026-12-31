class_name Athlete
extends Node3D
## One athlete: a jointed figure in flat colour and ink, drawn by AthleteFigure, and every move. The origin is on the ground between
## the feet and the figure faces -Z. Whoever runs the event places and turns the figure; pose() only shapes the body.

## A foot has just landed while running: 0 is the left, 1 the right.
signal foot_down(side: int)

const BLEND_S := 0.14           ## how long one move takes to melt into the next

## An event may go from one sum to another in a single step, such as from the run-up to the flight. The drawn body then carries on as it
## moved and joins the new path within about a fifth of a second. Only the picture does so.
const JERK := 2.2               ## metres a second of change in one step that a body can't do by itself; no running stride comes near
const SPIN_JERK := 8.0          ## the same for a turn, in radians a second; rising out of the blocks takes 4
const CATCH_UP := 16.0          ## how fast it joins; higher is sooner
const LEAP_M := 0.8             ## further than this it has been put somewhere else
const LEAP_TURN := 1.0

const PACE_S := 0.2            ## a tap changes the speed at once; the stride follows this slowly, as a body does
## In these the event itself leads the body on from the run, and reads the hips back from here, so nothing is added.
const LED := [&"lj_flight", &"lj_land", &"hj_flight", &"hj_land", &"pv_plant", &"pv_swing", &"pv_clear", &"pv_land"]
const DRIFT_S := 0.035          ## a limb keeps moving this long as a new move takes over
const RUNS := [&"run", &"tired_run", &"pv_run", &"javelin_run", &"javelin_draw"]
const OVER_RUN := [&"dip", &"stumble"]
const HEIGHT_M := 1.83
const SHADOW := Color(0.114, 0.141, 0.2, 0.22)

var look := {}
var ground := 0.0               ## height of what lies under them, such as a mat's top, for the shadow of a body in the air or lying down
var rig: AthleteRig
var figure: AthleteFigure
var _picture: Flat
var _shadow: Flat
var _move := &""
var _phase := 0.0
var _from_phase := 0.0
var _run_at := 0.0
var _pace := 0.0                ## the speed the stride is shaped for
var _lean := 3.0
var _crouched := false          ## the run began in a crouch, and the body rises from it bit by bit
var _slip := Vector2()          ## how far ahead of the usual place each foot stands
var _spot := Vector3()
var _shown: AthleteRig          ## the body between two physics steps, for screens faster than those
var _before := PackedFloat32Array()
var _now := PackedFloat32Array()
var _frame := -1
var _was := PackedFloat32Array()
var _changed_ms := -100000     ## when the move began, on the simulation's clock, and on the wall's
var _changed_wall_ms := -100000
var _drift := PackedFloat32Array()      ## how fast each angle was turning when the last move ended
var _angles := AthleteRig.empty()
var _body_frame := -1000
var _path := Transform3D()      ## the hips in the world as posed, and as drawn, in the last step
var _drawn := Transform3D()
var _going := Vector3()         ## and how the drawn ones moved and turned
var _turning := Vector3()
var _off := Vector3()           ## what the drawn hips are away from the posed ones, and how that changes
var _off_going := Vector3()
var _off_turn := Vector3()
var _off_turning := Vector3()
var _fresh := false
var _step_before := []         ## all of these as the last step left them, because an event may pose twice in a step


func _ready() -> void:
	if rig == null:
		set_look(look)


static func has_move(move: StringName) -> bool:
	return AthleteMoves.has(move)


## Takes a row of rivals.json as it is, or any part of one: {id, height_m, muscle, weight, skin, hair, hair_color, eyes, face, kit, trim,
## third, shorts_color, shoes, pattern, top, shorts, country, name, number}. Colours may be "#rrggbb" or Color. Missing keys keep a sensible
## value, a missing kit takes the country's colours, and unknown keys are ignored.
func set_look(new_look: Dictionary) -> void:
	look = new_look.duplicate()
	if not look.has("kit"):      # a player runs in the colours of the nation they picked
		look.merge(Flags.colours(str(look.get("country", ""))), true)
	rig = AthleteRig.new(float(look.get("height_m", HEIGHT_M)), 1.0 + 0.14 * (float(look.get("muscle", 0.72)) - 0.72))
	rig.set_style(int(look.get("id", 0)))
	_shown = AthleteRig.new(float(look.get("height_m", HEIGHT_M)), 1.0 + 0.14 * (float(look.get("muscle", 0.72)) - 0.72))
	_frame = -1
	figure = AthleteFigure.new(look, _palette(), rig)
	_print()
	if _picture == null:
		_shadow = Flat.of(self, _paint_shadow, -3)
		_picture = Flat.of(self, _paint)
	_move = &""
	pose(&"stand", 0.0, 0.0)


static func _color(value: Variant, otherwise: Color) -> Color:
	return value if value is Color else (Color.html(value) if value is String and Color.html_is_valid(value) else otherwise)


## In the order that look/figure.gdshader lists.
func _palette() -> Array:
	var kit := _color(look.get("kit"), Color(0.93, 0.3, 0.12))
	var trim := _color(look.get("trim"), Color(0.97, 0.97, 0.95))
	var third := _color(look.get("third"), trim)
	var skin := _color(look.get("skin"), Color("b9835c"))
	skin = skin.lerp(Color("8a5638"), clampf(0.62 - skin.get_luminance() * 2.4, 0.0, 0.42))      # lines and faces must show on the darkest skin
	var hair := _color(look.get("hair_color"), Color(0.13, 0.09, 0.07))
	hair = hair.lerp(Color("3a3340"), clampf(0.3 - hair.get_luminance() * 2.0, 0.0, 0.3))      # never as dark as the ink round it
	var lips := skin.lerp(Color("a8323a"), 0.34)
	return [FlatStyle.INK, skin, kit, trim, third, _color(look.get("shorts_color"), kit.darkened(0.3)), _color(look.get("shoes"), Color("d5f03c")), _color(look.get("shoe_trim"), Color(0.12, 0.13, 0.2)),
		hair, trim if absf(trim.get_luminance() - hair.get_luminance()) > 0.2 else kit, Color(0.98, 0.97, 0.94), _color(look.get("eyes"), Color(0.2, 0.1, 0.05)).darkened(0.35), lips,
		skin.lerp(hair, 0.08 + 0.16 * float(look.get("stubble", 0.0))), Color("5c1f2a"), skin.lerp(hair, 0.62)]


## Country, flag, name and number, on the vest and the shorts.
func _print() -> void:
	var kit := _color(look.get("kit"), Color(0.93, 0.3, 0.12))
	var trim := _color(look.get("trim"), Color(0.97, 0.97, 0.95))
	# The letters take whichever of the kit's colours stands out most.
	# On stripes they have to stand out from both.
	var striped := int(look.get("pattern", 0)) == 3
	var pale := maxf(kit.get_luminance(), trim.get_luminance()) if striped else kit.get_luminance()
	var ink := Color.WHITE if pale < 0.36 else Color(0.06, 0.06, 0.08)
	for choice: Color in [] if striped else [_color(look.get("third"), trim), trim]:
		if absf(choice.get_luminance() - kit.get_luminance()) > 0.38:
			ink = choice
	var material := figure.material
	var flag := Flags.of(str(look.get("country", "")))
	AthletePrint.of(look, ink, func(made: Texture2D) -> void:
		material.set_shader_parameter("print_map", made)
		if flag != null:
			material.set_shader_parameter("flag_map", flag)
			material.set_shader_parameter("flag_wide", float(flag.get_width()) / flag.get_height())
		else:
			material.set_shader_parameter("flag_wide", 0.0001)
		material.set_shader_parameter("has_print", 1.0))


## Shapes the body. progress drives the movement: metres covered for runs, 0 to 1 for most other moves. speed is metres a second.
## INTERFACES.md lists the moves. An unknown one stands still.
func pose(move: StringName, progress: float, speed: float) -> void:
	if rig == null:
		set_look(look)
	if not has_move(move):
		move = &"stand"
	var now := _clock_ms()
	if move != _move:
		if _move != &"":
			_was = rig.angles.duplicate()
			_was[AthleteRig.HIP_Y] = (rig.hips_place.y - _was[AthleteRig.OFF_Y]) / rig.stand_height
			_was[AthleteRig.GROUND] = 0.0
			_clear_off(_was)
			_drift = _speeds()
			_changed_ms = _simulated_ms() - roundi(1000.0 / Engine.physics_ticks_per_second)      # moving on at once, without a step of standing still
			_changed_wall_ms = Time.get_ticks_msec()
		if move in RUNS:
			_run_at = progress
			if _move not in RUNS and _move not in OVER_RUN:
				_phase = 0.1 if _move in [&"set", &"marks", &"stand_start"] else 0.0      # out of the blocks the back leg comes through first
				_crouched = _phase > 0.0
				_pace = _shape_for(progress, speed)
				_lean = 36.0 if _crouched else _push(progress, speed)
				_slip = Vector2()
				if _phase > 0.0:      # the front foot pushes from the very place where it stands
					var stand := RunCycle.footing(rig, _pace, _lean)
					_slip.x = clampf(-rig.places.toes_l.z - (stand.x + 0.02 - _phase * stand.y), -0.4, 0.4)
		_from_phase = _phase
		_move = move
	if move in RUNS:
		_run(progress, speed, move)
	elif move in OVER_RUN:
		_over_run(move, clampf(progress, 0.0, 1.0), speed)
	elif move in [&"discus_ready", &"discus_spin"]:
		AthleteMoves.whirl(move, progress, _angles)
	else:
		AthleteMoves.sample(move, progress, _angles)
		if move == &"stand":      # breathing, and weight shifting from foot to foot
			var t := now / 1000.0 + get_instance_id() % 100
			_angles[AthleteRig.BACK] += 0.9 * sin(t * 1.7)
			_angles[AthleteRig.ROLL] += 1.6 * sin(t * 0.43)
			_angles[AthleteRig.SIDE] -= 1.8 * sin(t * 0.43)
			_angles[AthleteRig.LOOK] += 6.0 * sin(t * 0.31) * sin(t * 0.17)
	var fast := speed if move in RUNS or move in OVER_RUN else 0.0
	_angles[AthleteRig.TAIL_LAG] = clampf(fast * 0.11, 0.0, 1.15) + 0.14 * sin(TAU * _phase * 2.0) * clampf(fast / 6.0, 0.0, 1.0)
	_angles[AthleteRig.TAIL_SWING] = 0.2 * sin(TAU * _phase) * clampf(fast / 6.0, 0.0, 1.0)
	if is_inside_tree():
		_spot = global_position
	_clear_off(_angles)
	rig.solve(_angles)
	var share := (now - (_changed_ms if Engine.is_in_physics_frame() else _changed_wall_ms)) / 1000.0 / BLEND_S
	if share >= 0.0 and share < 1.0:
		var mixed := rig.angles.duplicate()
		mixed[AthleteRig.HIP_Y] = rig.hips_place.y / rig.stand_height
		mixed[AthleteRig.GROUND] = 0.0
		var t := smoothstep(0.0, 1.0, share)
		for i in mixed.size():
			mixed[i] = lerpf(_was[i] + _drift[i] * DRIFT_S * (1.0 - exp(-share * BLEND_S / DRIFT_S)), mixed[i], t)
		rig.solve(mixed)
	_carry_on()
	_keep()


static func _clear_off(angles: PackedFloat32Array) -> void:
	for i in range(AthleteRig.OFF_X, AthleteRig.OFF_ROLL + 1):
		angles[i] = 0.0


## Degrees a second of every angle over the last two steps. None if a whole event is played within one step, as tests do.
func _speeds() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(AthleteRig.COUNT)
	if _frame < 0 or not Engine.is_in_physics_frame() or Engine.get_physics_frames() - _frame != 1 or _before.size() != _now.size():
		return out
	for i in AthleteRig.OFF_X:
		var gap := _now[i] - _before[i]
		out[i] = gap * Engine.physics_ticks_per_second if absf(gap) < 20.0 else 0.0
	return out


## Keeps the drawn body moving as a body does when the event's own sums make it jump.
func _carry_on() -> void:
	var frame := Engine.get_physics_frames() if Engine.is_in_physics_frame() and is_inside_tree() else -1000
	var here := global_transform.orthonormalized() if is_inside_tree() else Transform3D()
	var path := here * Transform3D(rig.hips, rig.hips_place)
	if frame >= 0 and frame == _body_frame and _step_before:
		_body_frame = _step_before[0]
		_path = _step_before[1]
		_drawn = _step_before[2]
		_going = _step_before[3]
		_turning = _step_before[4]
		_off = _step_before[5]
		_off_going = _step_before[6]
		_off_turn = _step_before[7]
		_off_turning = _step_before[8]
		_fresh = _step_before[9]
	else:
		_step_before = [_body_frame, _path, _drawn, _going, _turning, _off, _off_going, _off_turn, _off_turning, _fresh]
	var steps := frame - _body_frame
	if frame < 0 or steps < 0 or steps > 6:
		_stop_carrying()
		_going = Vector3()
		_turning = Vector3()
	elif steps > 0:
		var dt := steps / float(Engine.physics_ticks_per_second)
		if _fresh:      # now the new path's own speed is known
			_off_going = _going - (path.origin - _path.origin) / dt
			_off_turning = _turning - _turn_between(_path.basis, path.basis) / dt
			_fresh = false
		if _move in LED:
			_stop_carrying()
		var fade := exp(-CATCH_UP * dt)
		var pull := _off_going + _off * CATCH_UP
		_off = (_off + pull * dt) * fade
		_off_going = (_off_going - pull * CATCH_UP * dt) * fade
		pull = _off_turning + _off_turn * CATCH_UP
		_off_turn = (_off_turn + pull * dt) * fade
		_off_turning = (_off_turning - pull * CATCH_UP * dt) * fade
		var jerk := (path.origin + _off - _drawn.origin) / dt - _going
		var spin := _turn_between(_drawn.basis, _turned_by(_off_turn) * path.basis) / dt - _turning
		var strike := _going.y < -1.2 and jerk.y > 0.0 and jerk.length() < 7.0      # sand, a mat or the ground stops a body at once
		if _move not in LED and ((jerk.length() > JERK and not strike) or spin.length() > SPIN_JERK):
			_off = _drawn.origin + _going * dt - path.origin
			_off_turn = _turn_between(path.basis, _turned_by(_turning * dt) * _drawn.basis)
			_fresh = true
			if _off.length() > LEAP_M or _off_turn.length() > LEAP_TURN:
				_stop_carrying()
	var drawn := Transform3D(_turned_by(_off_turn) * path.basis, path.origin + _off)
	if steps > 0 and steps <= 6:
		var leapt := drawn.origin.distance_to(_drawn.origin) > LEAP_M
		_going = Vector3() if leapt else (drawn.origin - _drawn.origin) * Engine.physics_ticks_per_second / steps
		_turning = Vector3() if leapt else _turn_between(_drawn.basis, drawn.basis) * Engine.physics_ticks_per_second / steps
	_body_frame = frame
	_path = path
	_drawn = drawn
	if _off.length_squared() + _off_turn.length_squared() < 1e-7:
		return
	var angles := rig.angles.duplicate()
	angles[AthleteRig.HIP_Y] = rig.hips_place.y / rig.stand_height
	angles[AthleteRig.GROUND] = 0.0
	var away := here.basis.transposed() * _off
	var turn := here.basis.transposed() * _off_turn
	for i in 3:
		angles[AthleteRig.OFF_X + i] = away[i]
		angles[AthleteRig.OFF_PITCH + i] = rad_to_deg(turn[i])
	rig.solve(angles)


func _stop_carrying() -> void:
	_off = Vector3()
	_off_going = Vector3()
	_off_turn = Vector3()
	_off_turning = Vector3()
	_fresh = false


static func _turned_by(turn: Vector3) -> Basis:
	return Basis(turn.normalized(), turn.length()) if turn.length_squared() > 1e-10 else Basis()


## The turn that takes one to the other: its axis, as long as its angle.
static func _turn_between(from: Basis, to: Basis) -> Vector3:
	var turn := Quaternion((to * from.transposed()).orthonormalized())
	if turn.w < 0.0:
		turn = -turn
	return turn.get_axis() * turn.get_angle() if turn.w < 0.9999999 else Vector3()


## Remembers this step's body and the one before it, to draw what lies between.
func _keep() -> void:
	var frame := Engine.get_physics_frames() if Engine.is_in_physics_frame() else -1
	if frame < 0 or frame != _frame:
		_before = _now
		_now = rig.angles.duplicate()
		if frame < 0 or _frame != frame - 1:
			_before = _now
	else:
		_now = rig.angles.duplicate()
	_now[AthleteRig.HIP_Y] = (rig.hips_place.y - _now[AthleteRig.OFF_Y]) / rig.stand_height
	_now[AthleteRig.GROUND] = 0.0
	_frame = frame


## The body to draw now. Screens show more moments than the simulation has steps, and a foot on the ground must not tremble between them.
func _between() -> AthleteRig:
	if _frame < 0 or _frame != Engine.get_physics_frames() or not is_physics_interpolated_and_enabled() or _before.size() != _now.size():
		return rig
	var share := Engine.get_physics_interpolation_fraction()
	var angles := _now.duplicate()
	for i in angles.size():
		var gap := _now[i] - _before[i]
		if absf(gap) > 180.0:      # a whole turn, in the discus circle
			gap -= 360.0 * signf(gap)
		angles[i] = _now[i] - gap * (1.0 - share)
	_shown.solve(angles)
	return _shown


## Time as the simulation counts it, so that a slow picture does not cut a move short; outside the simulation, the wall's. The two must never
## be compared: a pose set while the event loads would then melt a second time, in the middle of the start.
static func _clock_ms() -> int:
	return _simulated_ms() if Engine.is_in_physics_frame() else Time.get_ticks_msec()


static func _simulated_ms() -> int:
	return roundi(Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second)


## Finishes any melting between moves at once, for tests and stills.
func settle() -> void:
	_changed_ms = -100000
	_changed_wall_ms = -100000
	_stop_carrying()
	_body_frame = -1000
	_step_before = []


func _run(progress: float, speed: float, move: StringName) -> void:
	var gone := progress - _run_at
	if gone < 0.0 and gone > -0.5:      # a press that counts from a moment ago may take back a little; the stride waits, and never runs backward
		gone = 0.0
	else:
		_run_at = progress
	if absf(gone) > 4.0 or gone < -0.5:      # placed somewhere else: any step will do, but the same one everywhere
		_pace = speed
		_crouched = false
		_lean = _push(progress, speed)
		_phase = fposmod(progress / (RunCycle.stride(speed) * rig.stride_style), 1.0)
		_slip = Vector2()
	else:
		_stride(gone, speed, _shape_for(progress, speed), _push(progress, speed))
	_fill_run(1.0 if move == &"tired_run" else 0.0)
	match move:
		&"pv_run":       # right hand by the hip, left hand in front of the ribs, both on the pole
			_put_angles({"r_arm": -27, "r_wide": 14, "r_roll": 1, "r_elbow": 72, "r_palm": 30, "l_arm": 53, "l_wide": -22, "l_roll": 24, "l_elbow": 14, "l_palm": 40, "l_grip": 1, "r_grip": 1})
			_angles[AthleteRig.TWIST] *= 0.35
		&"javelin_run":  # the hand above the shoulder, palm up
			_put_angles({"r_arm": 92, "r_wide": 34, "r_roll": 52, "r_elbow": 112, "r_palm": 60, "r_wrist": 0, "r_grip": 0.9})
			_angles[AthleteRig.TWIST] *= 0.5
		&"javelin_draw": # side on, arm straight back, eyes ahead
			_put_angles({"r_arm": 4, "r_wide": 100, "r_roll": 0, "r_elbow": 6, "r_palm": 100, "r_grip": 0.9, "l_arm": 78, "l_wide": -4, "l_elbow": 52, "back": 8, "look": 58})
			_angles[AthleteRig.TWIST] = -48.0


## Speed gained in a short distance means a hard push, and a body that leans into it.
func _push(progress: float, speed: float) -> float:
	var push := speed * speed / (2.0 * maxf(progress, 0.35))
	var lean := clampf((push - 0.6) * 6.5, 0.0, 40.0) * clampf(speed / 1.5, 0.0, 1.0)
	if _crouched:
		lean = maxf(lean, 34.0 * (1.0 - clampf(progress / 10.0, 0.0, 1.0)) * clampf(0.5 + speed * 0.1, 0.0, 1.0))
	return 3.0 + rig.lean_style + lean


## The speed whose stride suits this moment. Nobody walks out of the blocks: the first steps are long and slow.
func _shape_for(progress: float, speed: float) -> float:
	return maxf(speed, 3.4 * (1.0 - smoothstep(2.0, 6.0, progress))) if _crouched else speed


## Runs on by that many metres. The stride follows the speed smoothly, and a foot on the ground stays where it is meanwhile.
func _stride(gone: float, speed: float, pace: float, lean: float) -> void:
	var was := RunCycle.footing(rig, _pace, _lean)
	var share := 1.0 - exp(-absf(gone) / maxf(speed, 0.5) / PACE_S)
	_pace = lerpf(_pace, pace, share)
	_lean = lerpf(_lean, lean, share)
	var from := _phase
	_phase = fposmod(_phase + gone / (RunCycle.stride(_pace) * rig.stride_style), 1.0)
	var now := RunCycle.footing(rig, _pace, _lean)
	for k in 2:
		var p := fposmod(from + 0.5 * k, 1.0)
		var q := fposmod(_phase + 0.5 * k, 1.0)
		if q < p and gone > 0.0:
			foot_down.emit(k)
		elif p < was.z and q > p:
			_slip[k] = clampf(_slip[k] + (was.x - p * was.y) - gone - (now.x - q * now.y), -0.45, 0.45)
		else:
			_slip[k] *= exp(-9.0 * absf(q - p))


## The legs run on underneath while the body does something else for a moment.
func _over_run(move: StringName, t: float, speed: float) -> void:
	if is_inside_tree():
		_stride(clampf((global_position - _spot).dot(-global_basis.z.normalized()), 0.0, 0.5), speed, speed, 5.0)
	else:
		_phase = fposmod(_from_phase + t, 1.0)
	_fill_run(0.0)
	if move == &"dip":
		var s := smoothstep(0.0, 0.7, t)
		_mix_angles({"back": -44, "head": 14, "twist": -12, "l_arm": -58, "r_arm": -58, "l_elbow": 22, "r_elbow": 22, "l_wide": 24, "r_wide": 24, "effort": 1}, s)
		_angles[AthleteRig.PITCH] -= 12.0 * s
	else:
		var s := sin(PI * t)
		_mix_angles({"back": -34, "head": 24, "l_arm": 74, "r_arm": 60, "l_elbow": 40, "r_elbow": 34, "l_wide": 52, "r_wide": 64, "effort": 1}, s)
		_angles[AthleteRig.PITCH] -= 12.0 * s
		_angles[AthleteRig.SIDE] += 16.0 * sin(TAU * t)


func _fill_run(tired: float) -> void:
	for i: int in [AthleteRig.GROUND, AthleteRig.HIP_X, AthleteRig.HIP_Z, AthleteRig.JOY]:
		_angles[i] = 0.0
	RunCycle.fill(_angles, rig, _phase, _pace, _lean, tired, _slip)


func _put_angles(values: Dictionary) -> void:
	_mix_angles(values, 1.0)


func _mix_angles(values: Dictionary, share: float) -> void:
	for key: String in values:
		var i: int = AthleteRig.NAMES[key]
		_angles[i] = lerpf(_angles[i], values[key], share)


## The body's shape as transforms, for a replay to keep and blend. Only the origins carry anything.
func shape() -> Array:
	var held := rig.angles.duplicate()
	held[AthleteRig.HIP_Y] = (rig.hips_place.y - held[AthleteRig.OFF_Y]) / rig.stand_height
	held[AthleteRig.GROUND] = 0.0
	while held.size() % 3 != 0:
		held.append(0.0)
	var out := []
	for i in range(0, held.size(), 3):      # small numbers, because Replay takes a jump of 3 for a move to another place
		out.append(Transform3D(Basis(), Vector3(held[i], held[i + 1], held[i + 2]) * 0.004))
	return out


func show_shape(kept: Array) -> void:
	var held := PackedFloat32Array()
	for part: Transform3D in kept:
		held.append_array([part.origin.x / 0.004, part.origin.y / 0.004, part.origin.z / 0.004])
	held.resize(AthleteRig.COUNT)
	rig.solve(held)
	_frame = -1


## Where the "l" or "r" hand grips, in the world, after the last pose. y runs along what is held, towards the thumb.
func hand(side: StringName) -> Transform3D:
	return global_transform * rig.grip(0 if side == &"l" else 1)


func hand_position(side: StringName) -> Vector3:
	return hand(side).origin


func _paint(on: Flat) -> void:
	var body := _between()
	var spot := on.at(body.hips_place)
	var room := on.px(2.6)
	if spot.x < -room or spot.x > on.get_viewport_rect().size.x + room:
		return
	var beat := (Time.get_ticks_msec() + get_instance_id() % 3000) % 3700
	var effort := rig.angles[AthleteRig.EFFORT]
	var joy := rig.angles[AthleteRig.JOY]
	figure.draw(on, body, joy - 0.35 * effort, clampf(maxf(effort - 0.15, joy * 0.75), 0.0, 1.0), clampf(1.0 - absf(beat - 90.0) / 90.0, 0.0, 1.0))


## A soft-edged patch would be a gradient, so the shadow is one flat oval that shrinks as the body rises.
func _paint_shadow(on: Flat) -> void:
	var middle := global_transform * rig.hips_place
	var up := clampf(1.0 - (middle.y - ground - 0.6) / 4.5, 0.25, 1.0) if _angles[AthleteRig.GROUND] <= 0.0 else 1.0
	# Whoever stands has the ground at their feet, on a podium too. In the air it is what the event says.
	var on_feet := _angles[AthleteRig.GROUND] > 0.0
	var below := global_position.y if on_feet else ground
	var spot := on.at(global_transform.affine_inverse() * Vector3(middle.x, below, middle.z))
	on.draw_set_transform(spot, 0.0, Vector2(1.0, 0.2))
	on.draw_circle(Vector2.ZERO, on.px(0.42) * up, SHADOW)
	on.draw_set_transform(Vector2.ZERO)
