class_name ThrowEvent
extends SportEvent
## What the shot put, discus and javelin share: three rounds, rivals, other players, flags, view and screen texts.
## Each player has the circle to themselves on their own screen. Between their own throws they watch one other athlete.
## This node stands in the middle of the circle or on the javelin line. Subclasses give the controls and the movement.

const WALL_SHARE := 0.36          ## the stadium's wall stands this share of the view's width behind the middle
const ATTEMPTS := 3
const START_LIMIT_S := 30.0         ## to start an attempt
const THROW_LIMIT_S := 14.0         ## and then to let go
const RESULT_S := 2.8               ## how long a result stays on show
const SKIP_AFTER_S := 0.8           ## so that the key that made the throw does not also skip the next one
const EASE_S := 0.8                 ## an athlete who walks off is posed until they have eased into standing
const FOUL_TEXT := {"step": "Stepped out", "sector": "Outside the lines", "cage": "Into the net", "time": "Out of time",
	"line": "Over the line"}
const FOUL_HELP := {"step": "Act sooner, while the bar is in the green", "sector": "Wait for the green, and tap evenly",
	"cage": "Wait until the bar is in the green", "line": "Let go of {action} before the line", "time": "Start sooner"}

var ground := ThrowGround.new()
var _throwers := {}                 # entrant id -> Thrower
var _mine: Thrower
var _shown: Thrower                 # whoever is in the circle on this screen
var _mode := &"before"              # before, mine, watch, waiting
var _mode_t := 0.0
var _round := 0
var _due := {}                      # rival id -> event clock when this round's mark comes in
var _featured: Thrower              # the rival to watch this round
var _was_featured := {}
var _lead := -1.0
var _lead_id := -1
var _seed := 1
var _difficulty := "normal"
var _implement: Node3D
var _loose: Node3D
var _aloft := Node3D.new()          # part of the implement, and only visible while it flies
var _trail := ThrowTrail.new()
var _guide := Node3D.new()          # the arrow that shows the angle before letting go
var _guide_gap := 0.45             # metres from the hand to the start of the arrow
var _jumped := true                 # whoever is on show has just come to a new place
var _in_hand_at := -9               # the step of the game in which the implement was last in a hand
var _trail_after_s := 0.0
var _view := FlatView.START


# What each event adds.

func _prepare() -> void:                                                        # ground, arcs, waiting places
	pass


func _paint_implement(_on: Flat) -> void:
	pass


func _tap(_who: Thrower, _action: StringName, _at_s: float) -> void:
	pass


func _action_down(_who: Thrower, _at_s: float) -> void:
	pass


func _action_up(_who: Thrower, _at_s: float) -> void:
	pass


func _play(_who: Thrower, _delta: float) -> void:                               # ready, build and go
	pass


func _auto(_who: Thrower, _skill: float) -> void:
	pass


func _pose(_who: Thrower) -> void:
	pass


## Where the implement is while it is in the hand.
func _held(who: Thrower) -> Transform3D:
	return Transform3D(Basis(), to_local(who.figure.hand(&"r").origin))


## Where it is in the air.
func _flying(who: Thrower, t: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(float(who.throw[2]))) * Basis(Vector3.RIGHT, _drawn_tilt(who.flight, t)),
		ThrowFlight.point_at(who.flight, t))


## Metres across the picture before the throw and at the landing, and how far in front of the thrower to look.
func _close_views() -> Vector3:
	return Vector3(12.0, 11.0, 1.2)


## True while time goes by at the pace of the player's level: from the drive to the release.
func _is_paced(who: Thrower) -> bool:
	return who.phase == &"go"


## Degrees up if the hand opened now, or -1 when there is nothing to show yet.
func _guide_angle(_who: Thrower) -> float:
	return -1.0


func _tell(_who: Thrower) -> Dictionary:                                        # title, hint, meters
	return {}


## A rival's angle up, in degrees, for a good throw.
func _usual_lift() -> float:
	return 38.0


