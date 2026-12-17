extends RefCounted
## A likeness of the neighbors' trader, for the trade window. Placeholder art,
## drawn by code like the rest.

const Pen := preload("res://scripts/view/pen.gd")

const SIZE := Vector2i(150, 180)

const SKIN := Color(0.66, 0.45, 0.31)
const SKIN_DARK := Color(0.52, 0.34, 0.23)
const SKIN_LIGHT := Color(0.695, 0.485, 0.342)
const HAIR := Color(0.10, 0.08, 0.08)
const HIDE := Color(0.74, 0.57, 0.37)
const COPPER := Color(0.83, 0.47, 0.23)
const SHELL := Color(0.93, 0.91, 0.86)

static var _made: Texture2D


static func trader() -> Texture2D:
	if _made == null:
		_made = _draw()
	return _made


static func _draw() -> Texture2D:
	var pen := Pen.new(SIZE, Vector2(SIZE) * 0.5)  # Coordinates from the middle.
	_woods(pen)
	_shoulders(pen)
	_head(pen)
	return pen.finish()["texture"]


static func _woods(pen: Pen) -> void:
	pen.poly([Vector2(-75, -90), Vector2(75, -90), Vector2(75, 90), Vector2(-75, 90)], Color(0.60, 0.69, 0.58))
	pen.ellipse(Vector2(0, -20), Vector2(60, 62), Color(0.68, 0.75, 0.62))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		var x := -80.0 + i * 20.0 + rng.randf_range(-5.0, 5.0)
		var shade := Color(0.36, 0.46, 0.34).lerp(Color(0.50, 0.60, 0.46), rng.randf())
		pen.line(Vector2(x, 90), Vector2(x + rng.randf_range(-4.0, 4.0), -90), rng.randf_range(4.0, 8.0), shade)
	for i in 26:
		var at := Vector2(rng.randf_range(-78.0, 78.0), rng.randf_range(-92.0, -44.0))
		pen.ellipse(at, Vector2(15, 10) * rng.randf_range(0.7, 1.3), Color(0.30, 0.43, 0.26).lerp(Color(0.42, 0.56, 0.33), rng.randf()))
	for i in 18:
		var at := Vector2(rng.randf_range(-78.0, 78.0), rng.randf_range(62.0, 92.0))
		pen.ellipse(at, Vector2(14, 9), Color(0.34, 0.47, 0.26).lerp(Color(0.44, 0.57, 0.33), rng.randf()))


static func _shoulders(pen: Pen) -> void:
	# Neck and bare shoulder, then a deerskin mantle over the other one.
	pen.poly([Vector2(-13, 14), Vector2(13, 14), Vector2(16, 44), Vector2(-16, 44)], SKIN_DARK)
	pen.poly(
		[Vector2(-16, 36), Vector2(16, 36), Vector2(42, 48), Vector2(54, 64), Vector2(58, 92),
		Vector2(-58, 92), Vector2(-54, 64), Vector2(-42, 48)], SKIN
	)
	pen.poly([Vector2(16, 36), Vector2(42, 48), Vector2(54, 64), Vector2(58, 92), Vector2(38, 92), Vector2(34, 62)], SKIN_DARK)
	pen.line(Vector2(-14, 45), Vector2(-3, 51), 1.6, SKIN_DARK)
	pen.line(Vector2(14, 45), Vector2(3, 51), 1.6, SKIN_DARK)
	pen.poly(
		[Vector2(-20, 34), Vector2(-46, 47), Vector2(-60, 64), Vector2(-66, 92), Vector2(44, 92),
		Vector2(26, 78), Vector2(2, 58)], HIDE
	)
	pen.poly([Vector2(-20, 34), Vector2(2, 58), Vector2(26, 78), Vector2(44, 92), Vector2(34, 92), Vector2(10, 74), Vector2(-14, 52)], HIDE.lightened(0.16))
	for fold: Array in [[Vector2(-40, 52), Vector2(-34, 92)], [Vector2(-22, 50), Vector2(-8, 92)], [Vector2(-52, 64), Vector2(-52, 92)]]:
		pen.line(fold[0], fold[1], 1.8, HIDE.darkened(0.18))
	for i in 12:  # Fringe along the edge.
		var along := Vector2(-18, 38).lerp(Vector2(40, 90), i / 11.0)
		pen.line(along, along + Vector2(4.5, -5.5), 1.3, HIDE.darkened(0.12))
	for i in 11:  # Shell beads, and a copper disk.
		var turn := lerpf(PI * 0.93, PI * 0.07, i / 10.0)
		pen.ellipse(Vector2(0, 34) + Vector2(cos(turn) * 18, sin(turn) * 17), Vector2(2.3, 2.3), SHELL)
	pen.ellipse(Vector2(0, 56), Vector2(6.4, 6.4), COPPER.darkened(0.25))
	pen.ellipse(Vector2(-0.6, 55.4), Vector2(5.3, 5.3), COPPER)
	pen.ellipse(Vector2(-2, 53.8), Vector2(1.8, 1.5), COPPER.lightened(0.35))


