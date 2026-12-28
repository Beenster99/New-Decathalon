class_name Speech
extends Node
## The commentator and the stadium announcer, who share one microphone and never talk over each other. Lines wait their turn
## for a moment and are dropped when they are out of date. Something big may cut off something small.

signal said(line: String)

const GREAT := 900            ## points from which a mark is praised to the skies
const GOOD := 650
const BREATH_S := 0.35

var spoken: Array[String] = []     ## everything said since clear(), for checks
var _mouth := AudioStreamPlayer.new()
var _waiting: Array[Dictionary] = []
var _weight := 0
var _quiet_at := 0.0
var _clock := 0.0
var _used := {}                 ## group -> its variants said already, in the order they were
var _totals := {}               ## kind of place -> how often it was spoken of in this contest
var _said_at := {}              ## group -> when
var _event: SportEvent
var _finished := 0
var _kicked := false


func _ready() -> void:
	_mouth.bus = "Voices"
	add_child(_mouth)


func speaking() -> bool:
	return _clock < _quiet_at


## name is one line, or a group whose lines end in _1, _2 and so on. weight 0 is chatter and 3 must be heard.
## A line is dropped when it has not been said within patience seconds of its time, or when its group spoke less than rest ago.
func say(line: String, weight := 1, delay := 0.0, patience := 1.5, rest := 0.0) -> void:
	if _clock - float(_said_at.get(line, -1e9)) < rest:
		return
	_said_at[line] = _clock
	_waiting.append({"line": line, "weight": weight, "from": _clock + delay, "until": _clock + delay + patience})


func clear() -> void:
	_waiting.clear()
	spoken.clear()
	_mouth.stop()
	_quiet_at = 0.0


## Nothing more about what is over, but a sentence is finished.
func forget() -> void:
	_waiting.clear()


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w.until >= _clock)
	var next := {}
	for w in _waiting:
		if w.from <= _clock and (next.is_empty() or w.weight > next.weight):
			next = w
	if next.is_empty() or speaking() and not (next.weight >= 3 and _weight < 3):
		return
	_waiting.erase(next)
	var chosen := _pick(next.line)
	var stream := Audio.sound(chosen)
	if stream == null:
		return
	spoken.append(chosen)
	said.emit(chosen)
	_weight = next.weight
	_quiet_at = _clock + stream.get_length() + BREATH_S
	if not Audio.deaf:
		_mouth.stream = stream
		_mouth.play()


## A variant of the group that has not been heard yet. Once all have been, those heard longest ago come again.
func _pick(line: String) -> String:
	var found := _ways(line)
	if found.is_empty():
		return line
	var used: Array = _used.get_or_add(line, [])
	var fresh := found.filter(func(each: String) -> bool: return each not in used)
	if fresh.is_empty():
		fresh = used.slice(0, maxi(used.size() / 2, 1))
	var chosen: String = fresh.pick_random()
	used.erase(chosen)
	used.append(chosen)
	return chosen


## The line itself, if it was recorded, and those that end in _1, _2 and so on.
func _ways(line: String) -> Array[String]:
	var found: Array[String] = []
	if Audio.sound(line) != null:
		found.append(line)
	for i in range(1, 10):
		if Audio.sound("%s_%d" % [line, i]) == null:
			break
		found.append("%s_%d" % [line, i])
	return found


# ---------------------------------------------------------------- What there is to say

func open(event: SportEvent) -> void:
	forget()
	_event = event
	_finished = 0
	_kicked = false
	# The starter speaks at once in a race, so those were introduced with the last results.
	if not Scoring.is_race(event.event_id()):
		introduce(event.event_id(), 0.2)


func introduce(event_id: String, delay: float) -> void:
	say("announcer_event_" + event_id, 2, delay, 3.0, 60.0)
	say("commentator_start_" + event_id, 1, delay + 2.2, 4.0, 60.0)


