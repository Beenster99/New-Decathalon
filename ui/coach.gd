class_name Coach
extends Node
## Watches the player in practice and says after each try what would help most. In field events it reads the same meters as
## the player: where each stood when a button went down or up, against the green range. In races it looks at the running.
##
##   Coach.attach(event, Net.local_entrant_id())

## Meter -> [what helps when it was too low, what helps when it was too high]. A meter's text goes before its id.
const FAULTS := {
	"board": ["Take off closer to the white board", "Hold {action} a little sooner, before the board ends"],
	"take_off": ["Take off a little closer to the bar", "Take off a little sooner, further from the bar"],
	"plant": ["Plant the pole closer to the box", "Plant the pole a little sooner"],
	"lift": ["Hold {action} a little longer for more lift", "Let go of {action} a little sooner"],
	"reach": ["Press {action} later, just before you land", "Press {action} sooner, just before you land"],
	"arch": ["Press {action} later to arch over the bar", "Press {action} sooner to arch over the bar"],
	"push": ["Let go of the pole a little later, at the very top", "Let go of the pole a little sooner"],
	"release": ["Let go of {action} a little later", "Let go of {action} a little sooner"],
	"angle": ["Hold {action} a little longer, so that it flies higher", "Let go of {action} sooner, so that it flies lower and further"],
	"runway": ["Throw from closer to the line", ""],
	"speed": ["Run faster: tap quicker, in an even rhythm", ""],
	"power": ["Tap quicker and evenly to build more power", ""],
	"Spin": ["Tap quicker to spin faster", ""],
	"turn": ["Press {action} a little later", "Press {action} a little sooner"]}
const MISSED := {"reach": "Press {action} again just before you land, to throw your heels forward", "arch": "Press {action} again just before the bar, to arch over it",
	"push": "Press {action} again at the top, to push off the pole"}
const FOULS := {"over_line": "Hold {action} a little sooner. Your foot was over the board", "short": "Build more speed, and hold {action} at the white board",
	"no_jump": "Hold {action} before you reach the line", "time": "Start sooner. Each try has a time limit",
	"step": "Let go of {action} sooner, before you step out", "line": "Let go of {action} sooner, before you cross the line"}
const USUAL_FROM := 0.88         ## of a meter without a green range
const FINE := 0.12               ## faults smaller than this are not worth a word
const GOOD_TRY := "Very well done. Do just the same again"

var event: SportEvent
var me := 0
var tip := ""                    ## the newest one, until the next try is under way
var tries: Array = []            ## [{mark, status, tip}]
var _seen := {}                  ## the player's meters a moment ago: id -> meter
var _faults: Array = []          ## [[how bad, tip], ...] in this try
var _asked := {}                 ## second presses that are wanted
var _pressed := {}               ## and those that came
var _done := {}                  ## the attempt, once it has ended
var _word := ""                  ## the event's own words about it
var _why := ""
var _judged := false
var _reaction := -1.0
var _even := 0.0
var _rate := 0.0
var _count := 0
var _empty_at := -1.0
var _early := false


static func attach(to: SportEvent, for_entrant: int) -> Coach:
	var out := Coach.new()
	out.event = to
	out.me = for_entrant
	to.moment.connect(out._on_moment)
	to.attempt_ended.connect(out._on_attempt)
	to.add_child(out)
	return out


func _physics_process(_delta: float) -> void:
	step()


func step() -> void:
	if event is RaceEvent:
		_watch_race((event as RaceEvent)._runners.get(me))
		return
	var told := event.hud(me)
	if told.has("watching"):
		return
	_seen = {}
	for meter: Dictionary in told.get("meters", []):
		_seen[str(meter.id)] = meter
		if MISSED.has(str(meter.id)) and not _pressed.has(str(meter.id)):
			_asked[str(meter.id)] = true
	for id: String in ["speed", "power"]:
		if tip != "" and _seen.has(id) and _seen[id].value > 0.12 and _done.is_empty():
			tip = ""


func _on_moment(what: StringName, data: Dictionary) -> void:
	if int(data.get("id", -1)) != me or event is RaceEvent:
		return
	match what:
		&"attempt_start":
			_begin()
		&"plant", &"take_off", &"release":
			for id: String in _seen:
				_weigh(_seen[id])
		&"landing", &"clearance", &"foul":
			_why = str(data.get("why", ""))
			_judged = true
			_close()
		_:
			if _asked.has(String(what)):
				_asked.erase(String(what))
				_pressed[String(what)] = true
				if _seen.has(String(what)):
					_weigh(_seen[String(what)])