## How the implement lies on the picture, which may tell the flight more plainly than the sums do.
func _drawn_tilt(flight: Dictionary, t: float) -> float:
	return ThrowFlight.tilt_at(flight, t)


func _guide_from(_who: Thrower) -> Vector3:
	return _implement.position


# The life of the event.

func setup(for_entrants: Array, options := {}) -> void:
	super(for_entrants, options)
	_seed = int(options.get("seed", 1))
	_difficulty = str(options.get("difficulty", "normal"))
	add_child(ground)
	_prepare()
	_implement = _new_implement()
	add_child(_implement)
	_implement.add_child(_aloft)
	_aloft.visible = false
	_trail.layer_shift = -2
	_aloft.add_child(_trail)
	_guide.set_meta(&"not_in_replay", true)
	_guide.visible = false
	Flat.of(_guide, func(on: Flat) -> void: ThrowInk.guide(on, absf(_guide.rotation_degrees.x - _usual_lift()) < 7.0, _guide_gap), 60)
	add_child(_guide)
	for entrant: Dictionary in entrants:
		var who := Thrower.new()
		who.id = entrant.id
		who.name = entrant.name
		who.kind = entrant.kind
		who.nation = str(entrant.get("country", ""))
		who.look = entrant.get("rival", entrant)
		who.figure = load("res://athletes/athlete.tscn").instantiate()
		add_child(who.figure)
		if not who.look.is_empty():
			who.figure.set_look(who.look)
		# Rivals throw what was settled for them, at full pace.
		who.rules = ThrowLevel.of("hard" if who.kind == "rival" else Levels.of(entrant))
		who.home = _waiting_place(_throwers.size())
		_throwers[who.id] = who
		if who.kind == "local" and _mine == null:
			_mine = who
		_send_home(who)
	_shown = _mine if _mine != null else (_throwers.values()[0] if not _throwers.is_empty() else null)
	if _shown != null:
		_shown.enter(&"ready")
		_draw()


## Those who wait stand in loose rows behind the thrower, clear of the action.
func _waiting_place(number: int) -> Vector3:
	var row := number / 10
	return _waiting_corner() + Vector3(-row * 1.1 - 0.25 * sin(number * 2.4), 0, (number % 10) * 1.05 + 0.25 * sin(number * 1.7) + row * 0.5)


func _waiting_corner() -> Vector3:
	return Vector3(-2.4, 0, 3.2)


func _send_home(who: Thrower) -> void:
	who.figure.position = who.home
	who.figure.rotation = Vector3(0, atan2(who.home.x, who.home.z) + 0.2 * sin(who.id), 0)
	who.figure.pose(&"stand", 0.0, 0.0)
	who.figure.reset_physics_interpolation()
	who.easing_s = EASE_S


func press(entrant_id: int, action: StringName, at_s: float) -> void:
	var who: Thrower = _throwers.get(entrant_id)
	if who == null or _mode == &"before":
		return
	if who == _mine and _mode == &"watch":
		if action == &"action" and _mode_t > SKIP_AFTER_S:
			_end_watch()
		return
	if who.phase not in [&"ready", &"build", &"go"]:
		return
	if action == &"action":
		_action_down(who, at_s)
	else:
		_tap(who, action, at_s)


func release(entrant_id: int, action: StringName, at_s: float) -> void:
	var who: Thrower = _throwers.get(entrant_id)
	if who != null and action == &"action" and who.phase in [&"build", &"go"]:
		_action_up(who, at_s)


