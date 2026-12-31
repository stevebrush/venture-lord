extends RefCounted
## Likenesses of the governor's advisers and engineer, for when they stop the game to say
## something, and of the captain who brought them. Placeholder art, drawn by code like the
## rest. All of the advisers are made up. Captain Newport was real.

const Pen := preload("res://scripts/view/pen.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const SIZE := Vector2i(150, 180)
const INK := Color(0.16, 0.11, 0.09)

static var _made: Dictionary[String, Texture2D] = {}


## The likeness of Widgets.SOLDIER, SAILOR, ENGINEER or NEWPORT.
static func of(who: String) -> Texture2D:
	match who:
		Widgets.SAILOR:
			return sailor()
		Widgets.ENGINEER:
			return engineer()
		Widgets.NEWPORT:
			return captain()
		Widgets.SMITH:
			return smith()
		Widgets.KENDALL:
			return kendall()
	return soldier()


## Captain Hale: an old soldier in a morion and a steel gorget, gray, with a scar.
static func soldier() -> Texture2D:
	if not _made.has("soldier"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)  # Coordinates from the middle.
		const SKIN := Color(0.80, 0.60, 0.48)
		const GRAY := Color(0.66, 0.64, 0.61)
		const STEEL := Color(0.55, 0.58, 0.61)
		const COAT := Color(0.46, 0.15, 0.12)
		_palisade(pen)
		# A buff coat over red, and a gorget round the neck.
		pen.poly([Vector2(-18, 34), Vector2(18, 34), Vector2(48, 48), Vector2(62, 66), Vector2(66, 92), Vector2(-66, 92), Vector2(-62, 66), Vector2(-48, 48)], COAT)
		pen.poly([Vector2(18, 34), Vector2(48, 48), Vector2(62, 66), Vector2(66, 92), Vector2(40, 92), Vector2(36, 60)], COAT.darkened(0.22))
		pen.poly([Vector2(-26, 42), Vector2(26, 42), Vector2(34, 92), Vector2(-34, 92)], Color(0.74, 0.61, 0.39))
		pen.line(Vector2(0, 58), Vector2(0, 92), 1.5, Color(0.52, 0.41, 0.25))
		for i in 3:
			pen.ellipse(Vector2(4, 66 + i * 10), Vector2(1.8, 1.8), Color(0.40, 0.31, 0.19))
		pen.poly([Vector2(-20, 30), Vector2(20, 30), Vector2(33, 44), Vector2(18, 58), Vector2(0, 63), Vector2(-18, 58), Vector2(-33, 44)], STEEL.darkened(0.28))
		pen.poly([Vector2(-19, 30), Vector2(17, 30), Vector2(29, 43), Vector2(15, 55), Vector2(0, 60), Vector2(-17, 55), Vector2(-31, 43)], STEEL)
		pen.poly([Vector2(-17, 33), Vector2(-5, 33), Vector2(-9, 53), Vector2(-26, 43)], STEEL.lightened(0.3))
		_face(pen, SKIN, GRAY)
		# A full gray beard, cut square, and mustaches.
		pen.poly([Vector2(-24, -8), Vector2(-18, 6), Vector2(-9, 8), Vector2(9, 8), Vector2(18, 6), Vector2(24, -8), Vector2(23, 18), Vector2(15, 34), Vector2(5, 40), Vector2(-5, 40), Vector2(-15, 34), Vector2(-23, 18)], GRAY)
		pen.poly([Vector2(9, 8), Vector2(18, 6), Vector2(24, -8), Vector2(23, 18), Vector2(15, 34), Vector2(5, 40)], GRAY.darkened(0.13))
		for i in 7:
			pen.line(Vector2(-15 + i * 5, 17), Vector2(-11 + i * 3.7, 35), 1.0, GRAY.darkened(0.2))
		_mouth(pen, GRAY.lightened(0.12))
		pen.line(Vector2(11, -7), Vector2(18, 5), 1.7, Color(0.63, 0.38, 0.32))  # The scar.
		pen.line(Vector2(-9, -30), Vector2(9, -30), 1.0, SKIN.darkened(0.2))
		# The morion: a brim that turns up at both ends, a bowl and a tall comb.
		pen.poly([Vector2(-22, -36), Vector2(-20, -58), Vector2(-9, -71), Vector2(9, -71), Vector2(20, -58), Vector2(22, -36)], STEEL)
		pen.poly([Vector2(6, -71), Vector2(9, -71), Vector2(20, -58), Vector2(22, -36), Vector2(11, -36)], STEEL.darkened(0.24))
		pen.poly([Vector2(-17, -40), Vector2(-15, -57), Vector2(-7, -67), Vector2(-9, -40)], STEEL.lightened(0.32))
		pen.poly([Vector2(-5, -62), Vector2(-4, -83), Vector2(0, -87), Vector2(4, -83), Vector2(5, -62)], STEEL.darkened(0.12))
		pen.line(Vector2(-1.6, -83), Vector2(-2.6, -63), 1.4, STEEL.lightened(0.35))
		pen.poly([Vector2(-44, -50), Vector2(-26, -40), Vector2(0, -36), Vector2(26, -40), Vector2(44, -50), Vector2(30, -31), Vector2(0, -26), Vector2(-30, -31)], STEEL.darkened(0.3))
		pen.poly([Vector2(-44, -50), Vector2(-26, -41), Vector2(0, -37), Vector2(26, -41), Vector2(44, -50), Vector2(29, -35), Vector2(0, -30), Vector2(-29, -35)], STEEL.lightened(0.12))
		for i in 7:
			pen.ellipse(Vector2(-18 + i * 6, -39.5 + absf(i - 3) * -0.6), Vector2(1.2, 1.2), Color(0.78, 0.66, 0.36))
		_made["soldier"] = pen.finish()["texture"]
	return _made["soldier"]


## Ned Pascoe: a ship's master in a knitted Monmouth cap, brown from the sun, with the sea
## behind him.
static func sailor() -> Texture2D:
	if not _made.has("sailor"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)
		const SKIN := Color(0.71, 0.48, 0.35)
		const HAIR := Color(0.42, 0.24, 0.13)
		const COAT := Color(0.20, 0.29, 0.38)
		const CAP := Color(0.55, 0.24, 0.16)
		_sea(pen)
		pen.poly([Vector2(-14, 14), Vector2(14, 14), Vector2(17, 44), Vector2(-17, 44)], SKIN.darkened(0.2))
		pen.poly([Vector2(-18, 36), Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(-62, 92), Vector2(-58, 66), Vector2(-46, 48)], COAT)
		pen.poly([Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(38, 92), Vector2(33, 60)], COAT.darkened(0.25))
		pen.poly([Vector2(-15, 40), Vector2(15, 40), Vector2(7, 92), Vector2(-7, 92)], Color(0.87, 0.82, 0.70))
		pen.poly([Vector2(-18, 36), Vector2(-15, 40), Vector2(-7, 92), Vector2(-20, 92), Vector2(-32, 52)], COAT.lightened(0.12))
		pen.poly([Vector2(18, 36), Vector2(15, 40), Vector2(7, 92), Vector2(20, 92), Vector2(32, 52)], COAT.darkened(0.1))
		# A kerchief, knotted.
		pen.poly([Vector2(-19, 30), Vector2(19, 30), Vector2(24, 40), Vector2(6, 49), Vector2(-6, 49), Vector2(-24, 40)], Color(0.78, 0.62, 0.27))
		pen.poly([Vector2(-4, 45), Vector2(5, 45), Vector2(10, 64), Vector2(1, 58), Vector2(-8, 65)], Color(0.68, 0.52, 0.21))
		for side: float in [-1.0, 1.0]:  # Hair down to the collar.
			pen.poly([Vector2(20 * side, -36), Vector2(29 * side, -30), Vector2(31 * side, 4), Vector2(27 * side, 25), Vector2(17 * side, 24)], HAIR.darkened(0.12))
		_face(pen, SKIN, HAIR)
		# A short beard along the jaw, and lines from looking into the wind.
		pen.poly([Vector2(-25, -4), Vector2(-19, 8), Vector2(-9, 10), Vector2(9, 10), Vector2(19, 8), Vector2(25, -4), Vector2(21, 15), Vector2(11, 27), Vector2(0, 30), Vector2(-11, 27), Vector2(-21, 15)], HAIR)
		for i in 6:
			pen.line(Vector2(-12 + i * 5, 17), Vector2(-9 + i * 4, 27), 1.0, HAIR.lightened(0.15))
		_mouth(pen, HAIR.lightened(0.1))
		for side: float in [-1.0, 1.0]:
			for i in 2:
				pen.line(Vector2(17 * side, -13 + i * 3), Vector2(22 * side, -15 + i * 6), 1.0, SKIN.darkened(0.25))
		pen.ellipse(Vector2(-26.5, 1), Vector2(2.3, 3.2), Color(0.89, 0.72, 0.30))
		pen.ellipse(Vector2(-26.5, 1), Vector2(1.1, 1.9), HAIR.darkened(0.12))
		# The cap, with its rolled brim and button.
		pen.poly([Vector2(-26, -38), Vector2(-25, -56), Vector2(-13, -69), Vector2(4, -73), Vector2(19, -65), Vector2(27, -52), Vector2(27, -38)], CAP)
		pen.poly([Vector2(4, -73), Vector2(19, -65), Vector2(27, -52), Vector2(27, -38), Vector2(14, -38), Vector2(15, -56)], CAP.darkened(0.2))
		for i in 9:
			pen.line(Vector2(-22 + i * 5.6, -42), Vector2(-9 + i * 2.6, -68), 0.8, CAP.darkened(0.14))
		pen.poly([Vector2(-30, -45), Vector2(0, -49), Vector2(30, -45), Vector2(29, -33), Vector2(0, -37), Vector2(-29, -33)], CAP.lightened(0.12))
		for i in 12:
			var x := -27.0 + i * 5.0
			pen.line(Vector2(x, -46 + absf(x) * 0.07), Vector2(x, -36 + absf(x) * 0.09), 0.9, CAP.darkened(0.1))
		pen.ellipse(Vector2(3, -73), Vector2(4, 3.4), CAP.lightened(0.1))
		_made["sailor"] = pen.finish()["texture"]
	return _made["sailor"]


## Captain Newport: past forty, in a ruff and a broad hat with a plume, with the sea behind him.
## He had lost his right arm to the Spanish, so that sleeve is pinned up.
static func captain() -> Texture2D:
	if not _made.has("captain"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)
		const SKIN := Color(0.78, 0.57, 0.44)
		const HAIR := Color(0.30, 0.23, 0.19)
		const COAT := Color(0.36, 0.13, 0.13)
		const LINEN := Color(0.92, 0.89, 0.82)
		const HAT := Color(0.15, 0.13, 0.14)
		const GOLD := Color(0.80, 0.65, 0.32)
		_sea(pen)
		pen.poly([Vector2(-14, 14), Vector2(14, 14), Vector2(17, 44), Vector2(-17, 44)], SKIN.darkened(0.2))
		pen.poly([Vector2(-18, 36), Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(-44, 92), Vector2(-52, 78), Vector2(-46, 48)], COAT)
		pen.poly([Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(38, 92), Vector2(33, 60)], COAT.darkened(0.25))
		pen.poly([Vector2(-46, 48), Vector2(-52, 78), Vector2(-42, 82), Vector2(-32, 58)], COAT.lightened(0.10))  # The sleeve.
		pen.line(Vector2(-51, 77), Vector2(-42, 81), 2.4, GOLD)
		pen.line(Vector2(0, 46), Vector2(0, 92), 1.6, COAT.darkened(0.4))
		for i in 5:
			pen.ellipse(Vector2(4, 52 + i * 9), Vector2(1.9, 1.9), GOLD)
		pen.line(Vector2(-30, 46), Vector2(26, 92), 6.0, GOLD.darkened(0.25))  # A sash.
		pen.line(Vector2(-29, 45), Vector2(27, 91), 2.0, GOLD)
		for side: float in [-1.0, 1.0]:
			pen.poly([Vector2(20 * side, -38), Vector2(29 * side, -32), Vector2(31 * side, 2), Vector2(25 * side, 20), Vector2(17 * side, 20)], HAIR.darkened(0.1))
		pen.ellipse(Vector2(0, 34), Vector2(33, 10), LINEN.darkened(0.15))
		pen.ellipse(Vector2(0, 32), Vector2(32, 8.5), LINEN)
		for i in 13:
			var x := -29.0 + i * 4.8
			pen.line(Vector2(x * 0.6, 28), Vector2(x, 39 - absf(x) * 0.2), 1.0, LINEN.darkened(0.22))
		_face(pen, SKIN, HAIR)
		# A pointed beard, going gray.
		pen.poly([Vector2(-13, 9), Vector2(-7, 7), Vector2(7, 7), Vector2(13, 9), Vector2(10, 24), Vector2(0, 38), Vector2(-10, 24)], HAIR)
		for i in 5:
			pen.line(Vector2(-7 + i * 3.5, 16), Vector2(-3 + i * 1.6, 31), 1.0, HAIR.lightened(0.35))
		_mouth(pen, HAIR.lightened(0.08))
		for side: float in [-1.0, 1.0]:
			pen.line(Vector2(17 * side, -13), Vector2(22 * side, -15), 1.0, SKIN.darkened(0.25))
		# The hat, and its plume.
		pen.poly([Vector2(-22, -38), Vector2(-20, -66), Vector2(-8, -73), Vector2(10, -72), Vector2(21, -64), Vector2(23, -38)], HAT)
		pen.poly([Vector2(10, -72), Vector2(21, -64), Vector2(23, -38), Vector2(13, -38)], HAT.darkened(0.35))
		pen.ellipse(Vector2(0, -37), Vector2(44, 7.5), HAT.darkened(0.2))
		pen.ellipse(Vector2(0, -39), Vector2(43, 6.5), HAT.lightened(0.08))
		pen.poly([Vector2(-22, -46), Vector2(23, -46), Vector2(23, -40), Vector2(-22, -40)], GOLD.darkened(0.2))
		for i in 8:
			pen.ellipse(Vector2(20 + i * 3.2, -50 - i * 2.6 + i * i * 0.42), Vector2(5.6 - i * 0.4, 4.6 - i * 0.3), LINEN.darkened(0.04 * (i % 2)))
		_made["captain"] = pen.finish()["texture"]
	return _made["captain"]


## Captain Smith: 27, a farmer's son and a soldier, bareheaded, with a full brown beard and a steel gorget.
static func smith() -> Texture2D:
	if not _made.has("smith"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)
		const SKIN := Color(0.80, 0.58, 0.45)
		const HAIR := Color(0.45, 0.26, 0.14)
		const COAT := Color(0.42, 0.33, 0.20)
		const STEEL := Color(0.55, 0.58, 0.61)
		_palisade(pen)
		_coat(pen, SKIN, COAT)
		pen.poly([Vector2(-20, 30), Vector2(20, 30), Vector2(33, 44), Vector2(18, 58), Vector2(0, 63), Vector2(-18, 58), Vector2(-33, 44)], STEEL.darkened(0.28))
		pen.poly([Vector2(-19, 30), Vector2(17, 30), Vector2(29, 43), Vector2(15, 55), Vector2(0, 60), Vector2(-17, 55), Vector2(-31, 43)], STEEL)
		pen.poly([Vector2(-26, -20), Vector2(-30, -44), Vector2(-18, -62), Vector2(2, -67), Vector2(20, -61), Vector2(30, -43), Vector2(26, -20)], HAIR.darkened(0.12))
		_face(pen, SKIN, HAIR)
		pen.poly([Vector2(-26, -30), Vector2(-27, -46), Vector2(-14, -60), Vector2(6, -62), Vector2(22, -54), Vector2(27, -30), Vector2(18, -39), Vector2(2, -43), Vector2(-14, -38)], HAIR)
		pen.poly([Vector2(-25, -6), Vector2(-18, 7), Vector2(-9, 9), Vector2(9, 9), Vector2(18, 7), Vector2(25, -6), Vector2(24, 17), Vector2(14, 34), Vector2(0, 40), Vector2(-14, 34), Vector2(-24, 17)], HAIR)
		for i in 6:
			pen.line(Vector2(-13 + i * 5, 18), Vector2(-10 + i * 4, 33), 1.0, HAIR.lightened(0.14))
		_mouth(pen, HAIR.lightened(0.1))
		_made["smith"] = pen.finish()["texture"]
	return _made["smith"]


## Captain Kendall, of the council, who had the boughs laid: neat, dark and thin, in black and a plain collar.
static func kendall() -> Texture2D:
	if not _made.has("kendall"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)
		const SKIN := Color(0.85, 0.68, 0.57)
		const HAIR := Color(0.17, 0.13, 0.12)
		const COAT := Color(0.17, 0.18, 0.22)
		const LINEN := Color(0.92, 0.89, 0.82)
		_sea(pen)
		_coat(pen, SKIN, COAT)
		for side: float in [-1.0, 1.0]:
			pen.poly([Vector2(3 * side, 30), Vector2(20 * side, 30), Vector2(33 * side, 46), Vector2(8 * side, 56)], LINEN.darkened(0.05 + 0.08 * float(side > 0.0)))
			pen.poly([Vector2(20 * side, -36), Vector2(29 * side, -30), Vector2(30 * side, 0), Vector2(23 * side, 12), Vector2(18 * side, 8)], HAIR.darkened(0.1))
		pen.poly([Vector2(-26, -26), Vector2(-28, -46), Vector2(-16, -62), Vector2(4, -65), Vector2(21, -58), Vector2(28, -42), Vector2(26, -26)], HAIR)
		_face(pen, SKIN, HAIR)
		pen.poly([Vector2(-26, -28), Vector2(-24, -48), Vector2(-4, -56), Vector2(16, -52), Vector2(26, -28), Vector2(12, -41), Vector2(-8, -42)], HAIR)
		pen.poly([Vector2(-5, 18), Vector2(5, 18), Vector2(4, 27), Vector2(0, 34), Vector2(-4, 27)], HAIR)
		_mouth(pen, HAIR)
		_made["kendall"] = pen.finish()["texture"]
	return _made["kendall"]


## A neck, and a coat buttoned down the front.
static func _coat(pen: Pen, skin: Color, coat: Color) -> void:
	pen.poly([Vector2(-14, 14), Vector2(14, 14), Vector2(17, 44), Vector2(-17, 44)], skin.darkened(0.2))
	pen.poly([Vector2(-18, 36), Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(-62, 92), Vector2(-58, 66), Vector2(-46, 48)], coat)
	pen.poly([Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(38, 92), Vector2(33, 60)], coat.darkened(0.25))
	pen.line(Vector2(0, 46), Vector2(0, 92), 1.5, coat.darkened(0.4))
	for i in 4:
		pen.ellipse(Vector2(4, 62 + i * 9), Vector2(1.8, 1.8), Color(0.72, 0.62, 0.38))


## Tobias Reeve: bareheaded and bald on top, with a ruff, a square and a roll of plans, and
## the frame of a house going up behind him.
static func engineer() -> Texture2D:
	if not _made.has("engineer"):
		var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)
		const SKIN := Color(0.84, 0.65, 0.53)
		const HAIR := Color(0.24, 0.18, 0.14)
		const COAT := Color(0.27, 0.33, 0.24)
		const LINEN := Color(0.91, 0.88, 0.80)
		const PAPER := Color(0.87, 0.79, 0.61)
		_frame(pen)
		pen.poly([Vector2(-14, 14), Vector2(14, 14), Vector2(17, 44), Vector2(-17, 44)], SKIN.darkened(0.2))
		pen.poly([Vector2(-18, 36), Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(-62, 92), Vector2(-58, 66), Vector2(-46, 48)], COAT)
		pen.poly([Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(38, 92), Vector2(33, 60)], COAT.darkened(0.25))
		pen.line(Vector2(0, 46), Vector2(0, 92), 1.5, COAT.darkened(0.4))
		for i in 4:
			pen.ellipse(Vector2(4, 56 + i * 9), Vector2(1.8, 1.8), Color(0.72, 0.62, 0.38))
		for side: float in [-1.0, 1.0]:  # Hair round the back of the head.
			pen.poly([Vector2(21 * side, -40), Vector2(29 * side, -32), Vector2(31 * side, -4), Vector2(26 * side, 14), Vector2(18 * side, 14)], HAIR.darkened(0.1))
		pen.ellipse(Vector2(0, 33), Vector2(32, 10), LINEN.darkened(0.14))  # The ruff.
		pen.ellipse(Vector2(0, 31), Vector2(31, 8.5), LINEN)
		for i in 13:
			var x := -28.0 + i * 4.7
			pen.line(Vector2(x * 0.6, 27), Vector2(x, 38 - absf(x) * 0.2), 1.0, LINEN.darkened(0.22))
		pen.ellipse(Vector2(0, -38), Vector2(24, 23), SKIN)  # A bald crown, and the light on it.
		pen.ellipse(Vector2(-8, -48), Vector2(8, 5), SKIN.lightened(0.16))
		_face(pen, SKIN, HAIR)
		pen.line(Vector2(-12, -30), Vector2(12, -30), 1.0, SKIN.darkened(0.2))
		pen.line(Vector2(-10, -35), Vector2(10, -35), 1.0, SKIN.darkened(0.16))
		pen.poly([Vector2(-9, 17), Vector2(9, 17), Vector2(6, 30), Vector2(0, 39), Vector2(-6, 30)], HAIR)  # A pointed beard.
		pen.poly([Vector2(0, 17), Vector2(9, 17), Vector2(6, 30), Vector2(0, 39)], HAIR.darkened(0.15))
		_mouth(pen, HAIR.lightened(0.08))
		# Plans, rolled up under one arm, and a carpenter's square.
		pen.poly([Vector2(-70, 60), Vector2(-24, 78), Vector2(-28, 92), Vector2(-75, 76)], PAPER)
		pen.poly([Vector2(-73, 70), Vector2(-26, 87), Vector2(-28, 92), Vector2(-75, 76)], PAPER.darkened(0.2))
		pen.ellipse(Vector2(-26, 85), Vector2(4, 7.5), PAPER.lightened(0.2))
		pen.ellipse(Vector2(-26, 85), Vector2(2, 4.5), PAPER.darkened(0.35))
		pen.line(Vector2(34, 92), Vector2(44, 56), 5.0, Color(0.62, 0.46, 0.27))
		pen.line(Vector2(43, 57), Vector2(66, 64), 5.0, Color(0.62, 0.46, 0.27))
		_made["engineer"] = pen.finish()["texture"]
	return _made["engineer"]


