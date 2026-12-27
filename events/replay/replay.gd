class_name Replay
extends Node
## Remembers what an event looked like and shows the player's best moment again from another camera.
##
## It works with any SportEvent, because it knows nothing about sport: it notes where every moving part of the event was,
## thirty times a second, for the last few seconds. When the player's attempt ends the clip is kept if it is their best.
## play() then puts the parts back where they were, frame by frame. The event may go on underneath without harm.
##
##   var replay := Replay.attach(event, Net.local_entrant_id())
##   if replay.play(): while replay.playing, use replay.camera() and replay.hud(); replay.ended says when it is over.

signal ended

const SAMPLE_S := 1.0 / 30.0
const TRIM_TURNS := 30
const REMEMBER_S := 16.0        ## long enough for a javelin's run, flight and landing
const AFTER_S := 1.3            ## goes on this long after the end of the attempt
const BEFORE_RACE_S := 2.6
const BEFORE_ACTION_S := 1.5
const SLOW := 0.35
const SLOW_BEFORE_S := 0.45
const SLOW_AFTER_S := 0.4

var event: SportEvent
var entrant_id := 0
var playing := false
var clip := {}                  ## {from, to, keys, mark, tracks, spots, focus}

var _tracks := {}               # Node3D -> Track
var _spots := Track.new()       # where the athlete was, in the world
var _focus := Track.new()       # and the implement, if there is one
var _figure: Node3D
var _now := 0.0
var _next_sample := 0.0
var _trim_turn := 0
var _acted_at := -INF           # the last take-off or release
var _waiting := {}              # an attempt that has ended, until AFTER_S has passed
var _at := 0.0
var _shot := -1
var _cut := false
var _before := {}               # how things stood when the replay began


## What one part did. Only changes are kept.
class Track:
	var times := PackedFloat32Array()
	var places: Array = []      # Transform3D, or for a skeleton an array of them
	var shown := PackedByteArray()
	var checked_at := 0.0

	func note(t: float, place: Variant, visible: bool) -> void:
		var last := times.size() - 1
		if last >= 0 and places[last] == place and bool(shown[last]) == visible:
			checked_at = t
			return
		if last >= 0 and checked_at > times[last]:
			_add(checked_at, places[last], bool(shown[last]))   # it stood still until now
		_add(t, place, visible)
		checked_at = t

	func _add(t: float, place: Variant, visible: bool) -> void:
		times.append(t)
		places.append(place)
		shown.append(1 if visible else 0)

	func forget_before(t: float) -> void:
		var i := maxi(times.bsearch(t) - 1, 0)
		if i > 0:
			times = times.slice(i)
			places = places.slice(i)
			shown = shown.slice(i)

	func part(from: float, to: float) -> Track:
		var out := Track.new()
		var a := maxi(times.bsearch(from) - 1, 0)
		var b := mini(times.bsearch(to) + 1, times.size())
		out.times = times.slice(a, b)
		out.places = places.slice(a, b)
		out.shown = shown.slice(a, b)
		out.checked_at = checked_at
		return out

	func visible_at(t: float) -> bool:
		if times.is_empty() or t < times[0] - SAMPLE_S:
			return false
		return bool(shown[clampi(times.bsearch(t, false) - 1, 0, times.size() - 1)])

	func at(t: float) -> Variant:
		var i := times.bsearch(t, false) - 1
		if i < 0:
			return places[0]
		if i >= times.size() - 1:
			return places[-1]
		var share := (t - times[i]) / maxf(times[i + 1] - times[i], 0.0001)
		if places[i] is Transform3D:
			return Replay.between(places[i], places[i + 1], share)
		var out := []
		for bone in places[i].size():
			out.append(Replay.between(places[i][bone], places[i + 1][bone], share))
		return out


static func between(a: Transform3D, b: Transform3D, share: float) -> Transform3D:
	# Something thrown away and brought back did not travel the distance.
	if a.origin.distance_squared_to(b.origin) > 9.0:
		return a if share < 0.5 else b
	return a.interpolate_with(b, share)


static func attach(to: SportEvent, for_entrant: int) -> Replay:
	var out := Replay.new()
	out.event = to
	out.entrant_id = for_entrant
	to.add_child(out)
	return out


func _ready() -> void:
	_figure = _figure_of(event, entrant_id)
	_know(event)
	get_tree().node_added.connect(_on_node_added)
	event.moment.connect(_on_moment)
	event.attempt_ended.connect(_on_attempt)


## The event's own children are stepped after the game has moved the event on.
func _physics_process(_delta: float) -> void:
	record()


