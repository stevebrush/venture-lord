extends RefCounted
## The small signs that hang over things on the map. Drawn by code, as stand-ins for
## real artwork.

const JobRating := preload("res://scripts/sim/job_rating.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Pen := preload("res://scripts/view/pen.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")

enum Kind { MARK, NEEDS_PEOPLE, POINTER, TRADE, NEEDS_TREES, DARK_EARTH, FISH, PARTY, SPRING, GUARDED, NEEDS_STORE, NOT_NEEDED, NEEDS_WELL, NEEDS_WOOD, WATERED, SPOILED, GRAVES_FULL, PROTECTED, UNPROTECTED, NEEDS_MENDING, TOO_MUCH, NEEDS_SEED, BY_HOGS, BY_GRAVES, BY_SMOKE, BY_RATS, NO_BED, NO_FOOD, NO_CHURCH, NO_COMPANY }

## Over a building that another stands too close to, while either is chosen or being placed: what that is.
const TROUBLE := {Nuisance.Kind.HOGS: Kind.BY_HOGS, Nuisance.Kind.GRAVES: Kind.BY_GRAVES, Nuisance.Kind.SMOKE: Kind.BY_SMOKE, Nuisance.Kind.RATS: Kind.BY_RATS}

## Over a place of work that has none of one of the four nearby, while the map shows that one.
const LACKS := {JobRating.Part.BED: Kind.NO_BED, JobRating.Part.FOOD: Kind.NO_FOOD, JobRating.Part.FAITH: Kind.NO_CHURCH, JobRating.Part.COMPANY: Kind.NO_COMPANY}

const WOOD_DARK := Color(0.33, 0.23, 0.14)

static var _made: Dictionary[Kind, Dictionary] = {}


## A "texture", and the "offset" that puts its middle, or a pointer's tip, at zero.
static func of(kind: Kind) -> Dictionary:
	if not _made.has(kind):
		match kind:
			Kind.MARK:
				_made[kind] = _mark()
			Kind.NEEDS_PEOPLE:
				_made[kind] = _needs_people()
			Kind.POINTER:
				_made[kind] = _pointer()
			Kind.TRADE:
				_made[kind] = _trade_sign()
			Kind.NEEDS_TREES:
				_made[kind] = _needs_trees()
			Kind.DARK_EARTH:
				_made[kind] = _dark_earth()
			Kind.FISH:
				_made[kind] = _fish_sign()
			Kind.SPRING:
				_made[kind] = _spring_sign()
			Kind.GUARDED:
				_made[kind] = _lantern_sign()
			Kind.WATERED:
				_made[kind] = _watered()
			Kind.BY_HOGS:
				_made[kind] = _by_hogs()
			Kind.BY_GRAVES:
				_made[kind] = _by_graves()
			Kind.BY_SMOKE:
				_made[kind] = _by_smoke()
			Kind.BY_RATS:
				_made[kind] = _by_rats()
			Kind.NEEDS_STORE:
				_made[kind] = _needs_store()
			Kind.NOT_NEEDED:
				_made[kind] = _not_needed()
			Kind.NEEDS_WELL:
				_made[kind] = _needs_well()
			Kind.NEEDS_WOOD:
				_made[kind] = _needs_wood()
			Kind.NEEDS_MENDING:
				_made[kind] = _needs_mending()
			Kind.TOO_MUCH:
				_made[kind] = _too_much()
			Kind.NEEDS_SEED:
				_made[kind] = _needs_seed()
			Kind.SPOILED:
				_made[kind] = _spoiled()
			Kind.GRAVES_FULL:
				_made[kind] = _graves_full()
			Kind.PROTECTED:
				_made[kind] = _protected()
			Kind.UNPROTECTED:
				_made[kind] = _unprotected()
			Kind.PARTY:
				_made[kind] = _banner()
			Kind.NO_BED, Kind.NO_FOOD, Kind.NO_CHURCH, Kind.NO_COMPANY:
				_made[kind] = _lacks(LACKS.find_key(kind))
	return _made[kind]


## Hangs over the spring, and over a green hollow, where a well is always sweet.
static func _spring_sign() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.13, 0.33, 0.22))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var water := Color(0.20, 0.45, 0.60)
	pen.ellipse(Vector2(0, 2.4), Vector2(5.2, 5.2), water)
	pen.poly([Vector2(0, -8.5), Vector2(4.9, 0.8), Vector2(-4.9, 0.8)], water)
	pen.ellipse(Vector2(-1.9, 3.2), Vector2(1.2, 1.9), water.lightened(0.45))
	return pen.finish()


