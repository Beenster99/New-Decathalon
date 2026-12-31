class_name JumpEvent
extends SportEvent
## What the long jump, high jump and pole vault share: attempts, keys, rivals, watching others and other computers.
## All three have one grammar: tap to run, press the action key at the right spot and hold it for lift, let go, then
## press it once more in the air. Each event supplies its own geometry and flight.
##
## A flight is a pure function of a small dictionary and a time, so every computer draws the same jump. Time in the air
## runs at the pace of the player's level, a little slower than life, which gives the player time to act and the jump time to be seen.

const HELP_OFF := 0.16         ## how far from perfect the second press is that a level makes for the player
const CUE_S := 0.22            ## a prompt comes this long before its moment, because hands need time
const ACTION_FROM_M := 5.0     ## a press further than this from the spot does nothing
const EARLY_MOST_M := 0.3       ## the most that a press which waits for the spot can cost
const CARRY_S := 0.3
const CARRY_TURN_S := 0.2
const START_LIMIT_S := 30.0
const RUN_LIMIT_S := 25.0
const RESULT_S := 2.2
const WATCH_LIMIT_S := 14.0
const SEATS := 4               ## as many wait in the picture, and the player when somebody else jumps
const RIVAL_ROLL_IN_S := 2.0    ## a rival is first seen this long before the take-off

var jumpers := {}               ## entrant id -> Jumper
var focus: Jumper               ## the local player, or null
var shown: Jumper               ## whoever has the runway on this screen
var contest_seed := 1
var difficulty := "normal"
var _cue: JumpCue
var _zone: Node3D        ## where the action key is due, on the ground
var _begun := false
var _watch_at := 0.0
var _watched := {}
var _watch_count := 0
var _rng := RandomNumberGenerator.new()


# --- What each event supplies ---

func venue_transform() -> Transform3D: return Transform3D.IDENTITY
func build_venue() -> void: pass
func top_speed() -> float: return RunDrive.TOP_SPEED
## Below 1, slower tapping loses less than its share of speed.
func kindness() -> float: return 0.65
## Metres from the start of the run-up to the line that matters.
func run_length() -> float: return 36.0
## Where the foot should go down, in metres run.
func ideal_toe(_j: Jumper) -> float: return run_length()
## {pos, yaw, lean} on the run-up after j.drive.distance metres.
func run_spot(j: Jumper) -> Dictionary: return {"pos": Vector3(0, 0, run_length() - j.drive.distance), "yaw": 0.0, "lean": 0.0}
func run_move() -> StringName: return &"run"
## Past this the chance to jump has gone.
func too_late(j: Jumper) -> bool: return j.drive.distance > run_length()
## Near enough to the spot for a press to count.
func in_reach(j: Jumper) -> bool: return ideal_toe(j) - j.drive.distance < ACTION_FROM_M
## Metres before and after the best spot that are drawn as good.
func expected_turn() -> float: return -1.0
func good_zone() -> Vector2: return Vector2(0.35, 0.35)
func hold_ideal() -> float: return 0.2
func hold_most() -> float: return 0.4
## The flight that follows from j.toe_d, j.plant_speed, j.hold and j.second.
func launch(_j: Jumper) -> Dictionary: return {}
## {hips, basis, move, progress} at a flight time. flight.end is when the athlete lands.
func body(_flight: Dictionary, _t: float) -> Dictionary: return {}
func second_moment() -> StringName: return &""
## The best flight time for the second press.
func second_ideal(_j: Jumper) -> float: return 0.5
## And the last at which one is of any use.
func second_last(j: Jumper) -> float: return second_ideal(j) + 0.13
## Called through the flight: decide what can be decided by now.
func judge(_j: Jumper, _t: float) -> void: pass
## A rival's next attempt, ready to run: sets toe_d, plant_speed, turn_d and flight. False if there is none to see.
func prepare_rival(_j: Jumper) -> bool: return false
## Is there another attempt? If so, make it ready and enter CHOOSE or READY.
func next_attempt(_j: Jumper) -> bool: return false
## Marks of rivals whose attempts nobody watched, up to where the player is now.
func settle_rivals(_all: bool) -> void: pass


# --- SportEvent ---

