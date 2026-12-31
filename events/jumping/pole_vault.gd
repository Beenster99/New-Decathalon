class_name PoleVault
extends BarJump
## Sprint, press at the box to plant the pole, hold while it bends, let go to swing up, and press again to push off over
## the bar. In the event's own space the back of the box is z = 0 and the mat lies towards -Z.

const BAR_Z := -0.5
const TOE_Z := 4.0              ## the best plant has the foot this far from the back of the box
const TOE_LATEST := 2.5
const TOE_SOONEST := 6.0        ## a press before this does nothing: the pole would not reach the box
const FOOT := Vector3(0, -0.15, 0.12)   ## of the pole, in the box
const HAND_UP := 2.25           ## the top hand at the plant
const HIPS_UP := 1.1
const SWING_S := 1.2            ## from the plant to the top, in flight time
const TOP_ANGLE := 1.5          ## of the pole at the top, radians
const UPSIDE_DOWN := 2.85
const PUSH_WINDOW := 0.32
const FULL_SPEED := 10.0
const POWER := 4.75             ## metres that a perfect vault at full speed adds to the hips
const PUSH_SHARE := 0.09        ## of it that comes from the push at the top
const NEED := 0.1               ## the hips pass this far above the bar
const G := 9.81

var _pole: VaultPole
var _left_at := Vector3.ZERO      ## the hand when it last held the pole


func event_id() -> String: return "pole_vault"
func venue_transform() -> Transform3D: return TrackPlan.POLE_VAULT
func ground_under(at: Vector3) -> float: return TrackPlan.VAULT_MAT_TOP if TrackPlan.VAULT_MAT.has_point(Vector2(at.x, at.z)) else 0.0
func top_speed() -> float: return 10.4
func run_length() -> float: return 35.0
func ideal_toe(_j: Jumper) -> float: return run_length() - TOE_Z
func run_move() -> StringName: return &"pv_run"
func too_late(j: Jumper) -> bool: return j.drive.distance > run_length() - TOE_LATEST
func second_last(_j: Jumper) -> float: return SWING_S + 0.25
func in_reach(j: Jumper) -> bool: return run_length() - j.drive.distance < TOE_SOONEST
func hold_ideal() -> float: return 0.4
func hold_most() -> float: return 0.75
func second_moment() -> StringName: return &"push"
func second_ideal(_j: Jumper) -> float: return SWING_S
func opening() -> float: return 2.8
func lift_range() -> Vector2: return Vector2(1.3, 7.0)


func heights() -> Array:
	var out := []
	for cm in range(240, 540, 20):
		out.append(cm / 100.0)
	for cm in range(540, 631, 10):
		out.append(cm / 100.0)
	return out


func build_venue() -> void:
	bar = JumpBar.new(2.2, 6.6)
	bar.position.z = BAR_Z
	add_child(bar)
	bar.set_up(opening(), true)
	_pole = VaultPole.new()
	add_child(_pole)


## Whoever forgets to plant still runs into the box, and gets little from it.
func missed_take_off(j: Jumper) -> void:
	_plant(j, clock_s)
	_lift_off(j, 0.0)


# --- The flight ---

func launch(j: Jumper) -> Dictionary:
	var toe := run_length() - j.toe_d
	var planted := clampf(1.0 - absf(toe - TOE_Z) / 1.5, 0.0, 1.0)
	var held := clampf(1.0 - absf(j.hold - hold_ideal()) / 0.42, 0.0, 1.0)
	var energy := POWER * pow(j.plant_speed / FULL_SPEED, 1.4)
	var out := {"toe": toe, "push": j.second, "energy": energy, "up": HIPS_UP - 0.05 + energy * (0.69 + 0.11 * planted + 0.11 * held),
		"length": 4.35 + 0.7 * clampf((j.plant_speed - 6.0) / 4.0, 0.0, 1.0)}
	derive(out, j.height)
	return out


func derive(f: Dictionary, height: float) -> void:
	f.off = f.push if f.push >= 0.0 else SWING_S + PUSH_WINDOW
	f.quality = clampf(1.0 - absf(f.off - SWING_S) / PUSH_WINDOW, 0.0, 1.0) if f.push >= 0.0 else 0.0
	var from := _on_pole(f, f.off)
	# Whoever lets go early leaves the rest of the pole's push behind.
	var peak: float = lerpf(from.hips.y + 0.05, f.up + f.energy * PUSH_SHARE * f.quality, smoothstep(0.5, 0.9, f.off / SWING_S))
	f.from = from.hips
	f.rise = sqrt(2.0 * G * maxf(peak - f.from.y, 0.02))
	f.on = clampf((f.from.z - BAR_Z) / (f.rise / G), 1.1, 2.7)
	f.cross = f.off + (f.from.z - BAR_Z) / f.on
	f.spare = minf(_free_height(f, f.cross) - height - NEED, _free_height(f, f.cross + 0.13) - height - NEED + 0.12)
	var mat := TrackPlan.VAULT_MAT_TOP + 0.24
	f.end = f.off + (f.rise + sqrt(maxf(f.rise * f.rise + 2.0 * G * (f.from.y - mat), 0.0))) / G
	if f.end < f.cross:
		f.cross = NO_CROSSING
		f.spare = -1.0


