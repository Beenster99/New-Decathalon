class_name Contest
extends RefCounted
## A whole competition: who takes part, which event is next, and the points so far. Plain data goes in and out, so that
## the host can save it after every event and send it to a player who comes back.

const LEVELS := ["beginner", "easy", "normal", "hard"]   ## how hard the game is, for each player by themselves
const LEVEL := "normal"            ## for a player without one, as in older saves

var players: Array = []            ## [{id, name, kind: "local" | "remote", country, level, look, away}]. away: has left, but keeps a line
var rivals: Array = []             ## rows of rivals.json
var events: PackedStringArray = Scoring.ORDER
var contest_seed := 0
var difficulty := "normal"
var done := {}                     ## event id -> results, best first


static func create(with_players: Array, rival_count: int, seed_value: int, level := "normal", with_events := Scoring.ORDER) -> Contest:
	var out := Contest.new()
	out.players = with_players.duplicate(true)
	out.rivals = Rivals.pick(rival_count, seed_value)
	out.contest_seed = seed_value
	out.difficulty = level
	out.events = with_events
	return out


## "" when every event is over.
func current_event() -> String:
	for event_id in events:
		if not done.has(event_id):
			return event_id
	return ""


func entrants() -> Array:
	var out := players.duplicate(true)
	for player: Dictionary in out:
		player.merge({"level": LEVEL})
	for rival: Dictionary in rivals:
		out.append({"id": rival.id, "name": rival.name, "country": rival.country, "kind": "rival", "rival": rival})
	return out


## The entrants that SportEvent.setup gets: the heat with the players in races, everyone in other events.
func field_for(event_id: String) -> Array:
	return Heats.plan(event_id, entrants().filter(func(e: Dictionary) -> bool: return not e.get("away", false)))[0]


func options_for(_event_id: String) -> Dictionary:
	return {"seed": contest_seed, "difficulty": difficulty}


## Takes an event's results and adds the rivals who ran in other heats.
func add_results(event_id: String, results: Array) -> void:
	var all := results.duplicate(true)
	var seen := {}
	for result: Dictionary in all:
		seen[result.id] = true
	for rival: Dictionary in rivals:
		if not seen.has(rival.id):
			var mark := Scoring.rounded(event_id, Rivals.mark(rival, event_id, contest_seed, difficulty))
			all.append({"id": rival.id, "mark": mark, "status": SportEvent.OK, "points": Scoring.points(event_id, mark)})
	done[event_id] = Scoring.ranked(event_id, all)


## Best first: [{id, name, country, kind, away, place, total, points: {event id: points}}]. Equal totals share a place.
func standings() -> Array:
	var out := []
	for entrant: Dictionary in entrants():
		var row := {"id": entrant.id, "name": entrant.name, "country": entrant.get("country", ""), "kind": entrant.kind, "away": entrant.get("away", false),
			"place": 1, "total": 0, "points": {}}
		for event_id: String in done:
			for result: Dictionary in done[event_id]:
				if result.id == entrant.id:
					row.points[event_id] = result.points
					row.total += result.points
		out.append(row)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.total > b.total if a.total != b.total else a.id < b.id)
	for i in range(1, out.size()):
		out[i].place = out[i - 1].place if out[i].total == out[i - 1].total else i + 1
	return out


func to_data() -> Dictionary:
	return {"players": players, "rival_ids": rivals.map(func(r: Dictionary) -> int: return r.id), "events": events,
		"seed": contest_seed, "difficulty": difficulty, "done": done}.duplicate(true)


static func from_data(data: Dictionary) -> Contest:
	var out := Contest.new()
	out.players = data.players.duplicate(true)
	for player: Dictionary in out.players:
		player.merge({"level": LEVEL})
	# In the order they were picked, because lanes follow it.
	var by_id := {}
	for rival: Dictionary in Rivals.all():
		by_id[int(rival.id)] = rival
	for id: Variant in data.rival_ids:
		if by_id.has(int(id)):
			out.rivals.append(by_id[int(id)])
	out.events = PackedStringArray(data.events)
	out.contest_seed = int(data.seed)
	out.difficulty = data.difficulty
	out.done = data.done.duplicate(true)
	return out