func setup(for_entrants: Array, options := {}) -> void:
	super(for_entrants, options)
	contest_seed = int(options.get("seed", 1))
	difficulty = str(options.get("difficulty", "normal"))
	_rng.seed = hash("%d/%s" % [contest_seed, event_id()])
	transform = venue_transform()
	build_venue()
	_cue = JumpCue.new()
	_zone = Node3D.new()
	add_child(_cue)
	add_child(_zone)
	Flat.of(_zone, _paint_zone, -62)
	var known := {}
	for rival: Dictionary in Rivals.all():
		known[rival.id] = rival
	# Players take the front seats, rivals the ones behind them.
	var players := 0
	var others := 0
	for entrant: Dictionary in entrants:
		others += 1 if entrant.get("kind", "local") == "remote" else 0
	for entrant: Dictionary in entrants:
		var j := Jumper.new()
		j.id = entrant.id
		j.called = str(entrant.get("name", ""))
		j.country = str(entrant.get("country", ""))
		j.kind = entrant.get("kind", "local")
		if j.kind == "rival":
			j.rival = entrant.get("rival", known.get(j.id, {}))
		else:
			j.set_level(Levels.of(entrant))
		j.figure = load("res://athletes/athlete.tscn").instantiate()
		var look := _look(entrant if j.rival.is_empty() else j.rival)
		j.pivot.add_child(j.figure)
		add_child(j.pivot)
		if not look.is_empty():
			j.figure.set_look(look)
		j.stand = j.figure.rig.stand_height
		if j.kind == "local" and focus == null:
			focus = j
			shown = j
			j.seat = _seat(0)
		else:
			var place: int
			if j.kind == "rival":
				others += 1
				place = others
			else:
				players += 1
				place = players
			j.seat = _seat(place)
			j.seated = place <= SEATS
		jumpers[j.id] = j
		_sit(j)
	if focus != null:
		focus.reset_run(top_speed(), kindness())
		_place(focus)


func press(entrant_id: int, action: StringName, at_s: float) -> void:
	var j: Jumper = jumpers.get(entrant_id)
	if j == null or j.kind != "local" or not _begun:
		return
	if action == &"action":
		j.held = true
	match j.phase:
		Jumper.Phase.REST:
			if action == &"action" and shown != j and clock_s - _watch_at > 0.6:
				_stop_watching()
		Jumper.Phase.CHOOSE:
			choose(j, action)
		Jumper.Phase.READY, Jumper.Phase.RUN:
			if action == &"action":
				if j.phase == Jumper.Phase.RUN:
					_action_on_run(j, at_s)
			else:
				if j.phase == Jumper.Phase.READY:
					j.enter(Jumper.Phase.RUN, at_s)
				j.drive.step(action, at_s)
		Jumper.Phase.PLANT:
			if action == &"action":
				j.slept = false
		Jumper.Phase.AIR:
			if action == &"action" and j.second < 0.0 and not j.judged and not j.ran_through:
				var ideal := second_ideal(j)
				j.second = maxf(0.0, ideal + j.eased(_flight_time(j, at_s) - ideal))
				j.flight = launch(j)
				moment.emit(second_moment(), {"id": j.id})


func release(entrant_id: int, action: StringName, at_s: float) -> void:
	var j: Jumper = jumpers.get(entrant_id)
	if j != null and action == &"action":
		j.held = false
	if j != null and action == &"action" and j.phase == Jumper.Phase.PLANT and not j.slept:
		_lift_off(j, _flight_time(j, at_s))


func advance(delta: float) -> void:
	super(delta)
	if not _begun:
		if clock_s < 0.0:
			return
		_begun = true
		for j: Jumper in jumpers.values():
			if j.kind == "local":
				_next(j)
	for j: Jumper in jumpers.values():
		if j.kind == "local":
			_advance_jumper(j, delta)
	if shown != null and shown.kind == "rival":
		_advance_jumper(shown, delta)
	elif shown != null and shown.kind == "remote" and shown.phase in [Jumper.Phase.AIR, Jumper.Phase.DOWN] and not shown.flight.is_empty():
		remote_flight(shown, _flight_time(shown, clock_s))
	_keep_watching()
	if shown != null:
		_place(shown)
		_cue.tell(cue(shown) if shown == focus else "", shown.pivot.position + Vector3(0, 2.0, 0))