## What they all have: a head seen from the front, lit from the left.
static func _face(pen: Pen, skin: Color, hair: Color) -> void:
	for side: float in [-1.0, 1.0]:
		pen.ellipse(Vector2(25.5 * side, -11), Vector2(4.2, 7), skin.darkened(0.16))
	pen.poly([Vector2(-24, -38), Vector2(-25, -10), Vector2(-21, 12), Vector2(-11, 25), Vector2(0, 28), Vector2(11, 25), Vector2(21, 12), Vector2(25, -10), Vector2(24, -38)], skin)
	pen.poly([Vector2(14, -38), Vector2(24, -38), Vector2(25, -10), Vector2(21, 12), Vector2(11, 25), Vector2(13, 4), Vector2(16, -20)], skin.darkened(0.1))
	for side: float in [-1.0, 1.0]:
		pen.ellipse(Vector2(13 * side, 0), Vector2(6, 4), skin.lerp(Color(0.80, 0.36, 0.28), 0.22))
		var eye := Vector2(10.5 * side, -13)
		pen.ellipse(eye + Vector2(0, 3.6), Vector2(5.4, 1.8), skin.darkened(0.12))
		pen.ellipse(eye, Vector2(4.8, 2.5), Color(0.94, 0.92, 0.87))
		pen.ellipse(eye, Vector2(2.4, 2.5), Color(0.27, 0.35, 0.40))
		pen.ellipse(eye, Vector2(1.1, 1.3), INK)
		pen.ellipse(eye + Vector2(-0.8, -0.9), Vector2(0.7, 0.7), Color.WHITE)
		pen.line(eye + Vector2(-5, -1.4), eye + Vector2(0, -2.9), 1.5, INK)
		pen.line(eye + Vector2(0, -2.9), eye + Vector2(5, -1.4), 1.5, INK)
		pen.line(Vector2(4.5 * side, -18.5), Vector2(17 * side, -21), 3.4, hair.darkened(0.12))
	pen.poly([Vector2(-2.4, -15), Vector2(2.4, -15), Vector2(4, 0), Vector2(-4, 0)], skin.lightened(0.1))
	pen.line(Vector2(3.8, -13), Vector2(5.4, 0), 1.6, skin.darkened(0.2))
	pen.ellipse(Vector2(0.3, 1), Vector2(5.8, 3), skin.lerp(Color(0.80, 0.36, 0.28), 0.18))
	for side: float in [-1.0, 1.0]:
		pen.ellipse(Vector2(2.9 * side, 2.6), Vector2(1.2, 0.8), skin.darkened(0.45))


