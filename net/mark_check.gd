class_name MarkCheck
extends RefCounted
## Whether a mark that another computer sends can be true. The limits are beyond any human record, and beyond what the game
## allows, so they only stop nonsense and cheating.

const BEST := {"100m": 8.5, "400m": 38.0, "110m_hurdles": 11.0, "1500m": 180.0, "long_jump": 10.5, "shot_put": 27.0, "high_jump": 2.8,
	"discus": 88.0, "pole_vault": 7.0, "javelin": 120.0}
const FIELD_LIMIT_S := 1800.0


static func is_possible(event_id: String, mark: Variant, status: Variant, clock_s: float) -> bool:
	if status in [SportEvent.FOUL, SportEvent.DID_NOT_FINISH]:
		return mark is float and is_finite(mark)
	if status != SportEvent.OK or not mark is float or not is_finite(mark) or mark <= 0.0:
		return false
	if Scoring.is_race(event_id):
		# Nobody can have finished later than now.
		return mark >= BEST[event_id] and mark <= clock_s + 0.5
	return mark <= BEST.get(event_id, INF)


## When the host stops waiting for whoever is still out there. In a race that is well after the last point has gone.
static func time_limit(event_id: String) -> float:
	return Scoring.TABLE[event_id].b + 12.0 if Scoring.is_race(event_id) else FIELD_LIMIT_S
