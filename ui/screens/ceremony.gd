extends Page
## Names under the podium, appearing as each athlete is called up.

var _best: Array = []
var _cards := {}


func build() -> void:
	_best = Net.contest.standings().slice(0, 3)
	screens.open_podium(_best)
	add_child(Banner.new(Programme.name_of(Array(Net.contest.events)) + ", final standings"))
	var row := HBoxContainer.new()
	row.set_anchors_preset(PRESET_BOTTOM_WIDE)
	row.offset_left = 64
	row.offset_right = -64
	row.offset_top = -226
	row.offset_bottom = -104
	row.add_theme_constant_override("separation", 28)
	add_child(row)
	# Second, first, third: as they stand.
	for place: int in [1, 0, 2]:
		var card := PodiumCard.new()
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.modulate.a = 0.0
		row.add_child(card)
		if place < _best.size():
			var who: Dictionary = screens.names.get(int(_best[place].id), {"mine": false})
			card.place = place + 1
			card.row = _best[place]
			card.mine = who.mine
			_cards[place] = card
	var foot := SlantPanel.new()
	foot.lean = 0.0
	foot.set_anchors_preset(PRESET_CENTER_BOTTOM)
	foot.offset_left = -240
	foot.offset_right = 240
	foot.offset_top = -86
	foot.offset_bottom = -14
	add_child(foot)
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.offset_left = 10
	column.offset_right = -14
	column.offset_top = 6
	foot.add_child(column)
	lane(column, "See all standings", back, 0, 36)


func _process(delta: float) -> void:
	for place: int in _cards:
		if screens.podium != null and screens.podium.called(place):
			_cards[place].modulate.a = move_toward(_cards[place].modulate.a, 1.0, delta * 3.0)


func back() -> void:
	screens.show_page("results")


class Banner extends Control:
	var _text := ""

	func _init(text: String) -> void:
		_text = text
		set_anchors_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var wide := Look.font("display").get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		Look.sheet(self, Look.slanted(Rect2(-30, 28, wide + 124, 72)), 41)
		Look.write(self, _text, 48, 64, 46, Look.INK, "display")


class PodiumCard extends Control:
	var place := 1
	var row := {}
	var mine := false

	func _init() -> void:
		custom_minimum_size = Vector2(380, 122)

	func _draw() -> void:
		if row.is_empty():
			return
		Look.sheet(self, Look.slanted(Rect2(0, 0, size.x - 34, size.y)), 50 + place, Look.SUN if mine else Look.PAPER)
		Look.write(self, str(place), 74, size.y / 2.0, 88, Look.INK if mine else Look.CORAL, "display", HORIZONTAL_ALIGNMENT_CENTER)
		var wide := Look.flag(self, row.country, 128, 42, 34)
		var left := 128 + wide + (16 if wide > 0.0 else 0)
		Look.write(self, Look.fit(row.name, Look.font("strong"), 38, size.x - left - 40), left, 42, 38, Look.INK, "strong")
		Look.write(self, Look.thousands(row.total) + " points", 128, 86, 32, Look.INK if mine else Look.QUIET)
