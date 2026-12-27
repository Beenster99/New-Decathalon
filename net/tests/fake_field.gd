extends SportEvent
## A small field event for the network tests: three tries, one second apart, whose marks are known beforehand.

const TRIES := 3

var attempts := {}      # entrant id -> {number: attempt}
var _next := 1.0


func event_id() -> String:
	return "long_jump"


static func mark_of(id: int, number: int) -> float:
	return 5.0 + id * 0.1 + number * 0.01


func advance(delta: float) -> void:
	super(delta)
	if clock_s < _next:
		return
	_next += 1.0
	for entrant: Dictionary in entrants:
		if entrant.kind == "remote":
			continue
		var mine: Dictionary = attempts.get_or_add(entrant.id, {})
		if mine.size() >= TRIES:
			continue
		var number := mine.size() + 1
		var attempt := {"mark": mark_of(entrant.id, number), "status": OK, "attempt": number}
		mine[number] = attempt
		moment.emit(&"landing", {"id": entrant.id, "mark": attempt.mark})
		attempt_ended.emit(entrant.id, attempt)
		if mine.size() == TRIES:
			record(entrant.id, attempt.mark)


func entrant_state(_entrant_id: int) -> Dictionary:
	return {"p": Vector3(0, 0, -clock_s)}


func apply_attempt(entrant_id: int, attempt: Dictionary) -> void:
	attempts.get_or_add(entrant_id, {})[attempt.attempt] = attempt
