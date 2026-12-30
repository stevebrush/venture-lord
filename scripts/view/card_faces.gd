extends RefCounted
## Likenesses of those who offer to stay off a ship, one for each trade, each with something of the trade about them.
## Placeholder art, drawn by code like the advisers'.

const Cards := preload("res://scripts/sim/cards.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Portrait := preload("res://scripts/view/adviser_portrait.gd")

enum Hat { NONE, CAP, BROAD, COIF, FLAT }
enum Beard { NONE, SHORT, FULL, POINTED }

const LINEN := Color(0.91, 0.88, 0.80)
const WOOD := Color(0.60, 0.44, 0.26)
const STEEL := Color(0.62, 0.65, 0.68)
const LOOKS := {
	Cards.Card.SMOKER: {"skin": Color(0.66, 0.44, 0.33), "hair": Color(0.20, 0.15, 0.12), "coat": Color(0.38, 0.27, 0.20), "hat": Hat.CAP, "color": Color(0.36, 0.33, 0.28), "beard": Beard.FULL},
	Cards.Card.HUNTSMAN: {"skin": Color(0.73, 0.51, 0.39), "hair": Color(0.40, 0.25, 0.14), "coat": Color(0.26, 0.34, 0.21), "hat": Hat.BROAD, "color": Color(0.33, 0.26, 0.17), "beard": Beard.FULL},
	Cards.Card.STOREKEEPER: {"skin": Color(0.83, 0.63, 0.50), "hair": Color(0.50, 0.36, 0.20), "coat": Color(0.30, 0.36, 0.30), "hat": Hat.FLAT, "color": Color(0.22, 0.24, 0.22), "beard": Beard.SHORT},
	Cards.Card.BAKER: {"skin": Color(0.87, 0.67, 0.55), "hair": Color(0.62, 0.42, 0.22), "coat": LINEN, "hat": Hat.COIF, "color": LINEN, "beard": Beard.NONE},
	Cards.Card.MASON: {"skin": Color(0.76, 0.56, 0.44), "hair": Color(0.55, 0.52, 0.48), "coat": Color(0.52, 0.48, 0.42), "hat": Hat.CAP, "color": Color(0.32, 0.38, 0.46), "beard": Beard.FULL},
	Cards.Card.SURGEON: {"skin": Color(0.84, 0.66, 0.55), "hair": Color(0.22, 0.17, 0.14), "coat": Color(0.17, 0.17, 0.20), "hat": Hat.FLAT, "color": Color(0.12, 0.12, 0.14), "beard": Beard.POINTED, "ruff": true},
	Cards.Card.BREWER: {"skin": Color(0.86, 0.60, 0.48), "hair": Color(0.60, 0.33, 0.16), "coat": Color(0.55, 0.34, 0.18), "hat": Hat.NONE, "color": Color.BLACK, "beard": Beard.FULL},
	Cards.Card.CHAPLAIN: {"skin": Color(0.84, 0.66, 0.54), "hair": Color(0.60, 0.58, 0.55), "coat": Color(0.11, 0.11, 0.12), "hat": Hat.FLAT, "color": Color(0.09, 0.09, 0.10), "beard": Beard.SHORT, "bands": true},
	Cards.Card.CONSTABLE: {"skin": Color(0.78, 0.57, 0.45), "hair": Color(0.30, 0.21, 0.15), "coat": Color(0.44, 0.17, 0.14), "hat": Hat.BROAD, "color": Color(0.24, 0.18, 0.14), "beard": Beard.POINTED},
	Cards.Card.WHEELWRIGHT: {"skin": Color(0.74, 0.53, 0.40), "hair": Color(0.35, 0.24, 0.15), "coat": Color(0.31, 0.37, 0.44), "hat": Hat.NONE, "color": Color.BLACK, "beard": Beard.SHORT},
	Cards.Card.JOINER: {"skin": Color(0.85, 0.65, 0.52), "hair": Color(0.70, 0.52, 0.28), "coat": Color(0.48, 0.42, 0.26), "hat": Hat.CAP, "color": Color(0.46, 0.25, 0.18), "beard": Beard.NONE},
	Cards.Card.THATCHER: {"skin": Color(0.80, 0.58, 0.44), "hair": Color(0.72, 0.56, 0.30), "coat": Color(0.40, 0.34, 0.26), "hat": Hat.BROAD, "color": Color(0.74, 0.62, 0.36), "beard": Beard.NONE},
	Cards.Card.SWINEHERD: {"skin": Color(0.72, 0.50, 0.38), "hair": Color(0.42, 0.28, 0.16), "coat": Color(0.36, 0.30, 0.20), "hat": Hat.BROAD, "color": Color(0.46, 0.38, 0.24), "beard": Beard.SHORT},
	Cards.Card.GUNNER: {"skin": Color(0.70, 0.49, 0.38), "hair": Color(0.24, 0.20, 0.18), "coat": Color(0.24, 0.28, 0.36), "hat": Hat.FLAT, "color": Color(0.40, 0.14, 0.12), "beard": Beard.FULL},
	Cards.Card.INTERPRETER: {"skin": Color(0.84, 0.64, 0.50), "hair": Color(0.66, 0.46, 0.24), "coat": Color(0.55, 0.40, 0.25), "hat": Hat.NONE, "color": Color.BLACK, "beard": Beard.NONE},
	Cards.Card.TURNER: {"skin": Color(0.82, 0.61, 0.48), "hair": Color(0.30, 0.19, 0.11), "coat": Color(0.27, 0.33, 0.42), "hat": Hat.CAP, "color": Color(0.52, 0.20, 0.15), "beard": Beard.SHORT},
	Cards.Card.PLANTERS: {"skin": Color(0.77, 0.55, 0.42), "hair": Color(0.52, 0.34, 0.18), "coat": Color(0.33, 0.40, 0.24), "hat": Hat.BROAD, "color": Color(0.62, 0.50, 0.28), "beard": Beard.SHORT},
	Cards.Card.GROWER: {"skin": Color(0.79, 0.57, 0.44), "hair": Color(0.28, 0.18, 0.11), "coat": Color(0.45, 0.25, 0.20), "hat": Hat.BROAD, "color": Color(0.20, 0.16, 0.13), "beard": Beard.POINTED},
}

static var _made: Dictionary[int, Texture2D] = {}


static func of(card: int) -> Texture2D:
	if not LOOKS.has(card):
		return null
	if not _made.has(card):
		_made[card] = _draw(card, LOOKS[card])
	return _made[card]


static func _draw(card: int, look: Dictionary) -> Texture2D:
	var pen := Pen.new(Portrait.SIZE, Vector2(Portrait.SIZE) * 0.5)
	var skin: Color = look["skin"]
	var hair: Color = look["hair"]
	var coat: Color = look["coat"]
	Portrait._sea(pen)
	pen.poly([Vector2(-14, 14), Vector2(14, 14), Vector2(17, 44), Vector2(-17, 44)], skin.darkened(0.2))
	pen.poly([Vector2(-18, 36), Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(-62, 92), Vector2(-58, 66), Vector2(-46, 48)], coat)
	pen.poly([Vector2(18, 36), Vector2(46, 48), Vector2(58, 66), Vector2(62, 92), Vector2(38, 92), Vector2(33, 60)], coat.darkened(0.22))
	if look.has("ruff"):
		pen.ellipse(Vector2(0, 33), Vector2(32, 10), LINEN.darkened(0.14))
		pen.ellipse(Vector2(0, 31), Vector2(31, 8.5), LINEN)
	elif look.has("bands"):
		pen.poly([Vector2(-18, 34), Vector2(18, 34), Vector2(24, 44), Vector2(-24, 44)], LINEN)
		pen.poly([Vector2(-9, 42), Vector2(-1, 42), Vector2(-2, 66), Vector2(-13, 64)], LINEN)
		pen.poly([Vector2(9, 42), Vector2(1, 42), Vector2(2, 66), Vector2(13, 64)], LINEN.darkened(0.07))
	else:
		pen.poly([Vector2(-18, 32), Vector2(18, 32), Vector2(27, 45), Vector2(9, 53), Vector2(0, 42), Vector2(-9, 53), Vector2(-27, 45)], LINEN.darkened(0.06))
	_tool(pen, card)
	for side: float in [-1.0, 1.0]:
		pen.poly([Vector2(20 * side, -40), Vector2(29 * side, -30), Vector2(30 * side, -2), Vector2(25 * side, 14), Vector2(17 * side, 14)], hair.darkened(0.1))
	pen.ellipse(Vector2(0, -38), Vector2(27, 23), hair)
	Portrait._face(pen, skin, hair)
	match int(look["beard"]):
		Beard.SHORT, Beard.FULL:
			var long := 40.0 if look["beard"] == Beard.FULL else 29.0
			pen.poly([Vector2(-25, -5), Vector2(-18, 8), Vector2(-9, 9), Vector2(9, 9), Vector2(18, 8), Vector2(25, -5), Vector2(21, long * 0.55), Vector2(9, long), Vector2(-9, long), Vector2(-21, long * 0.55)], hair)
		Beard.POINTED:
			pen.poly([Vector2(-11, 10), Vector2(11, 10), Vector2(8, 25), Vector2(0, 38), Vector2(-8, 25)], hair)
	if look["beard"] == Beard.NONE:
		pen.ellipse(Vector2(0, 14.4), Vector2(6.5, 2.4), Color(0.70, 0.40, 0.34))
		pen.line(Vector2(-6.5, 13.6), Vector2(6.5, 13.6), 1.2, Color(0.35, 0.17, 0.13))
	else:
		Portrait._mouth(pen, hair.lightened(0.08))
	_hat(pen, look["hat"], look["color"])
	return pen.finish()["texture"]


static func _hat(pen: Pen, hat: int, color: Color) -> void:
	match hat:
		Hat.CAP:
			pen.poly([Vector2(-26, -36), Vector2(-25, -56), Vector2(-12, -69), Vector2(5, -72), Vector2(20, -64), Vector2(27, -50), Vector2(27, -36)], color)
			pen.poly([Vector2(-29, -44), Vector2(0, -48), Vector2(29, -44), Vector2(28, -33), Vector2(0, -37), Vector2(-28, -33)], color.lightened(0.13))
		Hat.BROAD:
			pen.poly([Vector2(-22, -38), Vector2(-20, -64), Vector2(-8, -71), Vector2(10, -70), Vector2(21, -62), Vector2(23, -38)], color)
			pen.ellipse(Vector2(0, -38), Vector2(44, 7.5), color.darkened(0.2))
			pen.ellipse(Vector2(0, -40), Vector2(43, 6.0), color.lightened(0.1))
		Hat.COIF:
			pen.poly([Vector2(-28, -20), Vector2(-28, -46), Vector2(-17, -62), Vector2(0, -67), Vector2(17, -62), Vector2(28, -46), Vector2(28, -20), Vector2(24, -34), Vector2(0, -40), Vector2(-24, -34)], color)
			pen.poly([Vector2(17, -62), Vector2(28, -46), Vector2(28, -20), Vector2(24, -34), Vector2(17, -36)], color.darkened(0.1))
		Hat.FLAT:
			pen.poly([Vector2(-26, -36), Vector2(-26, -50), Vector2(26, -50), Vector2(26, -36), Vector2(0, -40)], color.lightened(0.08))
			pen.poly([Vector2(-34, -47), Vector2(-24, -61), Vector2(24, -61), Vector2(34, -47)], color)


## What each has in hand, or over a shoulder.
static func _tool(pen: Pen, card: int) -> void:
	match card:
		Cards.Card.SMOKER:  # Fish on a stick.
			pen.line(Vector2(-72, 58), Vector2(-22, 54), 3.0, WOOD)
			for i in 3:
				pen.ellipse(Vector2(-63 + i * 15, 70), Vector2(4.4, 13), Color(0.62, 0.42, 0.20).darkened(i * 0.06))
		Cards.Card.HUNTSMAN:  # A fowling piece over the shoulder.
			pen.line(Vector2(-34, 92), Vector2(-60, -30), 3.4, STEEL.darkened(0.35))
			pen.line(Vector2(-30, 94), Vector2(-50, 4), 5.0, WOOD.darkened(0.2))
		Cards.Card.STOREKEEPER:  # Keys.
			pen.ellipse(Vector2(-34, 66), Vector2(8, 8), STEEL)
			pen.ellipse(Vector2(-34, 66), Vector2(5.4, 5.4), Color(0.30, 0.36, 0.30))
			for i in 3:
				pen.line(Vector2(-37 + i * 4, 73), Vector2(-42 + i * 9, 90), 2.6, STEEL.darkened(i * 0.1))
		Cards.Card.BAKER:  # A loaf.
			pen.ellipse(Vector2(-38, 76), Vector2(22, 12), Color(0.68, 0.43, 0.19))
			for i in 3:
				pen.line(Vector2(-50 + i * 11, 70), Vector2(-45 + i * 11, 79), 2.0, Color(0.88, 0.70, 0.42))
		Cards.Card.MASON:  # A mallet.
			pen.line(Vector2(-40, 92), Vector2(-48, 56), 4.5, WOOD)
			pen.poly([Vector2(-66, 46), Vector2(-34, 40), Vector2(-31, 57), Vector2(-62, 63)], WOOD.darkened(0.2))
		Cards.Card.SURGEON:  # A bottle.
			pen.poly([Vector2(-50, 92), Vector2(-50, 70), Vector2(-43, 63), Vector2(-43, 54), Vector2(-35, 54), Vector2(-35, 63), Vector2(-28, 70), Vector2(-28, 92)], Color(0.42, 0.55, 0.42))
			pen.poly([Vector2(-44, 48), Vector2(-34, 48), Vector2(-35, 56), Vector2(-43, 56)], WOOD)
		Cards.Card.BREWER:  # A tankard.
			pen.poly([Vector2(-54, 60), Vector2(-30, 60), Vector2(-28, 92), Vector2(-56, 92)], WOOD)
			for y: float in [66.0, 84.0]:
				pen.line(Vector2(-56, y), Vector2(-28, y), 3.0, STEEL.darkened(0.3))
			pen.ellipse(Vector2(-42, 59), Vector2(14, 5.5), LINEN)
		Cards.Card.CHAPLAIN:  # A book.
			pen.poly([Vector2(-58, 62), Vector2(-32, 58), Vector2(-28, 90), Vector2(-54, 94)], Color(0.40, 0.14, 0.12))
			pen.line(Vector2(-45, 66), Vector2(-42, 86), 2.4, Color(0.80, 0.65, 0.32))
			pen.line(Vector2(-51, 73), Vector2(-37, 71), 2.4, Color(0.80, 0.65, 0.32))
		Cards.Card.CONSTABLE:  # A staff of office.
			pen.line(Vector2(-46, 92), Vector2(-52, -20), 5.0, WOOD.darkened(0.15))
			pen.ellipse(Vector2(-52, -22), Vector2(5, 6), Color(0.80, 0.65, 0.32))
		Cards.Card.WHEELWRIGHT:  # A wheel.
			pen.ellipse(Vector2(-48, 74), Vector2(26, 26), WOOD.darkened(0.25))
			pen.ellipse(Vector2(-48, 74), Vector2(20, 20), Color(0.27, 0.42, 0.49))
			for i in 4:
				var spoke := Vector2.from_angle(PI * i / 4.0 + 0.2) * 21.0
				pen.line(Vector2(-48, 74) - spoke, Vector2(-48, 74) + spoke, 3.0, WOOD)
			pen.ellipse(Vector2(-48, 74), Vector2(5, 5), WOOD.darkened(0.3))
		Cards.Card.JOINER:  # Boards over the shoulder.
			for i in 3:
				pen.line(Vector2(-74, 34 + i * 8), Vector2(-18, 60 + i * 9), 6.0, Color(0.76, 0.60, 0.38).darkened(i * 0.1))
		Cards.Card.THATCHER:  # A bundle of reeds over the shoulder.
			for i in 7:
				pen.line(Vector2(-76 + i * 3, 30 + i * 5), Vector2(-22 + i * 2, 58 + i * 5), 4.0, Color(0.80, 0.68, 0.38).darkened(i % 3 * 0.09))
			pen.line(Vector2(-54, 38), Vector2(-42, 80), 4.0, WOOD.darkened(0.2))
		Cards.Card.SWINEHERD:  # A piglet under one arm.
			pen.ellipse(Vector2(-46, 76), Vector2(24, 13), Color(0.78, 0.55, 0.46))
			pen.ellipse(Vector2(-68, 71), Vector2(10, 9), Color(0.80, 0.57, 0.48))
			pen.ellipse(Vector2(-77, 73), Vector2(3.6, 4.4), Color(0.62, 0.38, 0.33))
			pen.poly([Vector2(-67, 64), Vector2(-60, 57), Vector2(-59, 67)], Color(0.62, 0.40, 0.34))
			pen.ellipse(Vector2(-70, 69), Vector2(1.5, 1.5), Color(0.12, 0.08, 0.07))
		Cards.Card.TURNER:  # A pin, and a ball.
			pen.poly([Vector2(-60, 92), Vector2(-64, 66), Vector2(-54, 36), Vector2(-57, 24), Vector2(-50, 16), Vector2(-43, 24), Vector2(-46, 36), Vector2(-36, 66), Vector2(-40, 92)], Color(0.80, 0.64, 0.40))
			pen.line(Vector2(-55, 38), Vector2(-45, 38), 2.5, WOOD.darkened(0.2))
			pen.ellipse(Vector2(-22, 82), Vector2(14, 14), WOOD.darkened(0.45))
			pen.ellipse(Vector2(-26, 77), Vector2(4, 3.5), WOOD)
		Cards.Card.PLANTERS:  # A hoe.
			pen.line(Vector2(-40, 94), Vector2(-54, -8), 4.5, WOOD)
			pen.poly([Vector2(-58, -14), Vector2(-28, -18), Vector2(-26, -4), Vector2(-55, -4)], STEEL)
		Cards.Card.GROWER:  # A hand of leaves, tied at the top.
			for i in 5:
				var tip := Vector2(-68 + i * 11, 90 - absi(i - 2) * 4)
				var side := Vector2(6.5, 0)
				var middle := Vector2(-46, 46).lerp(tip, 0.55)
				pen.poly([Vector2(-46, 46), middle + side, tip, middle - side], Color(0.62, 0.45, 0.19).darkened(i % 3 * 0.12))
			pen.line(Vector2(-51, 47), Vector2(-41, 47), 5.0, WOOD.darkened(0.3))
		Cards.Card.GUNNER:  # A rammer, and a ball.
			pen.line(Vector2(-40, 94), Vector2(-56, 0), 4.5, WOOD)
			pen.poly([Vector2(-65, -16), Vector2(-52, -19), Vector2(-48, 3), Vector2(-61, 6)], LINEN.darkened(0.25))
			pen.ellipse(Vector2(-30, 82), Vector2(12, 12), Color(0.20, 0.20, 0.22))
			pen.ellipse(Vector2(-34, 78), Vector2(3.5, 3.0), Color(0.42, 0.42, 0.45))
		Cards.Card.INTERPRETER:  # A string of shell beads.
			for i in 9:
				var bead := Vector2(-20.0 + i * 5.0, 48.0 + 14.0 * sin(PI * i / 8.0))
				pen.ellipse(bead, Vector2(3.0, 3.0), LINEN if i % 3 != 1 else Color(0.36, 0.20, 0.40))