## Hangs over a place that gets its water from the well that is chosen: a pale drop on blue,
## so as not to be taken for a hollow.
static func _watered() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.95, 0.88, 0.71))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.13, 0.36, 0.54))
	var water := Color(0.86, 0.95, 1.0)
	pen.ellipse(Vector2(0, 2.4), Vector2(5.2, 5.2), water)
	pen.poly([Vector2(0, -8.5), Vector2(4.9, 0.8), Vector2(-4.9, 0.8)], water)
	pen.ellipse(Vector2(-1.9, 3.2), Vector2(1.2, 1.9), Color(0.40, 0.66, 0.84))
	return pen.finish()


static func _lacks(part: JobRating.Part) -> Dictionary:
	var pen := _warning()
	RatingLook.draw(pen, part, Vector2.ZERO, 1.9, Color(0.45, 0.43, 0.41))
	return pen.finish()


static func _by_hogs() -> Dictionary:
	var pen := _warning()
	const HIDE := Color(0.72, 0.42, 0.36)
	pen.ellipse(Vector2(1.0, 0.0), Vector2(6.8, 4.4), HIDE)
	pen.ellipse(Vector2(-5.6, -0.4), Vector2(3.3, 3.0), HIDE)
	pen.poly([Vector2(-6.0, -2.2), Vector2(-4.0, -5.8), Vector2(-3.0, -2.0)], HIDE.darkened(0.25))
	pen.line(Vector2(-9.2, 0.2), Vector2(-9.2, 2.4), 1.4, HIDE.darkened(0.35))
	for x: float in [-3.0, -0.6, 3.4, 5.8]:
		pen.line(Vector2(x, 2.6), Vector2(x, 7.4), 1.8, HIDE.darkened(0.25))
	pen.line(Vector2(7.4, -1.6), Vector2(9.4, -4.2), 1.2, HIDE.darkened(0.25))
	pen.ellipse(Vector2(-6.4, -1.0), Vector2(0.7, 0.7), WOOD_DARK)
	return pen.finish()


static func _by_graves() -> Dictionary:
	var pen := _warning()
	var ink := Color(0.24, 0.20, 0.17)
	pen.line(Vector2(0, -8.4), Vector2(0, 5.0), 2.8, ink)
	pen.line(Vector2(-4.8, -4.2), Vector2(4.8, -4.2), 2.8, ink)
	pen.ellipse(Vector2(0, 6.4), Vector2(7.4, 2.6), Color(0.36, 0.23, 0.12))
	return pen.finish()


static func _by_smoke() -> Dictionary:
	var pen := _warning()
	var smoke := Color(0.42, 0.42, 0.44)
	pen.poly([Vector2(-3.0, 8.6), Vector2(3.0, 8.6), Vector2(2.2, 3.4), Vector2(-2.2, 3.4)], WOOD_DARK)
	for puff: Array in [[Vector2(0.4, 0.8), 2.6], [Vector2(-2.4, -2.6), 3.4], [Vector2(2.2, -4.0), 3.8], [Vector2(-1.6, -7.0), 2.8]]:
		pen.ellipse(puff[0], Vector2.ONE * float(puff[1]), smoke)
	return pen.finish()


static func _by_rats() -> Dictionary:
	var pen := _warning()
	var fur := Color(0.30, 0.25, 0.21)
	pen.ellipse(Vector2(1.0, 1.0), Vector2(5.6, 3.8), fur)
	pen.poly([Vector2(-9.0, 2.6), Vector2(-3.4, -2.4), Vector2(-2.6, 4.0)], fur)
	pen.ellipse(Vector2(-3.8, -2.6), Vector2(1.8, 1.8), fur)
	pen.line(Vector2(6.0, 2.4), Vector2(9.0, 0.0), 1.1, fur)
	pen.line(Vector2(9.0, 0.0), Vector2(7.6, -4.6), 1.1, fur)
	for x: float in [-1.4, 3.8]:
		pen.line(Vector2(x, 4.0), Vector2(x - 1.2, 6.4), 1.3, fur)
	pen.ellipse(Vector2(-6.0, 0.8), Vector2(0.7, 0.7), Color(0.95, 0.88, 0.71))
	return pen.finish()


