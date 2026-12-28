class_name Rivals
extends RefCounted
## The computer athletes: who they are and what they achieve. All of them are invented people.
## Marks depend only on the rival, the event, the contest's seed and the difficulty, so every computer gets the same ones.

const FILE := "res://athletes/rivals.json"
const MOST := 20
## A modest mark, an excellent one, and the skill that decides between them.
const RANGE := {
	"100m": [12.0, 10.35, "sprint"], "long_jump": [6.1, 8.0, "jump"], "shot_put": [11.0, 17.0, "throw"],
	"high_jump": [1.75, 2.15, "jump"], "400m": [54.0, 46.5, "sprint"], "110m_hurdles": [16.4, 13.6, "sprint"],
	"discus": [33.0, 54.0, "throw"], "pole_vault": [3.9, 5.5, "jump"], "javelin": [44.0, 72.0, "throw"],
	"1500m": [292.0, 249.0, "stamina"]}
const DIFFICULTY := {"easy": -0.38, "normal": 0.0, "hard": 0.26}
## How much a rival's day can lift or lower them. More at the easy level, so that someone is within reach of a beginner.
const FORM := {"easy": 0.12, "normal": 0.07, "hard": 0.07}
const BEND := 0.12              ## this near to either end of the range, marks start to crowd together


static func all() -> Array:
	var out: Array = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for rival: Dictionary in out:
		rival.id = int(rival.id)
	return out


## Which rivals take part. The same seed picks the same ones.
static func pick(count: int, contest_seed: int) -> Array:
	var out := all()
	var rng := RandomNumberGenerator.new()
	rng.seed = contest_seed
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: Variant = out[i]
		out[i] = out[j]
		out[j] = held
	return out.slice(0, clampi(count, 0, MOST))


## The mark this rival is good for today, attempt by attempt in field events. The event plays it out.
static func mark(rival: Dictionary, event_id: String, contest_seed: int, difficulty := "normal", attempt := 1) -> float:
	var span: Array = RANGE[event_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/%s/%d" % [contest_seed, rival.id, event_id, attempt])
	var skill: float = float(rival[span[2]]) + float(DIFFICULTY.get(difficulty, 0.0)) + clampf(rng.randfn(0.0, 0.09), -0.2, 0.2)
	return lerpf(span[0], span[1], _inside(skill + form(rival, contest_seed, difficulty)))


## Good and bad days: how far a rival is above or below their usual self in this contest, the same in all ten events. Luck in
## single events evens out over ten of them, so without this the final table would hardly differ from one contest to the next.
static func form(rival: Dictionary, contest_seed: int, difficulty := "normal") -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/form" % [contest_seed, rival.id])
	return clampf(rng.randfn(), -2.0, 2.0) * float(FORM.get(difficulty, FORM.normal))


## Never beyond the range, and bending gently towards its ends, so that several very good rivals don't share one mark.
static func _inside(skill: float) -> float:
	if skill > 1.0 - BEND:
		return 1.0 - BEND * exp(-(skill - 1.0 + BEND) / BEND)
	return BEND * exp((skill - BEND) / BEND) if skill < BEND else skill