func advance(delta: float) -> void:
	super(delta)
	_mode_t += delta
	if _mode == &"before":
		if clock_s >= 0.0:
			_start_round(_round + 1)
	for who: Thrower in _throwers.values():
		if who.kind == "remote" or who == _shown or who == _mine:
			_step(who, delta)
	for who: Thrower in _throwers.values():
		if who != _shown and who.easing_s > 0.0:
			who.easing_s -= delta
			who.figure.pose(&"stand", 0.0, 0.0)
	for id: int in _due.keys():
		if clock_s >= _due[id]:
			_due.erase(id)
			_settle(_throwers[id])
	match _mode:
		&"mine":
			if _mine.phase == &"down" and _mine.t > RESULT_S:
				if _mine.tries.size() >= ATTEMPTS:
					_mine.enter(&"done")
				_watch()
		&"watch":
			if _shown.phase in [&"down", &"wait", &"done"] and _shown.t > RESULT_S * 0.8 or _mode_t > 24.0:
				_end_watch()
		&"waiting":
			if _shown == null or _shown.kind != "remote" or not _shown.is_acting():
				var busy := _busy_remote()
				if busy != null and (_shown == null or _shown.phase != &"down" or _shown.t > 2.0):
					_show(busy)
	_draw()


func _step(who: Thrower, delta: float) -> void:
	who.t += delta * (who.rules.pace if _is_paced(who) else 1.0)
	if who.is_acting() and _mode != &"before":
		who.since_start += delta
	if who.kind == "rival" and who == _shown and who.phase in [&"ready", &"build", &"go"]:
		_auto(who, 1.0)
	if who.phase in [&"ready", &"build", &"go"] and _mode != &"before":
		_play(who, delta)
		if who.kind == "local":
			if who.phase == &"ready" and who.since_start > START_LIMIT_S or who.phase in [&"build", &"go"] and who.since_start > START_LIMIT_S + THROW_LIMIT_S:
				_foul(who, "time")
	elif who.phase == &"flight" and who.kind != "remote" and who.t >= who.flight.time:
		_land(who)


func _start_round(number: int) -> void:
	_round = number
	_due.clear()
	var rivals := _throwers.values().filter(func(w: Thrower) -> bool: return w.kind == "rival")
	for who: Thrower in rivals:
		who.plan = _plan_for(who, number)
	# Watch the best throw of the round by someone not yet seen.
	var unseen := rivals.filter(func(w: Thrower) -> bool: return not _was_featured.has(w.id))
	var choice := unseen if not unseen.is_empty() else rivals
	choice.sort_custom(func(a: Thrower, b: Thrower) -> bool: return a.plan.mark > b.plan.mark if a.plan.why == b.plan.why else a.plan.why == "")
	_featured = choice[0] if not choice.is_empty() else null
	if _featured != null:
		_was_featured[_featured.id] = true
	for who: Thrower in rivals:
		if who != _featured:
			_due[who.id] = clock_s + 3.0 + _rng(who.id, number, "when").randf() * 14.0
	if _mine != null:
		_mode = &"mine"
		_mode_t = 0.0
		_mine.begin(number)
		_show(_mine)
		moment.emit(&"attempt_start", {"id": _mine.id, "attempt": number})
	else:
		_watch()


## A rival's throw is settled in advance, the same on every computer: the mark, the direction, and now and then a foul.
func _plan_for(who: Thrower, number: int) -> Dictionary:
	var rng := _rng(who.id, number, "throw")
	var mark := Rivals.mark(who.look, event_id(), _seed, _difficulty, number)
	var out := {"mark": Scoring.rounded(event_id(), mark), "side": rng.randfn(0.0, 0.3) * ground.half_angle,
		"up": _usual_lift() + rng.randfn(0.0, 2.0), "why": ""}
	out.side = clampf(out.side, -0.85 * ground.half_angle, 0.85 * ground.half_angle)
	if rng.randf() < 0.1 and (number < ATTEMPTS or who.best() > 0.0):
		out.why = "sector"
		out.side = ground.half_angle * (1.25 if rng.randf() < 0.5 else -1.25)
	return out


func _rng(id: int, number: int, what: String) -> RandomNumberGenerator:
	var out := RandomNumberGenerator.new()
	out.seed = hash("%d/%d/%s/%d/%s" % [_seed, id, event_id(), number, what])
	return out


