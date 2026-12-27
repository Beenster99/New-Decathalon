class_name ThrowEvent
extends SportEvent
## What the shot put, discus and javelin share: three rounds, rivals, other players, flags, camera and screen texts.
## Each player has the circle to themselves on their own screen. Between their own throws they watch one other athlete.
## This node stands in the middle of the circle or on the javelin line. Subclasses give the controls and the movement.

const ATTEMPTS := 3
const START_LIMIT_S := 30.0         ## to start an attempt
const THROW_LIMIT_S := 14.0         ## and then to let go
const RESULT_S := 2.8               ## how long a result stays on show
const SKIP_AFTER_S := 0.8           ## so that the key that made the throw does not also skip the next one
const EASE_S := 0.8                 ## an athlete who walks off is posed until they have eased into standing
const FOUL_TEXT := {"step": "Stepped out", "sector": "Outside the lines", "cage": "Into the net", "time": "Out of time",
	"line": "Over the line"}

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
var _trail := MeshInstance3D.new()
var _trail_after_s := 0.0
var _view := {"position": Vector3(3, 2, 5), "look_at": Vector3(0, 1, 0), "fov": 50.0}


# What each event adds.

func _prepare() -> void:                                                        # ground, arcs, waiting places
	pass


func _make_implement() -> Node3D:
	return Node3D.new()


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
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(float(who.throw[2]))) * Basis(Vector3.RIGHT, ThrowFlight.tilt_at(who.flight, t)),
		ThrowFlight.point_at(who.flight, t))


func _start_view(_who: Thrower) -> Dictionary:
	return _view


func _tell(_who: Thrower) -> Dictionary:                                        # title, hint, meters
	return {}


## A rival's angle up, in degrees, for a good throw.
func _usual_lift() -> float:
	return 38.0


# The life of the event.

func setup(for_entrants: Array, options := {}) -> void:
	super(for_entrants, options)
	_seed = int(options.get("seed", 1))
	_difficulty = str(options.get("difficulty", "normal"))
	add_child(ground)
	_prepare()
	_implement = _make_implement()
	add_child(_implement)
	_trail.mesh = ImmediateMesh.new()
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.vertex_color_use_as_albedo = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = glow
	add_child(_trail)
	for entrant: Dictionary in entrants:
		var who := Thrower.new()
		who.id = entrant.id
		who.name = entrant.name
		who.kind = entrant.kind
		who.look = entrant.get("rival", entrant.get("look", {}))
		who.figure = load("res://athletes/athlete.tscn").instantiate()
		add_child(who.figure)
		if not who.look.is_empty():
			who.figure.set_look(who.look)
		who.home = _waiting_place(_throwers.size())
		_throwers[who.id] = who
		if who.kind == "local" and _mine == null:
			_mine = who
		_send_home(who)
	_shown = _mine if _mine != null else (_throwers.values()[0] if not _throwers.is_empty() else null)
	if _shown != null:
		_shown.enter(&"ready")
		_draw()


## Those who wait stand in loose rows beside the circle, clear of the camera.
func _waiting_place(number: int) -> Vector3:
	var row := number / 7
	return _waiting_corner() + Vector3(-row * 1.3 - 0.3 * sin(number * 2.4), 0, (number % 7) * 1.15 + 0.25 * sin(number * 1.7) + row * 0.5)


func _waiting_corner() -> Vector3:
	return Vector3(-5.0, 0, -1.0)


func _send_home(who: Thrower) -> void:
	who.figure.position = who.home
	who.figure.rotation = Vector3(0, atan2(who.home.x, who.home.z) + 0.2 * sin(who.id), 0)
	who.figure.pose(&"stand", 0.0, 0.0)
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
	who.t += delta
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
	if _loose != null:
		_loose.queue_free()
		_loose = null
	(_trail.mesh as ImmediateMesh).clear_surfaces()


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
	ground.set_flag(who.id, ground.spot(one.mark, one.side), _colour_of(who), "%.2f" % one.mark if who == _mine else "")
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
	var flying := who.phase == &"flight" and not who.flight.is_empty()
	_implement.visible = who.phase in [&"ready", &"build", &"go"] or flying or who.phase == &"down" and who.throw.is_empty()
	if flying:
		var t: float = who.t
		_implement.transform = _flying(who, t)
		_draw_trail(who.flight, t)
	elif _implement.visible:
		_implement.transform = _held(who)
	_aim(who)