func _begin() -> void:
	_faults = []
	_asked = {}
	_pressed = {}
	_done = {}
	_why = ""
	_word = ""
	_judged = false


## How far the meter was from its green range, as a share of that range's width.
func _weigh(meter: Dictionary) -> void:
	var words: Array = FAULTS.get(str(meter.get("text", "")), FAULTS.get(str(meter.id), []))
	if words.is_empty():
		return
	var from: float = meter.get("good_from", USUAL_FROM)
	var to: float = meter.get("good_to", 1.0)
	var value: float = meter.value
	var wide := maxf(to - from, 0.06) if meter.has("good_from") else 0.3
	if value < from:
		_faults.append([(from - value) / wide, words[0]])
	elif value > to and words[1] != "":
		_faults.append([(value - to) / wide, words[1]])


func _on_attempt(id: int, attempt: Dictionary) -> void:
	if id != me:
		return
	_done = attempt
	if event is RaceEvent:
		_judge_race((event as RaceEvent)._runners.get(me))
		_write(_worst())
		return
	_word = str(event.hud(me).get("hint", ""))
	_close()


## Events tell of the end of a try in two ways and in either order.
func _close() -> void:
	if not _judged or _done.is_empty():
		return
	for id: String in _asked:
		_faults.append([1.2, MISSED[id]])
	var out := _worst()
	if _done.status != SportEvent.OK:
		if FOULS.has(_why):
			out = "Press {action} sooner, before you step out" if _why == "step" and event.event_id() == "discus" else FOULS[_why]
		elif _why in ["bar", "under"] and _word != "" and not _word.ends_with("short"):
			out = _word
		elif out == GOOD_TRY:
			out = _word + ". A faster run-up carries you higher" if _word.ends_with("short") else "Very close. Try once more"
	_write(out)


func _worst() -> String:
	_faults.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return _faults[0][1] if not _faults.is_empty() and _faults[0][0] > FINE else GOOD_TRY


func _write(words: String) -> void:
	tip = words
	tries.append({"mark": _done.mark, "status": _done.status, "tip": words})
	_judged = false
	_done = {}


# ---------------------------------------------------------------- Races

func _watch_race(runner: RaceRunner) -> void:
	if runner == null or runner.done:
		return
	_early = _early or runner.held_until > 0.0
	if event.clock_s <= 0.0:
		return
	if _reaction < 0.0 and runner.distance > 0.02:
		_reaction = event.clock_s
	if event.clock_s > 2.0:
		_even += runner.drive.evenness
		_rate += 1.0 / maxf(runner.drive._gap, 0.05)
		_count += 1
	if _empty_at < 0.0 and runner.energy < 0.04:
		_empty_at = runner.distance


func _judge_race(runner: RaceRunner) -> void:
	var race := event as RaceEvent
	if _early:
		_faults.append([3.0, "Wait for the gun. Tapping too soon holds you back at the start"])
	elif _reaction > 0.0:
		_faults.append([(_reaction - 0.35) / 0.4, "Start tapping as soon as the gun goes. You needed %.2f seconds" % _reaction])
	var down := 0
	for i in 10:
		down += 1 if runner.downed & (1 << i) else 0
	if down > 0:
		_faults.append([0.4 + 0.3 * down, "You hit %d hurdle%s. Press {action} when your foot reaches the bright strip" % [down, "" if down == 1 else "s"]])
	if _count > 0:
		_faults.append([(0.88 - _even / _count) / 0.25, "Tap more evenly. A steady rhythm is faster than quick, ragged taps"])
		var rate := _rate / _count
		if not race.uses_energy:
			_faults.append([(0.93 - rate / runner.drive.best_rate) / 0.25, "Tap quicker. You made %.1f steps a second, and %.1f give full speed" % [rate, runner.drive.best_rate]])
	if race.uses_energy:
		if _empty_at >= 0.0:
			_faults.append([(0.97 - _empty_at / race.length_m) / 0.12, "Start more slowly. Your energy was gone with %d metres to go" % roundi(race.length_m - _empty_at)])
		else:
			_faults.append([(runner.energy - 0.06) / 0.2, "Go faster earlier. You still had energy left at the line"])
	if runner.kick_at == INF and race.event_id() == "1500m":
		_faults.append([0.5, "Press {action} for your kick, about 200 metres from the end"])
	elif race.event_id() != "1500m" and event.clock_s - runner.dip_at > RaceRunner.LEAN_OUT_S or runner.dip_at == INF and race.event_id() != "1500m":
		_faults.append([0.3, "Press {action} just before the line to dip for it"])
