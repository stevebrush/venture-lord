extends RefCounted
## How the rating of a place to work at is shown: a star for each of four things, gold for what is near and gray for what isn't, and a few words.
## See job_rating.gd.

const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")

const NAMES := {JobRating.Part.BED: "bed", JobRating.Part.FOOD: "food", JobRating.Part.FAITH: "church", JobRating.Part.COMPANY: "public house"}
const BIG := 1.0
const SMALL := 0.62  ## The size of those in a window.
const ACROSS := 31.0  ## From one star to the next.
const HIGH := 32.0
const OUT := 15.0  ## From the middle of a star to its points,
const IN := 9.0  ## and to between them.
const GOLD := Color(0.96, 0.75, 0.20)
const GRAY := Color(0.60, 0.59, 0.56)
const EDGE := Color(0.26, 0.17, 0.07)
const INK := Color(0.30, 0.18, 0.05)
const FADED := Color(0.86, 0.85, 0.82)

static var _made: Dictionary[Array, Texture2D] = {}


## The row for a building's window: what is near, and what is missing.
static func row(sim: Colony, building: Building) -> Dictionary:
	var has := JobRating.parts_for(sim, building)
	var soon := JobRating.parts_for(sim, building, true).size()
	var then := ". %d once what is being built nearby is done" % soon if soon > has.size() else ""
	return {"heading": "Rating", "picture": stars(has, JobRating.Part.values(), SMALL), "text": words(has) + then}


## For a homestead, whose couple wants only one of the four.
static func church_row(has_one: bool) -> Dictionary:
	var has: Array = [JobRating.Part.FAITH] if has_one else []
	return {"heading": "Church", "picture": stars(has, [JobRating.Part.FAITH], SMALL), "text": "Near enough to walk to on Sundays" if has_one else "None nearby. With one they would send twice as much"}


static func words(has: Array[JobRating.Part]) -> String:
	if has.size() == NAMES.size():
		return "4 of 4"
	return "%d of 4. No %s nearby" % [has.size(), missing(has)]


## Such as "food, church or public house".
static func missing(has: Array[JobRating.Part]) -> String:
	var names: Array[String] = []
	for part: JobRating.Part in NAMES:
		if not has.has(part):
			names.append(NAMES[part])
	var last: String = names.pop_back()
	return last if names.is_empty() else "%s or %s" % [", ".join(names), last]


## Why nobody else comes to work somewhere, or "".
static func why_so_few(sim: Colony, building: Building) -> String:
	match Choosing.held(sim, building):
		Choosing.Held.NO_GUNS:
			return "Needs more guns"
		Choosing.Held.NOT_NEEDED:
			return "You gave your word to fell no trees" if building.job() == Defs.Job.FELL and Patience.spares_the_woods(sim) else "There is lumber enough" if building.job() == Defs.Job.FELL else "Nobody plays in winter" if building.job() == Defs.Job.PINS else "There are no hogs to mind"
		Choosing.Held.FAR:
			return "Nobody comes to a place with a rating of 0"
		Choosing.Held.OFF:
			return "%d are between shifts, and may come" % Shifts.idle_and_off(sim).y
		Choosing.Held.BUSY:
			return "Everyone is at better-rated or urgent work"
	return ""


## Why the work there comes before all other, or "".
static func why_urgent(sim: Colony, building: Building) -> String:
	if building.closed or not Choosing.is_wanted(sim, building) or not Choosing.is_urgent(sim, building):
		return ""
	if Housing.is_urgent(sim, building):
		return "It is cold, and people have no roof"
	match building.job():
		Defs.Job.BURY:
			return "The dead lie unburied"
		Defs.Job.COOK:
			return "Everyone has to eat"
		Defs.Job.NURSE:
			return "People are sick"
		Defs.Job.MEND:
			return "Something has broken down"
		Defs.Job.GUARD:
			return "There is a war"
	if building.is_field() and building.crop.state == Crop.State.RIPE:
		return "The harvest is ready"
	if building.is_field() and building.crop.state == Crop.State.NONE:
		return "It is time to sow"
	return "Food is low"


## A star for each of `of`, gold with those that a place `has` and gray without, and a picture in each of what it is for.
static func stars(has: Array, of: Array, size: float) -> Texture2D:
	var key := [has.duplicate(), of.duplicate(), size]
	if not _made.has(key):
		var pen := Pen.new(Vector2i(ceili(ACROSS * size) * of.size() + 2, ceili(HIGH * size)), Vector2(ACROSS / 2.0 + 1.0, HIGH / 2.0 + 1.0) * size, 2.0)
		for i in of.size():
			var at := Vector2(ceili(ACROSS * size) * i, 0)
			var is_lit := has.has(of[i])
			_star(pen, at, size, EDGE)
			_star(pen, at, size * 0.88, GOLD if is_lit else GRAY)
			draw(pen, of[i], at + Vector2(0, 0.8) * size, 1.35 * size, INK if is_lit else FADED)
		_made[key] = pen.finish()["texture"]
	return _made[key]


static func _star(pen: Pen, at: Vector2, size: float, color: Color) -> void:
	var points: Array[Vector2] = []
	for i in 10:
		points.append(at + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (OUT if i % 2 == 0 else IN) * size)
	pen.poly(points, color)


## `by` is how many times the usual size.
static func draw(pen: Pen, part: JobRating.Part, at: Vector2, by: float, color: Color) -> void:
	match part:
		JobRating.Part.BED:
			pen.line(at + Vector2(-3.8, -2.2) * by, at + Vector2(-3.8, 3.0) * by, 1.1 * by, color)
			pen.line(at + Vector2(3.8, 0.4) * by, at + Vector2(3.8, 3.0) * by, 1.1 * by, color)
			pen.line(at + Vector2(-3.8, 1.2) * by, at + Vector2(3.8, 1.2) * by, 1.6 * by, color)
			pen.ellipse(at + Vector2(-1.9, -0.5) * by, Vector2(1.3, 0.9) * by, color)
		JobRating.Part.FOOD:
			pen.poly([at + Vector2(-3.8, -0.4) * by, at + Vector2(3.8, -0.4) * by, at + Vector2(2.4, 3.0) * by, at + Vector2(-2.4, 3.0) * by], color)
			for x: float in [-1.4, 1.4]:
				pen.line(at + Vector2(x, -3.6) * by, at + Vector2(x, -1.4) * by, 0.9 * by, color)
		JobRating.Part.FAITH:
			pen.line(at + Vector2(0, -4.0) * by, at + Vector2(0, 4.0) * by, 1.5 * by, color)
			pen.line(at + Vector2(-2.6, -1.4) * by, at + Vector2(2.6, -1.4) * by, 1.5 * by, color)
		JobRating.Part.COMPANY:
			pen.poly([at + Vector2(-2.8, -2.6) * by, at + Vector2(1.6, -2.6) * by, at + Vector2(1.6, 3.2) * by, at + Vector2(-2.8, 3.2) * by], color)
			pen.line(at + Vector2(1.6, -1.2) * by, at + Vector2(3.6, -1.2) * by, 1.0 * by, color)
			pen.line(at + Vector2(3.4, -1.2) * by, at + Vector2(3.4, 1.8) * by, 1.0 * by, color)
			pen.line(at + Vector2(1.6, 1.6) * by, at + Vector2(3.6, 1.6) * by, 1.0 * by, color)
