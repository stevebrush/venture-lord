extends RefCounted
## Games kept on disk: one that the player saves, and one the game saves by itself
## at the start of each month. Each file has two lines, a short description and
## then everything in the sim.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")

const SAVED := "saved"
const AUTO := "autosave"


## The one kept at the start of each season of a chapter: see chapter.gd.
static func of_season(season: int) -> String:
	return "season_%d" % season


## Tests keep theirs somewhere else, so they can't touch the player's.
static var folder := "user://saves"


## Returns whether it worked.
static func write(slot: String, sim: Colony) -> bool:
	DirAccess.make_dir_recursive_absolute(folder)
	# Written beside the old one first, so a failure can't lose both.
	var part := _path(slot) + ".part"
	var file := FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		return false
	file.store_line(JSON.stringify({
		"version": Colony.SAVE_VERSION, "colony": str(sim.rng.seed), "day": sim.day(),
		"people": sim.settlers.size(),
	}))
	file.store_line(sim.to_json())
	var worked := file.get_error() == OK
	file.close()
	return worked and DirAccess.rename_absolute(part, _path(slot)) == OK


## What a saved game is, without loading it all, or {} if there isn't one. Has
## "colony", "text" and "fits", which is false if this version can't load it.
static func describe(slot: String) -> Dictionary:
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null:
		return {}
	var about: Variant = JSON.parse_string(file.get_line())
	if about is not Dictionary or not about.has_all(["version", "colony", "day", "people"]):
		return {}
	var count := int(about["people"])
	return {
		"colony": about["colony"],
		"text": "%s, %s" % [Calendar.text(int(about["day"])), "1 person" if count == 1 else "%d people" % count],
		"fits": int(about["version"]) == Colony.SAVE_VERSION,
	}


## The whole game, for Colony.from_dict(), or {} if it can't be read.
static func read(slot: String) -> Dictionary:
	var about := describe(slot)
	if about.is_empty() or not about["fits"]:
		return {}
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	file.get_line()
	var game: Variant = JSON.parse_string(file.get_line())
	return game if game is Dictionary else {}


static func _path(slot: String) -> String:
	return "%s/%s.json" % [folder, slot]