## Bar events let the player pick a height. Others never enter that phase.
func choose(_j: Jumper, _action: StringName) -> void:
	pass


# --- One attempt ---

func _next(j: Jumper) -> void:
	if j == focus and shown != j:
		if shown != null:
			_sit(shown)
		shown = j
	j.reset_run(top_speed(), kindness())
	j.told = {}
	if next_attempt(j):
		moment.emit(&"attempt_start", {"id": j.id, "attempt": j.attempt})
		return
	j.enter(Jumper.Phase.OVER, clock_s)
	var mark := j.best()
	record(j.id, mark, OK if mark > 0.0 else FOUL)


## A press near the spot. Too early by no more than the level allows, it waits for the spot.
func _action_on_run(j: Jumper, at_s: float) -> void:
	if not in_reach(j):
		return
	var before := ideal_toe(j) - j.drive.distance
	var counts: float = minf(before * j.ease.pull, EARLY_MOST_M) if before < j.ease.early * maxf(j.drive.speed, 1.0) else j.eased_m(before)
	if before > 0.0 and counts < before - 0.01:
		j.waits = true
		j.toe_d = ideal_toe(j) - counts
	else:
		_plant(j, at_s)


## Where a late foot counts from.
func _eased_toe(j: Jumper, toe: float) -> float:
	var after := toe - ideal_toe(j)
	if after <= 0.0:
		return toe
	if j.ease.late > 0.0 and after <= j.ease.late * j.drive.speed + 0.3:
		return ideal_toe(j) - after * j.ease.pull
	return ideal_toe(j) + j.eased_m(after)


func _plant(j: Jumper, at_s: float) -> void:
	# The key went down between two steps, so the foot is a little further on than the figure.
	var toe := j.drive.distance + j.drive.speed * clampf(at_s - clock_s, -0.05, 0.05)
	j.toe_d = _eased_toe(j, toe)
	j.waits = false
	j.plant_speed = j.drive.speed
	j.plant_at = at_s
	j.hold = 0.0
	j.flight = launch(j)
	j.enter(Jumper.Phase.PLANT, at_s)
	moment.emit(&"plant", {"id": j.id})


func _lift_off(j: Jumper, held: float) -> void:
	j.hold = 0.0 if j.slept else clampf(hold_ideal() + j.eased(held - hold_ideal()), 0.0, hold_most())
	j.flight = launch(j)
	j.enter(Jumper.Phase.AIR, clock_s)
	moment.emit(&"take_off", {"id": j.id})


func _flight_time(j: Jumper, at_s: float) -> float:
	return maxf(0.0, (at_s - j.plant_at) * j.ease.pace)


func _advance_jumper(j: Jumper, delta: float) -> void:
	var here := clock_s - j.phase_at
	match j.phase:
		Jumper.Phase.CHOOSE:
			if here > START_LIMIT_S / 2.0:
				choose(j, &"action")
		Jumper.Phase.READY:
			if here > START_LIMIT_S:
				end_attempt(j, j.height, FOUL, "time", "Out of time", "Start your run within %d seconds" % int(START_LIMIT_S))
		Jumper.Phase.RUN:
			if j.kind == "rival":
				_advance_rival_run(j, delta)
				return
			j.drive.advance(delta, clock_s)
			run_step(j)
			if j.phase != Jumper.Phase.RUN:
				return
			if j.held and not j.waits and j.ease.early > 1.0 and j.drive.distance < ideal_toe(j):
				_action_on_run(j, clock_s)   # held since long before
			if j.waits and j.drive.distance >= j.toe_d:
				_plant(j, clock_s)
				if not j.held:
					_lift_off(j, 0.0)
			elif Levels.helps(j.level) and not j.waits and j.drive.distance > ideal_toe(j) + 0.3:
				j.slept = true
				_plant(j, clock_s)
			elif too_late(j):
				missed_take_off(j)
			elif here > RUN_LIMIT_S:
				end_attempt(j, j.height, FOUL, "time", "Out of time", "Keep running once you have started")
		Jumper.Phase.PLANT:
			var t := _flight_time(j, clock_s)
			if t >= hold_most() or j.slept and t > j.ease.late * j.ease.pace:
				_lift_off(j, hold_most())
			else:
				j.hold = t
				j.flight = launch(j)
		Jumper.Phase.AIR:
			var t := _flight_time(j, clock_s)
			if j.kind == "local" and Levels.helps(j.level) and j.second < 0.0 and not j.judged and t >= second_last(j):
				j.second = second_ideal(j) + HELP_OFF   # never pressed: done for the player, but not as well
				j.flight = launch(j)
			judge(j, t)
			if t >= j.flight.end and j.phase == Jumper.Phase.AIR:
				touch_down(j)
		Jumper.Phase.DOWN:
			if j.ran_through:
				j.drive.speed = move_toward(j.drive.speed, 0.0, delta * 9.0)
				j.drive.distance += j.drive.speed * delta
			if here > result_time(j) and j.kind == "local":
				j.enter(Jumper.Phase.REST, clock_s)
				if j != focus or not watch_now(j) or not _start_watching():
					_next(j)