## A short ribbon behind the flight, because a shot is hard to see from where it lands.
func _draw_trail(flight: Dictionary, t: float) -> void:
	var mesh := _trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var last := mini(int(t / ThrowFlight.STEP_S), flight.points.size() - 1)
	var first := maxi(int(_trail_after_s / ThrowFlight.STEP_S), last - 40)
	if last - first < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(first, last + 1):
		var share := float(i - first) / (last - first)
		var wide := Vector3((0.05 + 0.0009 * absf(flight.land.z)) * share, 0, 0)
		mesh.surface_set_color(Color(1.0, 0.42, 0.08, 0.9 * share))
		mesh.surface_add_vertex(flight.points[i] - wide)
		mesh.surface_set_color(Color(1.0, 0.42, 0.08, 0.9 * share))
		mesh.surface_add_vertex(flight.points[i] + wide)
	mesh.surface_end()


## The implement on the ground after landing. Jolt rolls it. This is only for show, because the mark is already known.
func _drop(who: Thrower) -> void:
	if who != _shown:
		return
	if _loose != null:
		_loose.queue_free()
	(_trail.mesh as ImmediateMesh).clear_surfaces()
	var points: PackedVector3Array = who.flight.points
	var speed := (points[-1] - points[-2]) / ThrowFlight.STEP_S
	_loose = _loose_implement(who, points[-1], speed)
	add_child(_loose)
	var turf := CPUParticles3D.new()
	turf.position = points[-1] + Vector3(0, 0.05, 0)
	turf.one_shot = true
	turf.explosiveness = 1.0
	turf.amount = 26
	turf.lifetime = 0.8
	turf.direction = Vector3(0, 1, -0.4)
	turf.spread = 40.0
	turf.initial_velocity_min = 1.0
	turf.initial_velocity_max = 3.2
	turf.mesh = SphereMesh.new()
	turf.mesh.radius = 0.022
	turf.mesh.height = 0.03
	turf.mesh.radial_segments = 6
	turf.mesh.rings = 3
	turf.mesh.material = ThrowGround._paint(Color(0.2, 0.26, 0.1))
	turf.finished.connect(turf.queue_free)
	add_child(turf)
	turf.emitting = true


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


func _aim(who: Thrower) -> void:
	var start := _start_view(who)
	if who.phase == &"flight" and not who.flight.is_empty() or who.phase == &"down" and not who.flight.is_empty():
		var land: Vector3 = who.flight.land
		var t: float = who.t if who.phase == &"flight" else who.flight.time
		var at := ThrowFlight.point_at(who.flight, t)
		# Follow from behind, further back the higher it flies, then settle beside the landing.
		var through: float = t / maxf(who.flight.time, 0.1)
		var share := smoothstep(0.0, 0.95, through)
		var reach := absf(land.z)
		var from: Vector3 = who.flight.points[0]
		var beside := Vector3(2.2 + reach * 0.025, 1.7 + reach * 0.018, 5.0 + reach * 0.05)
		var high := maxf(at.y - from.y, 0.0)
		var behind: Vector3 = start.position - Vector3(from.x, 0, from.z)
		var place := Vector3(at.x, 0, at.z) + behind.lerp(beside, share) + Vector3(0, high * 0.3, high * 0.85)
		var aim := Vector3(at.x, at.y * 0.72, at.z).lerp(land + Vector3(0, 0.6, 0), smoothstep(0.75, 1.0, through))
		_view = {"position": place, "look_at": Vector3(start.look_at).lerp(aim, smoothstep(0.0, 0.15, through)), "fov": lerpf(start.fov, 48.0, share)}
	else:
		_view = start


func camera() -> Dictionary:
	return {"position": position + _view.position, "look_at": position + _view.look_at, "fov": _view.fov}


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
			out.hint = "Press Space for your next throw" if _round < ATTEMPTS else "Press Space to go on"
		elif _mode == &"waiting":
			out.hint = "Waiting for the others to finish"
	return out


func _result_of(who: Thrower) -> Dictionary:
	if who.last.is_empty():
		return {}
	if who.last.status == FOUL:
		return {"title": FOUL_TEXT.get(who.why, "No throw"), "hint": "This one does not count"}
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
	return who.t + at_s - clock_s
