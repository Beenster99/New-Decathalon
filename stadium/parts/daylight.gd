class_name Daylight
extends RefCounted
## The hours of two days of sport, from morning into night. One set of painted layers serves them all: each hour lays its own
## tint over them, and has its own sky.

## When each event takes place, in the order they are held.
const EVENT_TIMES := {"100m": &"morning", "long_jump": &"day", "shot_put": &"day", "high_jump": &"golden", "400m": &"dusk",
	"110m_hurdles": &"morning", "discus": &"day", "pole_vault": &"golden", "javelin": &"dusk", "1500m": &"night"}

## top, low: the sky. tint: over the scenery, its alpha is how much. orb: the sun or moon, with its place on the picture, 0 to 1,
## and size. lamps, stars: 0 to 1.
const TIMES := {
	&"morning": {"top": Color("6bbbe0"), "low": Color("f7ecd6"), "tint": Color(1.0, 0.90, 0.72, 0.10), "lamps": 0.0, "stars": 0.0,
		"orb": Color("fff6d8"), "at": Vector2(0.84, 0.25), "size": 44.0},
	&"day": {"top": Color("5fb2dc"), "low": Color("d9eef0"), "tint": Color(1, 1, 1, 0.0), "lamps": 0.0, "stars": 0.0,
		"orb": Color(1, 1, 1, 0), "at": Vector2(), "size": 0.0},
	&"golden": {"top": Color("6c9cc4"), "low": Color("fbc27f"), "tint": Color(0.98, 0.62, 0.30, 0.20), "lamps": 0.25, "stars": 0.0,
		"orb": Color("ffe2a0"), "at": Vector2(0.80, 0.27), "size": 62.0},
	&"dusk": {"top": Color("4a4a8c"), "low": Color("f7a070"), "tint": Color(0.62, 0.32, 0.46, 0.32), "lamps": 0.8, "stars": 0.35,
		"orb": Color("ffb27a"), "at": Vector2(0.76, 0.33), "size": 58.0},
	&"night": {"top": Color("0f1738"), "low": Color("2b3b6b"), "tint": Color(0.10, 0.14, 0.33, 0.56), "lamps": 1.0, "stars": 1.0,
		"orb": Color("f6efd2"), "at": Vector2(0.70, 0.22), "size": 34.0}}

const GREY := Color("8fa0ab")


## The hour's values under a sky this grey. The lamps come on when it is dull.
static func at(time: StringName, grey: float) -> Dictionary:
	var out: Dictionary = TIMES.get(time, TIMES[&"morning"]).duplicate()
	var bright: float = Color(out.low).get_luminance()
	var dull := GREY * lerpf(0.35, 1.0, bright)
	dull.a = 1.0
	out.top = Color(out.top).lerp(dull.darkened(0.15), grey * 0.9)
	out.low = Color(out.low).lerp(dull.lightened(0.25), grey * 0.9)
	var tint: Color = out.tint
	var wet := Color(0.36, 0.44, 0.52, maxf(tint.a, 0.30))
	out.tint = tint.lerp(Color(wet.lerp(tint, 0.0 if tint.a < 0.25 else 0.6), wet.a), grey)
	out.lamps = maxf(out.lamps, 0.7 * grey)
	out.stars *= 1.0 - grey
	out.orb = Color(out.orb, Color(out.orb).a * (1.0 - grey))
	return out
