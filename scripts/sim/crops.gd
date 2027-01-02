extends RefCounted
## What can be grown, where people choose their own work (`sim.picks_work`). Any field takes any crop, and each has its
## season. Seed is a number, like copper: how many times SEED_CELLS of a farm there is enough for. Nobody carries it. Elsewhere there is
## only maize, as in farming.gd.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Crop := preload("res://scripts/sim/crop.gd")

enum Kind { MAIZE, PEAS, BEANS, WHEAT, TOBACCO }

## "sow" is each time of year for it, from one date to another. "harvest" is in barrels, from a field well hoed, in a
## normal year, on soil of 100. "hoeing" is a percentage of what maize takes. "soil" is what a harvest does to the
## ground, in points. "hardy" crops live through the frost. Tobacco is no good to eat: it is a number, `sim.leaf`, that ships
## buy. See exports.gd.
const KINDS := {
	Kind.MAIZE: {
		"title": "Corn field", "good": B.Good.CORN, "sow": [[Vector2i(4, 1), Vector2i(6, 30)]],
		"days": 100, "harvest": 60, "hoeing": 100, "soil": -24,
	},
	Kind.PEAS: {
		"title": "Pea field", "good": B.Good.VEGETABLES, "sow": [[Vector2i(3, 1), Vector2i(6, 15)], [Vector2i(8, 1), Vector2i(9, 10)]],
		"days": 48, "harvest": 12, "hoeing": 50, "soil": 4,
	},
	Kind.BEANS: {
		"title": "Bean field", "good": B.Good.VEGETABLES, "sow": [[Vector2i(4, 15), Vector2i(7, 15)]],
		"days": 80, "harvest": 24, "hoeing": 60, "soil": 8,
	},
	Kind.WHEAT: {
		"title": "Wheat field", "good": B.Good.WHEAT, "sow": [[Vector2i(9, 15), Vector2i(11, 30)]],
		"days": 260, "harvest": 38, "hoeing": 0, "soil": -14, "hardy": true,
	},
	Kind.TOBACCO: {
		"title": "Tobacco field", "good": B.Good.NONE, "sow": [[Vector2i(4, 1), Vector2i(6, 15)]],
		"days": 110, "harvest": 20, "hoeing": 140, "soil": -30,
	},
}
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const FROM_ENGLAND := {Kind.PEAS: 3, Kind.WHEAT: 2}  ## Fields' worth, that they land with.
const BY_SHIP := {Kind.PEAS: 1, Kind.WHEAT: 1}  ## With each ship.
const WITH_GROWER := {Kind.TOBACCO: 3}  ## What whoever can grow it brings,
const BY_SHIP_AFTER := {Kind.TOBACCO: 1}  ## and each ship from then on.
const SEED_BACK := 2  ## Times what was sown, from each harvest.
const SEED_CELLS := 32  ## Cells of a farm that one seed is enough for.
const PACE := 55  ## Percent of the day that someone gets to hoe, with walking, meals and the odd sick day.
const POOREST := 20  ## Soil never gets worse than this.
const AHEAD := 30  ## Days before its season that something can be chosen for a field.
const HANDS := B.FIELD_HANDS  ## Who sow it, for working out how long that takes.
const PICKS_IN := 2  ## Days that it takes to get in enough of it to be worth sowing.
const HILL_SLOPE := 2  ## Steps in one cell that can be dug into rows.
const HILL_CELLS := 6  ## Of a field, that slope: from here on it is dug in rows.
const HILL_HARVEST := 80  ## Percent of what the same field would give on gentle ground.


## The seed that comes ashore with them. Any seed corn already in the stores counts with it.
static func start(sim: Colony) -> void:
	sim.has_had_seed = true
	if sim.seeds.any(func(each: int) -> bool: return each > 0):
		return
	take_in(sim, FROM_ENGLAND)
	sim.casks = PublicHouse.CASKS_FROM_ENGLAND if PublicHouse.are_there(sim) else 0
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


static func is_food(kind: int) -> bool:
	return KINDS[kind]["good"] != B.Good.NONE


## What the player can know of. Nobody grows tobacco until somebody has shown them how.
static func known(sim: Colony) -> Array[int]:
	var found: Array[int] = []
	for kind: int in KINDS:
		if is_food(kind) or sim.seeds[kind] > 0 or Cards.has(sim, Cards.Card.GROWER):
			found.append(kind)
	return found


## How much seed it takes to sow all of a field.
static func seed_for(field: Building) -> int:
	return ceili(field.tended / float(SEED_CELLS)) if field.is_farm() else 1


