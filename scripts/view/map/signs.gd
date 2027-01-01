extends RefCounted
## The small signs that hang over things on the map: a white picture on one solid color. Drawn by code, as stand-ins for
## real artwork.

const Defs := preload("res://scripts/sim/building_defs.gd")
const Health := preload("res://scripts/sim/health.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Pen := preload("res://scripts/view/pen.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")

enum Kind { MARK, NEEDS_PEOPLE, POINTER, TRADE, NEEDS_TREES, DARK_EARTH, FISH, PARTY, SPRING, GUARDED, NEEDS_STORE, NOT_NEEDED, NEEDS_WELL, NEEDS_WOOD, WATERED, SPOILED, GRAVES_FULL, PROTECTED, UNPROTECTED, NEEDS_MENDING, TOO_MUCH, NEEDS_SEED, NO_BED, NO_FOOD, NO_CHURCH, SICK_WATER, SICK_AIR, SICK_COLD, SICK_CAUGHT, NO_SICK_BED, NO_MEALS, UPGRADE, OVERRUN, FOUL_WELL, POOR_WATER }

## Over a place of work that has none of one of the three nearby, while the map shows that one.
const LACKS := {JobRating.Part.BED: Kind.NO_BED, JobRating.Part.FOOD: Kind.NO_FOOD, JobRating.Part.FAITH: Kind.NO_CHURCH}

## Over what makes people sick, while the map shows that.
const SICKENS := {Health.Group.WATER: Kind.SICK_WATER, Health.Group.AIR: Kind.SICK_AIR, Health.Group.COLD: Kind.SICK_COLD, Health.Group.CAUGHT: Kind.SICK_CAUGHT}

const WHITE := Palette.ON_SIGN
const GOOD := Palette.GOOD_SIGN
const POOR := Palette.POOR_SIGN
const BAD := Palette.BAD_SIGN
const NEWS := Palette.NEWS_SIGN
const WASTEFUL: Array[Kind] = [Kind.NOT_NEEDED, Kind.TOO_MUCH, Kind.SPOILED, Kind.FOUL_WELL, Kind.POOR_WATER]  ## Those that nothing stops for.
const WOOD_DARK := Color(0.33, 0.23, 0.14)

static var _made: Dictionary[Kind, Dictionary] = {}
static var _sources: Dictionary[String, Texture2D] = {}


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
			Kind.NEEDS_STORE:
				_made[kind] = _needs_store()
			Kind.NOT_NEEDED:
				_made[kind] = _not_needed()
			Kind.FOUL_WELL:
				_made[kind] = _foul_well()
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
			Kind.POOR_WATER:  # It makes few people sick.
				var pen := _board(POOR)
				_tap(pen)
				_made[kind] = pen.finish()
			Kind.SICK_WATER, Kind.SICK_AIR, Kind.SICK_COLD, Kind.SICK_CAUGHT:
				_made[kind] = _sickens(kind)
			Kind.UPGRADE:
				_made[kind] = _upgrade()
			Kind.NO_MEALS:
				_made[kind] = _no_meals()
			Kind.OVERRUN:
				_made[kind] = _overrun()
			Kind.NO_SICK_BED:
				_made[kind] = _part(JobRating.Part.BED, BAD)
			Kind.NO_BED, Kind.NO_FOOD, Kind.NO_CHURCH:
				_made[kind] = _part(LACKS.find_key(kind), Palette.MISSING_SIGN)
	return _made[kind]


static func _sickens(kind: Kind) -> Dictionary:
	var pen := _board(BAD)
	match kind:
		Kind.SICK_WATER:
			_tap(pen)
		Kind.SICK_AIR:
			_stink(pen, [-4.6, 0.0, 4.6], 7.0)
			_stink(pen, [-4.6, 0.0, 4.6], 1.0)
		Kind.SICK_COLD:
			for i in 3:
				var arm := Vector2.from_angle(PI * i / 3.0 + PI / 6.0) * 8.4
				pen.line(-arm, arm, 2.0, WHITE)
		Kind.SICK_CAUGHT:
			RatingLook.draw_sick(pen, BAD)
	return pen.finish()


## What an arrow by the sign has to match.
static func color_of(kind: Kind) -> Color:
	return Palette.CHOSEN if kind == Kind.POINTER else POOR if kind in WASTEFUL else BAD


## Where the green arrows from a kind of building begin: what it gives.
static func giving(kind: String) -> Texture2D:
	var part := JobRating.part_of(kind)
	if part >= 0:
		return giving_part(part)
	if not _sources.has(kind):
		var pen := _board(GOOD)
		match kind:
			Defs.WELL:
				_tap(pen)
			Defs.WATCH_HOUSE:
				_lantern(pen, GOOD)
			Defs.PUBLIC_HOUSE, Defs.NINE_PINS:
				_mug(pen)
		_sources[kind] = pen.finish()["texture"]
	return _sources[kind]


static func giving_part(part: JobRating.Part) -> Texture2D:
	var key := "part %d" % part
	if not _sources.has(key):
		_sources[key] = _part(part, GOOD)["texture"]
	return _sources[key]


## Where the red arrows from one begin: what it does to others.
static func harming(nuisance: Nuisance.Kind) -> Texture2D:
	var key := "harm %d" % nuisance
	if not _sources.has(key):
		var pen := _board(BAD)
		match nuisance:
			Nuisance.Kind.HOGS:
				_hog(pen)
			Nuisance.Kind.SMOKE:
				_smoke(pen)
			Nuisance.Kind.RATS:
				_rat(pen)
			Nuisance.Kind.SICK:
				RatingLook.draw_sick(pen, BAD)
		_sources[key] = pen.finish()["texture"]
	return _sources[key]


## The round board behind each.
static func _board(color: Color) -> Pen:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.ellipse(Vector2.ZERO, Vector2(13, 13), color)
	return pen


static func _part(part: JobRating.Part, ground: Color) -> Dictionary:
	var pen := _board(ground)
	RatingLook.draw(pen, part, Vector2.ZERO, 1.9, WHITE, ground)
	return pen.finish()


## Water: a tap with a drop under it. A drop alone looked like blood on red.
static func _tap(pen: Pen, at := Vector2.ZERO, by := 1.0) -> void:
	var put := func(points: Array[Vector2]) -> Array[Vector2]:
		var moved: Array[Vector2] = []
		for each in points:
			moved.append(at + each * by)
		return moved
	pen.line(at + Vector2(-4.0, -7.6) * by, at + Vector2(4.0, -7.6) * by, 2.2 * by, WHITE)  # Its handle,
	pen.line(at + Vector2(0, -7.6) * by, at + Vector2(0, -3.0) * by, 2.0 * by, WHITE)
	pen.poly(put.call([Vector2(-9.0, -5.2), Vector2(-7.0, -5.2), Vector2(-7.0, 3.0), Vector2(-9.0, 3.0)] as Array[Vector2]), WHITE)  # where it comes out of the wall,
	pen.poly(put.call([Vector2(-7.0, -3.4), Vector2(3.6, -3.4), Vector2(6.4, -2.2), Vector2(7.4, 0.4), Vector2(7.4, 3.2), Vector2(3.2, 3.2), Vector2(3.2, 1.0), Vector2(-7.0, 1.0)] as Array[Vector2]), WHITE)  # and its spout.
	pen.ellipse(at + Vector2(5.3, 7.2) * by, Vector2(1.6, 1.7) * by, WHITE)
	pen.poly(put.call([Vector2(5.3, 4.2), Vector2(6.7, 6.8), Vector2(3.9, 6.8)] as Array[Vector2]), WHITE)


static func _mug(pen: Pen) -> void:
	pen.poly([Vector2(-5.6, -5.4), Vector2(3.0, -5.4), Vector2(3.0, 5.8), Vector2(-5.6, 5.8)], WHITE)
	pen.line(Vector2(3.0, -2.6), Vector2(7.0, -2.6), 1.9, WHITE)
	pen.line(Vector2(6.6, -2.6), Vector2(6.6, 3.2), 1.9, WHITE)
	pen.line(Vector2(3.0, 2.8), Vector2(7.0, 2.8), 1.9, WHITE)


static func _cross_out(pen: Pen, ground: Color) -> void:
	pen.line(Vector2(-7.4, 7.4), Vector2(7.4, -7.4), 4.2, ground)
	pen.line(Vector2(-7.8, 7.8), Vector2(7.8, -7.8), 2.2, WHITE)


static func _hammer(pen: Pen) -> void:
	pen.line(Vector2(-5.5, 7), Vector2(2.5, -2), 2.6, WHITE)
	pen.poly([Vector2(-3.2, -4.6), Vector2(1.2, -8.6), Vector2(8.2, -1.0), Vector2(4.6, 2.2)], WHITE)


static func _lantern(pen: Pen, ground: Color) -> void:
	pen.line(Vector2(0, -9), Vector2(0, -6.5), 1.6, WHITE)
	pen.poly([Vector2(-4.5, -6.5), Vector2(4.5, -6.5), Vector2(3.6, 6.5), Vector2(-3.6, 6.5)], WHITE)
	pen.poly([Vector2(-2.7, -4.7), Vector2(2.7, -4.7), Vector2(2.1, 4.9), Vector2(-2.1, 4.9)], ground)
	pen.ellipse(Vector2(0, 1.0), Vector2(1.4, 2.8), WHITE)
	pen.line(Vector2(-5, 7.5), Vector2(5, 7.5), 1.8, WHITE)


static func _hog(pen: Pen) -> void:
	pen.ellipse(Vector2(1.0, 0.0), Vector2(6.8, 4.4), WHITE)
	pen.ellipse(Vector2(-5.6, -0.4), Vector2(3.3, 3.0), WHITE)
	pen.poly([Vector2(-6.0, -2.2), Vector2(-4.0, -5.8), Vector2(-3.0, -2.0)], WHITE)
	pen.line(Vector2(-9.0, -0.6), Vector2(-9.0, 2.2), 1.6, WHITE)
	for x: float in [-3.0, -0.4, 3.4, 6.0]:
		pen.line(Vector2(x, 2.6), Vector2(x, 7.4), 1.8, WHITE)
	pen.line(Vector2(7.2, -1.6), Vector2(9.4, -4.2), 1.2, WHITE)
	pen.ellipse(Vector2(-6.4, -1.0), Vector2(0.8, 0.8), BAD)


static func _grave(pen: Pen) -> void:
	pen.line(Vector2(0, -8.6), Vector2(0, 4.6), 2.8, WHITE)
	pen.line(Vector2(-4.8, -4.4), Vector2(4.8, -4.4), 2.8, WHITE)
	pen.ellipse(Vector2(0, 6.4), Vector2(7.4, 2.4), WHITE)


static func _smoke(pen: Pen) -> void:
	pen.poly([Vector2(-3.0, 9.0), Vector2(3.0, 9.0), Vector2(2.2, 4.6), Vector2(-2.2, 4.6)], WHITE)
	for puff: Array in [[Vector2(0.4, 0.8), 2.4], [Vector2(-2.4, -2.6), 3.2], [Vector2(2.4, -4.2), 3.6], [Vector2(-1.6, -7.0), 2.6]]:
		pen.ellipse(puff[0], Vector2.ONE * float(puff[1]), WHITE)


static func _rat(pen: Pen) -> void:
	pen.ellipse(Vector2(1.0, 1.0), Vector2(5.6, 3.8), WHITE)
	pen.poly([Vector2(-9.0, 2.6), Vector2(-3.4, -2.4), Vector2(-2.6, 4.0)], WHITE)
	pen.ellipse(Vector2(-3.8, -2.6), Vector2(1.9, 1.9), WHITE)
	pen.line(Vector2(6.0, 2.4), Vector2(9.0, 0.0), 1.3, WHITE)
	pen.line(Vector2(9.0, 0.0), Vector2(7.6, -4.6), 1.3, WHITE)
	for x: float in [-1.4, 3.8]:
		pen.line(Vector2(x, 4.0), Vector2(x - 1.2, 6.6), 1.5, WHITE)
	pen.ellipse(Vector2(-6.0, 0.8), Vector2(0.8, 0.8), BAD)


static func _corn(pen: Pen, ground: Color) -> void:
	pen.ellipse(Vector2(0, -1.8), Vector2(3.4, 7.0), WHITE)
	for row in 4:
		pen.line(Vector2(-3.6, -5.6 + row * 2.4), Vector2(3.6, -5.6 + row * 2.4), 0.7, ground)
	for side: float in [-1.0, 1.0]:
		pen.poly([Vector2(0, 9.4), Vector2(side * 7.2, -1.6), Vector2(side * 2.8, 2.6)], WHITE)


## Over the spring, and over a green hollow, where a well is always sweet.
static func _spring_sign() -> Dictionary:
	var pen := _board(GOOD)
	_tap(pen)
	return pen.finish()


## Over a place that gets its water from the well that is chosen: blue, as it is neither good nor bad.
static func _watered() -> Dictionary:
	var pen := _board(NEWS)
	_tap(pen)
	return pen.finish()


## Over a building that something can be added to now: an arrow up, in blue, as nothing is wrong.
static func _upgrade() -> Dictionary:
	var pen := _board(NEWS)
	pen.poly([Vector2(0, -8.6), Vector2(7.4, -0.6), Vector2(-7.4, -0.6)], WHITE)
	pen.poly([Vector2(-2.6, -1.0), Vector2(2.6, -1.0), Vector2(2.6, 7.6), Vector2(-2.6, 7.6)], WHITE)
	return pen.finish()


## Over the landing place while food lies there that should be in a storehouse: a barrel under a roof.
static func _needs_store() -> Dictionary:
	var pen := _board(BAD)
	pen.poly([Vector2(0, -9), Vector2(8.6, -2.4), Vector2(6.6, -0.8), Vector2(0, -5.8), Vector2(-6.6, -0.8), Vector2(-8.6, -2.4)], WHITE)
	pen.poly([Vector2(-2.6, -1.6), Vector2(2.6, -1.6), Vector2(3.8, 2.8), Vector2(2.6, 7.6), Vector2(-2.6, 7.6), Vector2(-3.8, 2.8)], WHITE)
	for row: float in [0.8, 5.0]:
		pen.line(Vector2(-3.8, row), Vector2(3.8, row), 0.9, BAD)
	return pen.finish()


## Over a cook fire that a kitchen has made unnecessary: a pot, crossed out.
static func _not_needed() -> Dictionary:
	var pen := _board(POOR)
	_pot(pen)
	_cross_out(pen, POOR)
	return pen.finish()


## Over one that hungry people wait at, as its cooks can't keep up: a pot.
static func _no_meals() -> Dictionary:
	var pen := _board(BAD)
	_pot(pen)
	return pen.finish()


## Over a watch house or a workshop with more to do than its people can: a clock.
static func _overrun() -> Dictionary:
	var pen := _board(BAD)
	pen.ellipse(Vector2.ZERO, Vector2(8.2, 8.2), WHITE)
	pen.ellipse(Vector2.ZERO, Vector2(6.0, 6.0), BAD)
	pen.line(Vector2.ZERO, Vector2(0, -4.6), 2.0, WHITE)
	pen.line(Vector2.ZERO, Vector2(3.4, 1.8), 2.0, WHITE)
	return pen.finish()


static func _pot(pen: Pen) -> void:
	pen.ellipse(Vector2(0, 0.6), Vector2(6.0, 5.0), WHITE)
	pen.poly([Vector2(-7.0, -4.4), Vector2(7.0, -4.4), Vector2(6.0, -1.4), Vector2(-6.0, -1.4)], WHITE)
	for x: float in [-3.6, 3.6]:
		pen.line(Vector2(x, 4.0), Vector2(x * 1.3, 8.2), 1.8, WHITE)


## Over a well that works, but whose water is foul: a tap that reeks.
static func _foul_well() -> Dictionary:
	var pen := _board(POOR)
	_tap(pen, Vector2(0.4, 4.4), 0.82)
	_stink(pen, [-5.6, 0.0, 5.6], -3.8)
	return pen.finish()


## Over wherever people drink foul water for want of a well: a tap, crossed out.
static func _needs_well() -> Dictionary:
	var pen := _board(BAD)
	_tap(pen)
	_cross_out(pen, BAD)
	return pen.finish()


## Over a store with barrels to clear out: one with the stink coming off it.
static func _spoiled() -> Dictionary:
	var pen := _board(POOR)
	pen.poly([Vector2(-4.2, -2.2), Vector2(4.2, -2.2), Vector2(5.8, 3.0), Vector2(4.2, 8.6), Vector2(-4.2, 8.6), Vector2(-5.8, 3.0)], WHITE)
	for row: float in [0.4, 5.8]:
		pen.line(Vector2(-6.0, row), Vector2(6.0, row), 1.1, POOR)
	_stink(pen, [-3.4, 0.0, 3.4], -3.6)
	return pen.finish()


static func _stink(pen: Pen, across: Array[float], from: float) -> void:
	for x in across:
		for i in 3:
			var way := 0.9 if i % 2 == 0 else -0.9
			pen.line(Vector2(x + way, from - i * 2.0), Vector2(x - way, from - 2.0 - i * 2.0), 1.4, WHITE)


## Over a fishing stage or hunter's camp that brings in more than anyone can use: a fish that reeks.
static func _too_much() -> Dictionary:
	var pen := _board(POOR)
	pen.ellipse(Vector2(-1.5, 4.0), Vector2(6.2, 3.3), WHITE)
	pen.poly([Vector2(3.2, 4.0), Vector2(8.6, 0.4), Vector2(8.6, 7.6)], WHITE)
	pen.ellipse(Vector2(-4.8, 3.2), Vector2(0.9, 0.9), POOR)
	_stink(pen, [-4.4, -0.4, 3.6], -1.8)
	return pen.finish()


## Over a field that is waiting for the player to say what goes in it: a seedling.
static func _needs_seed() -> Dictionary:
	var pen := _board(BAD)
	pen.line(Vector2(0, 5), Vector2(0, -3), 1.8, WHITE)
	pen.poly([Vector2(0, -1.5), Vector2(-3.0, -7.0), Vector2(-8.2, -6.6), Vector2(-5.4, -2.0)], WHITE)
	pen.poly([Vector2(0, -2.5), Vector2(2.6, -8.4), Vector2(8.0, -8.2), Vector2(5.4, -3.2)], WHITE)
	pen.poly([Vector2(-8, 8), Vector2(-5.5, 4.4), Vector2(5.5, 4.4), Vector2(8, 8)], WHITE)
	return pen.finish()


## Over a graveyard with no room left while the dead lie about: a cross, and a spade.
static func _graves_full() -> Dictionary:
	var pen := _board(BAD)
	pen.line(Vector2(-3.2, -7.6), Vector2(-3.2, 6.4), 2.4, WHITE)
	pen.line(Vector2(-7.2, -3.6), Vector2(0.8, -3.6), 2.4, WHITE)
	pen.line(Vector2(-8.0, 7.0), Vector2(8.0, 7.0), 2.2, WHITE)
	pen.line(Vector2(5.0, -7.4), Vector2(5.0, 0.4), 1.6, WHITE)
	pen.line(Vector2(3.0, -7.4), Vector2(7.0, -7.4), 1.6, WHITE)
	pen.poly([Vector2(2.4, 0.0), Vector2(7.6, 0.0), Vector2(7.0, 3.6), Vector2(5.0, 5.4), Vector2(3.0, 3.6)], WHITE)
	return pen.finish()


## Over a stretch of palisade that men at a bulwark would keep anyone from climbing: a tick, on a square.
static func _protected() -> Dictionary:
	var pen := Pen.new(Vector2i(32, 32), Vector2(16, 16))
	pen.poly([Vector2(-11, -11), Vector2(11, -11), Vector2(11, 11), Vector2(-11, 11)], GOOD)
	pen.line(Vector2(-5.8, 0.0), Vector2(-1.6, 5.0), 3.2, WHITE)
	pen.line(Vector2(-2.0, 5.0), Vector2(6.2, -5.4), 3.2, WHITE)
	return pen.finish()


## Over one that anyone could climb: a man going up the logs.
static func _unprotected() -> Dictionary:
	var pen := _board(BAD)
	for x: float in [-7.0, -3.6, -0.2]:
		pen.poly([Vector2(x - 1.3, 8), Vector2(x - 1.3, -3), Vector2(x, -5.4), Vector2(x + 1.3, -3), Vector2(x + 1.3, 8)], WHITE)
	pen.ellipse(Vector2(5.2, -5.4), Vector2(2.1, 2.1), WHITE)
	pen.line(Vector2(5.2, -2.8), Vector2(5.4, 2.2), 3.0, WHITE)
	pen.line(Vector2(5.0, -2.0), Vector2(1.0, -6.4), 1.7, WHITE)
	pen.line(Vector2(5.4, 2.0), Vector2(2.4, 4.0), 1.8, WHITE)
	pen.line(Vector2(5.4, 2.0), Vector2(6.0, 6.6), 1.8, WHITE)
	return pen.finish()


## Over a home with nothing to burn: crossed logs under a snowflake.
static func _needs_wood() -> Dictionary:
	var pen := _board(BAD)
	pen.line(Vector2(-7.4, 7.4), Vector2(7.0, 2.4), 3.0, WHITE)
	pen.line(Vector2(7.4, 7.4), Vector2(-7.0, 2.4), 4.4, BAD)
	pen.line(Vector2(7.4, 7.4), Vector2(-7.0, 2.4), 3.0, WHITE)
	for i in 3:
		var arm := Vector2.from_angle(PI * i / 3.0 + PI / 6.0) * 4.8
		pen.line(Vector2(0, -4.2) - arm, Vector2(0, -4.2) + arm, 1.5, WHITE)
	return pen.finish()


## Over a building that has broken down, and that nobody will get to: a hammer.
static func _needs_mending() -> Dictionary:
	var pen := _board(BAD)
	_hammer(pen)
	return pen.finish()


## Over a store the watch guards: a lantern.
static func _lantern_sign() -> Dictionary:
	var pen := _board(GOOD)
	_lantern(pen, GOOD)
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


## The blaze cut on a tree that is to be felled: an axe.
static func _mark() -> Dictionary:
	var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
	pen.ellipse(Vector2.ZERO, Vector2(8, 8), NEWS)
	pen.line(Vector2(-3, 5), Vector2(1.5, -4), 1.8, WHITE)
	pen.poly([Vector2(-1, -4.5), Vector2(4.5, -3.5), Vector2(4, 0.8), Vector2(0.4, -1.4)], WHITE)
	return pen.finish()


## Over a site that has work and not enough people.
static func _needs_people() -> Dictionary:
	var pen := _board(BAD)
	pen.ellipse(Vector2(0, -3.4), Vector2(2.9, 3.2), WHITE)
	pen.ellipse(Vector2(0, -5.6), Vector2(5.4, 1.3), WHITE)
	pen.poly([Vector2(-5.5, 7.5), Vector2(-4, 0.8), Vector2(4, 0.8), Vector2(5.5, 7.5)], WHITE)
	return pen.finish()


## Over someone the player has picked out.
static func _pointer() -> Dictionary:
	var pen := Pen.new(Vector2i(20, 20), Vector2(10, 19))
	pen.poly([Vector2(-4, -7), Vector2(4, -7), Vector2(0, -1)], Palette.CHOSEN)
	return pen.finish()


## Over visitors who have come to trade.
static func _trade_sign() -> Dictionary:
	var pen := _board(NEWS)
	_corn(pen, NEWS)
	return pen.finish()


## Over a lumber camp whose people have nothing left to cut.
static func _needs_trees() -> Dictionary:
	var pen := _board(BAD)
	pen.line(Vector2(0, 3), Vector2(0, 8.6), 2.4, WHITE)
	for tier: Array in [[-8.8, 3.6], [-5.2, 5.0], [-1.2, 6.2]]:
		var top: float = tier[0]
		var wide: float = tier[1]
		pen.poly([Vector2(0, top), Vector2(wide, top + 5.5), Vector2(-wide, top + 5.5)], WHITE)
	return pen.finish()


## Marks earth that corn does well in, while a field is being placed.
static func _dark_earth() -> Dictionary:
	var pen := _board(GOOD)
	_corn(pen, GOOD)
	return pen.finish()


## Over a fishing spot while the player is placing a stage.
static func _fish_sign() -> Dictionary:
	var pen := _board(GOOD)
	pen.ellipse(Vector2(-1.5, 0), Vector2(6.4, 3.6), WHITE)
	pen.poly([Vector2(3.5, 0), Vector2(9, -4), Vector2(9, 4)], WHITE)
	pen.ellipse(Vector2(-5, -0.8), Vector2(0.9, 0.9), GOOD)
	return pen.finish()