## Hangs over the landing place while food lies there that should be in a storehouse: a barrel
## under a roof.
static func _needs_store() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var ink := Color(0.58, 0.16, 0.11)
	pen.poly([Vector2(0, -9), Vector2(8.6, -2.4), Vector2(6.6, -0.8), Vector2(0, -5.8), Vector2(-6.6, -0.8), Vector2(-8.6, -2.4)], ink)
	pen.poly([Vector2(-2.6, -1.6), Vector2(2.6, -1.6), Vector2(3.8, 2.8), Vector2(2.6, 7.6), Vector2(-2.6, 7.6), Vector2(-3.8, 2.8)], ink)
	for row: float in [0.8, 5.0]:
		pen.line(Vector2(-3.4, row), Vector2(3.4, row), 0.9, Color(0.95, 0.88, 0.71))
	return pen.finish()


## Hangs over a cook fire that a kitchen has made unnecessary: a pot on its fire, crossed
## out.
static func _not_needed() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.36, 0.22, 0.05))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var ink := Color(0.24, 0.20, 0.17)
	pen.ellipse(Vector2(0, -1.4), Vector2(5.6, 4.4), ink)
	pen.poly([Vector2(-6.6, -5.4), Vector2(6.6, -5.4), Vector2(5.6, -2.6), Vector2(-5.6, -2.6)], ink)
	for x: float in [-3.6, 0.0, 3.6]:
		pen.poly([Vector2(x, 3.2 if x == 0.0 else 4.0), Vector2(x + 1.8, 8.4), Vector2(x - 1.8, 8.4)], Color(0.85, 0.45, 0.10))
	pen.line(Vector2(-7.4, 7.4), Vector2(7.4, -7.4), 4.0, Color(0.95, 0.88, 0.71))
	pen.line(Vector2(-7.8, 7.8), Vector2(7.8, -7.8), 2.2, Color(0.66, 0.16, 0.10))
	return pen.finish()


## Hangs over wherever people drink foul water with their meals: a muddy drop, crossed out.
static func _needs_well() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var mud := Color(0.36, 0.36, 0.16)
	pen.ellipse(Vector2(0, 2.4), Vector2(5.4, 5.4), mud)
	pen.poly([Vector2(0, -8.8), Vector2(5.1, 0.8), Vector2(-5.1, 0.8)], mud)
	pen.line(Vector2(-7.4, 7.4), Vector2(7.4, -7.4), 4.0, Color(0.95, 0.88, 0.71))
	pen.line(Vector2(-7.8, 7.8), Vector2(7.8, -7.8), 2.2, Color(0.66, 0.16, 0.10))
	return pen.finish()


## Hangs over a store with barrels to clear out: a green one, with the stink coming off it.
static func _spoiled() -> Dictionary:
	var pen := _warning()
	var green := Color(0.33, 0.42, 0.16)
	pen.poly([Vector2(-4.2, -2.2), Vector2(4.2, -2.2), Vector2(5.8, 3.0), Vector2(4.2, 8.6), Vector2(-4.2, 8.6), Vector2(-5.8, 3.0)], green)
	for row: float in [0.4, 5.8]:
		pen.line(Vector2(-5.2, row), Vector2(5.2, row), 1.1, Color(0.95, 0.88, 0.71))
	for x: float in [-3.4, 0.0, 3.4]:
		var way := 1.0 if x == 0.0 else -1.0
		for i in 3:
			pen.line(Vector2(x + way * (0.9 if i % 2 == 0 else -0.9), -3.6 - i * 2.0), Vector2(x + way * (-0.9 if i % 2 == 0 else 0.9), -5.6 - i * 2.0), 1.3, green)
	return pen.finish()