## How many people it takes to keep the weeds down.
static func hands(kind: int, field: Building = null) -> int:
	if field != null and field.is_farm():
		return ceili(field.tended * int(KINDS[kind]["hoeing"]) / (B.CELLS_EACH * 100.0))
	return ceili(B.FIELD_HANDS * int(KINDS[kind]["hoeing"]) / float(PACE))


static func is_season(sim: Colony, kind: int) -> bool:
	return KINDS[kind]["sow"].any(func(each: Array) -> bool: return Calendar.is_between(sim.day(), each[0], each[1]))


## Whether a field could be sown now with what the player has chosen for it.
static func can_sow(sim: Colony, field: Building) -> bool:
	return field.crop.planned and is_season(sim, field.crop.kind) and sim.seeds[field.crop.kind] > 0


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
			return field.food() > 0 or can_sow(sim, field) or field.is_farm() and Farms.wants_digging(field)
		Crop.State.GROWING:
			return field.food() > 0 or field.crop.hoeing() > 0 or field.is_farm() and Farms.wants_digging(field)
	return true


## Why something can't be sown in a field next, or "" if it can and there would be a harvest.
static func problem(sim: Colony, field: Building, kind: int) -> String:
	if Hogs.in_farm(sim, field) != null:
		return "The hogs are in it"
	if spare_seed(sim, field, kind) <= 0:
		return "No seed" if sim.seeds[kind] == 0 else "The seed is for other fields"
	var digging := digging_left(sim, field)
	var left := days_left(sim, kind)
	var opens := Calendar.days_until(sim.day(), next_season(sim, kind))
	if left < digging:
		return "" if opens <= maxi(AHEAD, digging) else "Out of season" if left < 0 else "Too late: it can't be dug in time"
	if KINDS[kind].get("hardy", false):
		return ""
	var takes := digging + (ceili(Farms.sowing(field) / float(field.workers_full() * B.TICKS_PER_DAY)) if field.is_farm() else ceili(B.SOW_TICKS / float(HANDS * B.TICKS_PER_DAY))) + int(KINDS[kind]["days"]) + PICKS_IN
	return "" if takes < Calendar.days_until(sim.day(), B.FROST) else "" if opens <= AHEAD else "Too late: frost would kill it"


## Whether there is anything at all that a field could have next.
static func has_choice(sim: Colony, field: Building) -> bool:
	return KINDS.keys().any(func(kind: int) -> bool: return problem(sim, field, kind) == "")


## Fields that are dug and empty, with something they could have and nobody having said what.
static func undecided(sim: Colony) -> Array[Building]:
	if not sim.picks_work:
		return []
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.is_field() and each.done and not each.dismantling and each.crop.is_undecided() and each.food() == 0 and has_choice(sim, each)
	)


## What a sensible governor would sow to eat: the most of what there would be a harvest from now, or -1.
static func suggest(sim: Colony, field: Building) -> int:
	var best := -1
	for kind: int in KINDS:
		if is_food(kind) and problem(sim, field, kind) == "" and (best < 0 or KINDS[kind]["harvest"] > KINDS[best]["harvest"]):
			best = kind
	return best


## Barrels it would come to in a normal year, well hoed.
static func expected(field: Building, kind: int) -> int:
	if field.is_farm():
		var hills: int = B.BEANS_HARVEST if kind == Kind.MAIZE and field.fitted else 100
		return Farms.harvest(kind, field.worth) * field.crop.guarded(kind) / 100 * hills / 100 * field.crop.soil / 100
	return int(KINDS[kind]["harvest"]) * (HILL_HARVEST if field.crop.on_hill else 100) / 100 * field.crop.soil / 100


## Seed that no other field is waiting for.
static func spare_seed(sim: Colony, field: Building, kind: int) -> int:
	var spare := sim.seeds[kind]
	for each in sim.buildings:
		if each != field and each.is_field() and not each.dismantling and each.crop.state == Crop.State.NONE and each.crop.planned and each.crop.kind == kind:
			spare -= seed_for(each)
	return spare


## Days it would take a full crew to finish digging, or to have enough of a farm dug to be worth sowing.
static func digging_left(sim: Colony, field: Building) -> int:
	if field.is_farm():
		var barn := 0 if field.done else ceili(Construction.days_for(field, field.workers_full() * sim.work_speed / 100.0))
		return barn + (0 if Farms.dug(field).size() >= Farms.FEWEST else Farms.FEW_DUG)
	return 0 if field.done else ceili(Construction.days_for(field, field.workers_full() * sim.work_speed / 100.0))