## The results are on show. contest may be null.
func close(contest: Contest, me: int) -> void:
	_event = null
	if contest == null or contest.events.size() < 2:
		return
	var next := contest.current_event()
	var rows := contest.standings()
	if next != "" and rows.size() > 3:
		for row: Dictionary in rows:
			if row.id == me:
				var how := "first" if row.place == 1 else ("close" if row.place <= 3 else ("mid" if row.place <= rows.size() * 0.75 else "last"))
				var was := _place_before(contest, me)
				if row.place > 1 and was > 0 and absi(was - row.place) >= 2:
					how = "up" if row.place < was else "down"
				if contest.done.size() == 1:
					_totals = {}
				_totals[how] = _totals.get(how, 0) + 1
				if _totals[how] <= _ways("commentator_total_" + how).size():      # better silent than the same again
					say("commentator_total_" + how, 2, 0.8, 4.0)
	if contest.done.size() == 5 and contest.events == Scoring.ORDER:
		say("commentator_day_two", 2, 1.2, 6.0)
	if next != "":
		introduce(next, 4.0)


## This player's place before the last event, or 0 after the first one.
func _place_before(contest: Contest, me: int) -> int:
	if contest.done.size() < 2:
		return 0
	var last: String = contest.done.keys()[-1]
	var rows := contest.standings()
	var before := func(row: Dictionary) -> int: return row.total - int(row.points.get(last, 0))
	var mine := 0
	for row: Dictionary in rows:
		if row.id == me:
			mine = before.call(row)
	return 1 + rows.filter(func(row: Dictionary) -> bool: return before.call(row) > mine).size()


## Rivals are heard of only when it matters. mine says whether it is about this player.
func hear(cue_name: StringName, data: Dictionary, mine: bool) -> void:
	if cue_name == &"podium":
		say("announcer_podium_%d" % data.place, 3, 0.0, 2.5)
		if int(data.id) > 100:
			say("announcer_name_%d" % data.id, 3, 0.4, 5.0)
		elif mine and data.place == 1:
			say("commentator_champion", 2, 1.5, 5.0)
		return
	if cue_name == &"record":
		say("commentator_record_total" if data.get("total", false) else "commentator_record", 2, 0.1, 6.0)
		return
	if _event == null:
		return
	var id := int(data.get("id", -1))
	var race := Scoring.is_race(_event.event_id())
	match cue_name:
		&"gun":
			say("commentator_gun", 1, 0.5)
		&"false_start":
			if mine:
				say("announcer_false_start", 2)
		&"lead_change":
			if race and _event.clock_s > 2.5 and _finished == 0:
				say("commentator_me_lead" if mine else "commentator_lead_%d" % id, 1, 0.2, 0.8, 6.0 if mine else 1200.0)
		&"finish":
			_finished += 1
			if _finished == 1:
				say("commentator_me_win" if mine else "commentator_win_%d" % id, 3)
			elif mine:
				_judge("commentator_race_", data.mark, 1.2)
		&"landing":
			if mine:
				_judge("commentator_field_", data.mark, 0.5)
		&"clearance":
			if mine and not race:
				say("commentator_clear", 2, 0.3)
		&"bar_down":
			if mine:
				say("commentator_miss", 2, 0.4, 1.5, 3.0)
		&"foul":
			if mine and data.get("shown", true) and _clock - float(_said_at.get("commentator_miss", -1e9)) > 3.0:
				say("commentator_foul", 2, 0.5)
		&"hurdle_down":
			if mine:
				say("commentator_hurdle", 0, 0.1, 0.5, 5.0)
		&"bell":
			say("commentator_bell", 2, 1.6)
		&"kick":
			if not _kicked:
				_kicked = true
				say("commentator_kick", 1, 0.1)
		&"attempt_start":
			if mine and int(data.get("attempt", 1)) > 1:
				var last := int(data.attempt) == 3
				say(("commentator_bar_last" if _event is BarJump else "commentator_last") if last else "commentator_field", 1 if last else 0, 0.8, 1.5, 12.0)


func _judge(group: String, mark: float, delay: float) -> void:
	var points := Scoring.points(_event.event_id(), mark)
	say(group + ("great" if points >= GREAT else ("good" if points >= GOOD else "poor")), 2, delay, 2.5)
