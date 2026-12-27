class_name FlatStyle
extends RefCounted
## The game's one drawn style: inked by hand, flat colours, a light paper grain. Everybody draws with these colours and rules.
## See INTERFACES.md, "The picture".

const INK := Color("1d2433")            ## contours and the darkest dark. Nothing is black
const TRACK := Color("2f6fb3")
const TRACK_SHADE := Color("255a96")
const LINE := Color("f6f1e4")
const CORAL := Color("f0623f")          ## the game's own accent: runways' edges, mats, the roof's rim
const SUN := Color("ffb52e")            ## the player's ring, medals, meters
const CANOPY := Color("f3e6cc")
const GRASS := Color("7cb356")
const GRASS_SHADE := Color("6aa14a")
const SAND := Color("ecd19a")
const SKY := Color("a9dcee")
const HILL := Color("8fb98a")
const TEAL := Color("1f8a8a")

const CONTOUR_M := 0.027                ## the ink line, in metres: 3 pixels at the usual width of 17.5 m


## The shaded side of any colour: deeper, and a little towards the blue of the shadows.
static func shade(colour: Color) -> Color:
	return colour.lerp(Color(INK, colour.a), 0.24)


## The lit edge.
static func light(colour: Color) -> Color:
	return colour.lerp(Color(1.0, 0.97, 0.88, colour.a), 0.3)
