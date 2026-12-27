class_name Flags
extends RefCounted
## Every nation an athlete can compete for: its real flag, its name and its colours. Codes are the three letters used at athletics
## meetings, such as KEN. The pictures are 144 pixels high in each flag's own true proportions, so keep the aspect when drawing:
## Nepal's is not a rectangle, Switzerland's is square and Qatar's is very long.

const FILE := "res://athletes/nations.json"

static var _nations := {}           ## code -> row, in order of name
static var _loaded := {}            ## kept, or a flag drawn from a local variable would be gone before the frame is


static func _all() -> Dictionary:
	if _nations.is_empty():
		for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(FILE)):
			_nations[row.code] = row
	return _nations


## All codes, sorted by the nation's name.
static func codes() -> Array:
	return _all().keys()


## The flag, or null for an unknown code.
static func of(code: String) -> Texture2D:
	if not _all().has(code):
		return null
	if not _loaded.has(code):
		_loaded[code] = load("res://athletes/flags/%s.png" % code)
	return _loaded[code]


## "Kenya" for KEN. An unknown code comes back as it is.
static func name_of(code: String) -> String:
	return _all()[code].name if _all().has(code) else code


## The nation's colours as keys for Athlete.set_look(): kit, trim, third and shorts_color. Empty for an unknown code.
## set_look() uses them by itself for a look that has a country and no kit.
static func colours(code: String) -> Dictionary:
	if not _all().has(code):
		return {}
	var row: Dictionary = _all()[code]
	var kit := Color(str(row.kit))
	var shorts := kit.darkened(0.3) if kit.get_luminance() < 0.75 or kit.s > 0.4 else Color(str(row.trim))
	return {"kit": row.kit, "trim": row.trim, "third": row.third, "shorts_color": "#" + shorts.to_html(false)}