static func _mouth(pen: Pen, hair: Color) -> void:
	pen.ellipse(Vector2(0, 14.4), Vector2(6.5, 2.4), Color(0.62, 0.33, 0.28))
	pen.line(Vector2(-6.5, 13.6), Vector2(6.5, 13.6), 1.2, Color(0.30, 0.14, 0.11))
	pen.poly([Vector2(0, 6), Vector2(8, 8), Vector2(16, 14), Vector2(6, 12.6), Vector2(0, 11), Vector2(-6, 12.6), Vector2(-16, 14), Vector2(-8, 8)], hair)


static func _frame(pen: Pen) -> void:
	pen.poly([Vector2(-75, -90), Vector2(75, -90), Vector2(75, 90), Vector2(-75, 90)], Color(0.78, 0.83, 0.82))
	pen.poly([Vector2(-75, 26), Vector2(75, 14), Vector2(75, 90), Vector2(-75, 90)], Color(0.45, 0.53, 0.33))
	const OAK := Color(0.57, 0.42, 0.26)
	for x: float in [-62.0, -34.0, 38.0, 64.0]:
		pen.line(Vector2(x, -34), Vector2(x, 60), 6.0, OAK)
	pen.line(Vector2(-70, -34), Vector2(72, -34), 6.0, OAK.darkened(0.12))
	pen.line(Vector2(-70, 14), Vector2(72, 14), 5.0, OAK.darkened(0.12))
	pen.line(Vector2(-62, 12), Vector2(-36, -32), 4.0, OAK.darkened(0.2))
	pen.line(Vector2(64, 12), Vector2(40, -32), 4.0, OAK.darkened(0.2))
	pen.line(Vector2(-72, -32), Vector2(0, -86), 6.0, OAK)
	pen.line(Vector2(72, -32), Vector2(0, -86), 6.0, OAK)