## Hangs over a fishing stage or hunter's camp that brings in more than anyone can use: a fish that reeks.
static func _too_much() -> Dictionary:
	var pen := _warning()
	var green := Color(0.33, 0.42, 0.16)
	pen.ellipse(Vector2(-1.5, 4.0), Vector2(6.2, 3.3), green)
	pen.poly([Vector2(3.2, 4.0), Vector2(8.6, 0.4), Vector2(8.6, 7.6)], green)
	pen.ellipse(Vector2(-4.8, 3.2), Vector2(0.9, 0.9), Color(0.95, 0.88, 0.71))
	for x: float in [-4.4, -0.4, 3.6]:
		for i in 3:
			pen.line(Vector2(x + (0.9 if i % 2 == 0 else -0.9), -1.6 - i * 2.2), Vector2(x + (-0.9 if i % 2 == 0 else 0.9), -3.8 - i * 2.2), 1.3, green)
	return pen.finish()


## Hangs over a field that is waiting for the player to say what goes in it: a seedling.
static func _needs_seed() -> Dictionary:
	var pen := _warning()
	const LEAF := Color(0.24, 0.45, 0.15)
	pen.line(Vector2(0, 5), Vector2(0, -3), 1.8, LEAF)
	pen.poly([Vector2(0, -1.5), Vector2(-3.0, -7.0), Vector2(-8.2, -6.6), Vector2(-5.4, -2.0)], LEAF)
	pen.poly([Vector2(0, -2.5), Vector2(2.6, -8.4), Vector2(8.0, -8.2), Vector2(5.4, -3.2)], LEAF.lightened(0.15))
	pen.poly([Vector2(-8, 8), Vector2(-5.5, 4.4), Vector2(5.5, 4.4), Vector2(8, 8)], Color(0.36, 0.23, 0.12))
	return pen.finish()


## Hangs over a graveyard with no room left while the dead lie about: a cross, and a spade.
static func _graves_full() -> Dictionary:
	var pen := _warning()
	var ink := Color(0.58, 0.16, 0.11)
	pen.line(Vector2(-3.2, -7.6), Vector2(-3.2, 6.4), 2.4, ink)
	pen.line(Vector2(-7.2, -3.6), Vector2(0.8, -3.6), 2.4, ink)
	pen.line(Vector2(-8.0, 7.0), Vector2(8.0, 7.0), 2.2, ink)
	pen.line(Vector2(5.0, -7.4), Vector2(5.0, 0.4), 1.6, ink)
	pen.line(Vector2(3.0, -7.4), Vector2(7.0, -7.4), 1.6, ink)
	pen.poly([Vector2(2.4, 0.0), Vector2(7.6, 0.0), Vector2(7.0, 3.6), Vector2(5.0, 5.4), Vector2(3.0, 3.6)], ink)
	return pen.finish()


## Hangs over a stretch of palisade that men at a bulwark would keep anyone from climbing: a ticked box.
static func _protected() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	var green := Color(0.16, 0.42, 0.14)
	pen.poly([Vector2(-11, -11), Vector2(11, -11), Vector2(11, 11), Vector2(-11, 11)], green.darkened(0.35))
	pen.poly([Vector2(-9, -9), Vector2(9, -9), Vector2(9, 9), Vector2(-9, 9)], Color(0.95, 0.88, 0.71))
	pen.line(Vector2(-5.4, 0.2), Vector2(-1.6, 4.8), 3.2, green)
	pen.line(Vector2(-1.6, 4.8), Vector2(5.8, -5.0), 3.2, green)
	return pen.finish()


## Hangs over one that anyone could climb: a man going up the logs.
static func _unprotected() -> Dictionary:
	var pen := _warning()
	var ink := Color(0.62, 0.15, 0.10)
	for x: float in [-6.4, -3.2, 0.0]:
		pen.poly([Vector2(x - 1.4, 8), Vector2(x - 1.4, -3), Vector2(x, -5.4), Vector2(x + 1.4, -3), Vector2(x + 1.4, 8)], WOOD_DARK)
	pen.ellipse(Vector2(4.6, -5.4), Vector2(2.1, 2.1), ink)
	pen.line(Vector2(4.6, -2.8), Vector2(4.8, 2.2), 3.0, ink)
	pen.line(Vector2(4.4, -2.0), Vector2(0.6, -5.2), 1.7, ink)
	pen.line(Vector2(4.8, 2.0), Vector2(1.6, 3.8), 1.8, ink)
	pen.line(Vector2(4.8, 2.0), Vector2(5.4, 6.6), 1.8, ink)
	return pen.finish()


