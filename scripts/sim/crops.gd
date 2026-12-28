extends RefCounted
## What can be grown, where people choose their own work (`sim.picks_work`). Any field takes any crop, and each has its
## season. Seed is a number, like copper: how many fields there is enough for. Nobody carries it. Elsewhere there is
## only maize, as in farming.gd.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Crop := preload("res://scripts/sim/crop.gd")

enum Kind { MAIZE, PEAS, BEANS, WHEAT }

## "sow" is each time of year for it, from one date to another. "harvest" is in barrels, from a field well hoed, in a
## normal year, on soil of 100. "hoeing" is a percentage of what maize takes. "soil" is what a harvest does to the
## ground, in points. "hardy" crops live through the frost.
const KINDS := {
	Kind.MAIZE: {
		"title": "Corn field", "good": B.Good.CORN, "sow": [[Vector2i(4, 1), Vector2i(6, 30)]],
		"days": 100, "harvest": 60, "hoeing": 100, "soil": -14,
	},
	Kind.PEAS: {
		"title": "Pea field", "good": B.Good.VEGETABLES, "sow": [[Vector2i(3, 1), Vector2i(6, 15)], [Vector2i(8, 1), Vector2i(9, 10)]],
		"days": 48, "harvest": 32, "hoeing": 50, "soil": 4,
	},
	Kind.BEANS: {
		"title": "Bean field", "good": B.Good.VEGETABLES, "sow": [[Vector2i(4, 15), Vector2i(7, 15)]],
		"days": 80, "harvest": 46, "hoeing": 60, "soil": 14,
	},
	Kind.WHEAT: {
		"title": "Wheat field", "good": B.Good.WHEAT, "sow": [[Vector2i(9, 15), Vector2i(11, 30)]],
		"days": 260, "harvest": 50, "hoeing": 0, "soil": -7, "hardy": true,
	},
}
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const FROM_ENGLAND := {Kind.PEAS: 3, Kind.WHEAT: 2}  ## Fields' worth, that they land with.
const BY_SHIP := {Kind.PEAS: 2, Kind.WHEAT: 2}  ## With each ship.
const SEED_BACK := 2  ## Fields' worth from each harvest: to sow it again, and another.
const POOREST := 30  ## Soil never gets worse than this,
const RICHEST := B.SOIL_DARK  ## nor better.
const HILL_SLOPE := 2  ## Steps in one cell that can be dug into rows.
const HILL_CELLS := 6  ## Of a field, that slope: from here on it is dug in rows.
const HILL_HARVEST := 80  ## Percent of what the same field would give on gentle ground.


## The seed that comes ashore with them. Any seed corn already in the stores counts with it.
static func start(sim: Colony) -> void:
	sim.has_had_seed = true
	if sim.seeds.any(func(each: int) -> bool: return each > 0):
		return
	take_in(sim, FROM_ENGLAND)
	sim.casks = PublicHouse.CASKS_FROM_ENGLAND
	for building in sim.buildings:
		if building.amount(B.Good.SEED) > 0:
			from_neighbors(sim, building.amount(B.Good.SEED))
			building.add(B.Good.SEED, -building.amount(B.Good.SEED))
		if building.is_field():
			_measure(sim, building)


static func take_in(sim: Colony, seeds: Dictionary) -> void:
	for kind: int in seeds:
		sim.seeds[kind] += seeds[kind]
	sim.revision += 1


## The neighbors grow beans and squash among their corn, and sell the seed of them all together.
static func from_neighbors(sim: Colony, count: int) -> void:
	take_in(sim, {Kind.MAIZE: count, Kind.BEANS: count})


static func is_season(sim: Colony, kind: int) -> bool:
	return KINDS[kind]["sow"].any(func(each: Array) -> bool: return Calendar.is_between(sim.day(), each[0], each[1]))


## Whether a field could be sown now with what the player has chosen for it.
static func can_sow(sim: Colony, field: Building) -> bool:
	return is_season(sim, field.crop.kind) and sim.seeds[field.crop.kind] > 0


## Days left to sow it, if it is the season, or else less than 0.
static func days_left(sim: Colony, kind: int) -> int:
	for each: Array in KINDS[kind]["sow"]:
		if Calendar.is_between(sim.day(), each[0], each[1]):
			return Calendar.days_until(sim.day(), each[1])
	return -1