## Gives a rival this round's mark at once, without showing the throw.
func _settle(who: Thrower) -> void:
	if who.tries.size() >= _round:
		return
	who.attempt = _round
	who.why = who.plan.why
	_add_try(who, who.plan.mark if who.why == "" else 0.0, who.plan.side)


func _watch() -> void:
	_mode = &"watch"
	_mode_t = 0.0
	for id: int in _due:
		_due[id] = minf(_due[id], clock_s + 0.3 + 3.0 * _rng(id, _round, "soon").randf())
	var busy := _busy_remote()
	if busy != null:
		_show(busy)
	elif _featured != null and _featured.tries.size() < _round:
		_featured.begin(_round)
		_show(_featured)
		moment.emit(&"attempt_start", {"id": _featured.id, "attempt": _round})
	else:
		_end_watch()


## Another player who has not let go yet, or only just.
func _busy_remote() -> Thrower:
	for who: Thrower in _throwers.values():
		if _results.has(who.id) or clock_s - who.heard_at > 3.0:
			continue
		if who.kind == "remote" and (who.phase in [&"ready", &"build", &"go"] or who.phase == &"flight" and who.t < 0.4):
			return who
	return null


func _end_watch() -> void:
	for who: Thrower in _throwers.values():
		if who.kind == "rival":
			_settle(who)
	_due.clear()
	if _round < ATTEMPTS:
		_start_round(_round + 1)
		return
	_mode = &"waiting"
	_mode_t = 0.0
	for who: Thrower in _throwers.values():
		if who.kind == "rival":
			_record_best(who)


func _show(who: Thrower) -> void:
	if _shown != null and _shown != who:
		_send_home(_shown)
	_shown = who
	_jumped = true
	if _loose != null:
		_loose.queue_free()
		_loose = null