func _process(delta: float) -> void:
	if playing:
		step(delta)


# --- Remembering ---

func record() -> void:
	_now = event.clock_s
	if playing or _now < _next_sample:
		return
	_next_sample = maxf(_next_sample + SAMPLE_S, _now)
	for node: Variant in _tracks.keys():   # it may have been freed since
		if not is_instance_valid(node):
			continue
		var track: Track = _tracks[node]
		if node is Skeleton3D:
			var bones := []
			for i in node.get_bone_count():
				bones.append(node.get_bone_pose(i))
			track.note(_now, bones, node.visible)
		else:
			track.note(_now, node.transform, node.visible)
	if _figure != null:
		_spots.note(_now, _figure.global_transform, true)
	var thrown := _implement()
	if thrown != null:
		_focus.note(_now, thrown.global_transform, thrown.visible)
	if not _waiting.is_empty() and _now >= _waiting.end + AFTER_S:
		_keep(_waiting)
		_waiting = {}
	# A few at a time, so that no single step has to do all of it.
	var nodes := _tracks.keys()
	for i in range(_trim_turn, nodes.size(), TRIM_TURNS):
		if is_instance_valid(nodes[i]):
			_tracks[nodes[i]].forget_before(_now - REMEMBER_S)
		else:
			_tracks.erase(nodes[i])
	_trim_turn = (_trim_turn + 1) % TRIM_TURNS
	if _trim_turn == 0:
		_spots.forget_before(_now - REMEMBER_S)
		_focus.forget_before(_now - REMEMBER_S)


func _on_node_added(node: Node) -> void:
	if event.is_ancestor_of(node):
		_know_one(node)


func _know(node: Node) -> void:
	for child in node.get_children():
		_know_one(child)
		_know(child)


func _know_one(node: Node) -> void:
	# Bones carry their attachments along, and shapes follow their body.
	if node is Node3D and not (node is BoneAttachment3D or node is CollisionShape3D or node.has_meta(&"not_in_replay")):
		_tracks[node] = Track.new()


func _on_moment(what: StringName, data: Dictionary) -> void:
	if data.get("id", -1) == entrant_id and what in [&"take_off", &"release"] and not Scoring.is_race(event.event_id()):
		_acted_at = event.clock_s


func _on_attempt(id: int, attempt: Dictionary) -> void:
	if id != entrant_id or attempt.status != SportEvent.OK:
		return
	var better: bool = clip.is_empty() or (attempt.mark < clip.mark) == Scoring.is_race(event.event_id())
	if better:
		_waiting = {"mark": attempt.mark, "end": event.clock_s, "acted": _acted_at if event.clock_s - _acted_at < REMEMBER_S - 3.0 else -INF}


func _keep(attempt: Dictionary) -> void:
	var keys := [attempt.end]
	var from: float = attempt.end - BEFORE_RACE_S
	if attempt.acted > -INF:
		keys.push_front(attempt.acted)
		from = attempt.acted - BEFORE_ACTION_S
	var to: float = attempt.end + AFTER_S
	clip = {"from": from, "to": to, "keys": keys, "mark": attempt.mark, "tracks": {},
		"spots": _spots.part(from, to), "focus": _focus.part(from, to)}
	for node: Variant in _tracks:
		if is_instance_valid(node) and not _tracks[node].times.is_empty():
			clip.tracks[node] = _tracks[node].part(from, to)


# --- Showing ---

## False if there is nothing worth showing: no good attempt, or it is not over yet.
func play() -> bool:
	if not _waiting.is_empty() and _now > _waiting.end + 0.3:
		_keep(_waiting)
		_waiting = {}
	if clip.is_empty() or clip.spots.times.is_empty() or playing:
		return false
	_before.clear()
	for node: Variant in clip.tracks:
		if is_instance_valid(node):
			_before[node] = [_place_of(node), node.visible, node is RigidBody3D and node.freeze]
			if node is RigidBody3D:
				node.freeze = true
	# What came later has no place in it, such as the shot of a later attempt.
	for node: Variant in _tracks:
		if is_instance_valid(node) and not clip.tracks.has(node):
			_before[node] = [_place_of(node), node.visible, node is RigidBody3D and node.freeze]
			node.visible = false
	playing = true
	_at = clip.from
	_shot = -1
	step(0.0)
	return true


