class_name Records
extends RefCounted
## The player's own best marks, one for each event and one for each kind of contest, kept in user://records.cfg.
## A key is an event id, or "total/" and the contest's name, such as "total/Decathlon". Each level of difficulty has its own.
## In the file the level comes first, except for the hard one: up to version 0.2.0 there was no other.

const FILE := "user://records.cfg"

static var _file := ""                ## "" keeps nothing on the disk, for checks and pictures
static var _best := {}                ## key -> {mark, when}


static func open(path: String) -> void:
	_file = path
	_best = {}
	var file := ConfigFile.new()
	if path == "" or file.load(path) != OK:
		return
	for key in (file.get_section_keys("best") if file.has_section("best") else PackedStringArray()):
		var row: Variant = file.get_value("best", key)
		if row is Dictionary and row.get("mark") is float and row.mark > 0.0 and row.get("when") is float:
			_best[key] = row


## {mark, when}, or {} if there is none yet.
static func best(key: String, level: String) -> Dictionary:
	return _best.get(_place(key, level), {})


static func _place(key: String, level: String) -> String:
	return key if level == "hard" else level + "/" + key


## Takes a mark if it is better than the one that is kept. Gives {new, before}, where before is 0 for the first one.
static func offer(key: String, mark: float, level: String) -> Dictionary:
	var before: float = best(key, level).get("mark", 0.0)
	var better := mark < before if Scoring.is_race(key) else mark > before
	if mark <= 0.0 or before > 0.0 and not better:
		return {"new": false, "before": before}
	_best[_place(key, level)] = {"mark": mark, "when": Time.get_unix_time_from_system()}
	if _file != "":
		var file := ConfigFile.new()
		for each: String in _best:
			file.set_value("best", each, _best[each])
		if file.save(_file) != OK:
			push_warning("The records could not be saved")
	return {"new": true, "before": before}


## What one event's result and, after the last one, the whole contest mean for the records:
## {event id or "total": {new, before}}. total_level is the easiest level that this contest was played at.
static func take(contest: Contest, event_id: String, me: int, level: String, total_level: String) -> Dictionary:
	var out := {}
	for result: Dictionary in contest.done.get(event_id, []):
		if result.id == me and result.status == SportEvent.OK:
			out[event_id] = offer(event_id, result.mark, level)
	if contest.current_event() == "" and contest.events.size() > 1:
		for row: Dictionary in contest.standings():
			if row.id == me:
				out["total"] = offer("total/" + Programme.name_of(Array(contest.events)), float(row.total), total_level)
	return out


## One line about it for the results.
static func news_text(event_id: String, news: Dictionary) -> String:
	if news.is_empty():
		return ""
	var total := event_id == "total"
	if not news.new:
		return "Your record total is %s points" % Look.thousands(int(news.before)) if total else "Your record is " + Scoring.mark_text(event_id, news.before)
	if news.before == 0.0:
		return "Your first %s. Now beat it" % ("total" if total else "mark")
	return "A new record total!" if total else "A new personal record!"