## The round board behind anything that needs seeing to.
static func _warning() -> Pen:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	return pen


## Hangs over a home with nothing to burn: crossed logs, with no flame.
static func _needs_wood() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	const LOG := Color(0.45, 0.28, 0.14)
	const END := Color(0.80, 0.62, 0.38)
	pen.line(Vector2(-7, 6.5), Vector2(6, 1.5), 3.2, LOG)
	pen.line(Vector2(7, 6.5), Vector2(-6, 1.5), 3.2, LOG.lightened(0.1))
	pen.ellipse(Vector2(-7, 6.5), Vector2(1.7, 1.7), END)
	pen.ellipse(Vector2(7, 6.5), Vector2(1.7, 1.7), END)
	const ICE := Color(0.25, 0.48, 0.66)
	for i in 3:  # A snowflake over them.
		var arm := Vector2.from_angle(PI * i / 3.0 + PI / 6.0) * 4.6
		pen.line(Vector2(0, -4) - arm, Vector2(0, -4) + arm, 1.4, ICE)
	return pen.finish()


## Hangs over a building that is falling to pieces, and that nobody will get to: a hammer.
static func _needs_mending() -> Dictionary:
	const IRON := Color(0.20, 0.20, 0.22)
	var pen := _warning()
	_hammer(pen, Color(0.55, 0.35, 0.17), IRON)
	pen.line(Vector2(-1.4, -5.6), Vector2(1.0, -7.6), 1.0, IRON.lightened(0.45))
	return pen.finish()


static func _hammer(pen: Pen, shaft: Color, head: Color) -> void:
	pen.line(Vector2(-5.5, 7), Vector2(2.5, -2), 2.6, shaft)
	pen.poly([Vector2(-3.2, -4.6), Vector2(1.2, -8.6), Vector2(8.2, -1.0), Vector2(4.6, 2.2)], head)


## Hangs over a store the watch guards: a lantern.
static func _lantern_sign() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.45, 0.08, 0.05))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	const IRON := Color(0.16, 0.14, 0.12)
	pen.line(Vector2(0, -9), Vector2(0, -6.5), 1.6, IRON)
	pen.poly([Vector2(-4.5, -6.5), Vector2(4.5, -6.5), Vector2(3.6, 6.5), Vector2(-3.6, 6.5)], IRON)
	pen.poly([Vector2(-3, -5), Vector2(3, -5), Vector2(2.4, 5), Vector2(-2.4, 5)], Color(1.0, 0.78, 0.30))
	pen.ellipse(Vector2(0, 0.5), Vector2(1.4, 2.4), Color(1.0, 0.95, 0.75))
	pen.line(Vector2(-5, 7.5), Vector2(5, 7.5), 1.8, IRON)
	return pen.finish()


## The cross of St George, on a pole.
static func _banner() -> Dictionary:
	var pen := Pen.new(Vector2i(34, 40), Vector2(8, 38))
	const RED := Color(0.72, 0.14, 0.11)
	pen.line(Vector2(0, 0), Vector2(0, -36), 2.4, WOOD_DARK)
	pen.poly([Vector2(1, -36), Vector2(24, -34), Vector2(23, -19), Vector2(1, -20)], WOOD_DARK)
	pen.poly([Vector2(1, -34.6), Vector2(22.6, -32.8), Vector2(21.8, -20.4), Vector2(1, -21.4)], Color(0.95, 0.93, 0.86))
	pen.line(Vector2(1, -28), Vector2(22.2, -26.6), 3.2, RED)
	pen.line(Vector2(10.6, -33.8), Vector2(10.2, -20.9), 3.2, RED)
	return pen.finish()