## The thrower lets go. at is measured from the middle of the circle.
func _let_go(who: Thrower, speed: float, up: float, side: float, at: Vector3, late_s := 0.0) -> void:
	if who.kind == "rival":
		up = who.plan.up
		side = who.plan.side
		speed = ThrowFlight.speed_for(event_id(), who.plan.mark, up, side, at, ground)
	who.throw = [snappedf(speed, 0.001), snappedf(up, 0.01), snappedf(side, 0.01), snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
	_work_out_flight(who)
	who.enter(&"flight", late_s)
	moment.emit(&"release", {"id": who.id})


func _work_out_flight(who: Thrower) -> void:
	var r := who.throw
	who.flight = ThrowFlight.fly(event_id(), r[0], r[1], r[2], Vector3(r[3], r[4], r[5]))


## An attempt that ends before the landing.
func _foul(who: Thrower, why: String) -> void:
	who.why = why
	who.enter(&"down")
	_add_try(who, 0.0, 0.0)


func _land(who: Thrower) -> void:
	var land: Vector3 = who.flight.land
	var mark := ground.measure(land)
	if not ground.is_inside(land) and who.why == "":
		who.why = "sector"
	if who.kind == "rival":
		mark = who.plan.mark
		who.why = who.plan.why
	who.enter(&"down")
	_drop(who)
	_add_try(who, mark if who.why == "" else 0.0, ground.side_of(land))


func _add_try(who: Thrower, mark: float, side: float) -> void:
	var one := {"mark": Scoring.rounded(event_id(), mark), "status": OK if who.why == "" else FOUL, "side": side}
	var best := who.best()
	who.tries.append(one)
	who.last = one
	_tell_result(who, one, best)
	if who.kind == "local" and who.tries.size() == ATTEMPTS:
		_record_best(who)


func _tell_result(who: Thrower, one: Dictionary, best: float) -> void:
	var on_show := who == _shown and _mode != &"before"
	if one.status == OK:
		moment.emit(&"landing", {"id": who.id, "mark": one.mark, "shown": on_show})
	else:
		moment.emit(&"foul", {"id": who.id, "why": who.why, "shown": on_show})
	if _mark_ground(who, one, best):
		moment.emit(&"lead_change", {"id": who.id})
	attempt_ended.emit(who.id, {"mark": one.mark, "status": one.status, "attempt": who.tries.size(), "side": snappedf(one.side, 0.1), "why": who.why})


## Moves the thrower's flag and the lead line. Returns true when the lead has passed to them from someone else.
func _mark_ground(who: Thrower, one: Dictionary, best: float) -> bool:
	if one.status != OK or one.mark <= best:
		return false
	ground.set_flag(who.id, ground.spot(one.mark, one.side), _colour_of(who), who.nation, "%.2f" % one.mark if who == _mine else "")
	if one.mark <= _lead:
		return false
	_lead = one.mark
	ground.set_lead(_lead, "Lead %.2f" % _lead)
	var passed := _lead_id not in [-1, who.id]
	_lead_id = who.id
	return passed


func _record_best(who: Thrower) -> void:
	var best := who.best()
	record(who.id, maxf(best, 0.0), OK if best > 0.0 else FOUL)


static func _colour_of(who: Thrower) -> Color:
	return Color(str(who.look.kit)) if who.look.has("kit") else Color(0.95, 0.35, 0.16)


# Other computers.

func entrant_state(entrant_id: int) -> Dictionary:
	return _throwers[entrant_id].pack()


func apply_entrant_state(entrant_id: int, state: Dictionary, _at_s: float) -> void:
	var who: Thrower = _throwers.get(entrant_id)
	if who == null or who.kind != "remote" or not state.has("p"):
		return
	who.heard_at = clock_s
	var was := who.phase
	if who.unpack(state):
		_work_out_flight(who)
	if who.phase == &"down" and was != &"down" and who == _shown and not who.flight.is_empty():
		_drop(who)


## A remote thrower's attempt, or one of the local player's own from before they left and came back.
func apply_attempt(entrant_id: int, attempt: Dictionary) -> void:
	var who: Thrower = _throwers.get(entrant_id)
	if who == null or int(attempt.attempt) != who.tries.size() + 1 or who.tries.size() >= ATTEMPTS:
		return
	var side := float(attempt.get("side", 0.0))
	if not attempt.has("side") and not who.flight.is_empty() and who.attempt == int(attempt.attempt):
		side = ground.side_of(who.flight.land)
	var one := {"mark": float(attempt.mark), "status": str(attempt.status), "side": side}
	var best := who.best()
	who.tries.append(one)
	who.last = one
	who.why = str(attempt.get("why", who.why))
	_mark_ground(who, one, best)
	if who == _mine:
		_catch_up()


## The local player is back in an event that went on without them: earlier rounds are over for the rivals too.
func _catch_up() -> void:
	var made := _mine.tries.size()
	for number in range(1, made + 1):
		_round = number
		for who: Thrower in _throwers.values():
			if who.kind == "rival" and who.tries.size() < number:
				who.plan = _plan_for(who, number)
				_settle(who)
	_due.clear()
	if made == ATTEMPTS:
		_mine.enter(&"done")
		_record_best(_mine)
		_end_watch()
	elif _mode != &"before":
		_start_round(made + 1)


# Pictures.

func _draw() -> void:
	if _shown == null:
		return
	var who := _shown
	_pose(who)
	if _jumped:                          # nobody slides from where they were before
		who.figure.reset_physics_interpolation()
	var flying := who.phase == &"flight" and not who.flight.is_empty()
	_implement.visible = who.phase in [&"ready", &"build", &"go"] or flying or who.phase == &"down" and who.throw.is_empty()
	_aloft.visible = flying and who.t > _trail_after_s
	if flying:
		_implement.transform = _flying(who, who.t)
	elif _implement.visible:
		_implement.transform = _held(who)
	_in_hand_at = Engine.get_physics_frames() if _implement.visible and not flying else -9
	# In the hand it follows the picture of the hand, see _process(). In the air it is smoothed like everything else.
	var smoothing := PHYSICS_INTERPOLATION_MODE_INHERIT if flying else PHYSICS_INTERPOLATION_MODE_OFF
	if _implement.physics_interpolation_mode != smoothing or _jumped:
		_implement.physics_interpolation_mode = smoothing
		_implement.reset_physics_interpolation()
	_jumped = false
	var was_shown := _guide.visible
	var up := _guide_angle(who) if who.phase in [&"build", &"go"] else -1.0
	_guide.visible = up >= 0.0
	if _guide.visible:
		_guide.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(up)), _guide_from(who))
		if not was_shown:
			_guide.reset_physics_interpolation()
	_aim(who)


