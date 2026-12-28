extends RefCounted
## How the rating of a place to work at is shown: four small pictures, gray for what isn't near, and a few words.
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
const ACROSS := 13.0  ## From one picture to the next.
const LIT := Color(0.36, 0.52, 0.22)
const GRAY := Color(0.72, 0.66, 0.54)
const PAPER := Color(0.97, 0.93, 0.80)

static var _made: Dictionary[int, Texture2D] = {}


## The row for a building's window: what is near, and what is missing.
static func row(sim: Colony, building: Building) -> Dictionary:
	var has := JobRating.parts_for(sim, building)
	var soon := JobRating.parts_for(sim, building, true).size()
	var then := ". %d once what is being built nearby is done" % soon if soon > has.size() else ""
	return {"heading": "Rating", "picture": picture(has), "text": words(has) + then}


## For a homestead, whose couple wants only one of the four.
static func church_row(has_one: bool) -> Dictionary:
	var pen := Pen.new(Vector2i(13, 13), Vector2(6.5, 6.5), 2.0)
	pen.ellipse(Vector2.ZERO, Vector2(6.0, 6.0), LIT if has_one else GRAY)
	draw(pen, JobRating.Part.FAITH, Vector2.ZERO)
	return {"heading": "Church", "picture": pen.finish()["texture"], "text": "Near enough to walk to on Sundays" if has_one else "None nearby. With one they would send twice as much"}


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
			return "You gave your word to fell no trees" if building.job() == Defs.Job.FELL and Patience.spares_the_woods(sim) else "There is lumber enough" if building.job() == Defs.Job.FELL else "There are no hogs to mind"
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


static func picture(has: Array[JobRating.Part]) -> Texture2D:
	var key := 0
	for part in has:
		key |= 1 << part
	if not _made.has(key):
		var pen := Pen.new(Vector2i(int(ACROSS) * 4, 13), Vector2(ACROSS / 2.0, 6.5), 2.0)
		for part: JobRating.Part in NAMES:
			pen.ellipse(Vector2(ACROSS * part, 0), Vector2(6.0, 6.0), LIT if has.has(part) else GRAY)
			draw(pen, part, Vector2(ACROSS * part, 0))
		_made[key] = pen.finish()["texture"]
	return _made[key]


## `by` is how many times the usual size.
static func draw(pen: Pen, part: JobRating.Part, at: Vector2, by := 1.0) -> void:
	match part:
		JobRating.Part.BED:
			pen.line(at + Vector2(-3.8, -2.2) * by, at + Vector2(-3.8, 3.0) * by, 1.1 * by, PAPER)
			pen.line(at + Vector2(3.8, 0.4) * by, at + Vector2(3.8, 3.0) * by, 1.1 * by, PAPER)
			pen.line(at + Vector2(-3.8, 1.2) * by, at + Vector2(3.8, 1.2) * by, 1.6 * by, PAPER)
			pen.ellipse(at + Vector2(-1.9, -0.5) * by, Vector2(1.3, 0.9) * by, PAPER)
		JobRating.Part.FOOD:
			pen.poly([at + Vector2(-3.8, -0.4) * by, at + Vector2(3.8, -0.4) * by, at + Vector2(2.4, 3.0) * by, at + Vector2(-2.4, 3.0) * by], PAPER)
			for x: float in [-1.4, 1.4]:
				pen.line(at + Vector2(x, -3.6) * by, at + Vector2(x, -1.4) * by, 0.9 * by, PAPER)
		JobRating.Part.FAITH:
			pen.line(at + Vector2(0, -4.0) * by, at + Vector2(0, 4.0) * by, 1.5 * by, PAPER)
			pen.line(at + Vector2(-2.6, -1.4) * by, at + Vector2(2.6, -1.4) * by, 1.5 * by, PAPER)
		JobRating.Part.COMPANY:
			pen.poly([at + Vector2(-2.8, -2.6) * by, at + Vector2(1.6, -2.6) * by, at + Vector2(1.6, 3.2) * by, at + Vector2(-2.8, 3.2) * by], PAPER)
			pen.line(at + Vector2(1.6, -1.2) * by, at + Vector2(3.6, -1.2) * by, 1.0 * by, PAPER)
			pen.line(at + Vector2(3.4, -1.2) * by, at + Vector2(3.4, 1.8) * by, 1.0 * by, PAPER)
			pen.line(at + Vector2(1.6, 1.6) * by, at + Vector2(3.6, 1.6) * by, 1.0 * by, PAPER)