## The next day that it can be sown, as (month, day).
static func next_season(sim: Colony, kind: int) -> Vector2i:
	var starts: Array = KINDS[kind]["sow"].map(func(each: Array) -> Vector2i: return each[0])
	starts.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return Calendar.days_until(sim.day(), a) < Calendar.days_until(sim.day(), b))
	return starts[0]


## Whether there is anything for people to do in a field.
static func wants_people(sim: Colony, field: Building) -> bool:
	match field.crop.state:
		Crop.State.NONE:
			return field.food() > 0 or can_sow(sim, field)
		Crop.State.GROWING:
			return field.food() > 0 or field.crop.hoeing() > 0
	return true


## What people would sow here if nobody told them: what can be dug and sown in time now, the biggest harvest first, or
## else what has the soonest season. What there is no seed for comes last.
static func suggest(sim: Colony, field: Building) -> int:
	var digging := digging_left(sim, field)
	var best := 0
	var best_points := -INF
	for kind: int in KINDS:
		var points := 0.0 if sim.seeds[kind] > fields_waiting(sim, kind) else -10000.0
		if days_left(sim, kind) >= digging:
			points += 1000.0 + KINDS[kind]["harvest"]
		else:
			points -= Calendar.days_until(sim.day() + 1, next_season(sim, kind))
		if points > best_points:
			best = kind
			best_points = points
	return best


## Fields that are to have it next, and so have a claim on the seed.
static func fields_waiting(sim: Colony, kind: int) -> int:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.is_field() and not each.dismantling and each.crop.state == Crop.State.NONE and each.crop.kind == kind
	).size()


## Days it would take a full crew to finish digging.
static func digging_left(sim: Colony, field: Building) -> int:
	return 0 if field.done else ceili(Construction.days_for(field, field.workers_full() * sim.work_speed / 100.0))


## Gets a new field ready for something to be chosen for it.
static func lay_out(sim: Colony, field: Building) -> void:
	_measure(sim, field)
	set_kind(field, suggest(sim, field))


static func _measure(sim: Colony, field: Building) -> void:
	field.crop.on_hill = is_hillside(sim, field.rect())
	set_kind(field, field.crop.kind)


## Whether a field here would be dug in rows: much of it slopes, or some of it steeply.
static func is_hillside(sim: Colony, rect: Rect2i) -> bool:
	var sloping := WorldMap.cells_in(rect).filter(func(cell: Vector2i) -> bool: return sim.map.in_bounds(cell) and sim.map.slope_at(cell) > 0)
	return sloping.size() >= HILL_CELLS or not sloping.all(func(cell: Vector2i) -> bool: return sim.map.slope_at(cell) <= B.FIELD_SLOPE)


static func set_kind(field: Building, kind: int) -> void:
	field.crop.kind = kind
	field.crop.full = int(KINDS[kind]["harvest"]) * (HILL_HARVEST if field.crop.on_hill else 100) / 100


static func choose(sim: Colony, id: int, kind: int) -> String:
	var field := sim.building_by_id(id)
	if field == null or not field.is_field() or not KINDS.has(kind) or not sim.picks_work:
		return "Nothing can be sown there."
	if field.crop.state != Crop.State.NONE:
		return "Something is growing there already."
	set_kind(field, kind)
	sim.revision += 1
	return ""


## The last of it is in: there is seed for more, and the ground is the better or the worse for it.
static func harvested(sim: Colony, field: Building) -> void:
	sim.seeds[field.crop.kind] += SEED_BACK
	field.crop.soil = clampi(field.crop.soil + int(KINDS[field.crop.kind]["soil"]), POOREST, RICHEST)


## Says when something can be sown again, if there is a field to put it in.
static func new_day(sim: Colony) -> void:
	var empty := sim.buildings.filter(func(each: Building) -> bool:
		return each.is_field() and each.done and not each.dismantling and each.crop.state == Crop.State.NONE
	).size()
	if empty == 0:
		return
	for kind: int in KINDS:
		if sim.seeds[kind] > 0 and KINDS[kind]["sow"].any(func(each: Array) -> bool: return Calendar.is_on(sim.day(), each[0])):
			sim.tell({"kind": "sow", "crop": kind, "fields": empty})