## Between two steps of the game the body is drawn a little behind its newest place, so what it holds goes back as far.
func _process(_delta: float) -> void:
	if _shown == null or Engine.get_physics_frames() - _in_hand_at > 2 or physics_interpolation_mode == PHYSICS_INTERPOLATION_MODE_OFF:     # off in a replay
		return
	var body := _shown.figure
	_implement.transform = _held(_shown)
	_implement.global_position += body.get_global_transform_interpolated().origin - body.global_position


## The implement on the ground after landing. Jolt rolls it. This is only for show, because the mark is already known.
func _drop(who: Thrower) -> void:
	if who != _shown:
		return
	if _loose != null:
		_loose.queue_free()
	var points: PackedVector3Array = who.flight.points
	var speed := (points[-1] - points[-2]) / ThrowFlight.STEP_S
	_loose = _loose_implement(who, points[-1], speed)
	add_child(_loose)
	_loose.reset_physics_interpolation()
	var turf := Node3D.new()
	turf.set_meta(&"not_in_replay", true)
	turf.position = points[-1]
	var from_s := clock_s
	Flat.of(turf, func(on: Flat) -> void: ThrowInk.turf(on, clock_s - from_s), 3)
	add_child(turf)
	get_tree().create_timer(2.0).timeout.connect(turf.queue_free)


func _new_implement() -> Node3D:
	var out := Node3D.new()
	Flat.of(out, _paint_implement, 2)
	return out


func _loose_implement(_who: Thrower, _at: Vector3, _speed: Vector3) -> Node3D:
	return Node3D.new()


static func _body(mass: float, shape: Shape3D, at: Vector3, speed: Vector3, picture: Node3D) -> RigidBody3D:
	var out := RigidBody3D.new()
	out.mass = mass
	out.collision_layer = 8
	out.collision_mask = 1
	out.linear_damp = 1.2
	out.angular_damp = 1.5
	out.position = at
	out.linear_velocity = speed
	out.physics_material_override = PhysicsMaterial.new()
	out.physics_material_override.friction = 0.9
	var holder := CollisionShape3D.new()
	holder.shape = shape
	out.add_child(holder)
	out.add_child(picture)
	return out


## Close on the thrower, then along with the flight and as wide as it takes to see it and the ground together, then close
## on the landing.
func _aim(who: Thrower) -> void:
	var close := _close_views()
	if who.phase in [&"flight", &"down"] and not who.flight.is_empty():
		_view = _view_of(ThrowFlight.point_at(who.flight, who.t if who.phase == &"flight" else who.flight.time),
			clampf(who.t / who.flight.time, 0.0, 1.0) if who.phase == &"flight" else 1.0)
	else:
		_view = {"look_at": to_global(Vector3(0, 0, who.figure.position.z - close.z)), "width": close.x, "anchor": Vector2(0.45, 0.7)}


## through is 0 as the throw leaves the hand and 1 as it lands.
func _view_of(thing: Vector3, through: float) -> Dictionary:
	var close := _close_views()
	# Between the display at the top and the ground line there are about 560 of the 1080 pixels.
	var needed := (thing.y + 1.2) * FlatView.SCREEN.x / 560.0
	var base := exp(lerpf(log(close.x), log(close.y), smoothstep(0.0, 1.0, through)))
	# The far sector line must stay on the grass, up to the right edge in flight and near the middle after landing.
	var out := maxf(ground.apex.z - thing.z, 0.0)
	var slope := tan(deg_to_rad(ground.half_angle))
	var edge := lerpf(0.5, 0.1, smoothstep(0.85, 1.0, through))
	base = maxf(base, (out * slope + maxf(thing.x, 0.0)) / (WALL_SHARE - edge * slope))
	var ahead := close.z * (1.0 - smoothstep(0.0, 0.35, through))
	return {"look_at": to_global(Vector3(thing.x * smoothstep(0.0, 0.6, through), 0, thing.z - ahead)), "width": maxf(base, needed),
		"anchor": Vector2(lerpf(0.45, 0.5, through), lerpf(0.7, 0.76, smoothstep(0.0, 0.3, through)))}