static func _head(pen: Pen) -> void:
	# Worn long on one side and cut close on the other, so as not to catch a bow.
	pen.poly([Vector2(6, -56), Vector2(27, -44), Vector2(32, -16), Vector2(31, 22), Vector2(26, 46), Vector2(18, 44), Vector2(18, -10)], HAIR)
	pen.ellipse(Vector2(-25, -12), Vector2(4.5, 7), SKIN_DARK)
	pen.poly(
		[Vector2(-24, -34), Vector2(-25, -10), Vector2(-21, 10), Vector2(-11, 23), Vector2(0, 26),
		Vector2(11, 23), Vector2(21, 10), Vector2(25, -10), Vector2(24, -34), Vector2(12, -50), Vector2(-12, -50)], SKIN
	)
	pen.poly([Vector2(9, -48), Vector2(24, -34), Vector2(25, -10), Vector2(21, 10), Vector2(11, 23), Vector2(2, 26), Vector2(13, 6), Vector2(15, -20)], SKIN.darkened(0.10))
	pen.ellipse(Vector2(-12, 1), Vector2(6, 4.5), SKIN_LIGHT)
	pen.ellipse(Vector2(-4, -38), Vector2(11, 5), SKIN_LIGHT)
	# Hair over the top, with a roach along the crown.
	pen.poly(
		[Vector2(-25, -30), Vector2(-21, -46), Vector2(-9, -57), Vector2(6, -60), Vector2(20, -52),
		Vector2(28, -38), Vector2(27, -14), Vector2(22, -30), Vector2(12, -41), Vector2(-6, -44), Vector2(-19, -38)], HAIR
	)
	pen.line(Vector2(10, -56), Vector2(23, -36), 1.3, Color(0.27, 0.24, 0.25))
	pen.line(Vector2(27, -22), Vector2(27, 34), 1.3, Color(0.27, 0.24, 0.25))
	# Brows, eyes, nose and mouth: calm, and looking straight at you.
	pen.line(Vector2(-17, -20), Vector2(-5, -20.5), 2.6, HAIR)
	pen.line(Vector2(5, -20.5), Vector2(17, -20), 2.6, HAIR)
	for side: float in [-1.0, 1.0]:
		var eye := Vector2(10.5 * side, -12.5)
		pen.ellipse(eye, Vector2(5.2, 2.9), Color(0.95, 0.93, 0.89))
		pen.ellipse(eye + Vector2(0.2, 0), Vector2(2.6, 2.7), Color(0.20, 0.12, 0.08))
		pen.ellipse(eye + Vector2(-0.7, -0.9), Vector2(0.8, 0.8), Color(1, 1, 1))
		pen.line(eye + Vector2(-5.4, -1.2), eye + Vector2(0, -3.2), 1.4, HAIR)
		pen.line(eye + Vector2(0, -3.2), eye + Vector2(5.4, -1.2), 1.4, HAIR)
	pen.line(Vector2(3.5, -13), Vector2(5, 0), 1.6, SKIN_DARK)
	pen.poly([Vector2(-2, -14), Vector2(2, -14), Vector2(3, 0), Vector2(-3.4, 0)], SKIN_LIGHT)
	pen.ellipse(Vector2(0.4, 1.4), Vector2(5.2, 2.7), SKIN.darkened(0.06))
	pen.ellipse(Vector2(-2.4, 2.6), Vector2(1.2, 0.8), SKIN_DARK.darkened(0.25))
	pen.ellipse(Vector2(3.0, 2.6), Vector2(1.2, 0.8), SKIN_DARK.darkened(0.25))
	pen.poly([Vector2(-8, 11), Vector2(-2, 9.4), Vector2(0, 10.2), Vector2(2, 9.4), Vector2(8, 11), Vector2(3, 14.6), Vector2(-3, 14.6)], Color(0.60, 0.32, 0.26))
	pen.line(Vector2(-8, 11.3), Vector2(8, 11.3), 1.1, Color(0.36, 0.19, 0.15))
	# A copper earring on the side that shows.
	pen.ellipse(Vector2(-26.5, -2.5), Vector2(2.4, 3.6), COPPER)
	pen.ellipse(Vector2(-27, -3.5), Vector2(1.0, 1.4), COPPER.lightened(0.35))
