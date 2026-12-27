class_name BarJump
extends JumpEvent
## What the high jump and pole vault share: a list of heights, three failures in a row, and a bar that can fall.
## A failure is written down with the height it was made at, so that a returning player can carry on from the card.

const MISSES := 3
const BOLD := 0.8              ## how much of the room to spare goes into the next height offered
const MOST_WATCHED := 2        ## turns of others shown in one contest, so that it does not drag
const NO_CROSSING := 99.0
const HOLD_S := 0.4            ## a held button starts to run through the heights after this
const HOLD_STEP_S := 0.1

var bar: JumpBar
var _turning := &""            ## the button that is held to run through the heights
var _turn_at := 0.0


# --- What each event supplies ---

func heights() -> Array: return []
func opening() -> float: return 0.0
## Finishes a flight whose free numbers are known: adds cross (when it passes the bar), spare (metres to spare) and end.
func derive(_flight: Dictionary, _height: float) -> void: pass
## The number in the flight that lifts it, and the range to search.
func lift_key() -> String: return "up"
func lift_range() -> Vector2: return Vector2.ZERO
## Sets an ideal run-up and take-off for a rival.
func rival_run(_j: Jumper) -> void: pass
func advice(_j: Jumper) -> String: return ""


# --- Heights ---

func height_now(j: Jumper) -> float:
	return j.height


func set_height_of(j: Jumper, height: float) -> void:
	if height > 0.0 and absf(height - j.height) > 0.001:
		j.height = height
		if j == shown:
			bar.set_up(height)


func rung_above(height: float) -> float:
	for rung: float in heights():
		if rung > height + 0.001:
			return rung
	return heights()[-1]


func rung_below(height: float) -> float:
	var out: float = heights()[0]
	for rung: float in heights():
		if rung < height - 0.001:
			out = rung
	return out


## The highest one on the list that a mark reaches.
func rung_at(height: float) -> float:
	return rung_below(height + 0.002)


func misses_of(j: Jumper) -> int:
	var out := 0
	for i in range(j.marks.size() - 1, -1, -1):
		if j.marks[i].status == OK:
			break
		out += 1
	return out


func next_attempt(j: Jumper) -> bool:
	var misses := misses_of(j)
	if misses >= MISSES or j.best() >= heights()[-1] - 0.001:
		return false
	j.attempt = misses + 1
	if misses > 0:
		j.height = j.marks[-1].mark
		j.enter(Jumper.Phase.READY, clock_s)
	else:
		# Whoever clears by a long way is offered a bigger step. Left goes back down.
		j.height = maxf(rung_above(j.best()), rung_at(j.best() + BOLD * j.easily)) if j.best() > 0.0 else opening()
		j.enter(Jumper.Phase.CHOOSE, clock_s)
	if j == shown:
		bar.set_up(j.height, true)
	return true


func choose(j: Jumper, action: StringName) -> void:
	match action:
		&"step_right":
			j.height = rung_above(j.height)
		&"step_left":
			j.height = maxf(rung_below(j.height), rung_above(j.best()) if j.best() > 0.0 else float(heights()[0]))
		&"action":
			j.enter(Jumper.Phase.READY, clock_s)
			moment.emit(&"raise", {"id": j.id, "height": j.height})
	if j == shown:
		bar.set_up(j.height)


func press(entrant_id: int, action: StringName, at_s: float) -> void:
	var j: Jumper = jumpers.get(entrant_id)
	if j != null and j.kind == "local" and j.phase == Jumper.Phase.CHOOSE and action != &"action":
		_turning = action
		_turn_at = clock_s + HOLD_S
	super(entrant_id, action, at_s)


func release(entrant_id: int, action: StringName, at_s: float) -> void:
	if action == _turning:
		_turning = &""
	super(entrant_id, action, at_s)


func _hold_to_choose() -> void:
	if _turning == &"":
		return
	if focus == null or focus.phase != Jumper.Phase.CHOOSE:
		_turning = &""
	elif clock_s >= _turn_at:
		_turn_at = clock_s + HOLD_STEP_S
		choose(focus, _turning)


func result_time(j: Jumper) -> float:
	return RESULT_S if watch_now(j) else 1.6


## After a miss the same height comes again at once, which keeps the contest moving.
func watch_now(j: Jumper) -> bool:
	if _watch_count >= MOST_WATCHED:
		return false
	return j.marks.is_empty() or j.marks[-1].status == OK or misses_of(j) >= MISSES


# --- The bar decides ---

func advance(delta: float) -> void:
	super(delta)
	_hold_to_choose()
	bar.step(delta)


func judge(j: Jumper, t: float) -> void:
	if j.judged or t < j.flight.cross:
		return
	j.judged = true
	_meet_bar(j)
	if j.flight.spare < 0.0:
		j.told = {"title": "Bar down" if bar.is_down() else "Under the bar", "hint": advice(j)}
		if bar.is_down():
			moment.emit(&"bar_down", {"id": j.id, "shown": j == shown})