## One frame of the replay.
func step(delta: float) -> void:
	_at += delta * _pace(_at)
	if _at >= clip.to:
		stop()
		return
	for node: Variant in clip.tracks:
		if is_instance_valid(node):
			var track: Track = clip.tracks[node]
			node.visible = track.visible_at(_at)
			if node.visible:
				_put(node, track.at(_at))
	# The one that rolls on after landing may be gone by now, so the thrown one stays where it came down.
	var thrown := _implement()
	if thrown != null and not thrown.visible and _at > clip.keys[-1] - SLOW_BEFORE_S:
		thrown.visible = true
		thrown.global_transform = clip.focus.at(clip.keys[-1] - SAMPLE_S * 2.0)


func stop() -> void:
	if not playing:
		return
	playing = false
	for node: Variant in _before:
		if is_instance_valid(node):
			_put(node, _before[node][0])
			node.visible = _before[node][1]
			if node is RigidBody3D:
				node.freeze = _before[node][2]
	_before.clear()
	ended.emit()


func _pace(t: float) -> float:
	for key: float in clip.keys:
		if t > key - SLOW_BEFORE_S and t < key + SLOW_AFTER_S:
			return SLOW
	return 1.0


## Until the replay has its own side-on view it shows the event's.
func view() -> Dictionary:
	return event.view()


## {position, look_at, fov, cut}. cut is true when the view jumps, so that nothing sweeps across the stadium.
func camera() -> Dictionary:
	var spot: Vector3 = clip.spots.at(_at).origin
	var end: float = clip.keys[-1]
	var shot := 0
	var out := {}
	if Scoring.is_race(event.event_id()):
		# Low on the infield, far enough past the line to see by the posts of the arch.
		var line: Transform3D = clip.spots.at(end)
		var ahead := -line.basis.z.normalized()
		var left := Vector3.UP.cross(ahead)
		var out_m := maxf(TrackPlan.from_middle(line.origin) - TrackPlan.BEND_RADIUS, 0.0) + 1.5
		out = {"position": line.origin + ahead * 6.5 + left * out_m + Vector3(0, 1.25, 0), "look_at": spot + Vector3(0, 0.95, 0), "fov": 46.0}
	elif not clip.focus.times.is_empty() and _at > clip.keys[0] + 0.55 and clip.keys.size() > 1:
		# Waiting where the throw comes down.
		shot = 1
		var from: Vector3 = clip.focus.at(clip.keys[0]).origin
		var land: Vector3 = clip.focus.at(end - SAMPLE_S * 2.0).origin
		var along := Vector3(land.x - from.x, 0, land.z - from.z).normalized()
		var reach := from.distance_to(land)
		var thing: Vector3 = clip.focus.at(minf(_at, end - SAMPLE_S * 2.0)).origin
		out = {"position": Vector3(land.x, 0, land.z) + along * (4.0 + reach * 0.05) + along.cross(Vector3.UP) * 2.6 + Vector3(0, 1.3, 0),
			"look_at": Vector3(thing.x, maxf(thing.y, 0.4), thing.z), "fov": 44.0}
	else:
		# Beside the take-off or the throw. Every field event goes towards -Z.
		var acted: Vector3 = clip.spots.at(clip.keys[0]).origin
		var over: Vector3 = clip.spots.at(end).origin
		var highest := 0.0
		for place: Transform3D in clip.spots.places:
			highest = maxf(highest, place.origin.y)
		var middle := Vector3((acted.x + over.x) / 2.0, 0, lerpf(acted.z, over.z, 0.7))
		var wide := 3.8 + maxf(highest - 0.8, 0.0) * 0.9
		out = {"position": middle + Vector3(wide, 1.5, -1.6), "look_at": spot + Vector3(0, 1.0, 0), "fov": 52.0}
	out.cut = shot != _shot
	_shot = shot
	return out


func hud() -> Dictionary:
	return {"title": "Replay", "hint": "Press the action key to go on"}


# --- Small things ---

static func _place_of(node: Node3D) -> Variant:
	if node is Skeleton3D:
		var out := []
		for i in node.get_bone_count():
			out.append(node.get_bone_pose(i))
		return out
	return node.transform


static func _put(node: Node3D, place: Variant) -> void:
	if node is Skeleton3D:
		for i in place.size():
			node.set_bone_pose(i, place[i])
	else:
		node.transform = place


func _implement() -> Node3D:
	return event.get(&"_implement") as Node3D


## The athlete an entrant is drawn with, whichever kind of event this is.
static func _figure_of(of: SportEvent, id: int) -> Node3D:
	if of.has_method(&"figure_of"):
		return of.call(&"figure_of", id)
	for list: StringName in [&"_runners", &"jumpers", &"_throwers"]:
		var all: Variant = of.get(list)
		if all is Dictionary and all.has(id):
			return all[id].figure
	return null
