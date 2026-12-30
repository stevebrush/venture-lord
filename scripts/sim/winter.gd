extends RefCounted
## Hard frosts, snow, and the fires that keep people warm at home.
##
## From November to March every bunkhouse and house with people in it burns wood, and twice
## as much in a hard frost. The people who live there fetch it themselves, from whatever
## lumber isn't set aside for building. A home without it is as cold as a tent.
##
## In the depth of winter it snows instead of raining. Snow lies until it thaws, and people
## walk slowly in it. Each winter has a few hard frosts of some days, which begin with snow.
## When they come is settled by the map's seed, so nothing about them has to be saved.

const Tally := preload("res://scripts/sim/tally.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Food := preload("res://scripts/sim/food.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")


# --- Frost and snow -----------------------------------------------------------


## Whether it is a day of hard frost.
static func is_frost(sim: Colony) -> bool:
	if sim.weather.hold != Weather.Hold.NONE:
		return sim.weather.hold == Weather.Hold.FROST
	return _is_in_a_frost(sim, sim.day())


static func _is_in_a_frost(sim: Colony, day: int) -> bool:
	if _month(day) not in B.SNOWS_IN:
		return false
	return frosts(sim, day).any(func(each: Vector2i) -> bool: return day >= each.x and day < each.y)


## The hard frosts of the winter that `day` is in: the day each begins, and the day it is over.
static func frosts(sim: Colony, day: int) -> Array[Vector2i]:
	var date := Calendar.date(day)
	var first := day - _days_into_winter(date)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([sim.rng.seed, "frosts", first])
	var found: Array[Vector2i] = []
	var from := first + dice.randi_range(B.FROST_GAP.x / 2, B.FROST_GAP.y / 2)
	while _month(from) in B.SNOWS_IN:
		var until := from + dice.randi_range(B.FROST_DAYS.x, B.FROST_DAYS.y)
		found.append(Vector2i(from, until))
		from = until + dice.randi_range(B.FROST_GAP.x, B.FROST_GAP.y)
	return found


## Days since the first of December.
static func _days_into_winter(date: Dictionary) -> int:
	var days: int = date["day"] - 1
	var month: int = date["month"]
	while month != 12:
		month = 12 if month == 1 else month - 1
		days += Calendar.days_in_month(month, date["year"])
	return days


static func _month(day: int) -> int:
	return Calendar.date(day)["month"]


## Whether what falls is snow, and not rain.
static func is_snowing(sim: Colony) -> bool:
	return sim.weather.raining and (_month(sim.day()) in B.SNOWS_IN or is_frost(sim))


## Whether snow lies deep enough to slow people down.
static func is_deep(sim: Colony) -> bool:
	return sim.weather.snow >= B.SNOW_DEEP / 2


## Every tick.
static func update(sim: Colony) -> void:
	if sim.tick_count % B.TICKS_PER_DAY == 0:
		_new_day(sim)
	if sim.weather.raining and is_snowing(sim):
		sim.weather.snow = mini(B.SNOW_DEEP, sim.weather.snow + B.SNOW_FALLS)
	elif sim.weather.snow > 0 and not is_frost(sim):
		sim.weather.snow -= 1


static func _new_day(sim: Colony) -> void:
	var is_now := is_frost(sim)
	if sim.weather.hold == Weather.Hold.NONE and is_now and not _is_in_a_frost(sim, sim.day() - 1):
		sim.weather.raining = true
		sim.weather.ticks_left = B.FROST_SNOWS * B.TICKS_PER_DAY
		sim.tell({"kind": "hard_frost", "exposed": exposed(sim)})
	if sim.needs_off:
		return
	for home in sim.buildings:
		_burn(sim, home, is_now)


# --- Fires at home --------------------------------------------------------------


## What a home burns in a day, in hundredths of a load, if anyone lives there.
## Clapboard on its walls keeps the warmth in.
static func burns(home: Building, day: int, is_hard := false) -> int:
	var burned: int = B.HEARTH[_month(day) - 1] * int(home.def().get("hearth", 0)) / 100
	if home.bricked:
		burned = burned * B.BRICK_BURNS / 100
	elif home.boarded:
		burned = burned * B.BOARDED_BURNS / 100
	return burned * B.FROST_BURNS / 100 if is_hard else burned


static func is_lived_in(sim: Colony, home: Building) -> bool:
	return not sim.residents_of(home.id).is_empty()


static func _burn(sim: Colony, home: Building, is_hard: bool) -> void:
	home.is_cold = false
	if not home.done or not home.def().has("hearth"):
		return
	var wanted := burns(home, sim.day(), is_hard)
	if wanted == 0 or not is_lived_in(sim, home):
		return
	if home.broken:  # The wind comes in, and no fire can keep up with it.
		home.is_cold = true
		return
	while home.embers < wanted and home.amount(B.Good.TIMBER) > 0:
		home.add(B.Good.TIMBER, -1)
		Tally.add(home, Tally.What.WOOD)
		home.embers += 100
	if home.embers < wanted:
		home.is_cold = true
		return
	home.embers -= wanted


## How many people sleep without a roof, or without a fire under it. A hard frost can sicken
## any of them overnight, and most often kills those it does. See Health.
static func exposed(sim: Colony) -> int:
	var cold_homes := {0: true}
	for home in sim.buildings:
		if home.is_cold:
			cold_homes[home.id] = true
	return sim.settlers.filter(func(each: Settler) -> bool: return each.site >= 0 and cold_homes.has(each.home)).size()


## The most loads of wood that people keep by them at a home.
static func woodpile(home: Building) -> int:
	return maxi(B.LOAD[B.Good.TIMBER] * 2, B.WOODPILE * int(home.def().get("hearth", 0)) / 100)


## How many days the wood at a home will last, as the weather is now.
static func days_left(sim: Colony, home: Building) -> int:
	var today := burns(home, sim.day(), is_frost(sim))
	return (home.amount(B.Good.TIMBER) * 100 + home.embers) / today if today > 0 else 0


## Whether it is the time of year to keep a woodpile.
static func is_season(sim: Colony) -> bool:
	return Calendar.is_in_season(sim.day(), B.HEARTH_FROM, B.HEARTH_UNTIL)


## Sends someone who has nothing in hand for wood for their home, if it is running low. Those
## with work only go from close by, unless there is next to none left.
static func fetch_wood(sim: Colony, settler: Settler) -> bool:
	if settler.home == 0 or settler.site < 0 or settler.sick > 0 or settler.refuses or not is_season(sim) or sim.needs_off:
		return false
	var home := sim.building_by_id(settler.home)
	if not home.def().has("hearth"):  # A homestead sees to its own.
		return false
	var have := home.amount(B.Good.TIMBER)
	var most := woodpile(home)
	if have > most - B.LOAD[B.Good.TIMBER]:
		return false
	if settler.site > 0:
		var site := sim.building_by_id(settler.site)
		var is_urgent := have * 100 < burns(home, sim.day(), true) * B.HEARTH_LOW
		if Worship.rests_from(sim, site) or (not is_urgent and WorldMap.distance(settler.cell(), home.cell) > B.LOFT_WALK):
			return false
	var claims := Claims.of(sim)
	have += claims.inbound.get(Vector2i(home.id, B.Good.TIMBER), 0)
	return have <= most - B.LOAD[B.Good.TIMBER] and Kitchens.fetch_wood(sim, settler, claims, home)


## Loads that the homes there are now will burn over the next so many days, with no frost,
## less what lies at them already.
static func will_need(sim: Colony, days: int) -> int:
	var total := 0
	var there := 0
	for home in sim.buildings:
		if home.done and home.def().has("hearth") and is_lived_in(sim, home):
			there += home.amount(B.Good.TIMBER)
			for day in range(sim.day(), sim.day() + days):
				total += burns(home, day)
	return maxi(0, ceili(total / 100.0) - there)


## The same until spring, or 0 outside the season. It counts from B.HEARTH_TOLD, in time to
## lay some in.
static func until_spring(sim: Colony) -> int:
	if not Calendar.is_in_season(sim.day(), B.HEARTH_TOLD, B.HEARTH_UNTIL):
		return 0
	return will_need(sim, Calendar.days_until(sim.day(), B.HEARTH_UNTIL))


## Loads worth having by, from B.LAYS_IN on, where people choose their own work: what the homes and the cooks burn
## until spring, and something for the frosts. For the rest of the year only what the cooks burn in a month.
static func worth_keeping(sim: Colony) -> int:
	return sim.once(&"wood_worth_keeping", func() -> int: return _worth_keeping(sim))


static func _worth_keeping(sim: Colony) -> int:
	var a_day := Food.eaten_a_day(sim) / maxi(1, Kitchens.barrel_lasts(sim)) / B.BARRELS_PER_LOAD  # For the cooks.
	if not Calendar.is_in_season(sim.day(), B.LAYS_IN, B.HEARTH_UNTIL):
		return ceili(a_day * 30)
	var left := Calendar.days_until(sim.day(), B.HEARTH_UNTIL)
	var homes := sim.buildings.filter(func(each: Building) -> bool: return each.done and each.def().has("hearth") and is_lived_in(sim, each))
	var total := 0
	var day := sim.day()
	while day < sim.day() + left:  # A month at a time, as every day of one is alike.
		var date := Calendar.date(day)
		var days := mini(Calendar.days_in_month(date["month"], date["year"]) - int(date["day"]) + 1, sim.day() + left - day)
		for home: Building in homes:
			total += burns(home, day) * days
		day += days
	return ceili(a_day * left + total * B.FROST_SPARE / 10000.0)


## Whether there is too little wood for the weeks ahead.
static func is_short(sim: Colony) -> bool:
	if not Calendar.is_in_season(sim.day(), B.HEARTH_TOLD, B.HEARTH_UNTIL):
		return false
	var ahead := mini(B.HEARTH_AHEAD, Calendar.days_until(sim.day(), B.HEARTH_UNTIL))
	return maxi(0, Construction.lumber_to_spare(sim)) < will_need(sim, ahead)


## Whether a home is cold because there is no wood for it, which only the governor can mend.
static func needs_wood(sim: Colony, home: Building) -> bool:
	return home.is_cold and Construction.lumber_to_spare(sim) <= 0