func view() -> Dictionary:
	return _view


# Words.

func hud(entrant_id: int) -> Dictionary:
	var me: Thrower = _throwers.get(entrant_id)
	if me == null:
		return {}
	var out := {"attempt": clampi(me.tries.size() + (0 if me.phase in [&"down", &"done"] else 1), 1, ATTEMPTS), "attempts": ATTEMPTS,
		"marks": me.tries.map(func(one: Dictionary) -> Dictionary: return {"mark": one.mark, "status": one.status})}
	if _shown == me or _shown == null:
		out.merge(_result_of(me) if me.phase == &"down" else _tell(me))
		if me.phase == &"done":
			out.title = "Best %.2f m" % me.best() if me.best() > 0.0 else "No mark"
	else:
		out.watching = _shown.name
		out.merge(_result_of(_shown) if _shown.phase == &"down" else {"title": ""})
		if _mode == &"watch":
			out.hint = "{action} for your next throw" if _round < ATTEMPTS else "{action} to go on"
		elif _mode == &"waiting":
			out.hint = "Waiting for the others to finish"
	return out


func _result_of(who: Thrower) -> Dictionary:
	if who.last.is_empty():
		return {}
	if who.last.status == FOUL:
		return {"title": FOUL_TEXT.get(who.why, "No throw"), "hint": "%s.  This one does not count" % FOUL_HELP[who.why] if FOUL_HELP.has(who.why) else "This one does not count"}
	var hint := "%d points" % Scoring.points(event_id(), who.last.mark)
	if who.tries.size() > 1 and who.last.mark >= who.best():
		hint += ".  Best so far"
	return {"title": "%.2f m" % who.last.mark, "hint": hint}


func autoplay(entrant_id: int, skill := 0.7) -> void:
	var who: Thrower = _throwers.get(entrant_id)
	if who == null or _mode == &"before":
		return
	if who == _mine and _mode == &"mine" and who.phase in [&"ready", &"build", &"go"]:
		_auto(who, skill)


## Taps the two keys in turn at this rate. at is when the event clock says the next one is due.
func _auto_taps(who: Thrower, rate: float) -> void:
	while clock_s >= who.auto.get_or_add("next", clock_s + 0.4):
		who.auto.n = who.auto.get("n", 0) + 1
		press_as(who, &"step_left" if who.auto.n % 2 else &"step_right", who.auto.next)
		who.auto.next += 1.0 / rate


## Like press, but for whoever is on show.
func press_as(who: Thrower, action: StringName, at_s: float) -> void:
	if who.phase not in [&"ready", &"build", &"go"]:
		return
	if action == &"action":
		_action_down(who, at_s)
	else:
		_tap(who, action, at_s)


## The time in this thrower's phase when the event clock showed at_s.
func _when(who: Thrower, at_s: float) -> float:
	return who.t + (at_s - clock_s) * (who.rules.pace if _is_paced(who) else 1.0)


## When the screen should say "now": early enough to react to, and not before it would count.
func _is_time(who: Thrower, best: float) -> bool:
	return who.t > best - maxf(who.rules.early, 0.2 * who.rules.pace)


## With help a throw always comes down between the lines.
func _side_of_throw(who: Thrower, side: float) -> float:
	return clampf(side, -0.6 * ground.half_angle, 0.6 * ground.half_angle) if who.rules.help else side