static func _free_height(f: Dictionary, t: float) -> float:
	var s: float = t - f.off
	return f.from.y + f.rise * s - G * s * s / 2.0


## {hand, hips, tilt} while the athlete holds the pole.
static func _on_pole(f: Dictionary, t: float) -> Dictionary:
	var s := clampf(t / SWING_S, 0.0, 1.0)
	var first := Vector3(0, HAND_UP, f.toe) - FOOT
	var start_angle := atan2(first.y, first.z)
	var angle := lerpf(start_angle, TOP_ANGLE, lerpf(s, s * s * (3.0 - 2.0 * s), 0.5))
	var chord: float = lerpf(first.length(), f.length, s) - 0.2 * f.length * sin(PI * pow(s, 0.85))
	var hand := FOOT + Vector3(0, sin(angle), cos(angle)) * chord
	var tilt := UPSIDE_DOWN * smoothstep(0.2, 0.97, s)
	var reach := lerpf(HAND_UP - HIPS_UP, 0.45, smoothstep(0.15, 1.0, s))
	var hips := hand - Vector3(0, cos(tilt), sin(tilt)) * reach
	# With too little speed the pole never comes up straight.
	var top: float = FOOT.y + f.length * sin(TOP_ANGLE) - cos(UPSIDE_DOWN) * 0.45
	var sag: float = minf(0.0, f.up - 0.3 - top) * smoothstep(0.25, 1.0, s)
	return {"hand": hand + Vector3(0, sag, 0), "hips": hips + Vector3(0, sag, 0), "tilt": tilt}


func body(f: Dictionary, t: float) -> Dictionary:
	if t <= f.off:
		var held := _on_pole(f, t)
		var half_turn := PI * smoothstep(0.8, 1.25, t / SWING_S)
		var out := {"hips": held.hips, "basis": _turned(held.tilt, half_turn), "move": &"pv_swing", "progress": clampf((t - 0.14) / (SWING_S - 0.14), 0.0, 1.0)}
		if t < 0.14:
			out.move = &"pv_plant"
			out.progress = t / 0.14
		return out
	var hips := Vector3(0, _free_height(f, t), f.from.z - f.on * (t - f.off))
	var cross: float = f.cross if f.cross < NO_CROSSING else (f.off + f.end) / 2.0
	var before := smoothstep(0.0, 1.0, (t - f.off) / maxf(cross - f.off, 0.05))
	var after := clampf((t - cross) / maxf(f.end - cross, 0.05), 0.0, 1.0)
	var tilt := lerpf(_on_pole(f, f.off).tilt, PI / 2.0, before) if t < cross else lerpf(PI / 2.0, -1.35, smoothstep(0.0, 1.0, after))
	var turned: float = lerpf(PI * smoothstep(0.8, 1.25, f.off / SWING_S), PI, before)
	return {"hips": hips, "basis": _turned(tilt, turned), "move": &"pv_clear", "progress": clampf((t - f.off) / (f.end - f.off), 0.0, 1.0)}


static func _turned(tilt: float, half_turn: float) -> Basis:
	return Basis(Vector3.RIGHT, tilt) * Basis(Vector3.UP, half_turn)


func landed(_f: Dictionary, s: float, last: Dictionary) -> Dictionary:
	var hips: Vector3 = last.hips
	hips.y = lerpf(hips.y, TrackPlan.VAULT_MAT_TOP + 0.14, smoothstep(0.0, 0.3, s)) + 0.08 * sin(minf(s, 0.7) / 0.7 * PI)
	hips.z -= 0.3 * smoothstep(0.0, 0.6, s)
	return {"hips": hips, "basis": (last.basis as Basis).slerp(_turned(-PI / 2.0, PI), smoothstep(0.0, 0.5, s)), "move": &"pv_land", "progress": clampf(s / 1.2, 0.0, 1.0)}


