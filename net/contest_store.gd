class_name ContestStore
extends RefCounted
## Contests kept on the host's computer, one small file each, so that they can go on another day.
## A file holds the contest, the room code and who had which place. It never leaves this computer.

const VERSION := 1
const KEEP := 12           ## the oldest go first

static var folder := "user://contests"     ## tests use another


static func new_name() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()


## Written beside the old one and then swapped, so that a power cut leaves one of the two whole.
static func save(name_of: String, kept: Dictionary) -> bool:
	if not _is_name(name_of):
		return false
	DirAccess.make_dir_recursive_absolute(folder)
	var path := _path(name_of)
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(kept.merged({"v": VERSION, "when": Time.get_unix_time_from_system()}, true))
	var good := file.get_error() == OK
	file.close()
	if not good or DirAccess.rename_absolute(path + ".new", path) != OK:
		return false
	for old: Dictionary in list().slice(KEEP):
		forget(old.file)
	return true


## Empty when there is no such file or it can't be read.
static func open(name_of: String) -> Dictionary:
	if not _is_name(name_of) or not FileAccess.file_exists(_path(name_of)):
		return {}
	var file := FileAccess.open(_path(name_of), FileAccess.READ)
	if file == null or file.get_length() < 8 or file.get_length() > 1 << 20:
		return {}
	var size := file.get_32()
	if size + 4 != file.get_length():
		return {}
	var kept: Variant = bytes_to_var(file.get_buffer(size))
	if not kept is Dictionary or kept.get("v") != VERSION or not kept.get("contest") is Dictionary or not kept.get("places") is Dictionary:
		return {}
	return kept if kept.contest.has_all(["players", "rival_ids", "events", "seed", "difficulty", "done"]) else {}


## Newest first: [{file, when, players: [names], rivals, events_done, events, next_event}]. when is Unix time.
static func list() -> Array:
	var out := []
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var kept := open(file.trim_suffix(".contest")) if file.ends_with(".contest") else {}
		if kept.is_empty():
			continue
		var contest := Contest.from_data(kept.contest)
		out.append({"file": file.trim_suffix(".contest"), "when": kept.when, "events_done": contest.done.size(), "events": contest.events.size(),
			"players": contest.players.map(func(p: Dictionary) -> String: return p.name), "rivals": contest.rivals.size(),
			"next_event": contest.current_event()})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.when > b.when)
	return out


static func forget(name_of: String) -> void:
	if _is_name(name_of) and FileAccess.file_exists(_path(name_of)):
		DirAccess.remove_absolute(_path(name_of))


static func _path(name_of: String) -> String:
	return folder.path_join(name_of + ".contest")


static func _is_name(name_of: String) -> bool:
	return name_of.length() == 16 and name_of.is_valid_hex_number()