## Gets a new field ready for something to be chosen for it.
static func lay_out(sim: Colony, field: Building) -> void:
	if field.is_farm():
		Farms.lay_out(sim, field)
		return
	_measure(sim, field)
	field.crop.natural = field.crop.soil
	field.crop.planned = false


static func _measure(sim: Colony, field: Building) -> void:
	if field.is_farm():
		return
	field.crop.on_hill = is_hillside(sim, field.rect())
	set_kind(field, field.crop.kind)


## Whether a field here would be dug in rows: much of it slopes, or some of it steeply.
static func is_hillside(sim: Colony, rect: Rect2i) -> bool:
	var sloping := WorldMap.cells_in(rect).filter(func(cell: Vector2i) -> bool: return sim.map.in_bounds(cell) and sim.map.slope_at(cell) > 0)
	return sloping.size() >= HILL_CELLS or not sloping.all(func(cell: Vector2i) -> bool: return sim.map.slope_at(cell) <= B.FIELD_SLOPE)


static func set_kind(field: Building, kind: int) -> void:
	field.crop.kind = kind
	if field.is_farm():
		if field.crop.state == Crop.State.NONE:
			field.crop.full = Farms.harvest(kind, field.worth)
		return
	field.crop.full = int(KINDS[kind]["harvest"]) * (HILL_HARVEST if field.crop.on_hill else 100) / 100


## What a field is to have next, or -1 for the ground to rest.
static func choose(sim: Colony, id: int, kind: int) -> String:
	var field := sim.building_by_id(id)
	if field == null or not field.is_field() or (kind >= 0 and not KINDS.has(kind)) or not sim.picks_work:
		return "Nothing can be sown there."
	if field.crop.state != Crop.State.NONE:
		return "Something is growing there already."
	var why_not := problem(sim, field, kind) if kind >= 0 else ""
	if why_not != "":
		return "%s." % why_not
	plan(field, kind)
	sim.revision += 1
	Choosing.look_round(sim)
	return ""


static func plan(field: Building, kind: int) -> void:
	field.crop.planned = kind >= 0
	field.crop.fallow = kind < 0
	if kind >= 0:
		set_kind(field, kind)


## Nothing is sown again until the player says what.
static func clear(field: Building) -> void:
	field.sown = {}
	field.crop.planned = false
	field.crop.fallow = false


## The last of it is in: there is seed for more, and the ground is the better or the worse for it.
static func harvested(sim: Colony, field: Building) -> void:
	sim.seeds[field.crop.kind] += SEED_BACK * maxi(1, field.crop.seed)
	field.crop.soil = soil_after(field.crop, field.crop.kind)
	clear(field)


## What a harvest leaves of the soil. Peas and beans mend what other crops took, and no more.
static func soil_after(crop: Crop, kind: int) -> int:
	return clampi(crop.soil + int(KINDS[kind]["soil"]), mini(POOREST, crop.natural), crop.natural)


## A whole year with nothing sown makes ground as good as it was at first. Less does nothing for it. What can't be sown in time any more is given up.
static func _rest(sim: Colony, field: Building) -> void:
	var crop := field.crop
	if crop.state != Crop.State.NONE:
		return
	crop.rested = crop.rested + 1 if crop.fallow and crop.soil < crop.natural else 0
	if crop.rested >= B.SOIL_RESTS:
		crop.rested = 0
		crop.soil = crop.natural
		clear(field)
		sim.tell({"kind": "rested"}, field)
		sim.revision += 1
	if crop.planned and days_left(sim, crop.kind) < 0 and Calendar.days_until(sim.day(), next_season(sim, crop.kind)) > AHEAD:
		clear(field)
		sim.tell({"kind": "sow_missed", "crop": crop.kind, "fields": 1}, field)
		sim.revision += 1


## Says when something can be sown again, if there is a field to put it in.
static func new_day(sim: Colony) -> void:
	Farms.new_day(sim)
	for field in sim.buildings:
		if field.is_field():
			_rest(sim, field)
	var empty := sim.buildings.filter(func(each: Building) -> bool:
		return each.is_field() and each.done and not each.dismantling and each.crop.is_undecided()
	)
	if empty.is_empty():
		return
	for kind: int in KINDS:
		if sim.seeds[kind] > 0 and KINDS[kind]["sow"].any(func(each: Array) -> bool: return Calendar.is_on(sim.day(), each[0])):
			sim.tell({"kind": "sow", "crop": kind, "fields": empty.size()}, empty[0])