func missed_take_off(j: Jumper) -> void:
	j.ran_through = true
	end_attempt(j, j.height, FOUL, "no_jump", "No jump", "Press and hold {action} before the line")


## For a mark along the way, such as the high jump's turn.
func run_step(_j: Jumper) -> void:
	pass


func touch_down(_j: Jumper) -> void:
	pass


## Writes the attempt down once and tells everybody.
func end_attempt(j: Jumper, mark: float, status: String, why: String, title: String, hint: String) -> void:
	j.judged = true
	j.told = {"title": title, "hint": hint}
	_write(j, mark, status, why)
	j.enter(Jumper.Phase.DOWN, clock_s)


func _write(j: Jumper, mark: float, status: String, why := "") -> void:
	var line := {"mark": Scoring.rounded(event_id(), mark), "status": status, "attempt": j.marks.size() + 1}
	j.marks.append(line)
	attempt_ended.emit(j.id, line)
	_tell(j, line, why)


## The moment that goes with a line on the card.
func _tell(j: Jumper, line: Dictionary, why: String) -> void:
	if line.status == OK:
		moment.emit(&"landing", {"id": j.id, "mark": line.mark, "shown": j == shown})
	else:
		moment.emit(&"foul", {"id": j.id, "why": why, "shown": j == shown})


# --- Watching others ---

func result_time(_j: Jumper) -> float:
	return RESULT_S


## Whether the player watches somebody else after this attempt.
func watch_now(_j: Jumper) -> bool:
	return true


func _start_watching() -> bool:
	settle_rivals(false)
	var pick := _someone_to_watch()
	if pick == null:
		settle_rivals(true)
		return false
	_show(pick)
	return true


func _show(pick: Jumper) -> void:
	if shown != null:
		_sit(shown)
	shown = pick
	_watched[pick.id] = int(_watched.get(pick.id, 0)) + 1
	_watch_count += 1
	_watch_at = clock_s
	watching_begins(pick)
	if pick.kind == "rival":
		var speed := pick.plant_speed
		pick.drive.speed = speed * 0.8
		pick.drive.distance = maxf(0.0, pick.toe_d - speed * 0.9 * RIVAL_ROLL_IN_S)
		pick.enter(Jumper.Phase.RUN, clock_s)


## A bar has to be put at this athlete's height, for one.
func watching_begins(_pick: Jumper) -> void:
	pass


## A player who is on the runway now, or else a rival whose turn it is.
func _someone_to_watch() -> Jumper:
	for j: Jumper in jumpers.values():
		var about_to := j.phase == Jumper.Phase.RUN or j.phase == Jumper.Phase.READY and clock_s - j.phase_at < 3.0
		if j.kind == "remote" and about_to:
			return j
	var waiting: Array = jumpers.values().filter(func(j: Jumper) -> bool: return j.kind == "rival")
	waiting.sort_custom(func(a: Jumper, b: Jumper) -> bool:
		var seen_a := int(_watched.get(a.id, 0))
		var seen_b := int(_watched.get(b.id, 0))
		return rival_interest(a) > rival_interest(b) if seen_a == seen_b else seen_a < seen_b)
	for j: Jumper in waiting:
		j.reset_run(top_speed(), kindness())
		if prepare_rival(j):
			return j
	return null


func rival_interest(_j: Jumper) -> float:
	return 0.0