static func _palisade(pen: Pen) -> void:
	pen.poly([Vector2(-75, -90), Vector2(75, -90), Vector2(75, 90), Vector2(-75, 90)], Color(0.74, 0.80, 0.82))
	for i in 9:
		var x := -80.0 + i * 20.0
		var shade := Color(0.50, 0.38, 0.25).lerp(Color(0.60, 0.47, 0.32), float(i * 5 % 4) / 3.0)
		pen.poly([Vector2(x - 9.4, 92), Vector2(x - 9.4, -44), Vector2(x, -60), Vector2(x + 9.4, -44), Vector2(x + 9.4, 92)], shade)
		pen.line(Vector2(x + 7.4, -44), Vector2(x + 7.4, 92), 3.4, shade.darkened(0.2))


static func _sea(pen: Pen) -> void:
	pen.poly([Vector2(-75, -90), Vector2(75, -90), Vector2(75, 90), Vector2(-75, 90)], Color(0.76, 0.84, 0.86))
	for cloud: Array in [[-48, -62, 26], [-26, -68, 18], [52, -50, 24], [66, -56, 18]]:
		pen.ellipse(Vector2(cloud[0], cloud[1]), Vector2(cloud[2], 7), Color(0.90, 0.92, 0.90))
	pen.poly([Vector2(-75, 0), Vector2(75, 0), Vector2(75, 90), Vector2(-75, 90)], Color(0.29, 0.48, 0.55))
	for i in 16:
		var at := Vector2(-70 + i * 37 % 144, 7 + i * 5)
		pen.line(at, at + Vector2(13, 0), 1.4, Color(0.45, 0.62, 0.67))
	# A mast and its shrouds.
	pen.line(Vector2(56, -90), Vector2(56, 90), 6.0, Color(0.42, 0.30, 0.19))
	pen.line(Vector2(38, -78), Vector2(75, -82), 3.6, Color(0.42, 0.30, 0.19))
	for i in 3:
		pen.line(Vector2(56, -76), Vector2(24 - i * 11, 92), 1.0, Color(0.30, 0.23, 0.16))
