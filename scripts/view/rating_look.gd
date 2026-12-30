extends RefCounted
## How the rating of a place to work at is shown: a picture for each of four things,
## green for what is near and gray for what isn't, and a word for how many there are. The player reads "location", as "rating" sounded like how well a building works.
## See job_rating.gd.

const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")

const NAMES := {JobRating.Part.BED: "bed", JobRating.Part.FOOD: "food", JobRating.Part.FAITH: "church", JobRating.Part.COMPANY: "public house"}
const WORTH: Array[String] = ["Remote", "Poor", "Fair", "Good", "Prime"]  ## By how many of the four are near.
const BIG := 0.9
const IN_WINDOW := 1.0  ## Those in the window for finding a place, and
const SMALL := 0.62  ## in a row of another.
const ACROSS := 31.0  ## From one picture to the next.
const OUT := 14.0  ## From the middle of one to its edge.
## Why a place has no use for anyone now.
const NOT_NEEDED := {Defs.Job.PINS: "Nobody plays in winter", Defs.Job.NURSE: "Nobody is sick", Defs.Job.MEND: "Nothing needs looking over"}

static var _made: Dictionary[Array, Texture2D] = {}


## The row for a building's window: what is near, and what is missing.
static func row(sim: Colony, building: Building) -> Dictionary:
	var has := JobRating.parts_for(sim, building)
	var soon := JobRating.parts_for(sim, building, true).size()
	var then := ". %s once what is being built nearby is done" % WORTH[soon] if soon > has.size() else ""
	return {"heading": "Location", "picture": icons(has, JobRating.Part.values(), SMALL), "text": words(has) + then}


## For a homestead, whose couple wants only one of the four.
static func church_row(has_one: bool) -> Dictionary:
	var has: Array = [JobRating.Part.FAITH] if has_one else []
	return {"heading": "Church", "picture": icons(has, [JobRating.Part.FAITH], SMALL), "text": "Near enough to walk to on Sundays" if has_one else "None nearby. With one they would send twice as much"}


static func words(has: Array[JobRating.Part]) -> String:
	if has.size() == NAMES.size():
		return WORTH[has.size()]
	return "%s. No %s nearby" % [WORTH[has.size()], missing(has)]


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
		Choosing.Held.NOT_NEEDED:
			return "You gave your word to fell no trees" if building.job() == Defs.Job.FELL and Patience.spares_the_woods(sim) else "There is lumber enough" if building.job() == Defs.Job.FELL else ("There is tar enough" if Exports.has_enough(sim) else "No stumps in reach") if building.job() == Defs.Job.TAR else NOT_NEEDED.get(building.job(), "There are no hogs to mind")
		Choosing.Held.FAR:
			return "Nobody comes to so remote a place. Build a cook fire near it"
		Choosing.Held.OFF:
			return "%d are between shifts, and may come" % Shifts.idle_and_off(sim).y
		Choosing.Held.BUSY:
			return "Everyone is at urgent work" if Choosing.comes_first(building) else "Everyone is at better places, or urgent work"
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
		Defs.Job.FELL:
			return "Lumber is low"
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


## A round picture for each of `of`, green with those that a place `has` and gray without.
static func icons(has: Array, of: Array, size: float) -> Texture2D:
	var key := [has.duplicate(), of.duplicate(), size]
	if not _made.has(key):
		var across := ceili(ACROSS * size)
		var pen := Pen.new(Vector2i(across * of.size() + 2, ceili(ACROSS * size)), Vector2(ACROSS / 2.0 + 1.0, ACROSS / 2.0) * size, 2.0)
		for i in of.size():
			disc(pen, of[i], Vector2(across * i, 0), size, Palette.GOOD_SIGN if has.has(of[i]) else Palette.MISSING_SIGN)
		_made[key] = pen.finish()["texture"]
	return _made[key]


## For a button that shows one of them on the map. It says nothing of how things are, so it is blue.
static func button_icon(part: JobRating.Part) -> Texture2D:
	if not _made.has(["button", part]):
		var pen := Pen.new(Vector2i(33, 31), Vector2(16.5, 15.5), 2.0)
		disc(pen, part, Vector2.ZERO, 1.0, Palette.NEWS_SIGN)
		_made[["button", part]] = pen.finish()["texture"]
	return _made[["button", part]]