func _keep_watching() -> void:
	if focus == null or focus.phase == Jumper.Phase.OVER:
		_watch_after_the_end()
		return
	if shown == focus or focus.phase != Jumper.Phase.REST:
		return
	var landed := shown.phase == Jumper.Phase.DOWN and clock_s - shown.phase_at > RESULT_S * 0.8
	var gone := shown.kind == "remote" and shown.phase in [Jumper.Phase.REST, Jumper.Phase.OVER, Jumper.Phase.CHOOSE]
	if landed or gone or clock_s - _watch_at > WATCH_LIMIT_S:
		_stop_watching()


func _stop_watching() -> void:
	settle_rivals(true)
	_next(focus)


## The local player has finished, or there is none. Show players who are still jumping, and close the rivals' cards.
func _watch_after_the_end() -> void:
	if focus == null and shown == null or shown == focus:
		settle_rivals(true)
	if shown != null and shown.kind == "remote" and shown.phase in [Jumper.Phase.RUN, Jumper.Phase.READY, Jumper.Phase.PLANT, Jumper.Phase.AIR]:
		return
	if shown != null and clock_s - shown.phase_at < RESULT_S:
		return
	for j: Jumper in jumpers.values():
		if j != shown and j.kind == "remote" and j.phase in [Jumper.Phase.READY, Jumper.Phase.RUN]:
			_show(j)
			return


func _advance_rival_run(j: Jumper, delta: float) -> void:
	j.drive.speed = move_toward(j.drive.speed, j.plant_speed, delta * j.plant_speed * 0.2 / (RIVAL_ROLL_IN_S * 0.8))
	j.drive.distance += j.drive.speed * delta
	if j.drive.distance >= j.toe_d:
		j.plant_at = clock_s
		moment.emit(&"take_off", {"id": j.id})
		j.enter(Jumper.Phase.AIR, clock_s)


# --- Other computers ---

## What launch() needs, rather than the flight itself: it is smaller, and the other computer works out the same jump.
func entrant_state(entrant_id: int) -> Dictionary:
	var j: Jumper = jumpers[entrant_id]
	var out := {"p": int(j.phase)}
	if height_now(j) > 0.0:
		out.h = height_now(j)
	if j.phase == Jumper.Phase.RUN or j.ran_through:
		out.d = j.drive.distance
		out.v = j.drive.speed
	elif j.phase in [Jumper.Phase.PLANT, Jumper.Phase.AIR, Jumper.Phase.DOWN] and not j.flight.is_empty():
		out.d = j.toe_d
		out.v = j.plant_speed
		out.o = j.hold
		out.t = clock_s - j.plant_at
		if j.second >= 0.0:
			out.s = j.second
	if out.has("d") and j.turn_d >= 0.0:
		out.c = j.turn_d
	return out


func apply_entrant_state(entrant_id: int, state: Dictionary, _at_s: float) -> void:
	var j: Jumper = jumpers.get(entrant_id)
	if j == null or j.kind != "remote" or not state.has("p"):
		return
	var phase := int(state.p)
	if phase != j.phase:
		if phase < Jumper.Phase.PLANT:
			j.reset_run(top_speed(), kindness())
			j.told = {}
		j.enter(phase as Jumper.Phase, clock_s)
	set_height_of(j, float(state.get("h", 0.0)))
	j.turn_d = float(state.get("c", -1.0))
	if state.has("t"):
		j.toe_d = state.d
		j.plant_speed = state.v
		j.hold = state.o
		j.second = float(state.get("s", -1.0))
		j.plant_at = clock_s - float(state.t)
		j.flight = launch(j)
	elif state.has("d"):
		j.drive.distance = state.d
		j.drive.speed = state.v
		j.ran_through = phase == Jumper.Phase.DOWN


## Also brings back a returning local player's own attempts.
func apply_attempt(entrant_id: int, attempt: Dictionary) -> void:
	var j: Jumper = jumpers.get(entrant_id)
	if j == null:
		return
	j.marks.append({"mark": attempt.mark, "status": attempt.status, "attempt": j.marks.size() + 1})
	if j.kind == "remote":
		var good: bool = attempt.status == OK
		j.told = {"title": Scoring.mark_text(event_id(), attempt.mark) if good else "Foul"}
	elif j.phase in [Jumper.Phase.CHOOSE, Jumper.Phase.READY]:
		_next(j)
	attempt_applied(j)


