class_name Scoring
extends RefCounted
## Turns a mark into decathlon points, by the formula and constants of the 2001 scoring tables.
## Races: A * (B - seconds) ^ C. Field events: A * (mark - B) ^ C, jumps in centimetres and throws in metres.

const ORDER: PackedStringArray = ["100m", "long_jump", "shot_put", "high_jump", "400m",
	"110m_hurdles", "discus", "pole_vault", "javelin", "1500m"]
const TABLE := {
	"100m": {"kind": "race", "a": 25.4347, "b": 18.0, "c": 1.81},
	"long_jump": {"kind": "jump", "a": 0.14354, "b": 220.0, "c": 1.4},
	"shot_put": {"kind": "throw", "a": 51.39, "b": 1.5, "c": 1.05},
	"high_jump": {"kind": "jump", "a": 0.8465, "b": 75.0, "c": 1.42},
	"400m": {"kind": "race", "a": 1.53775, "b": 82.0, "c": 1.81},
	"110m_hurdles": {"kind": "race", "a": 5.74352, "b": 28.5, "c": 1.92},
	"discus": {"kind": "throw", "a": 12.91, "b": 4.0, "c": 1.1},
	"pole_vault": {"kind": "jump", "a": 0.2797, "b": 100.0, "c": 1.35},
	"javelin": {"kind": "throw", "a": 10.14, "b": 7.0, "c": 1.08},
	"1500m": {"kind": "race", "a": 0.03768, "b": 480.0, "c": 1.85},
}


static func is_race(event_id: String) -> bool:
	return TABLE.has(event_id) and TABLE[event_id].kind == "race"


## Races round up to the next hundredth and field marks down to the centimetre, as officials do.
static func rounded(event_id: String, mark: float) -> float:
	return ceilf(mark * 100.0 - 0.0001) / 100.0 if is_race(event_id) else floorf(mark * 100.0 + 0.0001) / 100.0


## mark is seconds or metres.
static func points(event_id: String, mark: float) -> int:
	if not TABLE.has(event_id):
		return 0
	var row: Dictionary = TABLE[event_id]
	var margin: float = row.b - mark if row.kind == "race" else (mark * 100.0 if row.kind == "jump" else mark) - row.b
	return int(row.a * pow(margin, row.c)) if margin > 0.0 else 0


static func mark_text(event_id: String, mark: float) -> String:
	if not is_race(event_id):
		return "%.2f m" % mark
	if mark < 60.0:
		return "%.2f s" % mark
	return "%d:%05.2f" % [int(mark / 60.0), fmod(mark, 60.0)]


## Results in order, best first. Those without a mark come last.
static func ranked(event_id: String, results: Array) -> Array:
	var out := results.duplicate()
	var race := is_race(event_id)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a.status == "ok") != (b.status == "ok"):
			return a.status == "ok"
		if a.mark == b.mark:
			return a.id < b.id
		return a.mark < b.mark if race else a.mark > b.mark)
	return out