## The pole follows the hands, then falls back down the runway.
func flight_drawn(j: Jumper, t: float) -> void:
	_pole.visible = true
	# The upper hand is the right one.
	var hand_now := transform.affine_inverse() * j.figure.hand_position(&"r")
	if t < 0.0:
		# Both hands carry it: the line through them is the line of the pole.
		var carried := transform.affine_inverse() * j.figure.hand_position(&"l") - hand_now
		var ready := smoothstep(ideal_toe(j) - 1.8, ideal_toe(j), j.drive.distance)
		var tip := hand_now + (carried.normalized() if carried.z < -0.1 else Vector3.FORWARD) * 4.6
		_pole.draw(tip.lerp(FOOT, ready), hand_now, 1.0)
		return
	var f := j.flight
	if t <= f.off:
		_left_at = hand_now
		# It takes a moment for the push to bow it.
		_pole.draw(FOOT, hand_now, lerpf(minf(f.length, hand_now.distance_to(FOOT)), f.length, pow(smoothstep(0.0, 0.4, t), 2.0)))
		return
	var hand: Vector3 = (_left_at if _left_at.y > 1.5 else _on_pole(f, f.off).hand) - FOOT
	var up := 0.2 * smoothstep(0.0, 0.5, t - f.off)   # out of the box
	var long: float = lerpf(hand.length(), f.length, smoothstep(0.0, 0.3, t - f.off))
	var angle := maxf(atan2(hand.y, hand.z) - 0.9 * pow(t - f.off, 2.0), 0.06)
	_pole.draw(FOOT + Vector3(0, up, 0), FOOT + Vector3(hand.x * (1.0 - smoothstep(0.0, 0.5, t - f.off)), up + sin(angle) * long, cos(angle) * long), long * lerpf(maxf(f.length / hand.length(), 1.0), 1.0, smoothstep(0.0, 0.2, t - f.off)))   # it springs straight


func rival_run(j: Jumper) -> void:
	j.plant_speed = clampf(FULL_SPEED * pow(maxf(j.height - 0.85, 0.5) / POWER, 1.0 / 1.4), 5.5, 10.2)
	j.toe_d = ideal_toe(j) + 0.05
	j.hold = hold_ideal()
	j.second = SWING_S


## What cost the most, in words.
func advice(j: Jumper) -> String:
	var toe: float = j.flight.toe
	if toe > TOE_Z + 0.6:
		return "Planted too soon"
	if toe < TOE_Z - 0.6:
		return "Planted too late"
	if j.second < 0.0:
		return "Press again at the top to push off the pole"
	if j.second < SWING_S - 0.15:
		return "Let go of the pole too soon"
	if j.second > SWING_S + 0.15:
		return "Let go of the pole too late"
	if j.hold < hold_ideal() - 0.15:
		return "Hold longer while the pole bends"
	if j.hold > hold_ideal() + 0.15:
		return "Swing up sooner"
	if j.plant_speed < 8.2:
		return "Run in faster"
	return "%d cm short" % maxi(1, ceili(-j.flight.spare * 100.0))


# --- Screen ---

func how_to() -> String:
	return "1  Tap {step_left} {step_right} to run    2  Hold {action} at the yellow mark    3  Let go to swing up    4  {action} again at the top"


func run_meters(j: Jumper) -> Array:
	return [spot_meter("plant", j.drive.distance, ideal_toe(j), 0.35, 0.35, "Plant")]


## The picture always holds the athlete and the bar, and rises with the vault.
func view() -> Dictionary:
	var j := shown
	if j == null or j.phase in [Jumper.Phase.CHOOSE, Jumper.Phase.REST, Jumper.Phase.OVER]:
		return _framed(-0.6, bar.height + 0.9, 1.5, 0.5, 13.0)
	if not j.flight.is_empty() and j.phase >= Jumper.Phase.PLANT:
		var t := minf(_flight_time(j, clock_s), j.flight.end)
		var hips: Vector3 = body(j.flight, t).hips
		var low := clampf(hips.y - 1.7, -0.6, maxf(bar.height - 1.4, -0.6))
		var high := maxf(hips.y + 1.3, bar.height + 0.9)
		return _framed(low, high, lerpf(hips.z, 0.3, 0.55), 0.5, 11.0)
	var z := j.pivot.position.z
	var near := smoothstep(16.0, 5.0, z)
	var run := _seen_at(Vector3(0, 0, z), 17.5, Vector2(0.26, 0.74))
	var at_box := _framed(-0.6, bar.height + 0.9, 2.0, 0.5, 13.0)
	return {"look_at": run.look_at.lerp(at_box.look_at, near), "width": lerpf(run.width, at_box.width, near), "anchor": run.anchor.lerp(at_box.anchor, near), "course": &"straight"}


## A view that shows these heights between the title above and the meters below.
func _framed(low: float, high: float, z: float, along: float, least: float) -> Dictionary:
	const TOP := 0.17
	const BOTTOM := 0.86
	var width := maxf((high - low) / (BOTTOM - TOP) * 16.0 / 9.0, least)
	return _seen_at(Vector3(0, low, z), width, Vector2(along, BOTTOM))