## Whether this athlete has the runway on this screen. A moment from another computer can't know that by itself.
func is_shown(entrant_id: int) -> bool:
	return shown != null and shown.id == entrant_id


func attempt_applied(_j: Jumper) -> void:
	pass


## Draw what follows from another computer's jump, such as a falling bar. Decide nothing.
func remote_flight(_j: Jumper, _t: float) -> void:
	pass


func height_now(_j: Jumper) -> float:
	return 0.0


func set_height_of(_j: Jumper, _height: float) -> void:
	pass


# --- Figures ---

static func _look(from: Dictionary) -> Dictionary:
	var out := from.duplicate()
	for key: String in ["kit", "skin", "trim"]:
		if out.get(key) is String:
			out[key] = Color(out[key])
	return out


## Two rows on the far side of the runway, facing it.
func _seat(index: int) -> Vector3:
	return Vector3(-2.5 - 0.8 * (index % 2), 0, 6.0 + 0.75 * index)


## The height of the ground, or of the mat, below a place in the event's own space.
func ground_under(_at: Vector3) -> float:
	return 0.0


## Only a few wait in the picture, so that the eye stays on the jumper.
func _sit(j: Jumper) -> void:
	j.pivot.visible = j.seated
	j.figure.set("ground", 0.0)
	JumpInk.put(j.pivot, Transform3D(Basis(Vector3.UP, -PI / 2.0), j.seat))
	j.figure.pose(&"stand", 0.0, 0.0)


func hips_transform(j: Jumper, basis_now: Basis, hips: Vector3) -> Transform3D:
	return Transform3D(basis_now, hips - basis_now * Vector3(0, j.stand, 0))


func _place(j: Jumper) -> void:
	j.pivot.visible = true
	if not j.flight.is_empty() and j.phase in [Jumper.Phase.PLANT, Jumper.Phase.AIR, Jumper.Phase.DOWN]:
		var t := _flight_time(j, clock_s)
		var now := body(j.flight, minf(t, j.flight.end))
		if t > j.flight.end:
			now = landed(j.flight, (t - j.flight.end) / j.ease.pace, now)
		now.hips = _carried(j, now.hips, now.basis)
		var facing := Basis(Quaternion.IDENTITY.slerp(j.carry_turn, 1.0 - smoothstep(0.0, CARRY_TURN_S, clock_s - j.carry_at))) * (now.basis as Basis)
		var at := hips_transform(j, facing, now.hips)
		j.figure.pose(now.move, now.progress, 0.0)
		if j.phase != Jumper.Phase.DOWN:
			# While the run melts into the flight, the figure's hips are not yet where the flight has them.
			at.origin += (now.hips - at * j.figure.rig.hips_place) * (1.0 - smoothstep(0.14, 0.34, clock_s - j.plant_at))
		JumpInk.put(j.pivot, at)
		_remember(j, now.hips)
		j.figure.set("ground", ground_under(now.hips))   # where the shadow falls
		flight_drawn(j, t)
		return
	j.figure.set("ground", 0.0)
	var spot := run_spot(j)
	JumpInk.put(j.pivot, Transform3D(Basis(Vector3.UP, spot.yaw) * Basis(Vector3.BACK, spot.lean), spot.pos))
	if j.drive.speed > 0.05:
		j.figure.pose(run_move(), j.drive.distance, j.drive.speed)
	else:
		j.figure.pose(&"stand", 0.0, 0.0)
	_remember(j, j.pivot.transform * j.figure.rig.hips_place)
	flight_drawn(j, -1.0)