## The same for all four together: a place marked on a map.
static func all_icon() -> Texture2D:
	if not _made.has(["all"]):
		var pen := Pen.new(Vector2i(33, 31), Vector2(16.5, 15.5), 2.0)
		pen.ellipse(Vector2.ZERO, Vector2.ONE * OUT, Palette.NEWS_SIGN)
		pen.ellipse(Vector2(0, -2.4), Vector2(5.6, 5.6), Palette.ON_SIGN)
		pen.poly([Vector2(-5.0, 0.2), Vector2(5.0, 0.2), Vector2(0, 9.0)], Palette.ON_SIGN)
		pen.ellipse(Vector2(0, -2.4), Vector2(2.2, 2.2), Palette.NEWS_SIGN)
		_made[["all"]] = pen.finish()["texture"]
	return _made[["all"]]


## The face of somebody who is sick.
static func sick_icon() -> Texture2D:
	if not _made.has(["sick"]):
		var pen := Pen.new(Vector2i(33, 31), Vector2(16.5, 15.5), 2.0)
		pen.ellipse(Vector2.ZERO, Vector2.ONE * OUT, Palette.NEWS_SIGN)
		draw_sick(pen, Palette.NEWS_SIGN)
		_made[["sick"]] = pen.finish()["texture"]
	return _made[["sick"]]


static func draw_sick(pen: Pen, ground: Color) -> void:
	pen.ellipse(Vector2.ZERO, Vector2(8.8, 8.8), Palette.ON_SIGN)
	for side: float in [-1.0, 1.0]:
		var eye := Vector2(side * 3.6, -2.2)
		pen.line(eye - Vector2(1.7, 1.7), eye + Vector2(1.7, 1.7), 1.3, ground)
		pen.line(eye + Vector2(1.7, -1.7), eye + Vector2(-1.7, 1.7), 1.3, ground)
	for i in 4:
		var way := 1.0 if i % 2 == 0 else -1.0
		pen.line(Vector2(-4.8 + i * 2.4, 4.4 + way), Vector2(-2.4 + i * 2.4, 4.4 - way), 1.4, ground)


static func disc(pen: Pen, part: JobRating.Part, at: Vector2, size: float, ground: Color) -> void:
	pen.ellipse(at, Vector2.ONE * OUT * size, ground)
	draw(pen, part, at, 2.0 * size, Palette.ON_SIGN, ground)


## `by` is how many times the usual size, and `ground` the color that it is drawn on.
static func draw(pen: Pen, part: JobRating.Part, at: Vector2, by: float, color: Color, ground: Color) -> void:
	match part:
		JobRating.Part.BED:
			pen.line(at + Vector2(-3.8, -2.2) * by, at + Vector2(-3.8, 3.0) * by, 1.1 * by, color)
			pen.line(at + Vector2(3.8, 0.4) * by, at + Vector2(3.8, 3.0) * by, 1.1 * by, color)
			pen.line(at + Vector2(-3.8, 1.2) * by, at + Vector2(3.8, 1.2) * by, 1.6 * by, color)
			pen.ellipse(at + Vector2(-1.9, -0.5) * by, Vector2(1.3, 0.9) * by, color)
		JobRating.Part.FOOD:  # A loaf, with cuts across its crust.
			for x: float in [-2.5, 0.0, 2.5]:
				pen.ellipse(at + Vector2(x, -0.7 if x == 0.0 else -0.3) * by, Vector2(2.1, 2.2) * by, color)
			pen.poly([at + Vector2(-4.3, -0.4) * by, at + Vector2(4.3, -0.4) * by, at + Vector2(3.8, 2.9) * by, at + Vector2(-3.8, 2.9) * by], color)
			for x: float in [-2.3, 0.0, 2.3]:
				pen.line(at + Vector2(x + 0.6, -1.7) * by, at + Vector2(x - 0.6, 0.7) * by, 0.6 * by, ground)
		JobRating.Part.FAITH:
			pen.line(at + Vector2(0, -4.0) * by, at + Vector2(0, 4.0) * by, 1.5 * by, color)
			pen.line(at + Vector2(-2.6, -1.4) * by, at + Vector2(2.6, -1.4) * by, 1.5 * by, color)
		JobRating.Part.COMPANY:
			pen.poly([at + Vector2(-2.8, -2.6) * by, at + Vector2(1.6, -2.6) * by, at + Vector2(1.6, 3.2) * by, at + Vector2(-2.8, 3.2) * by], color)
			pen.line(at + Vector2(1.6, -1.2) * by, at + Vector2(3.6, -1.2) * by, 1.0 * by, color)
			pen.line(at + Vector2(3.4, -1.2) * by, at + Vector2(3.4, 1.8) * by, 1.0 * by, color)
			pen.line(at + Vector2(1.6, 1.6) * by, at + Vector2(3.6, 1.6) * by, 1.0 * by, color)