## The blaze cut on a tree that is to be felled.
static func _mark() -> Dictionary:
	var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
	pen.ellipse(Vector2.ZERO, Vector2(8, 8), Color(0.25, 0.10, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(7, 7), Color(0.93, 0.85, 0.66))
	pen.line(Vector2(-3, 5), Vector2(1.5, -4), 1.8, WOOD_DARK)
	pen.poly(
		[Vector2(-1, -4.5), Vector2(4.5, -3.5), Vector2(4, 0.8), Vector2(0.4, -1.4)],
		Color(0.62, 0.17, 0.11)
	)
	return pen.finish()


## Hangs over a site that has work and not enough people.
static func _needs_people() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var ink := Color(0.58, 0.16, 0.11)
	pen.ellipse(Vector2(0, -3.4), Vector2(2.9, 3.2), ink)
	pen.ellipse(Vector2(0, -5.6), Vector2(5.4, 1.3), ink)
	pen.poly([Vector2(-5.5, 7.5), Vector2(-4, 0.8), Vector2(4, 0.8), Vector2(5.5, 7.5)], ink)
	return pen.finish()


## Hangs over someone the player has picked out.
static func _pointer() -> Dictionary:
	var pen := Pen.new(Vector2i(20, 20), Vector2(10, 19))
	pen.poly([Vector2(-8, -15), Vector2(8, -15), Vector2(0, -1)], Color(0.40, 0.09, 0.06))
	pen.poly([Vector2(-5.6, -13.6), Vector2(5.6, -13.6), Vector2(0, -3.8)], Color(0.98, 0.83, 0.42))
	return pen.finish()


## Hangs over visitors who have come to trade.
static func _trade_sign() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.22, 0.30, 0.12))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var leaf := Color(0.33, 0.46, 0.20)
	pen.ellipse(Vector2(0, -1.5), Vector2(3.6, 7.2), Color(0.91, 0.70, 0.20))
	for row in 5:
		pen.line(Vector2(-3.2, -5.6 + row * 2.2), Vector2(3.2, -5.6 + row * 2.2), 0.6, Color(0.70, 0.48, 0.12))
	pen.poly([Vector2(0, 8.5), Vector2(-6.4, -1.0), Vector2(-2.2, 2.0)], leaf)
	pen.poly([Vector2(0, 8.5), Vector2(6.4, -1.0), Vector2(2.2, 2.0)], leaf.darkened(0.15))
	return pen.finish()


## Hangs over a lumber camp whose people have nothing left to cut.
static func _needs_trees() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.40, 0.09, 0.06))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var ink := Color(0.58, 0.16, 0.11)
	pen.line(Vector2(0, 3), Vector2(0, 8), 2.4, ink)
	for tier: Array in [[-8.5, 3.6], [-5.0, 5.0], [-1.0, 6.2]]:
		var top: float = tier[0]
		var wide: float = tier[1]
		pen.poly([Vector2(0, top), Vector2(wide, top + 5.5), Vector2(-wide, top + 5.5)], ink)
	return pen.finish()


## Marks earth that corn does well in, while a field is being placed.
static func _dark_earth() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.25, 0.36, 0.12))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var husk := Color(0.36, 0.50, 0.18)
	pen.ellipse(Vector2(0, -1.5), Vector2(3.6, 7.2), Color(0.80, 0.58, 0.14))
	for row in 5:
		for side: float in [-1.6, 0.0, 1.6]:
			pen.ellipse(Vector2(side, -6.0 + row * 2.2), Vector2(0.9, 0.9), Color(0.97, 0.82, 0.36))
	pen.poly([Vector2(0, 9), Vector2(-6.5, 0), Vector2(-2.2, 2.5)], husk)
	pen.poly([Vector2(0, 9), Vector2(6.5, 0), Vector2(2.2, 2.5)], husk.darkened(0.15))
	return pen.finish()


## Hangs over a fishing spot while the player is placing a stage.
static func _fish_sign() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), Color(0.12, 0.27, 0.34))
	pen.ellipse(Vector2.ZERO, Vector2(11.5, 11.5), Color(0.95, 0.88, 0.71))
	var ink := Color(0.14, 0.34, 0.42)
	pen.ellipse(Vector2(-1.5, 0), Vector2(6.4, 3.6), ink)
	pen.poly([Vector2(3.5, 0), Vector2(9, -4), Vector2(9, 4)], ink)
	pen.ellipse(Vector2(-5, -0.8), Vector2(0.9, 0.9), Color(0.95, 0.88, 0.71))
	return pen.finish()