## The hips go on from where they were seen last, and join the new path within CARRY_S. Without this the body would snap
## at the take-off, and whenever a press in the air changes the path.
func _carried(j: Jumper, hips: Vector3, facing: Basis) -> Vector3:
	var was: Dictionary = j.seen if j.seen.at < clock_s else j.seen_before   # one step may be drawn twice
	var since: float = clock_s - was.at
	var airborne := j.phase in [Jumper.Phase.PLANT, Jumper.Phase.AIR]
	if airborne and since > 0.0 and since < 0.06 and (not was.flying or j.second != was.second):
		j.carry = was.hips + was.speed * since - hips
		j.carry_turn = (was.basis * facing.inverse()).get_rotation_quaternion()
		# The way up is the jump itself, but forwards and sideways nobody changes speed in an instant.
		var t := _flight_time(j, clock_s)
		var goes: Vector3 = (body(j.flight, t + 0.01).hips - body(j.flight, t).hips) * 100.0 * j.ease.pace
		j.carry_speed = (was.speed - goes) * Vector3(1, 0, 1)
		j.carry_at = clock_s
	elif since > 0.06 or since < 0.0:
		j.carry = Vector3.ZERO
		j.carry_speed = Vector3.ZERO
		j.carry_turn = Quaternion.IDENTITY
	var s := clampf((clock_s - j.carry_at) / CARRY_S, 0.0, 1.0)
	return hips + j.carry * (1.0 - smoothstep(0.0, 1.0, s)) + j.carry_speed * CARRY_S * s * (1.0 - s) * (1.0 - s)


func _remember(j: Jumper, hips: Vector3) -> void:
	if j.seen.at < clock_s:
		j.seen_before = j.seen
	var since: float = clock_s - j.seen_before.at
	j.seen = {"at": clock_s, "hips": hips, "basis": j.pivot.transform.basis.orthonormalized(), "speed": (hips - j.seen_before.hips) / since if since < 0.06 else Vector3.ZERO,
		"second": j.second, "flying": j.phase in [Jumper.Phase.PLANT, Jumper.Phase.AIR, Jumper.Phase.DOWN]}


## The body after landing, s seconds on. last is where the flight ended.
func landed(_flight: Dictionary, _s: float, last: Dictionary) -> Dictionary:
	return last


## For what goes with the body, such as a pole. t is below 0 on the run-up.
func flight_drawn(_j: Jumper, _t: float) -> void:
	pass


# --- Playing by itself ---

## At skill 1 nothing is ever early or late.
func autoplay(entrant_id: int, skill := 0.7) -> void:
	var j: Jumper = jumpers[entrant_id]
	var loose := 1.0 - skill
	if j.auto.is_empty():
		j.auto = {"next": clock_s + 0.5, "steps": 0, "hold": hold_ideal() + _rng.randfn(0.0, 0.12) * loose,
			"late": _rng.randfn(0.0, 0.18) * loose, "short": 0.12 + absf(_rng.randfn(0.0, 1.3)) * loose, "turn": _rng.randfn(0.0, 1.0) * loose}
	var auto := j.auto
	match j.phase:
		Jumper.Phase.CHOOSE:
			if clock_s - j.phase_at > 0.5:
				press(entrant_id, &"action", clock_s)
		Jumper.Phase.READY, Jumper.Phase.RUN:
			if clock_s >= auto.next:
				press(entrant_id, &"step_left" if auto.steps % 2 == 0 else &"step_right", auto.next)
				auto.steps += 1
				auto.next += 1.0 / lerpf(5.0, RunDrive.BEST_RATE, skill)
			if j.phase == Jumper.Phase.RUN:
				auto_run(j)
		Jumper.Phase.PLANT:
			if _flight_time(j, clock_s) >= auto.hold:
				release(entrant_id, &"action", clock_s)
		Jumper.Phase.AIR:
			if j.second < 0.0 and _flight_time(j, clock_s) >= second_ideal(j) + auto.late:
				press(entrant_id, &"action", clock_s)


func auto_run(j: Jumper) -> void:
	if j.drive.distance >= ideal_toe(j) - j.auto.short:
		press(j.id, &"action", clock_s)


# --- What to press ---

## A few words for this very moment, or "". They begin with "!" when the moment has come.
func cue(j: Jumper) -> String:
	var lead: float = CUE_S * j.ease.pace
	match j.phase:
		Jumper.Phase.READY:
			return "{step_left} {step_right} {step_left} {step_right}"
		Jumper.Phase.RUN:
			return run_cue(j)
		Jumper.Phase.PLANT:
			if j.slept:
				return "!Hold {action}"
			return "!Let go" if j.hold > hold_ideal() - lead else "Keep holding"
		Jumper.Phase.AIR:
			if j.second >= 0.0 or j.judged or j.flight.is_empty():
				return ""
			var left := second_ideal(j) - _flight_time(j, clock_s)
			return "" if left < -0.15 else "!{action} now" if left < lead else "Wait for it"
	return ""