func _meet_bar(j: Jumper) -> void:
	var spare: float = j.flight.spare
	var before: Vector3 = body(j.flight, maxf(0.0, j.flight.cross - 0.02)).hips
	var now: Vector3 = body(j.flight, j.flight.cross).hips
	if spare < 0.0 and now.y + 0.85 > j.height and absf(now.x) < bar.half_width + 0.3:
		bar.knock((now - before) / 0.02 * PACE, now.x)
	elif spare >= 0.0 and spare < 0.03:
		bar.brush()


func remote_flight(j: Jumper, t: float) -> void:
	if not j.judged and t >= j.flight.cross:
		j.judged = true
		_meet_bar(j)


func touch_down(j: Jumper) -> void:
	var clear: bool = j.flight.spare >= 0.0
	if clear:
		j.easily = j.flight.spare
		var spare := floori(j.flight.spare * 100.0)
		end_attempt(j, j.height, OK, "", "Cleared %.2f m" % j.height, ("%.2f m to spare" % (spare / 100.0) if spare >= 100 else "%d cm to spare" % spare) if spare > 0 else "It could not have been closer")
	else:
		var title: String = j.told.get("title", "No height")
		end_attempt(j, j.height, FOUL, "bar" if bar.is_down() else "under", title, advice(j))


func _tell(j: Jumper, line: Dictionary, why: String) -> void:
	if line.status == OK:
		moment.emit(&"clearance", {"id": j.id, "height": line.mark, "shown": j == shown})
	else:
		moment.emit(&"foul", {"id": j.id, "why": why, "shown": j == shown})


# --- Rivals ---

func rival_best(j: Jumper) -> float:
	return rung_at(Rivals.mark(j.rival, event_id(), contest_seed, difficulty))


## A rival's whole contest: a few heights on the way, now and then a miss, and three misses at the end.
func rival_card(j: Jumper) -> Array:
	var best := rival_best(j)
	var height := best
	var luck := hash("%d/%d/%s" % [contest_seed, j.id, event_id()])
	for i in 2 + luck % 3:
		height = rung_below(height)
	var out := []
	while height <= best + 0.001:
		luck = hash(luck)
		if luck % 4 == 0:
			out.append({"mark": height, "status": FOUL})
		out.append({"mark": height, "status": OK})
		if height == rung_above(height):
			return out
		height = rung_above(height)
	for i in MISSES:
		out.append({"mark": height, "status": FOUL})
	return out


func rival_interest(j: Jumper) -> float:
	return rival_best(j)


func prepare_rival(j: Jumper) -> bool:
	var card := rival_card(j)
	if focus == null or j.marks.size() >= card.size() or card[j.marks.size()].mark > focus.height + 0.001:
		return false
	var line: Dictionary = card[j.marks.size()]
	j.height = line.mark
	j.attempt = misses_of(j) + 1
	var chance := float(absi(hash(j.id * 77 + j.marks.size())) % 100) / 100.0
	aim(j, 0.01 + 0.07 * chance if line.status == OK else -0.02 - 0.08 * chance)
	return true


## A jump that passes the bar with exactly this much to spare.
func aim(j: Jumper, spare: float) -> void:
	rival_run(j)
	j.flight = launch(j)
	var span := lift_range()
	for i in 40:
		j.flight[lift_key()] = (span.x + span.y) / 2.0
		derive(j.flight, j.height)
		if j.flight.spare < spare:
			span.x = j.flight[lift_key()]
		else:
			span.y = j.flight[lift_key()]


func settle_rivals(all: bool) -> void:
	var over := focus == null or focus.phase == Jumper.Phase.OVER
	for j: Jumper in jumpers.values():
		if j.kind != "rival":
			continue
		var card := rival_card(j)
		while j.marks.size() < card.size():
			var line: Dictionary = card[j.marks.size()]
			if not over and line.mark > focus.height + (0.001 if all else -0.001):
				break
			_write(j, line.mark, line.status, "bar" if line.status != OK else "")
		if over:
			record(j.id, j.best())


func watching_begins(pick: Jumper) -> void:
	bar.set_up(pick.height, true)


# --- Screen ---

func hud(entrant_id: int) -> Dictionary:
	var out := super(entrant_id)
	var j: Jumper = jumpers.get(entrant_id)
	out.attempts = MISSES
	if shown != null and shown.height > 0.0:
		out.height = shown.height
	if _begun and shown == j:
		if j.phase == Jumper.Phase.CHOOSE:
			out.title = "%.2f m" % j.height
			out.hint = "{step_left} lower   {step_right} higher   {action} jump"
		elif j.phase == Jumper.Phase.READY:
			out.title = "%.2f m, try %d of %d" % [j.height, j.attempt, MISSES]
			out.hint = how_to()
	return out


func how_to() -> String:
	return ""