func run_cue(j: Jumper) -> String:
	if j.waits:
		return "Keep holding"
	return spot_cue(j, ideal_toe(j), "Hold {action}")


func spot_cue(j: Jumper, spot: float, what: String) -> String:
	var left := (spot - j.drive.distance) / maxf(j.drive.speed, 1.0)
	if left < CUE_S:
		return "!" + what
	return "Soon: " + what if left < 1.3 else "{step_left} {step_right}"


## Where to press, painted on the ground.
func _paint_zone(on: Flat) -> void:
	var j := focus
	if j == null or shown != j or not j.phase in [Jumper.Phase.READY, Jumper.Phase.RUN]:
		return
	var good := good_zone()
	var turned := j.turn_d
	if j.turn_d < 0.0:
		j.turn_d = expected_turn()
	var from := ideal_toe(j) - good.x - (0.5 if Levels.helps(j.level) else 0.0)
	var to := ideal_toe(j) + good.y
	var near := PackedVector2Array()
	var far := PackedVector2Array()
	var was := j.drive.distance
	for i in 7:
		j.drive.distance = lerpf(from, to, i / 6.0)
		var spot := run_spot(j)
		var across := Basis(Vector3.UP, spot.yaw) * Vector3(0.36, 0, 0)
		near.append(on.at(spot.pos + across))
		far.append(on.at(spot.pos - across))
	j.drive.distance = was
	j.turn_d = turned
	far.reverse()
	JumpInk.shape(on, near + far, FlatStyle.SUN)


# --- Screen ---

func hud(entrant_id: int) -> Dictionary:
	var j: Jumper = jumpers.get(entrant_id)
	if j == null:
		return {}
	var out := {"attempt": j.attempt, "marks": j.marks}
	if not _begun:
		out.title = "Get ready"
		return out
	if shown != null and shown != j:
		out.watching = shown.called
		out.title = shown.told.get("title", "")
		if out.title == "":
			out.title = "%s  %s" % [shown.called, shown.country]
		out.hint = "{action} to go on" if j.phase == Jumper.Phase.REST else ""
		return out
	if not j.told.is_empty():
		out.merge(j.told)
		return out
	var speed := {"id": "speed", "value": clampf(j.drive.speed / j.drive.top_speed, 0.0, 1.0)}
	match j.phase:
		Jumper.Phase.RUN:
			out.meters = [speed] + run_meters(j)
		Jumper.Phase.PLANT:
			var span := hold_most()
			var good: float = 0.05 + Levels.PLAYER[j.level].free_s * j.ease.pace
			out.meters = [{"id": "lift", "value": j.hold / span, "good_from": maxf(hold_ideal() - good, 0.0) / span,
				"good_to": (hold_ideal() + good) / span, "text": hold_text(j)}]
		Jumper.Phase.AIR:
			if not j.flight.is_empty() and not j.judged:
				var ideal := second_ideal(j)
				var span: float = ideal + 0.25
				var good: float = 0.06 + Levels.PLAYER[j.level].free_s * j.ease.pace
				out.meters = [{"id": str(second_moment()), "value": clampf(_flight_time(j, clock_s) / span, 0.0, 1.0),
					"good_from": maxf(ideal - good, 0.0) / span, "good_to": (ideal + good) / span, "text": ""}]
	return out


func run_meters(_j: Jumper) -> Array:
	return []


func hold_text(_j: Jumper) -> String:
	return ""


## A meter that fills over the last metres before a spot.
static func spot_meter(id: String, run: float, spot: float, slack_before: float, slack_after: float, text: String, lead_in := 14.0) -> Dictionary:
	var from := spot - lead_in
	var span := lead_in * 1.15
	return {"id": id, "value": clampf((run - from) / span, 0.0, 1.0), "good_from": (spot - slack_before - from) / span,
		"good_to": (spot + slack_after - from) / span, "text": text}


## A view in the event's own space. at is the place that anchor means.
func _seen_at(at: Vector3, width: float, anchor: Vector2) -> Dictionary:
	return {"look_at": transform * at, "width": width, "anchor": anchor, "course": &"straight"}
