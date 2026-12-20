extends RefCounted
## The whole colony as plain data, moved forward one fixed tick at a time.
##
## The same seed and the same commands always give the same result. Nothing here
## knows how the game is drawn. The view reads this state and changes it only
## through apply_command().
##
## A building is paid for when it is started: the lumber it costs is set aside, and
## nobody else can use it. What can be built grows with what the colony has done.
##
## People are sent to a building site and stay until its work is done. They do
## everything it needs themselves, carrying included. People at a lumber camp,
## a kitchen or a fishing stage stay until they are sent somewhere else. Whoever
## makes something carries it in. What came off the ship waits at the landing
## place until people are sent there to move it to a storehouse. People at a corn
## field see it through from digging to harvest, and then they are free.
##
## Morale sets how fast people work. complaints() says what is wrong, if anything.
##
## Parties can be sent to explore. While they are gone they aren't in `settlers`.
##
## People go to a kitchen when they are hungry, eat what the rations allow, and go
## back to what they were doing. If no meals are to be had, they eat cold food from
## the stores, which uses it up faster.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Names := preload("res://scripts/sim/names.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What a building needs next. A site moves between TIMBER and WORK as loads
## arrive and are used up. FELL is a lumber camp with trees still to cut. TEND is
## a place whose work never ends, like a kitchen. MOVE is the landing place with
## barrels that could go to a storehouse.
enum Stage { TIMBER, WORK, FELL, TEND, MOVE, DONE }

## Raise this whenever what is saved changes, as old games can't be loaded then.
const SAVE_VERSION := 10
const NOWHERE := Vector2i(-1, -1)

## Woodcutters go this much further for timber already lying about than for
## another tree to cut.
const LOOSE_TIMBER_PULL := 10.0
const MOST_NEWS := 40
const SEATS := 40  ## Places to eat around a kitchen.
const WAITING_REACH := 6.0  ## How far from their site people will stand about.

var rng := RandomNumberGenerator.new()
var parties: Array[Expedition] = []  ## Setting out, or gone.
## What each party came back with, in order: its "goal", how many "went", the names
## of those "lost", the fishing spots found as "fish" and whether there is "more"
## shore to see, and how it changed what the neighbors think as "regard".
var reports: Array[Dictionary] = []
var tick_count := 0
var map := WorldMap.new()
var weather := Weather.new()
var neighbors := Neighbors.new()
var ship := Ship.new()
var settlers: Array[Settler] = []
var buildings: Array[Building] = []
## Goods lying on the ground. The key is (x, y, good).
var piles: Dictionary[Vector3i, int] = {}
var axes := B.START_AXES
var copper := B.START_COPPER
var trees_felled := 0
var loads_cut := 0  ## Timber from all of them, and from those part cut.
var barrels_caught := 0
var barrels_cooked := 0
var barrels_eaten_cold := 0
var barrels_spoiled := 0
var food_bought := 0
var seed_bought := 0
var corn_grown := 0
var corn_before_season := 0  ## How much of that was before this planting season.
var last_season_corn := 0
var loads_burned := 0

var ration := B.Ration.FULL
var deaths_lately: Array[int] = []  ## The days of them.
var last_harvest := -100  ## The day of it.
var last_safe_return := -100  ## The same, of explorers who lost nobody.
var last_rain := -100  ## The last day it rained.
var dead: Array[Dictionary] = []  ## "name" and the "day" they died.
## What has happened lately, for the player to be told. Each has a "kind":
##   "death" with a "name"
##   "storehouse", finished, with its "name" and the "barrels" still to move
##   "traded", for how much "food" and "seed"
##   "unlocked", more to build, and "by" what (Defs.Unlock)
##   "trader_away" for a while, with a "name"
##   "plant", "plant_soon" and "plant_late": it is time to, nearly too late to or
##       too late to plant, with how many "fields" haven't been
##   "frost_soon", with how many "fields" still have corn standing
##   "ripe", "harvest" when the last is picked, and "frost" when it kills what is
##       still standing, with the field's "name" and how much "corn"
var news: Array[Dictionary] = []
var news_count := 0  ## Ever, so a view can tell when there is more.
## For testing: nobody gets hungry and nothing spoils.
var needs_off := false
## What has happened to make more things buildable (Defs.Unlock), and stays so.
var unlocked: Dictionary[int, bool] = {}
var unlock_all := false  ## For testing: everything can be built from the start.
## Goes up whenever trees, marks, piles or buildings change, so a view can tell
## when it needs to look again.
var revision := 0

var _next_building_id := 1
var _next_settler_id := 0
var _shores: Dictionary[Vector2i, Vector2i] = {}  ## See _shore_by(). Not saved.


## What settlers have already set out to do, so two don't chase the same thing.
## Worked out fresh from the settlers each time, so it can never go stale.
class Claims:
	var trees: Dictionary[Vector2i, bool] = {}
	var piles: Dictionary[Vector3i, int] = {}
	var stock: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.
	var inbound: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.


func setup(seed_value: int) -> void:
	rng.seed = seed_value
	map.generate(rng)

	var landing := _add_building(Defs.LANDING, map.landing)
	landing.done = true
	landing.add(B.Good.FOOD, B.START_FOOD)
	landing.add(B.Good.TIMBER, B.START_LUMBER)
	map.block(landing.rect())

	var spots := _cells_around(landing.rect(), 45)
	var names := Names.pick(rng, B.START_SETTLERS)
	for i in B.START_SETTLERS:
		var settler := Settler.new()
		settler.id = i
		settler.name = names[i]
		settler.pos = Vector2(spots[i % spots.size()])
		settler.wait = rng.randi_range(0, 200)
		settlers.append(settler)
	for skill: int in B.START_SKILLS:
		var left: int = B.START_SKILLS[skill]
		while left > 0:
			var settler := settlers[rng.randi_range(0, settlers.size() - 1)]
			if settler.skill == B.Skill.NONE:
				settler.skill = skill as B.Skill
				left -= 1
	weather.setup(rng)
	for settler in settlers:  # Their last meals were on different days.
		settler.hunger = rng.randi_range(0, B.MEAL)
		settler.burned = settler.hunger
		settler.since_meal = settler.hunger
	_make_characters(settlers)
	_next_settler_id = settlers.size()
	_stock_the_shore()
	ship.plan(seed_value, 0)


## Gives everyone a demeanor, a couple of friends, and some a job they hate.
func _make_characters(group: Array[Settler]) -> void:
	var order := range(group.size())
	for i in range(order.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var kept: int = order[i]
		order[i] = order[other]
		order[other] = kept
	for i in order.size():
		var settler := group[order[i]]
		var first := mini(i / 3, order.size() / 3 - 1) * 3  # Threes, and maybe a four.
		for j in range(first, mini(first + 3, order.size()) if first + 6 <= order.size() else order.size()):
			if j != i:
				settler.friends.append(group[order[j]].id)
		var roll := rng.randi_range(0, 99)
		for demeanor: B.Demeanor in B.DEMEANORS:
			roll -= B.DEMEANORS[demeanor]
			if roll < 0:
				settler.demeanor = demeanor
				break
		if rng.randi_range(0, 99) < B.HATES_A_JOB:
			settler.hates = rng.randi_range(1, Defs.Work.size() - 1) as Defs.Work
			var skilled := Defs.Work.NONE
			if settler.skill == B.Skill.WOODSMAN:
				skilled = Defs.Work.FELLING
			elif settler.skill == B.Skill.CARPENTER:
				skilled = Defs.Work.BUILDING
			if settler.hates == skilled:  # Nobody hates what they are good at.
				settler.hates = Defs.Work.NONE


func tick() -> void:
	tick_count += 1
	weather.tick(rng)
	if tick_count % B.TICKS_PER_DAY == 0:
		map.breed_fish()
		neighbors.new_day(day(), weather.raining)
		_new_farm_day()
		_check_unlocks()
		_house_people()
	if weather.raining:
		last_rain = day()
	_update_neighbors()
	_update_parties()
	_update_ship()
	for settler in settlers:
		_update(settler)
	if needs_off:
		return
	for building in buildings:
		_spoil(building)
	for settler: Settler in settlers.duplicate():
		settler.live()
		if settler.is_dead():
			_die(settler, "hunger")
		elif (tick_count + settler.id) % B.TICKS_PER_DAY == 0:
			_update_morale(settler)
			_update_health(settler)


# --- Reading the state -------------------------------------------------------


func day() -> int:
	return tick_count / B.TICKS_PER_DAY


## Goods in store. Firewood already at a kitchen doesn't count.
func total_stored(good: int) -> int:
	var total := 0
	for building in buildings:
		if building.keeps(good):
			total += building.amount(good)
	return total


func total_on_ground(good: int) -> int:
	var total := 0
	for key in piles:
		if key.z == good:
			total += piles[key]
	return total


func total_carried(good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.carrying == good:
			total += settler.load
	return total


func settler_by_id(id: int) -> Settler:
	for settler in settlers:
		if settler.id == id:
			return settler
	return null


func idle_count() -> int:
	return workers_at(0).size()


func count_sick() -> int:
	var count := 0
	for settler in settlers:
		count += int(settler.sick > 0)
	return count


## The ids of everyone sent to a building. Use 0 for the idle.
func workers_at(building_id: int) -> Array[int]:
	var ids: Array[int] = []
	for settler in settlers:
		if settler.site == building_id and (building_id != 0 or settler.is_idle()):
			ids.append(settler.id)
	return ids


## How many of the people at a building are doing what.
func work_under_way(building: Building) -> Dictionary:
	var counts := {
		"building": 0, "digging": 0, "felling trees": 0, "cooking": 0, "fishing": 0,
		"planting": 0, "hoeing": 0, "picking corn": 0, "carrying": 0, "eating": 0,
		"waiting": 0, "refusing to work": 0,
	}
	for settler in settlers:
		if settler.site != building.id:
			continue
		match settler.task:
			Settler.Task.BUILD:
				counts["digging" if building.is_field() else "building"] += 1
			Settler.Task.CHOP:
				counts["felling trees"] += 1
			Settler.Task.COOK:
				counts["cooking"] += 1
			Settler.Task.FISH:
				counts["fishing"] += 1
			Settler.Task.FARM:
				counts[farm_work(building)] += 1
			Settler.Task.HAUL:
				counts["carrying"] += 1
			Settler.Task.EAT:
				counts["eating"] += 1
			_:
				counts["refusing to work" if settler.refuses else "waiting"] += 1
	return counts


## What there is to do in a field now.
func farm_work(field: Building) -> String:
	match field.crop.state:
		Crop.State.GROWING:
			return "hoeing"
		Crop.State.RIPE:
			return "picking corn"
	return "planting"


## How much of something people are bringing here now.
func on_the_way(building: Building, good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.task == Settler.Task.HAUL and settler.to_id == building.id and settler.good == good:
			total += settler.load
	return total


func building_by_id(id: int) -> Building:
	for building in buildings:
		if building.id == id:
			return building
	return null


func building_at(cell: Vector2i) -> Building:
	for building in buildings:
		if building.rect().has_point(cell):
			return building
	return null


func stage(building: Building) -> Stage:
	if building.done:
		match building.job():
			Defs.Job.FELL:
				return Stage.FELL if marked_count(building.id) > 0 else Stage.DONE
			Defs.Job.COOK, Defs.Job.FISH, Defs.Job.TRADE:
				return Stage.TEND
			Defs.Job.MOVE:
				if building.emptying:
					return Stage.MOVE if barrels_inside(building) > 0 else Stage.DONE
				return Stage.MOVE if barrels_to_move() >= B.LOAD[B.Good.FOOD] else Stage.DONE
			Defs.Job.FARM:
				var busy := building.crop.state != Crop.State.NONE or building.food() > 0
				busy = busy or (lacks_seed(building) and _seed_in_store() > 0) or extra_seed(building) > 0
				return Stage.TEND if busy or can_plant() else Stage.DONE
		return Stage.DONE
	return Stage.WORK if building.work < building.work_allowed() else Stage.TIMBER


## Everything in a storehouse, seed corn included.
func barrels_inside(store: Building) -> int:
	return store.food() + store.amount(B.Good.SEED)


## Barrels at the landing place that there is room for in a storehouse.
func barrels_to_move() -> int:
	var room := 0
	for building in buildings:
		if building.job() == Defs.Job.NONE and building.is_food_store():
			room += building.food_room()
	return mini(room, buildings[0].food())


## How many trees a building's people still have to cut.
func marked_count(building_id: int) -> int:
	var count := 0
	for cell in map.marked:
		if map.marked[cell] == building_id:
			count += 1
	return count


## The most people that can be sent to a building now. Everyone at a lumber camp
## needs an axe.
func workers_max(building: Building) -> int:
	var most := building.workers_full()
	if building.kind != Defs.LUMBER_CAMP:
		return most
	return clampi(axes_free(building), 0, most)


## Axes that aren't held at a lumber camp. Those held at `camp` count as free.
func axes_free(camp: Building = null) -> int:
	var free := axes
	for other in buildings:
		if other.kind == Defs.LUMBER_CAMP and other != camp:
			free -= workers_at(other.id).size()
	return free


## Whether someone can be given a job at a building. Nobody is taken off one job
## for another: they have to be idle first.
func is_free_for(settler: Settler, building: Building) -> bool:
	return settler.is_idle() or settler.site == building.id


## Whether people are standing about at a lumber camp with nothing to cut.
func needs_trees(building: Building) -> bool:
	return (
		building.kind == Defs.LUMBER_CAMP
		and marked_count(building.id) == 0
		and not workers_at(building.id).is_empty()
	)


## How many people are missing from somewhere that should have a set number.
func people_short(building: Building) -> int:
	if building.crew_varies() or not building.takes_workers() or stage(building) == Stage.DONE:
		return 0
	return maxi(0, workers_max(building) - workers_at(building.id).size())


## How many people the player is to choose for a building: all it takes to start
## it, or as many of those as there are once it has been started.
func crew_to_choose(building: Building) -> int:
	if building_by_id(building.id) == null:
		return building.workers_full()
	return mini(workers_max(building), workers_at(building.id).size() + idle_count())


## Whether there is work here and nobody to do it, or some are missing and there
## are idle people who could take their place.
func needs_people(building: Building) -> bool:
	if not building.takes_workers() or stage(building) == Stage.DONE:
		return false
	return workers_at(building.id).is_empty() or (people_short(building) > 0 and idle_count() > 0)


## Everyone, with those the player is likeliest to want for a building first:
## the people there now, then the idle, then those busy elsewhere. Within each,
## the right skill comes first, then people skilled at something else, then
## anyone who can't stand this kind of work, and anyone starving.
func candidates(building: Building) -> Array[int]:
	var right: B.Skill = building.def()["skill"]
	var order := []
	for settler in settlers:
		var place := 1 if settler.is_idle() else 2
		if settler.site == building.id:
			place = 0
		var fit := 1 if settler.skill == B.Skill.NONE else 2
		if settler.skill == right:
			fit = 0
		if settler.dislikes(building.work_kind()):
			fit += 3
		if settler.is_starving():
			fit += 6
		order.append([place, fit, settler.name, settler.id])
	order.sort()
	var ids: Array[int] = []
	for entry: Array in order:
		ids.append(entry[3])
	return ids


## The best people for a building who wouldn't have to leave other work, as many
## as it takes. Those who would hate it only go if there is nobody else.
func suggest_workers(building: Building) -> Array[int]:
	var free := candidates(building).filter(func(id: int) -> bool:
		return is_free_for(settler_by_id(id), building)
	)
	return free.slice(0, workers_max(building))


## Days of building left if this many people without the skill did it.
func days_for(building: Building, count: float) -> float:
	return float(int(building.def()["work"]) - building.work) / (count * B.TICKS_PER_DAY)


## Days of building left if these people did it, not counting fetching timber.
## Returns -1 for nobody.
func days_to_build(building: Building, workers: Array[int]) -> float:
	var rate := 0.0
	for settler in settlers:
		if workers.has(settler.id):
			rate += settler.build_rate() * _pace(settler) / 100.0
	if rate == 0.0:
		return -1.0
	return days_for(building, rate)


## Barrels it would take to do the rest of the building, over and above what the
## same people would eat at rest.
func food_to_build(building: Building, workers: Array[int]) -> float:
	var person_days := days_for(building, 1)
	if not workers.is_empty():
		person_days = days_to_build(building, workers) * workers.size()
	return person_days * B.TICKS_PER_DAY * (B.TOIL - 1) / B.BARREL


## How many more days the colony's food would last if everyone went on as they
## are and nothing spoiled.
func days_of_food() -> float:
	var cooks := buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.COOK)
	var food := total_food() * (B.BARREL if cooks else B.COLD_BARREL)
	for building in buildings:
		food += building.cooked + building.opened
	var daily := _eaten_a_day()
	return food / daily if daily > 0.0 else 0.0


## The corn brought in this season, or last season while there is more of that.
func season_corn() -> int:
	return maxi(corn_grown - corn_before_season, last_season_corn)


## Barrels of everything that can be eaten, in store or being carried.
func total_food() -> int:
	var total := 0
	for good in B.FOODS:
		total += total_stored(good) + total_carried(good)
	return total


## Everything someone has to complain about, as a Complaint and the points it costs
## them. Each is something the player can put right.
func complaints(settler: Settler) -> Dictionary[B.Complaint, int]:
	var found: Dictionary[B.Complaint, int] = {}
	var add := func(complaint: B.Complaint, points: int) -> void:
		var minds: Dictionary = B.MINDS[settler.demeanor]
		points = points * int(minds.get(complaint, 100)) / 100
		if points < 0:
			found[complaint] = points
	match settler.hunger_state():
		Settler.Hunger.HUNGRY:
			add.call(B.Complaint.HUNGRY, B.COMPLAINTS[B.Complaint.HUNGRY])
		Settler.Hunger.STARVING:
			add.call(B.Complaint.STARVING, B.COMPLAINTS[B.Complaint.STARVING])
	match ration:
		B.Ration.SHORT:
			add.call(B.Complaint.SHORT_RATIONS, B.COMPLAINTS[B.Complaint.SHORT_RATIONS])
		B.Ration.STARVATION:
			add.call(B.Complaint.STARVATION_RATIONS, B.COMPLAINTS[B.Complaint.STARVATION_RATIONS])
	if settler.last_meal == Settler.Meal.COLD and settler.since_meal < B.MEAL_REMEMBERED:
		add.call(B.Complaint.COLD_FOOD, B.COMPLAINTS[B.Complaint.COLD_FOOD])
	if settler.drank >= B.TASTES_FOUL and settler.since_meal < B.MEAL_REMEMBERED:
		add.call(B.Complaint.FOUL_WATER, B.COMPLAINTS[B.Complaint.FOUL_WATER])
	if settler.sick > 0:
		add.call(B.Complaint.SICK, B.COMPLAINTS[B.Complaint.SICK])
	var home := building_by_id(settler.home)
	if home != null and home.is_boggy_home():
		add.call(B.Complaint.MARSH_AIR, B.COMPLAINTS[B.Complaint.MARSH_AIR])
	if settler.home == 0:
		add.call(B.Complaint.OUTSIDE, B.OUTSIDE[int(Calendar.date(day())["month"]) - 1])
		if day() - last_rain < B.WET_FOR:
			add.call(B.Complaint.RAIN, B.COMPLAINTS[B.Complaint.RAIN])
	var site := building_by_id(settler.site)
	if site != null and settler.dislikes(site.work_kind()):
		var hated := B.Complaint.HATED_JOB
		if settler.hates != site.work_kind():
			hated = B.Complaint.HARD_LABOR
		add.call(hated, B.COMPLAINTS[hated])
	if settler.grief > 0:
		add.call(B.Complaint.GRIEF, B.COMPLAINTS[B.Complaint.GRIEF] * settler.grief / B.GRIEVES_FOR)
	var deaths := deaths_lately.filter(func(when: int) -> bool: return day() - when < B.DEATHS_REMEMBERED).size()
	if deaths > 1:
		var cost := maxi(B.MOST_DEATHS, deaths * B.COMPLAINTS[B.Complaint.DEATHS])
		add.call(B.Complaint.DEATHS, cost / 2 if has_church() else cost)
	return found


## The good things someone has to say just now. They are worth nothing in
## themselves, but show that what the player did has worked.
func pleasures(settler: Settler) -> Array[B.Pleasure]:
	var found: Array[B.Pleasure] = []
	if settler.last_meal == Settler.Meal.HOT and settler.since_meal < B.MEAL_ENJOYED:
		found.append(B.Pleasure.HOT_MEAL)
	if settler.home != 0:
		# When it is new, or when they would be miserable without it.
		var month: int = Calendar.date(day())["month"]
		var is_bad_out := weather.raining or -B.OUTSIDE[month - 1] >= B.SPEAKS_UP
		if is_bad_out or day() - settler.moved_in < B.ROOF_IS_NEW:
			found.append(B.Pleasure.ROOF)
	var site := building_by_id(settler.site)
	if site != null and settler.is_good_at(site.work_kind()):
		found.append(B.Pleasure.GOOD_AT_IT)
	if day() - last_harvest < B.NEWS_REMEMBERED:
		found.append(B.Pleasure.HARVEST)
	if has_church() and (settler.grief > 0 or not deaths_lately.is_empty()):
		found.append(B.Pleasure.CHURCH)
	if day() - last_safe_return < B.NEWS_REMEMBERED:
		found.append(B.Pleasure.EXPLORERS)
	return found


## What someone's morale is heading for.
func morale_ahead(settler: Settler) -> int:
	var total := 100
	var found := complaints(settler)
	for complaint in found:
		total += found[complaint]
	return clampi(total, 0, 100)


func average_morale() -> int:
	var total := 0
	for settler in settlers:
		total += settler.morale
	return total / maxi(1, settlers.size())


## How fast someone works, as a percentage.
func _pace(settler: Settler) -> int:
	return 100 if needs_off else settler.pace()


## Whole meals ready to eat, in all the kitchens.
func meals_ready() -> int:
	var total := 0
	for building in buildings:
		total += building.cooked
	return total / B.MEAL


## How many days the meals that are ready would feed everyone.
func days_of_meals() -> float:
	var cooked := 0
	for building in buildings:
		cooked += building.cooked
	var daily := _eaten_a_day()
	return cooked / daily if daily > 0.0 else 0.0


## What everyone eats in a day on these rations, if they go on as they are.
func _eaten_a_day() -> float:
	var daily := 0.0
	for settler in settlers:
		daily += settler.effort() * B.TICKS_PER_DAY
	return daily * mini(100, B.RATIONS[ration]) / 100.0


func count_hungry() -> int:
	var count := 0
	for settler in settlers:
		count += int(settler.hunger_state() != Settler.Hunger.FED)
	return count


## Whether a kitchen has run out of firewood, and nobody is bringing more.
func lacks_wood(kitchen: Building) -> bool:
	return (
		kitchen.job() == Defs.Job.COOK
		and kitchen.amount(B.Good.TIMBER) == 0
		and on_the_way(kitchen, B.Good.TIMBER) == 0
	)


## The same for anything to cook.
func lacks_food(kitchen: Building) -> bool:
	if kitchen.job() != Defs.Job.COOK or kitchen.food() > 0:
		return false
	return not B.FOODS.any(func(good: B.Good) -> bool: return on_the_way(kitchen, good) > 0)


## Where people can go to pray. It helps them over grief, and over deaths.
func has_church() -> bool:
	return buildings.any(func(each: Building) -> bool: return each.done and each.kind == Defs.CHURCH)


## The month from 0 for January, to look things up by.
func _month() -> int:
	return int(Calendar.date(day())["month"]) - 1


## How good the water is along the shore at this time of year.
func shore_water() -> B.Water:
	return B.SHORE_WATER[_month()]


## Whether the shore will be worse next month (more than 0), better or the same.
func shore_water_change() -> int:
	return B.SHORE_WATER[(_month() + 1) % 12] - shore_water()


func well_water(well: Building) -> B.Water:
	return B.Water.SWEET if well.sweet else B.WELL_WATER[_month()]


func wells() -> Array[Building]:
	return buildings.filter(func(each: Building) -> bool: return each.done and each.kind == Defs.WELL)


## Where a kitchen's water comes from now: the "well", or null for the shore, with
## its "cell", how "far" that is and how good the "water" is. The worse the closest
## water is, the further cooks will go for better.
func water_for(kitchen: Building) -> Dictionary:
	var shore := _shore_by(kitchen)
	var best := {}
	var best_score := INF
	if shore != NOWHERE:
		best = {"well": null, "cell": shore, "water": shore_water()}
		best["far"] = WorldMap.distance(kitchen.cell, shore)
		best_score = best["far"] + B.WATER_MINDED[shore_water()]
	for well in wells():
		var far := WorldMap.distance(kitchen.cell, well.cell)
		var score := far + B.WATER_MINDED[well_water(well)]
		if score <= best_score:
			best = {"well": well, "cell": well.cell, "water": well_water(well), "far": far}
			best_score = score
	return best


## What people drink with cold food: a well if there is one close by, or the shore.
func water_near(store: Building) -> B.Water:
	var best := shore_water()
	for well in wells():
		if WorldMap.distance(store.cell, well.cell) <= B.WELL_REACH:
			best = mini(best, well_water(well)) as B.Water
	return best


## The closest place to a building where someone can fill a bucket from the shore.
## The land doesn't change, so it only has to be worked out again if it is built on.
func _shore_by(building: Building) -> Vector2i:
	var known: Vector2i = _shores.get(building.cell, NOWHERE)
	if known != NOWHERE and map.is_walkable(known):
		return known
	var best := NOWHERE
	var best_gap := INF
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		var gap := WorldMap.distance(building.cell, cell)
		if gap >= best_gap or not map.is_walkable(cell) or not map.reachable(_gathering_cell(), cell):
			continue
		for step in WorldMap.ORTHOGONAL:
			if map.in_bounds(cell + step) and map.is_water(cell + step):
				best = cell
				best_gap = gap
	_shores[building.cell] = best
	return best


## Whether it is the time of year for it.
func can_plant() -> bool:
	return Calendar.is_between(day(), B.PLANT_FROM, B.PLANT_BY)


## Fields that have yet to be sown, whether or not they have been dug.
func unplanted() -> Array[Building]:
	return buildings.filter(func(each: Building) -> bool:
		return each.is_field() and each.crop.state == Crop.State.NONE
	)


## Whether a field dug here could still be planted before it is too late this
## year, if everyone who fits were put to digging it.
func grows_this_year(plan: Building) -> bool:
	var digging := ceili(days_for(plan, plan.workers_full()))
	return can_plant() and Calendar.days_until(day(), B.PLANT_BY) >= digging


## How many people are away, out of sight.
func away_count() -> int:
	var count := 0
	for party in parties:
		count += party.members.size()
	return count


## Whether there is nobody left, here or away.
func is_lost() -> bool:
	return settlers.is_empty() and away_count() == 0


func party_to(goal: Expedition.Goal) -> Expedition:
	for party in parties:
		if party.goal == goal:
			return party
	return null


## Whether there is nothing more to find that way. A small party may not see all
## of the shore.
func has_explored(goal: Expedition.Goal) -> bool:
	if Expedition.is_shore(goal):
		return _unseen_fish(goal).is_empty()
	return has_been(goal)


func has_been(goal: Expedition.Goal) -> bool:
	return reports.any(func(report: Dictionary) -> bool: return report["goal"] == goal)


## Fishing spots that way that nobody has seen yet, the nearest first.
func _unseen_fish(goal: Expedition.Goal) -> Array[Vector2i]:
	var unseen: Array[Vector2i] = []
	for spot in map.fish:
		if (spot.y < map.landing.y) == (goal == Expedition.Goal.NORTH):
			if not map.known_fish.has(spot):
				unseen.append(spot)
	unseen.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return absi(a.y - map.landing.y) < absi(b.y - map.landing.y)
	)
	return unseen


func knows_fish(spot: Vector2i) -> bool:
	return unlock_all or map.known_fish.has(spot)


## Why these parties can't all set out together, or "" if they can. Each has a
## "goal" and its "people".
func embark_problem(groups: Array[Dictionary]) -> String:
	if groups.is_empty():
		return "Nobody has been chosen to go."
	var food := 0
	var going: Dictionary[int, bool] = {}
	var goals: Dictionary[int, bool] = {}
	for group in groups:
		var people: Array[int] = group["people"]
		var problem := explore_problem(group["goal"], people)
		if problem != "":
			return problem
		for id in people:
			if going.has(id):
				return "Nobody can go two ways at once."
			going[id] = true
		if goals.has(group["goal"]):
			return "Only one party can go each way."
		goals[group["goal"]] = true
		food += Expedition.food_for(group["goal"], people.size())
	return "" if food <= _food_to_pack() else "There isn't enough food for them all to take."


## Why these people can't be sent to explore, or "" if they can.
func explore_problem(goal: Expedition.Goal, people: Array[int]) -> String:
	if has_explored(goal):
		return "That way has been explored already."
	if party_to(goal) != null:
		return "A party has already gone that way."
	var stand_in := Building.new()
	stand_in.kind = Defs.PARTY
	var problem := workers_problem(stand_in, people)
	if problem == "" and _food_to_pack() < Expedition.food_for(goal, people.size()):
		problem = "There isn't enough food for them to take."
	return problem


## Provisions in store that nobody is on their way to fetch.
func _food_to_pack() -> int:
	var claims := _claims()
	var total := 0
	for store in buildings:
		if store.is_food_store():
			total += store.amount(B.Good.FOOD)
			total -= claims.stock.get(Vector2i(store.id, B.Good.FOOD), 0)
	return total


## Seed corn that isn't spoken for: more than the fields still need. Less than 0
## if they are short.
func seed_to_spare() -> int:
	var spare := total_on_ground(B.Good.SEED) + _seed_in_store()
	var needed: Dictionary[int, int] = {}
	for field in unplanted():
		needed[field.id] = B.SEED_PER_FIELD - field.amount(B.Good.SEED)
	for settler in settlers:
		if settler.task != Settler.Task.HAUL or settler.good != B.Good.SEED:
			continue
		if needed.has(settler.to_id):
			needed[settler.to_id] -= settler.load
			spare -= settler.load if settler.carrying == B.Good.NONE else 0
		elif settler.carrying != B.Good.NONE:
			spare += settler.load
	for id in needed:
		spare -= maxi(0, needed[id])
	return spare


## Whether a field can be supplied with seed corn from here.
func _has_seed(building: Building) -> bool:
	return building.keeps(B.Good.SEED) and not building.is_field()


func _seed_in_store() -> int:
	var total := 0
	for building in buildings:
		total += building.amount(B.Good.SEED) if _has_seed(building) else 0
	return total


## Where another field's seed could come from, or null if the corn is all eaten.
func _corn_for_seed(field: Building) -> Building:
	var claims := _claims()
	var places: Array[Building] = [field]
	places.append_array(buildings.filter(func(each: Building) -> bool: return each.is_food_store()))
	for place in places:
		if place.amount(B.Good.CORN) - int(claims.stock.get(Vector2i(place.id, B.Good.CORN), 0)) >= B.SEED_PER_FIELD:
			return place
	return null


## Whether a field holds off planting because its harvest has only just come in, and
## the player hasn't said what to do about seed.
func awaits_choice(field: Building) -> bool:
	return field.choosing_seed and day() - last_harvest < B.SEED_CHOICE_DAYS


## Whether the player could keep another barrel of seed from this harvest.
func can_save_seed(field: Building) -> bool:
	return field.choosing_seed and _corn_for_seed(field) != null


## Seed saved from a harvest over what the field needs itself, waiting to be taken
## to a store.
func extra_seed(field: Building) -> int:
	if field.job() != Defs.Job.FARM or field.crop.state != Crop.State.NONE:
		return 0
	return maxi(0, field.amount(B.Good.SEED) - B.SEED_PER_FIELD)


## Whether a field waits for seed corn, with none on its way. It can be brought at
## any time of year, and lies there until it can be planted.
func lacks_seed(field: Building) -> bool:
	if field.job() != Defs.Job.FARM or field.crop.state != Crop.State.NONE:
		return false
	return field.amount(B.Good.SEED) + on_the_way(field, B.Good.SEED) < B.SEED_PER_FIELD


## Why the seed corn can't be eaten, or "" if it can: only when there is nothing
## else.
func eat_seed_problem() -> String:
	if total_stored(B.Good.SEED) == 0:
		return "There is no seed corn."
	return "There is other food to eat first." if total_food() > 0 else ""


## Barrels a field will come to if its people go on as they are.
func harvest_forecast(field: Building) -> int:
	return field.crop.forecast(workers_at(field.id).size())


## The finished trading post, or null.
func trading_post() -> Building:
	for building in buildings:
		if building.job() == Defs.Job.TRADE:
			return building
	return null


## Why a bargain can't be struck, or "" if it can: copper for so many barrels of
## seed corn and of food, so many axes for more food, and perhaps a gift of copper.
func trade_problem(seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	if neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	if seeds == 0 and barrels == 0 and for_axes == 0 and not gift:
		return "Choose something to trade."
	var bargain := neighbors.quote(day(), seeds, barrels, for_axes)
	if copper < bargain["copper"] + (B.GIFT if gift else 0):
		return "You don't have enough copper."
	if for_axes > axes_free():
		return "Every other axe is in use at a lumber camp."
	if seeds > neighbors.seed:
		return "They don't have that much seed corn."
	# The last axe may buy less than it is worth, but it has to buy something.
	var without_last: int = neighbors.quote(day(), 0, barrels, maxi(0, for_axes - 1))["food"]
	if barrels > neighbors.food or (for_axes > 0 and barrels + without_last >= neighbors.food):
		return "They don't have that much food."
	return ""


## How full a fishing stage's spot is, from 0 to 1.
func fish_left(dock: Building) -> float:
	return map.fish.get(dock.spot, 0) / float(B.MOST_FISH)


## The fishing spot a stage would use if it stood here, or NOWHERE.
## Only counts those that have been found, unless told to count them `all`.
func spot_beside(rect: Rect2i, all := false) -> Vector2i:
	var reach := Rect2i(rect.end.x, rect.position.y - 1, 3, rect.size.y + 2)
	var middle := Vector2i(rect.end.x, rect.position.y)
	var best := NOWHERE
	for cell in map.fish:
		if reach.has_point(cell) and (all or knows_fish(cell)):
			if best == NOWHERE or WorldMap.distance(cell, middle) < WorldMap.distance(best, middle):
				best = cell
	return best


## Food that spoils here in a day, out of every 10,000 barrels.
func spoil_rate(building: Building) -> int:
	if building.def()["covered"]:
		return B.SPOIL_STORED + (B.SPOIL_DAMP - B.SPOIL_STORED) * building.damp / B.DAMPEST
	return B.SPOIL_OPEN * (2 if weather.raining else 1)


func has_lumber_camp() -> bool:
	return buildings.any(func(each: Building) -> bool:
		return each.done and each.kind == Defs.LUMBER_CAMP
	)


## Loads of timber that aren't set aside for a building already started. Logs
## still lying about count, since people go and get them if they have to.
func lumber_to_spare() -> int:
	var spare := total_stored(B.Good.TIMBER) + total_on_ground(B.Good.TIMBER)
	for site in buildings:
		if not site.done:
			spare -= site.timber_missing()
	for settler in settlers:
		if settler.task != Settler.Task.HAUL or settler.good != B.Good.TIMBER:
			continue
		var to := building_by_id(settler.to_id)
		if settler.carrying != B.Good.NONE:
			# On its way into a store, or to a site that was going to need it.
			spare += settler.load if to.keeps(B.Good.TIMBER) or not to.done else 0
		elif to.done and not to.keeps(B.Good.TIMBER):
			spare -= settler.load  # Firewood that cooks are on their way for.
	return spare


## Why the colony can't pay for a kind of building, or "" if it can.
func lumber_problem(kind: String) -> String:
	var cost: int = Defs.DEFS[kind]["timber"]
	var spare := maxi(0, lumber_to_spare())
	if spare < cost:
		return "You need %d lumber, and have %d." % [cost, spare]
	return ""


## What has to happen before a kind of building can be started, or NONE if
## nothing does any more.
func waits_for(kind: String) -> Defs.Unlock:
	var unlock: Defs.Unlock = Defs.DEFS[kind].get("unlock", Defs.Unlock.NONE)
	if unlock_all or unlocked.has(unlock) or _is_unlocked(unlock):
		return Defs.Unlock.NONE
	return unlock


## Whether what something waits for has happened yet. Once it has, it stays so.
func _is_unlocked(unlock: Defs.Unlock) -> bool:
	match unlock:
		Defs.Unlock.NONE:
			return true
		Defs.Unlock.FISH:
			return not map.known_fish.is_empty()
		Defs.Unlock.TOWN:
			return has_explored(Expedition.Goal.TOWN)
		Defs.Unlock.STOREHOUSE:
			return buildings.any(func(each: Building) -> bool: return each.done and each.kind == Defs.STOREHOUSE)
		Defs.Unlock.SEED:
			return seed_bought > 0
		Defs.Unlock.COLD_FOOD:
			return barrels_eaten_cold >= B.COLD_BEFORE_COOKING
		Defs.Unlock.BAD_WATER:
			return settlers.any(func(each: Settler) -> bool: return each.drank >= B.TASTES_FOUL or each.sick > 0)
	return false


## Notes what has happened today to make more buildable, and tells the player. Fish
## and the neighbors' town are told of in the explorers' report instead.
func _check_unlocks() -> void:
	for unlock: int in Defs.Unlock.values():
		if unlock in [Defs.Unlock.NONE, Defs.Unlock.LATER] or unlocked.has(unlock) or not _is_unlocked(unlock):
			continue
		unlocked[unlock] = true
		if not unlock_all and unlock not in [Defs.Unlock.FISH, Defs.Unlock.TOWN]:
			_tell({"kind": "unlocked", "by": unlock})
		revision += 1


## How many people the finished cottages can house.
func homes() -> int:
	var total := 0
	for building in buildings:
		if building.done:
			total += int(building.def()["homes"])
	return total


## Why a building can't go here, or "" if it can. `all_fish` counts fishing spots
## that nobody has found yet.
func placement_problem(kind: String, cell: Vector2i, all_fish := false) -> String:
	if not Defs.CAN_BUILD.has(kind):
		return "That can't be built."
	var rect := Rect2i(cell, Defs.DEFS[kind]["size"])
	var planned: Array[Rect2i] = []
	for building in buildings:
		if building.rect().intersects(rect):
			return "Something is already there."
		if kind == Defs.TRADING_POST and building.kind == kind:
			return "One trading post is enough. The neighbors only come to one."
		if not building.done and not building.is_open():
			planned.append(building.rect())
	for spot in WorldMap.cells_in(rect):
		if not map.in_bounds(spot):
			return "That's off the edge of the map."
		if map.is_water(spot):
			return "Can't build on water."
		if kind == Defs.WELL and map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			return "The water in a marsh isn't fit to drink."
		if kind == Defs.FIELD and map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "Corn won't grow in sand."
		if kind == Defs.WELL and map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "There is only salt water under the beach."
	var trees := trees_for(null, rect).size()
	if trees > 0:
		return "%s in the way. Have a lumber camp cut %s down first." % (
			["1 tree", "it"] if trees == 1 else ["%d trees" % trees, "them"]
		)
	if kind == Defs.FISHING_STAGE:
		if not _is_by_the_water(rect):
			return "It has to be at the water's edge."
		if spot_beside(rect, all_fish) == NOWHERE:
			return "There are no fish here that you know of. Look for ripples in the water."
	if not Defs.DEFS[kind].get("open", false) and map.would_cut_off(_gathering_cell(), rect, planned):
		return "That would block the way through."
	return ""


## Trees in an area that a lumber camp could cut, leaving out those that another
## camp has. Without a camp, all of them.
func trees_for(camp: Building, area: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in WorldMap.cells_in(area):
		if map.trees.has(cell) and (camp == null or map.marked.get(cell, camp.id) == camp.id):
			found.append(cell)
	return found


## Why a lumber camp can't have any trees in an area, or "" if it can.
func trees_problem(camp: Building, area: Rect2i) -> String:
	if not trees_for(camp, area).is_empty():
		return ""
	for cell in WorldMap.cells_in(area):
		if map.trees.has(cell):
			var owner := building_by_id(map.marked[cell])
			return "Those trees are already marked for the %s." % owner.title().to_lower()
	return "No trees there to mark."


## A building as it would be if it were placed here. It isn't in the colony yet.
func plan_building(kind: String, cell: Vector2i) -> Building:
	var building := Building.new()
	building.kind = kind
	building.cell = cell
	var marsh := 0
	for spot in WorldMap.cells_in(building.rect().grow(B.DAMP_REACH)):
		if map.in_bounds(spot) and map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			marsh += 1
	building.damp = mini(marsh, B.DAMPEST)
	building.boggy = WorldMap.cells_in(building.rect()).any(func(spot: Vector2i) -> bool:
		return map.in_bounds(spot) and map.terrain_at(spot) == WorldMap.Terrain.MARSH
	)
	if building.is_field():
		var total := 0
		for spot in WorldMap.cells_in(building.rect()):
			total += map.soil_at(spot) if map.in_bounds(spot) else 0
		building.crop.soil = total / building.rect().get_area()
	if kind == Defs.WELL:
		var inside := WorldMap.cells_in(building.rect()).filter(func(spot: Vector2i) -> bool: return map.hollows.has(spot))
		building.sweet = inside.size() * 2 >= building.rect().get_area()
	if kind == Defs.FISHING_STAGE:
		building.spot = spot_beside(building.rect())
	for other in buildings:
		if other.kind == kind:
			building.number = maxi(building.number, other.number + 1)
	return building


## Why these people can't be sent to a building, or "" if they can.
func workers_problem(building: Building, workers: Array[int]) -> String:
	# What has been started goes on with whoever there is.
	var fewest := building.workers_fewest() if building_by_id(building.id) == null else 1
	if building.kind == Defs.LUMBER_CAMP and axes_free(building) < fewest:
		return "You need %d axes for this, and have %d free." % [fewest, maxi(0, axes_free(building))]
	if workers.size() < fewest:
		var idle := idle_count()
		if idle + workers_at(building.id).size() < fewest:
			return "Only %d %s idle, and this takes %d. Free some up first." % [
				idle, "person is" if idle == 1 else "people are", fewest
			]
		if fewest == 1:
			return "Choose someone to work here."
		if building.crew_varies():
			return "Choose at least %d people." % fewest
		return "Choose %d people to work here." % fewest
	for id in workers:
		var settler := settler_by_id(id)
		if settler == null or settler.site < 0:
			return "Some of those people are off exploring."
		if settler.sick > 0:
			return "%s is sick." % settler.name
		if not is_free_for(settler, building):
			return "%s already has a job at the %s." % [
				settler.name, building_by_id(settler.site).title().to_lower()
			]
	if workers.size() > building.workers_full():
		return "There's only room for %d people." % building.workers_full()
	if workers.size() > workers_max(building):
		return "There aren't enough axes for everyone."
	return ""


## Why a planned building can't be started with these people and, for a lumber
## camp, these trees. Returns "" if it can. Doesn't check the ground it is on.
func start_problem(plan: Building, workers: Array[int], trees: Array[Vector2i]) -> String:
	var problem := lumber_problem(plan.kind)
	if problem == "":
		problem = workers_problem(plan, workers)
	if problem == "" and plan.is_field() and seed_to_spare() < B.SEED_PER_FIELD:
		problem = "You need seed corn to plant here."
	if problem != "" or plan.kind != Defs.LUMBER_CAMP:
		return problem
	if trees.is_empty():
		return "Choose some trees for this camp to cut."
	for cell in trees:
		if trees_for(plan, Rect2i(cell, Vector2i.ONE)).is_empty():
			return "Some of those trees can't be cut."
	return ""


# --- Commands ----------------------------------------------------------------


## The only way for the player to change anything. Returns "" if it worked, or
## the reason it didn't. Commands:
##   {"type": "place_building", "kind": String, "cell": Vector2i,
##       "workers": Array[int], "trees": Array[Vector2i]}  trees are for a camp
##   {"type": "cancel_building", "id": int}  one that isn't finished
##   {"type": "empty_store", "id": int, "on": bool}  stops using a storehouse, so that
##       people sent there carry everything out of it, or takes it back into use
##   {"type": "dismantle", "id": int}  one that is finished
##   {"type": "send_workers", "id": int, "workers": Array[int]}  everyone there,
##       out of those who are there already and the idle
##   {"type": "free_people", "people": Array[int]}  makes them idle
##   {"type": "mark_trees", "camp": int, "rect": Rect2i, "marked": bool}
##   {"type": "set_rations", "ration": B.Ration}
##   {"type": "explore", "parties": Array[Dictionary]}  all together or not at all,
##       each with a "goal" (Expedition.Goal) and "people": Array[int]
##   {"type": "choose_seed", "id": int, "extra": bool}  for a field with its harvest
##       in: whether to keep a barrel to plant another field with, or only its own
##   {"type": "eat_seed"}  once there is nothing else
##   {"type": "trade", "seeds": int, "barrels": int, "axes": int, "gift": bool}
##       with visitors: seed corn and food for copper, axes for more food, and a
##       gift of copper
##   {"type": "end_visit"}  sends them home without trading
## And for testing, from the dev panel:
##   {"type": "dev_weather", "hold": Weather.Hold}
##   {"type": "dev_bring_rain"}  it comes in a day
##   {"type": "dev_stock", "good": B.Good, "count": int}  less than 0 takes away
##   {"type": "dev_axes", "count": int}  the same
##   {"type": "dev_copper", "count": int}  the same
##   {"type": "dev_visit"}  the neighbors come to trade now
##   {"type": "dev_ship"}  a ship comes into sight now, or sails if it is here
##   {"type": "dev_regard", "regard": int}  what they think of the colony
##   {"type": "dev_unlock", "on": bool}  everything that can be built
##   {"type": "dev_return"}  explorers come back now
##   {"type": "dev_ripen"}  every field that has been sown
##   {"type": "dev_finish", "id": int}  or 0 for every site
##   {"type": "dev_meals", "count": int}  ready at the first kitchen
##   {"type": "dev_hunger", "days": int}  of rest since everyone was full
##   {"type": "dev_morale", "percent": int}  for everyone, for now
##   {"type": "dev_sick", "count": int}  this many more, or 0 to make everyone well
##   {"type": "dev_fish", "percent": int}  left at every spot
##   {"type": "dev_needs", "on": bool}  whether people get hungry and food spoils
func apply_command(command: Dictionary) -> String:
	match command["type"]:
		"place_building":
			return _place_building(
				command["kind"], command["cell"], command["workers"], command["trees"]
			)
		"cancel_building":
			return _cancel_building(command["id"])
		"empty_store":
			return _empty_store(command["id"], command["on"])
		"dismantle":
			return _dismantle(command["id"])
		"send_workers":
			return _send_workers(command["id"], command["workers"])
		"free_people":
			return _free_people(command["people"])
		"mark_trees":
			return _mark_trees(command["camp"], command["rect"], command["marked"])
		"set_rations":
			ration = command["ration"]
			return ""
		"explore":
			return _explore(command["parties"])
		"choose_seed":
			return _choose_seed(command["id"], command["extra"])
		"eat_seed":
			return _eat_seed()
		"trade":
			return _trade(command["seeds"], command["barrels"], command["axes"], command["gift"])
		"end_visit":
			return _end_visit()
		"dev_copper":
			copper = maxi(0, copper + int(command["count"]))
			return ""
		"dev_ship":
			ship.ticks_left = 0
			if not ship.is_about():
				ship.due = day()
			return ""
		"dev_visit":
			return _dev_visit()
		"dev_regard":
			neighbors.regard = clampi(command["regard"], 0, 100)
			return ""
		"dev_weather":
			weather.set_hold(command["hold"], rng)
			return ""
		"dev_bring_rain":
			weather.bring_rain()
			return ""
		"dev_stock":
			return _dev_stock(command["good"], command["count"])
		"dev_axes":
			axes = maxi(axes - axes_free(), axes + int(command["count"]))
			return ""
		"dev_finish":
			return _dev_finish(command["id"])
		"dev_meals":
			for building in buildings:
				if building.job() == Defs.Job.COOK:
					building.cooked = maxi(0, building.cooked + int(command["count"]) * B.MEAL)
					return ""
			return "Build a cook fire first."
		"dev_hunger":
			for settler in settlers:
				settler.hunger = int(command["days"]) * B.TICKS_PER_DAY
				settler.burned = settler.hunger
				settler.since_meal = settler.hunger
			return ""
		"dev_morale":
			for settler in settlers:
				settler.morale = clampi(command["percent"], 0, 100)
			return ""
		"dev_sick":
			return _dev_sick(command["count"])
		"dev_fish":
			for spot in map.fish:
				map.fish[spot] = B.MOST_FISH * int(command["percent"]) / 100
			return ""
		"dev_unlock":
			unlock_all = command["on"]
			return ""
		"dev_return":
			return _dev_return()
		"dev_ripen":
			return _dev_ripen()
		"dev_needs":
			needs_off = not command["on"]
			return ""
	return "Unknown command."


func _place_building(
	kind: String, cell: Vector2i, workers: Array[int], trees: Array[Vector2i]
) -> String:
	var problem := placement_problem(kind, cell)
	if problem == "" and waits_for(kind) != Defs.Unlock.NONE:
		problem = "That can't be built yet."
	if problem == "":
		problem = start_problem(plan_building(kind, cell), workers, trees)
	if problem != "":
		return problem
	var building := _add_building(kind, cell)
	if kind == Defs.LUMBER_CAMP:
		for spot in trees:
			map.marked[spot] = building.id
	_use_timber_on_site(building)
	return _send_workers(building.id, workers)


func _cancel_building(id: int) -> String:
	var building := building_by_id(id)
	if building == null or building.done:
		return "Only unfinished buildings can be cancelled."
	buildings.erase(building)
	for cell: Vector2i in map.marked.keys():
		if map.marked[cell] == id:
			map.marked.erase(cell)
	if building.delivered > 0:
		_add_pile(building.cell, B.Good.TIMBER, building.delivered)
	revision += 1
	for settler in settlers:
		if settler.to_id == id and settler.is_busy():
			_give_up(settler)
	_release(building)
	return ""


func _empty_store(id: int, on: bool) -> String:
	var store := building_by_id(id)
	if store == null or not store.done or store.kind != Defs.STOREHOUSE:
		return "Only storehouses can be emptied."
	if not on:
		_release(store)
	store.emptying = on
	revision += 1
	return ""


## Why a building can't be taken down now, or "" if it can.
func dismantle_problem(building: Building) -> String:
	if building.kind == Defs.LANDING:
		return "The ships need somewhere to land."
	if not building.done:
		return "It isn't finished. Abandon it instead."
	if building.kind == Defs.STOREHOUSE and barrels_inside(building) > 0:
		return "Move everything out first."
	if building.kind == Defs.TRADING_POST and neighbors.is_about():
		return "Not while the neighbors are about."
	return ""


## Lumber that comes of taking a building down.
func lumber_back(building: Building) -> int:
	return int(building.def()["timber"]) * B.DISMANTLE_RETURNS / 100


## Takes down a building there and then. What it gives back, and any goods in it,
## are left where it stood.
func _dismantle(id: int) -> String:
	var building := building_by_id(id)
	if building == null:
		return "There's nothing there."
	var problem := dismantle_problem(building)
	if problem != "":
		return problem
	buildings.erase(building)
	if not building.is_open():
		map.unblock(building.rect())
	_shores.clear()  # There may be a shorter way to the water now.
	for cell: Vector2i in map.marked.keys():
		if map.marked[cell] == id:
			map.marked.erase(cell)
	var left := building.stock.duplicate()
	left[B.Good.TIMBER] = left.get(B.Good.TIMBER, 0) + lumber_back(building)
	var spots := WorldMap.cells_in(building.rect())
	var next := 0
	for good: int in left:
		if left[good] > 0 and good != B.Good.WATER:
			_add_pile(spots[next % spots.size()], good, left[good])
			next += 1
	for settler in settlers:
		if settler.is_busy() and id in [settler.to_id, settler.from_id]:
			_give_up(settler)
		if settler.home == id:
			settler.home = 0
	_release(building)
	revision += 1
	return ""


## Sets exactly who is at a building.
func _send_workers(id: int, workers: Array[int]) -> String:
	var building := building_by_id(id)
	if building == null or not building.takes_workers():
		return "There's no work to do there."
	if not workers.is_empty():
		var problem := workers_problem(building, workers)
		if problem == "" and building.job() == Defs.Job.MOVE and stage(building) == Stage.DONE and (building.emptying or barrels_to_move() == 0):
			problem = "There's nothing to move, or no storehouse with room for it."
		if problem == "" and building.job() == Defs.Job.FARM and stage(building) == Stage.DONE:
			problem = "There's nothing to do here until %s." % Calendar.day_text(B.PLANT_FROM)
		if problem != "":
			return problem
	for settler in settlers:
		var wanted := workers.has(settler.id)
		if settler.site == id and not wanted:
			_send_home(settler)
		elif settler.site != id and wanted:
			_send_home(settler)
			settler.site = id
	revision += 1
	return ""


func _free_people(people: Array[int]) -> String:
	var freed := 0
	for settler in settlers:
		if settler.site > 0 and people.has(settler.id):
			_send_home(settler)
			freed += 1
	revision += 1
	return "" if freed > 0 else "They're idle already, or off exploring."


## The extra barrel comes out of the corn in the field, or else what is in store.
func _choose_seed(id: int, extra: bool) -> String:
	var field := building_by_id(id)
	if field == null or not field.choosing_seed:
		return "There's no harvest in that field to choose from."
	if extra:
		var source := _corn_for_seed(field)
		if source == null:
			return "There's no corn left to keep."
		source.add(B.Good.CORN, -B.SEED_PER_FIELD)
		source.add(B.Good.SEED, B.SEED_PER_FIELD)
	field.choosing_seed = false
	revision += 1
	return ""


func _mark_trees(camp_id: int, rect: Rect2i, want_marked: bool) -> String:
	var camp := building_by_id(camp_id)
	if camp == null or camp.kind != Defs.LUMBER_CAMP:
		return "Trees are marked for a lumber camp."
	var cells := trees_for(camp, rect)
	if want_marked:
		if cells.is_empty():
			return trees_problem(camp, rect)
		for cell in cells:
			map.marked[cell] = camp_id
	else:
		cells = cells.filter(func(cell: Vector2i) -> bool: return map.marked.has(cell))
		if cells.is_empty():
			return "None of this camp's trees there."
		for cell in cells:
			map.marked.erase(cell)
	revision += 1
	_stop_wrong_felling()
	return ""


## Adds to the first building that keeps these goods, or takes away from any
## that has some nobody is on their way to fetch.
func _dev_stock(good: B.Good, count: int) -> String:
	var claims := _claims()
	for building in buildings:
		if not building.keeps(good):
			continue
		if count >= 0:
			building.add(good, count)
			return ""
		var spare: int = building.amount(good) - claims.stock.get(Vector2i(building.id, good), 0)
		var taken := mini(spare, -count)
		building.add(good, -taken)
		count += taken
		if count == 0:
			return ""
	return ""


func _dev_finish(id: int) -> String:
	var sites := buildings.filter(func(site: Building) -> bool:
		return not site.done and (id == 0 or site.id == id)
	)
	if sites.is_empty():
		return "There's nothing to finish."
	for site: Building in sites:
		for settler in settlers:  # They may be bringing timber it no longer needs.
			if settler.to_id == site.id and settler.task == Settler.Task.HAUL:
				_give_up(settler)
		_dev_stock(B.Good.TIMBER, -site.timber_missing())  # What was set aside for it.
		site.delivered = int(site.def()["timber"])
		site.work = int(site.def()["work"])
		_finish(site)
	return ""


# --- Exploring ---------------------------------------------------------------


func _explore(groups: Array[Dictionary]) -> String:
	var problem := embark_problem(groups)
	if problem != "":
		return problem
	for group in groups:
		_send_party_out(group["goal"], group["people"])
	revision += 1
	return ""


## Food is packed at once, and the party sets out on foot.
func _send_party_out(goal: Expedition.Goal, people: Array[int]) -> void:
	var party := Expedition.new()
	party.goal = goal
	party.began = tick_count
	party.exit = _way_out(goal)
	party.food = Expedition.food_for(goal, people.size())
	var claims := _claims()
	var wanted := party.food
	for store in buildings:
		if not store.is_food_store():
			continue
		var claimed: int = claims.stock.get(Vector2i(store.id, B.Good.FOOD), 0)
		var taken := clampi(store.amount(B.Good.FOOD) - claimed, 0, wanted)
		if taken > 0:
			store.add(B.Good.FOOD, -taken)
			wanted -= taken
	parties.append(party)
	for settler in settlers:
		if people.has(settler.id):
			_send_home(settler)
			settler.site = party.site()


## Where a party goes out of sight: into the woods, or far along the shore.
func _way_out(goal: Expedition.Goal) -> Vector2i:
	var from := _gathering_cell()
	for attempt in 80:
		var to := from + Vector2i(
			-rng.randi_range(B.COMES_FROM.x, B.COMES_FROM.y), rng.randi_range(-10, 10)
		)
		if Expedition.is_shore(goal):
			var row := B.SHORE_WALK + rng.randi_range(-4, 4) - attempt / 10
			to.y = map.landing.y + (-row if goal == Expedition.Goal.NORTH else row)
			to.x = 0
			while map.in_bounds(to) and not map.is_water(to):
				to.x += 1
			to.x -= rng.randi_range(2, 5)
		if map.is_walkable(to) and map.reachable(from, to):
			return to
	return from


## A party leaves once everyone in it has got there, and then it is only time.
func _update_parties() -> void:
	for party: Expedition in parties.duplicate():
		if party.is_gone():
			party.ticks_left -= 1
			if party.ticks_left <= 0:
				_bring_back(party)
			continue
		var group := settlers.filter(func(each: Settler) -> bool: return each.site == party.site())
		if group.is_empty():  # They all died on the way out.
			buildings[0].add(B.Good.FOOD, party.food)
			parties.erase(party)
		elif group.all(func(each: Settler) -> bool:
			return each.task == Settler.Task.LEAVE and each.path.is_empty()
		):
			_set_out(party, group)


func _set_out(party: Expedition, group: Array[Settler]) -> void:
	party.went = group.size()
	var due := party.began + Expedition.days(party.goal) * B.TICKS_PER_DAY
	party.ticks_left = maxi(B.LEAST_AWAY, due - tick_count)
	for settler in group:
		settler.clear_task()
		party.members.append(settler)
		settlers.erase(settler)
	revision += 1


func _bring_back(party: Expedition) -> void:
	parties.erase(party)
	var spirits := party.morale()
	var lost: Array[String] = []
	var taken: Array[Settler] = []
	if rng.randi_range(1, 100) <= Expedition.danger(party.goal, party.went, neighbors.regard, spirits):
		for i in rng.randi_range(1, maxi(1, party.went / B.MOST_LOST)):
			var unlucky: Settler = party.members.pop_at(rng.randi_range(0, party.members.size() - 1))
			lost.append(unlucky.name)
			taken.append(unlucky)
			dead.append({"name": unlucky.name, "day": day(), "of": "exploring"})
	var at := party.exit
	if not map.is_walkable(at):
		at = _cells_around(Rect2i(at, Vector2i.ONE), 1)[0]
	for settler in party.members:
		settler.pos = Vector2(at)
		settler.site = 0
		settlers.append(settler)
	settlers.sort_custom(func(a: Settler, b: Settler) -> bool: return a.id < b.id)
	for settler in taken:
		_mourn(settler)

	var report := {"goal": party.goal, "went": party.went, "lost": lost, "fish": 0, "more": false, "regard": 0, "day": day()}
	if party.goal == Expedition.Goal.TOWN:
		var before := neighbors.regard
		neighbors.regard = clampi(before + Expedition.regard_change(party.went), 0, 100)
		report["regard"] = neighbors.regard - before
	else:
		# Some days' walking goes better than others.
		# People in low spirits don't go as far.
		var eager := party.went * mini(100, 60 + spirits / 2) / 100
		var reach := maxi(1, (eager + rng.randi_range(0, B.PEOPLE_PER_SPOT / 2)) / B.PEOPLE_PER_SPOT)
		for spot in _unseen_fish(party.goal).slice(0, reach):
			map.known_fish[spot] = true
			report["fish"] += 1
		report["more"] = not has_explored(party.goal)
	reports.append(report)
	if lost.is_empty():
		last_safe_return = day()
	revision += 1


func _dev_sick(count: int) -> String:
	for settler: Settler in settlers.duplicate():
		if count == 0:
			settler.tainted = 0
			if settler.sick > 0:
				_get_well(settler)
		elif count > 0 and settler.sick == 0 and settler.site >= 0:
			_fall_sick(settler)
			count -= 1
			if count == 0:
				return ""
	return ""


func _dev_return() -> String:
	if parties.is_empty():
		return "Nobody is out exploring."
	for party: Expedition in parties.duplicate():
		if not party.is_gone():
			var group := settlers.filter(func(each: Settler) -> bool: return each.site == party.site())
			for settler: Settler in group:
				if settler.carrying != B.Good.NONE:
					_give_up(settler)
			_set_out(party, group)
		_bring_back(party)
	return ""


# --- Trade -------------------------------------------------------------------


## Ships come in, lie at the landing place for a while and sail for home.
func _update_ship() -> void:
	if ship.at == Ship.At.SEA:
		if tick_count % B.TICKS_PER_DAY == 0 and Calendar.date(day())["day"] == 1:
			var soon := ship.expected(day())
			if soon.x - day() < B.SHIP_NEWS and ship.due > day():
				_tell({"kind": "ship_due", "from": soon.x, "to": soon.y})
		# With nobody left to find, it doesn't matter when.
		if day() >= ship.due and not is_lost():
			ship.at = Ship.At.SIGHTED
			ship.ticks_left = B.TICKS_PER_DAY
			_tell({"kind": "sail"})
		return
	ship.ticks_left -= 1
	if ship.ticks_left > 0:
		return
	match ship.at:
		Ship.At.SIGHTED:
			ship.at = Ship.At.HERE
			ship.ticks_left = B.SHIP_STAYS * B.TICKS_PER_DAY
			_unload()
		Ship.At.HERE:
			ship.at = Ship.At.LEAVING
			ship.ticks_left = B.TICKS_PER_DAY
			_tell({"kind": "ship_left"})
		Ship.At.LEAVING:
			ship.plan(rng.seed, day())


## What the next ship will bring, if this many of its orders have been carried out.
func cargo_for(met: int) -> Dictionary:
	var cargo := {}
	for what: String in B.CARGO:
		cargo[what] = B.CARGO[what][clampi(met, 0, B.CARGO[what].size() - 1)]
	return cargo


## Puts everything ashore at the landing place, and sees how the orders stand. Its
## cargo was decided by how the last ship found them.
func _unload() -> void:
	var met: Array[int] = []
	var missed: Array[int] = []
	for order in Orders.current(self):
		(met if Orders.is_met(self, order) else missed).append(order)
	var cargo: Dictionary = B.FIRST_CARGO
	if not ship.landings.is_empty():
		cargo = cargo_for(ship.landings.back()["met"].size())
	buildings[0].add(B.Good.FOOD, cargo["food"])
	axes += int(cargo["axes"])
	copper += int(cargo["copper"])
	_bring_settlers(cargo["people"])
	ship.landings.append({
		"day": day(), "met": met, "missed": missed, "food": cargo["food"], "axes": cargo["axes"],
		"copper": cargo["copper"], "people": cargo["people"],
	})
	revision += 1


func _bring_settlers(count: int) -> void:
	var taken: Array[String] = []
	for settler in settlers:
		taken.append(settler.name)
	for party in parties:
		for settler in party.members:
			taken.append(settler.name)
	for who in dead:
		taken.append(who["name"])
	var names := Names.pick(rng, count, taken)
	var spots := _cells_around(buildings[0].rect(), count)
	var group: Array[Settler] = []
	for i in count:
		var settler := Settler.new()
		settler.id = _next_settler_id
		_next_settler_id += 1
		settler.name = names[i]
		settler.pos = Vector2(spots[i % spots.size()])
		settler.wait = rng.randi_range(0, 200)
		settler.hunger = rng.randi_range(0, B.MEAL)
		settler.burned = settler.hunger
		settler.since_meal = settler.hunger
		if i % B.CARPENTERS_SENT == 0:
			settler.skill = B.Skill.CARPENTER
		elif i % B.WOODSMEN_SENT == 1:
			settler.skill = B.Skill.WOODSMAN
		group.append(settler)
	_make_characters(group)
	settlers.append_array(group)


func _update_neighbors() -> void:
	var post := trading_post()
	if post == null:
		return
	if not neighbors.path.is_empty():
		neighbors.pos = map.walk(neighbors.pos, neighbors.path)
		return
	match neighbors.visit:
		Neighbors.Visit.AWAY:
			neighbors.ticks_left -= 1
			if neighbors.ticks_left <= 0:
				_invite(post)
		Neighbors.Visit.COMING:
			neighbors.arrive(day())
		Neighbors.Visit.HERE:
			neighbors.ticks_left -= 1
			if neighbors.ticks_left <= 0:
				_end_visit()
		Neighbors.Visit.GOING:
			if not neighbors.go_home(rng):
				_tell({"kind": "trader_away", "name": neighbors.trader})


## The trading party comes out of the woods, somewhere inland.
func _invite(post: Building) -> void:
	var to := _counter(post)
	for attempt in 60:
		var from := post.cell + Vector2i(
			-rng.randi_range(B.COMES_FROM.x, B.COMES_FROM.y), rng.randi_range(-10, 10)
		)
		if map.is_walkable(from) and map.reachable(from, to):
			neighbors.set_out(day(), from, rng)
			_send_party(to)
			return


## Where visitors stand: in front of the counter if they can, and clear of trees.
func _counter(post: Building) -> Vector2i:
	var best := NOWHERE
	var best_score := -100
	for cell in map.cells_beside(post.rect()):
		var score := 3 if cell.y == post.rect().end.y else (1 if cell.x == post.rect().end.x else 0)
		score -= trees_for(null, Rect2i(cell, Vector2i(2, 2))).size()
		if score > best_score:
			best = cell
			best_score = score
	return best


func _send_party(to: Vector2i) -> void:
	neighbors.path = map.find_path(Vector2i(neighbors.pos.round()), to)


## Strikes a bargain with the visitors, who then set off home.
func _trade(seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	var problem := trade_problem(seeds, barrels, for_axes, gift)
	if problem != "":
		return problem
	var bargain := neighbors.quote(day(), seeds, barrels, for_axes)
	var paid: int = bargain["copper"] + (B.GIFT if gift else 0)
	var bought: int = barrels + bargain["food"]
	copper -= paid
	axes -= for_axes
	neighbors.copper_had += paid * 100
	neighbors.axes_had += for_axes * 100
	if gift:
		neighbors.regard = mini(100, neighbors.regard + B.REGARD_GIFT)
	neighbors.pleased = true
	if seeds > 0:
		trading_post().add(B.Good.SEED, seeds)
		seed_bought += seeds
	if bought > 0:
		trading_post().add(B.Good.FOOD, bought)
		food_bought += bought
	if seeds + bought > 0:
		_tell({"kind": "traded", "food": bought, "seed": seeds})
	return _end_visit()


func _end_visit() -> String:
	if neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	neighbors.leave()
	_send_party(neighbors.home)
	return ""


func _dev_visit() -> String:
	if trading_post() == null:
		return "Build a trading post first."
	if neighbors.is_about():
		return "They're on their way, or here already."
	_invite(trading_post())
	return ""


## Those at the trading post carry what was bought to a storehouse, or to the
## landing place if there is no room in one.
func _find_trading_work(settler: Settler, claims: Claims, post: Building) -> bool:
	for good: B.Good in [B.Good.SEED, B.Good.FOOD]:
		var count := post.amount(good)
		count -= claims.stock.get(Vector2i(post.id, good), 0)
		if count <= 0:
			continue
		var room := mini(count, B.LOAD[good]) if B.FOODS.has(good) else 0
		var store := _closest_storehouse(post, claims, room)
		if store == null:
			store = buildings[0]
		return _start_haul(settler, good, count, post.cell, post.id, store.id)
	return false


# --- Corn fields -------------------------------------------------------------


## The corn grows, ripens and dies by the day.
func _new_farm_day() -> void:
	if Calendar.is_on(day(), B.PLANT_FROM):
		last_season_corn = corn_grown - corn_before_season
		corn_before_season = corn_grown
	for field in buildings:
		if field.is_field() and field.crop.new_day(weather.raining):
			_tell({"kind": "ripe", "name": field.title(), "corn": field.crop.size})
	if Calendar.is_on(day(), B.FROST):
		_freeze_fields()
	elif Calendar.is_on(day(), B.FROST_REMINDER):
		var standing := buildings.filter(func(each: Building) -> bool:
			return each.crop.state != Crop.State.NONE
		).size()
		if standing > 0:
			_tell({"kind": "frost_soon", "fields": standing})
	var waiting := unplanted().size()
	if waiting == 0:
		return
	if Calendar.is_on(day(), B.PLANT_FROM):
		_tell({"kind": "plant", "fields": waiting})
	elif Calendar.is_on(day(), B.PLANT_REMINDER):
		_tell({"kind": "plant_soon", "fields": waiting})
	elif Calendar.is_on(day() - 1, B.PLANT_BY):
		_tell({"kind": "plant_late", "fields": waiting})


func _freeze_fields() -> void:
	for field in buildings:
		if field.crop.state == Crop.State.NONE:
			continue
		_tell({"kind": "frost", "name": field.title(), "corn": field.crop.freeze()})
		field.choosing_seed = field.crop.last > 0
		_stop_farming(field)


## Farmers bring the seed and sow it, keep the weeds down while it grows, then
## pick it and carry it in. When there is nothing more to do until next spring,
## they are free to go.
func _find_farm_work(settler: Settler, claims: Claims, field: Building) -> bool:
	var state := field.crop.state
	var corn := field.amount(B.Good.CORN)
	corn -= claims.stock.get(Vector2i(field.id, B.Good.CORN), 0)
	if corn >= B.LOAD[B.Good.CORN] or (corn > 0 and state == Crop.State.NONE):
		var store := _closest_storehouse(field, claims, mini(corn, B.LOAD[B.Good.CORN]))
		if store == null:
			store = buildings[0]
		return _start_haul(settler, B.Good.CORN, corn, field.cell, field.id, store.id)
	if state == Crop.State.NONE:
		var spare := extra_seed(field) - int(claims.stock.get(Vector2i(field.id, B.Good.SEED), 0))
		if spare > 0:
			var store := _closest_storehouse(field, claims, 0)
			if store == null:
				store = buildings[0]
			return _start_haul(settler, B.Good.SEED, spare, field.cell, field.id, store.id)
		var seed := field.amount(B.Good.SEED)
		if awaits_choice(field):
			if not can_plant():
				_send_home(settler)
			return false
		if seed >= B.SEED_PER_FIELD and can_plant():
			return _start_at(settler, Settler.Task.FARM, field.id)
		var short := B.SEED_PER_FIELD - seed
		short -= claims.inbound.get(Vector2i(field.id, B.Good.SEED), 0)
		if short > 0 and _fetch(settler, claims, field, B.Good.SEED, short):
			return true
	match state:
		Crop.State.SOWING, Crop.State.RIPE:
			return _start_at(settler, Settler.Task.FARM, field.id)
		Crop.State.GROWING:
			if field.crop.weeds() >= B.HOE_STINT:
				return _start_at(settler, Settler.Task.FARM, field.id)
		_:
			if stage(field) == Stage.DONE:
				_send_home(settler)
	return false


func _farm(settler: Settler) -> void:
	var field := building_by_id(settler.to_id)
	var crop := field.crop
	match crop.state:
		Crop.State.NONE:
			if not can_plant() or field.amount(B.Good.SEED) < B.SEED_PER_FIELD:
				settler.clear_task()
				return
			field.add(B.Good.SEED, -B.SEED_PER_FIELD)
			field.making = 0
			field.choosing_seed = false  # It's too late to ask.
			crop.sow()
		Crop.State.SOWING:
			field.making += 1
			if field.making >= B.SOW_TICKS:
				field.making = 0
				crop.start_growing()
				_stop_farming(field)
				return
		Crop.State.GROWING:
			if crop.weeds() == 0:
				settler.clear_task()
				return
			crop.hoed += 1
		Crop.State.RIPE:
			field.making += 1
			if field.making >= B.PICK_TICKS:
				field.making = 0
				# The first of it is kept in the field, to plant next year.
				var kept := field.amount(B.Good.SEED) < B.SEED_PER_FIELD
				field.add(B.Good.SEED if kept else B.Good.CORN, 1)
				corn_grown += 1
				if crop.pick():
					_tell({"kind": "harvest", "name": field.title(), "corn": crop.last})
					field.choosing_seed = true
					last_harvest = day()
					_stop_farming(field)
				settler.clear_task()
				return
	_end_stint(settler, B.HOE_STINT)


## Has someone in a field move along to another part of it every so often.
func _end_stint(settler: Settler, length: int) -> void:
	if settler.wait == 0:
		settler.wait = length
	settler.wait -= 1
	if settler.wait == 0:
		settler.clear_task()


## Everyone in a field looks for something else to do there.
func _stop_farming(field: Building) -> void:
	field.making = 0
	for settler in settlers:
		if settler.task == Settler.Task.FARM and settler.to_id == field.id:
			settler.clear_task()


## Where in a field to work next. People start well apart and go up one row and
## down the next.
func _cell_in_field(settler: Settler, field: Building) -> Vector2i:
	var rows: Array[Vector2i] = []
	for y in field.rect().size.y:
		for x in field.rect().size.x:
			var along := x if y % 2 == 0 else field.rect().size.x - 1 - x
			rows.append(field.cell + Vector2i(along, y))
	var here := rows.find(settler.cell())
	if here >= 0:
		return rows[(here + 1) % rows.size()]
	var place := maxi(0, workers_at(field.id).find(settler.id))
	return rows[place * rows.size() / field.workers_full()]


## When there is nothing else left, the seed corn becomes food.
func _eat_seed() -> String:
	var problem := eat_seed_problem()
	if problem != "":
		return problem
	var claims := _claims()
	for building in buildings:
		var count := building.amount(B.Good.SEED)
		count -= claims.stock.get(Vector2i(building.id, B.Good.SEED), 0)
		if count > 0:
			building.add(B.Good.SEED, -count)
			building.add(B.Good.CORN if building.keeps(B.Good.CORN) else B.Good.FOOD, count)
	revision += 1
	return ""


func _dev_ripen() -> String:
	var ripened := 0
	for field in buildings:
		if field.crop.state in [Crop.State.SOWING, Crop.State.GROWING]:
			_stop_farming(field)
			field.crop.ripen()
			ripened += 1
			_tell({"kind": "ripe", "name": field.title(), "corn": field.crop.size})
	return "" if ripened > 0 else "No field has been sown."


# --- Food --------------------------------------------------------------------


## Puts fishing spots along the shore, well apart, each where a stage could reach
## it.
func _stock_the_shore() -> void:
	var size: Vector2i = Defs.DEFS[Defs.FISHING_STAGE]["size"]
	var rows: Array[int] = []
	for y in range(1, WorldMap.SIZE - 2):
		rows.insert(rng.randi_range(0, rows.size()), y)
	# The first is always in easy reach of the landing place.
	rows.push_front(map.landing.y + (6 if rng.randf() < 0.5 else -6))
	var near := 0
	for y in rows:
		var is_near := absi(y - map.landing.y) <= B.NEAR_SHORE
		if (near if is_near else map.fish.size() - near) >= (B.NEAR_SPOTS if is_near else B.FAR_SPOTS):
			continue
		if map.fish.keys().any(func(cell: Vector2i) -> bool: return absi(cell.y - y) < B.SPOTS_APART):
			continue
		var shore := 0
		while shore < WorldMap.SIZE and not map.is_water(Vector2i(shore, y)):
			shore += 1
		var cell := Vector2i(shore + 1, y)
		if not map.in_bounds(cell) or not map.is_water(cell):
			continue
		map.fish[cell] = B.MOST_FISH
		var reached := false
		for x in range(cell.x - size.x - 2, cell.x):
			for top in range(y - size.y, y + 2):
				if placement_problem(Defs.FISHING_STAGE, Vector2i(x, top), true) == "":
					reached = true
		if not reached:
			map.fish.erase(cell)
		elif is_near:
			near += 1


func _is_by_the_water(rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		var beside := Vector2i(rect.end.x, y)
		if map.in_bounds(beside) and map.is_water(beside):
			return true
	return false


## Whether someone could stop for a meal now. Whoever is carrying something, or on
## the way to fetch it, sees to that first.
func _can_stop_to_eat(settler: Settler) -> bool:
	if not settler.wants_meal() or settler.site < 0 or settler.carrying != B.Good.NONE:
		return false
	return settler.task not in [Settler.Task.EAT, Settler.Task.HAUL, Settler.Task.LEAVE]


## Sets off for the closest kitchen with a meal to spare, or else for cold food.
## Returns false if there is neither, and then they go on with whatever they were doing.
func _go_to_eat(settler: Settler) -> bool:
	var kitchen := _kitchen_for(settler)
	if kitchen == null:
		kitchen = _cold_store_for(settler)
	if kitchen == null:
		return false
	settler.clear_task()
	settler.task = Settler.Task.EAT
	settler.to_id = kitchen.id
	return _set_off(settler)


## The closest kitchen with enough for this one after feeding all those already on
## their way there.
func _kitchen_for(settler: Settler) -> Building:
	var promised: Dictionary[int, int] = {}
	for other in settlers:
		if other.task == Settler.Task.EAT and other.meal == 0:
			promised[other.to_id] = promised.get(other.to_id, 0) + other.portion(ration)
	var least := mini(settler.portion(ration), B.MEAL)
	var best: Building = null
	var best_gap := INF
	for kitchen in buildings:
		if kitchen.job() != Defs.Job.COOK:
			continue
		if kitchen.cooked - promised.get(kitchen.id, 0) < maxi(1, least):
			continue
		var gap := WorldMap.distance(settler.cell(), kitchen.cell)
		if gap < best_gap and map.reachable(settler.cell(), _seat(settler, kitchen.id)):
			best = kitchen
			best_gap = gap
	return best


## The closest store with something to eat as it comes, or null. Nobody settles for
## that while cooks are at work, unless they are really hungry.
func _cold_store_for(settler: Settler) -> Building:
	if settler.hunger < B.HUNGRY_AT and buildings.any(func(each: Building) -> bool:
		return each.job() == Defs.Job.COOK and not workers_at(each.id).is_empty() and _can_cook(each)
	):
		return null
	var claims := _claims()
	var best: Building = null
	var best_gap := INF
	for store in buildings:
		if not store.is_food_store() or (store.opened == 0 and _cold_food(store, claims) == B.Good.NONE):
			continue
		var gap := WorldMap.distance(settler.cell(), store.cell)
		if gap < best_gap and map.reachable(settler.cell(), _seat(settler, store.id)):
			best = store
			best_gap = gap
	return best


## What there is to open here that nobody is on their way to fetch, or NONE.
func _cold_food(store: Building, claims: Claims) -> B.Good:
	for good in B.FOODS:
		if store.amount(good) > claims.stock.get(Vector2i(store.id, good), 0):
			return good
	return B.Good.NONE


## Opens barrels until there is enough for someone, or no more to open.
func _open_barrels(store: Building, wanted: int) -> void:
	var claims := _claims()
	while store.opened < wanted:
		var good := _cold_food(store, claims)
		if good == B.Good.NONE:
			return
		store.add(good, -1)
		store.opened += B.COLD_BARREL
		barrels_eaten_cold += 1


## Where someone sits down to eat. Diners spread out around the kitchen.
func _seat(settler: Settler, kitchen_id: int) -> Vector2i:
	var seats := _cells_around(building_by_id(kitchen_id).rect(), SEATS)
	return seats[settler.id % seats.size()]


func _eat(settler: Settler) -> void:
	if settler.meal == 0:
		var kitchen := building_by_id(settler.to_id)
		var wanted := settler.portion(ration)
		var is_cold := kitchen.job() != Defs.Job.COOK
		if is_cold:
			_open_barrels(kitchen, wanted)
		var served := mini(wanted, kitchen.opened if is_cold else kitchen.cooked)
		if served <= 0:
			settler.clear_task()  # All gone. They go back to work for now.
			return
		settler.last_meal = Settler.Meal.COLD if is_cold else Settler.Meal.HOT
		settler.drank = water_near(kitchen) * 100 if is_cold else kitchen.taint
		settler.tainted += settler.drank * served / B.MEAL
		if is_cold:
			kitchen.opened -= served
		else:
			kitchen.cooked -= served
		settler.eat(served, wanted)
		settler.meal = B.EAT_TICKS
	settler.meal -= 1
	if settler.meal == 0:
		settler.clear_task()


## Cooks fetch firewood, water and food while the kitchen is low on them, and
## otherwise turn the food into meals.
func _find_kitchen_work(settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var load_size: int = B.LOAD[B.Good.FOOD]
	var raw := kitchen.food()
	var coming := _food_coming(kitchen, claims)
	var room := kitchen.food_room() - coming
	var wood: int = kitchen.amount(B.Good.TIMBER)
	wood += claims.inbound.get(Vector2i(kitchen.id, B.Good.TIMBER), 0)
	if wood < B.LOW_FIREWOOD and _fetch_wood(settler, claims, kitchen):
		return true
	var water: int = kitchen.amount(B.Good.WATER)
	water += claims.inbound.get(Vector2i(kitchen.id, B.Good.WATER), 0)
	if water < B.LOW_WATER and _fetch_water(settler, kitchen):
		return true
	if room >= load_size and raw + coming < load_size * 2:
		if _fetch_food(settler, claims, kitchen, room):
			return true
	if _can_cook(kitchen):
		return _start_at(settler, Settler.Task.COOK, kitchen.id)
	# Nothing to do at the fire, so lay in more of everything.
	if water < B.MOST_WATER and _fetch_water(settler, kitchen):
		return true
	if wood < B.MOST_FIREWOOD and _fetch_wood(settler, claims, kitchen):
		return true
	return room >= load_size and _fetch_food(settler, claims, kitchen, room)


func _can_cook(kitchen: Building) -> bool:
	return (
		kitchen.food() > 0
		and kitchen.amount(B.Good.TIMBER) > 0
		and kitchen.amount(B.Good.WATER) > 0
		and kitchen.cooked < B.MOST_MEALS * B.MEAL
	)


## Sends a cook for water. There is always the shore, so they never go without.
func _fetch_water(settler: Settler, kitchen: Building) -> bool:
	var source := water_for(kitchen)
	if source.is_empty():
		return false
	var well: Building = source["well"]
	return _start_haul(
		settler, B.Good.WATER, B.LOAD[B.Good.WATER], source["cell"],
		well.id if well != null else Settler.FROM_GROUND, kitchen.id
	)


## Firewood for a kitchen, if there is any that isn't set aside for building.
func _fetch_wood(settler: Settler, claims: Claims, kitchen: Building) -> bool:
	var spare := lumber_to_spare()
	return spare > 0 and _fetch_timber(settler, claims, kitchen, mini(spare, B.LOAD[B.Good.TIMBER]))


## Barrels of anything to eat that people are bringing to a building.
func _food_coming(building: Building, claims: Claims) -> int:
	var total := 0
	for good in B.FOODS:
		total += claims.inbound.get(Vector2i(building.id, good), 0)
	return total


## Food for a kitchen: the ship's provisions and fish while there are any, and
## corn after that.
func _fetch_food(settler: Settler, claims: Claims, kitchen: Building, room: int) -> bool:
	for good in B.FOODS:
		if _fetch(settler, claims, kitchen, good, room):
			return true
	return false


## Something to eat for a kitchen, or seed for a field: any that was dropped, or
## else from the closest storehouse or the landing place. Seed can also come
## straight from the trading post.
func _fetch(
	settler: Settler, claims: Claims, to: Building, good: B.Good, room: int
) -> bool:
	var pile := _nearest_pile(settler, claims, good)
	if pile != NOWHERE:
		var key := Vector3i(pile.x, pile.y, good)
		var count := mini(room, piles[key] - claims.piles.get(key, 0))
		return _start_haul(settler, good, count, pile, Settler.FROM_GROUND, to.id)
	var best: Building = null
	var best_count := 0
	for source in buildings:
		if not source.is_food_store() and not (to.is_field() and _has_seed(source)):
			continue
		var claimed: int = claims.stock.get(Vector2i(source.id, good), 0)
		var count := source.amount(good) - claimed
		if count <= 0:
			continue
		var gap := WorldMap.distance(source.cell, to.cell)
		if best == null or gap < WorldMap.distance(best.cell, to.cell):
			best = source
			best_count = count
	if best == null:
		return false
	return _start_haul(
		settler, good, mini(room, best_count), best.cell, best.id, to.id
	)


func _cook(settler: Settler) -> void:
	var kitchen := building_by_id(settler.to_id)
	if not _can_cook(kitchen):
		settler.clear_task()
		return
	kitchen.making += 1
	if kitchen.making >= B.COOK_TICKS:
		kitchen.making = 0
		kitchen.add(_first_food(kitchen), -1)
		kitchen.burned += 1
		if kitchen.burned >= B.BARRELS_PER_LOAD:
			kitchen.burned = 0
			kitchen.add(B.Good.TIMBER, -1)
			loads_burned += 1
		# A measure of the water goes in, as good or bad as all of it together.
		var bad := roundi(float(kitchen.foul) / kitchen.amount(B.Good.WATER))
		kitchen.foul = maxi(0, kitchen.foul - bad)
		kitchen.add(B.Good.WATER, -1)
		if kitchen.amount(B.Good.WATER) == 0:
			kitchen.foul = 0
		kitchen.taint = (kitchen.taint * kitchen.cooked + bad * 100 * B.BARREL) / (kitchen.cooked + B.BARREL)
		kitchen.cooked += B.BARREL
		barrels_cooked += 1
		settler.clear_task()


## Whichever food a building has that is used up first.
func _first_food(building: Building) -> B.Good:
	return B.Good.FOOD if building.amount(B.Good.FOOD) > 0 else B.Good.CORN


## Fishers carry their catch to a store once there is a load of it, or once there
## are no more fish to wait for, and otherwise fish.
func _find_fishing_work(settler: Settler, claims: Claims, dock: Building) -> bool:
	var claimed: int = claims.stock.get(Vector2i(dock.id, B.Good.FOOD), 0)
	var caught := dock.amount(B.Good.FOOD) - claimed
	var can_fish: bool = map.fish.get(dock.spot, 0) >= B.FISH
	if caught >= B.LOAD[B.Good.FOOD] or (caught > 0 and not can_fish):
		# To the closest storehouse with room, or else the landing place.
		var store := _closest_storehouse(dock, claims, B.LOAD[B.Good.FOOD])
		if store == null:
			store = buildings[0]
		return _start_haul(settler, B.Good.FOOD, caught, dock.cell, dock.id, store.id)
	if can_fish and dock.food_room() > 0:
		return _start_at(settler, Settler.Task.FISH, dock.id)
	return false


## The closest storehouse to a building with room for at least this many more
## barrels, or null.
func _closest_storehouse(from: Building, claims: Claims, least: int) -> Building:
	var best: Building = null
	for store in buildings:
		if store.job() != Defs.Job.NONE or not store.is_food_store():
			continue
		if store.food_room() - _food_coming(store, claims) < least:
			continue
		var gap := WorldMap.distance(store.cell, from.cell)
		if best == null or gap < WorldMap.distance(best.cell, from.cell):
			best = store
	return best


func _fish(settler: Settler) -> void:
	var dock := building_by_id(settler.to_id)
	if dock.food_room() <= 0 or map.fish.get(dock.spot, 0) < B.FISH:
		settler.clear_task()
		return
	dock.making += 1
	if dock.making >= B.FISH_TICKS:
		dock.making = 0
		map.fish[dock.spot] -= B.FISH
		dock.add(B.Good.FOOD, 1)
		barrels_caught += 1
		settler.clear_task()


## Food goes off a little at a time, but never what someone is on their way for.
func _spoil(building: Building) -> void:
	var food := building.food()
	if food == 0:
		return
	building.rot += food * spoil_rate(building)
	if building.rot < B.SPOIL_OUT_OF * B.TICKS_PER_DAY:
		return
	building.rot -= B.SPOIL_OUT_OF * B.TICKS_PER_DAY
	var good := _first_food(building)
	if building.amount(good) > _claims().stock.get(Vector2i(building.id, good), 0):
		building.add(good, -1)
		barrels_spoiled += 1


func _die(settler: Settler, cause: String) -> void:
	_give_up(settler)  # Puts down whatever they had.
	settlers.erase(settler)
	dead.append({"name": settler.name, "day": day(), "of": cause})
	_tell({"kind": "death", "name": settler.name, "of": cause})
	_mourn(settler)


## One day of getting sick, or over it. Bad water does it, after a while, and being
## hungry or without a home makes it likelier and deadlier.
func _update_health(settler: Settler) -> void:
	settler.tainted = settler.tainted * B.TAINT_LASTS / 100
	var home := building_by_id(settler.home)
	if home != null and home.is_boggy_home():
		settler.tainted += B.MARSH_AIR
	var is_hungry := settler.hunger_state() != Settler.Hunger.FED
	if settler.sick > 0:
		settler.sick -= 1
		if settler.sick > 0:
			return
		var danger := B.SICK_DIES + (B.SICK_DIES_OUTSIDE if settler.home == 0 else 0)
		danger += B.SICK_DIES_HUNGRY if is_hungry else 0
		if rng.randi_range(1, 100) <= danger:
			_die(settler, "sickness")
		else:
			_get_well(settler)
		return
	if settler.site < 0 or settler.tainted <= B.SICKENS_AT:
		return
	var odds := (settler.tainted - B.SICKENS_AT) * B.SICK_ODDS
	odds = odds * B.SICK_OUTSIDE / 100 if settler.home == 0 else odds
	odds = odds * B.SICK_HUNGRY / 100 if is_hungry else odds
	if rng.randi_range(1, 100000) <= odds:
		_fall_sick(settler)


func _fall_sick(settler: Settler) -> void:
	if count_sick() == 0:
		_tell({"kind": "sick", "name": settler.name})
	_give_up(settler)
	settler.was_at = settler.site
	settler.site = 0
	settler.sick = rng.randi_range(B.SICK_DAYS.x, B.SICK_DAYS.y)
	revision += 1


## Goes back to where they worked, if nobody has taken their place.
func _get_well(settler: Settler) -> void:
	settler.sick = 0
	settler.tainted = settler.tainted * B.TAINT_AFTER / 100
	var place := building_by_id(settler.was_at)
	if place != null and people_short(place) > 0:
		settler.site = place.id
	settler.was_at = 0
	settler.clear_task()
	revision += 1


## The sick keep to their own cottage, or to wherever the others are.
func _rest(settler: Settler) -> void:
	var home := building_by_id(settler.home)
	var bed := home.cell if home != null else _gathering_place(settler)
	settler.clear_task()
	settler.wait = B.RETRY_TICKS * 2
	if WorldMap.distance(settler.cell(), bed) > 5.0 or _is_crowded(settler):
		_stroll(settler, bed, 3)


## Friends take a death hard, wherever they are, and everyone else a little.
func _mourn(lost: Settler) -> void:
	deaths_lately = deaths_lately.filter(func(when: int) -> bool: return day() - when < B.DEATHS_REMEMBERED)
	deaths_lately.append(day())
	var everyone := settlers.duplicate()
	for party in parties:
		everyone.append_array(party.members)
	for settler: Settler in everyone:
		if settler.friends.has(lost.id):
			settler.mourns = lost.name
			settler.grief = B.GRIEVES_FOR


## Fills the cottages, the healthiest first, with whoever is unhappiest. People move
## in by themselves and stay, unless they can get off the marsh.
func _house_people() -> void:
	var room: Dictionary[int, int] = {}
	for building in buildings:
		if building.done and int(building.def()["homes"]) > 0:
			room[building.id] = building.def()["homes"]
	var without: Array[Settler] = []
	for settler in settlers:
		if room.has(settler.home):
			room[settler.home] -= 1
		else:
			settler.home = 0
			without.append(settler)
	for party in parties:  # Their beds are kept for them.
		for settler in party.members:
			if room.has(settler.home):
				room[settler.home] -= 1
	without.sort_custom(func(a: Settler, b: Settler) -> bool:
		return a.morale < b.morale or (a.morale == b.morale and a.id < b.id)
	)
	var dry := room.keys().filter(func(id: int) -> bool: return not building_by_id(id).boggy)
	var boggy := room.keys().filter(func(id: int) -> bool: return building_by_id(id).boggy)
	for id: int in dry + boggy:
		while room[id] > 0 and not without.is_empty():
			_move_in(without.pop_front(), id)
			room[id] -= 1
	for id: int in dry:
		for settler in settlers:
			if room[id] > 0 and boggy.has(settler.home):
				_move_in(settler, id)
				room[id] -= 1


func _move_in(settler: Settler, id: int) -> void:
	settler.home = id
	settler.moved_in = day()


## How many people have a roof over them.
func housed() -> int:
	var count := 0
	for settler in settlers:
		count += int(settler.home != 0)
	return count


## One day's change of heart. Those at the end of their tether down tools.
func _update_morale(settler: Settler) -> void:
	var is_fed_well := settler.last_meal == Settler.Meal.HOT and settler.since_meal < B.MEAL_REMEMBERED
	settler.grief = maxi(0, settler.grief - (2 if is_fed_well else 1) - (1 if has_church() else 0))
	var regains := B.REGAINS_A_DAY + (B.MEAL_CHEERS if is_fed_well else 0)
	if day() - maxi(last_harvest, last_safe_return) < B.NEWS_REMEMBERED:
		regains += B.NEWS_CHEERS
	var change := morale_ahead(settler) - settler.morale
	settler.morale += clampi(change, -B.LOSES_A_DAY, regains)
	if settler.morale < B.REFUSES_AT:
		settler.refuses = true
		if settler.has_work():
			settler.clear_task()
	elif settler.morale >= B.WORKS_AGAIN_AT:
		settler.refuses = false


func _tell(item: Dictionary) -> void:
	news.append(item)
	news_count += 1
	if news.size() > MOST_NEWS:
		news.pop_front()


# --- People and sites --------------------------------------------------------


## Takes someone off their site. If they are carrying something or fetching it,
## they finish that first.
func _send_home(settler: Settler) -> void:
	settler.site = 0
	if settler.task != Settler.Task.HAUL:
		settler.clear_task()


## Lets everyone at a building go.
func _release(building: Building) -> void:
	for settler in settlers:
		if settler.site == building.id:
			_send_home(settler)


## Stops anyone cutting a tree that is no longer theirs to cut.
func _stop_wrong_felling() -> void:
	for settler in settlers:
		if settler.task == Settler.Task.CHOP and map.marked.get(settler.target, 0) != settler.site:
			settler.clear_task()


func _update(settler: Settler) -> void:
	if (tick_count + settler.id) % B.THINKS_OF_FOOD == 0 and _can_stop_to_eat(settler):
		if _go_to_eat(settler):
			return
	if not settler.path.is_empty():
		settler.pos = map.walk(settler.pos, settler.path)
		return
	if not settler.is_working():
		_act(settler)
		return
	settler.work_owed += _pace(settler)
	while settler.work_owed >= 100:
		settler.work_owed -= 100
		if settler.is_working():
			_act(settler)


## One tick of whatever someone is doing, now that they have got there.
func _act(settler: Settler) -> void:
	match settler.task:
		Settler.Task.CHOP:
			_chop(settler)
		Settler.Task.HAUL:
			_haul(settler)
		Settler.Task.BUILD:
			_build(settler)
		Settler.Task.COOK:
			_cook(settler)
		Settler.Task.FISH:
			_fish(settler)
		Settler.Task.FARM:
			_farm(settler)
		Settler.Task.EAT:
			_eat(settler)
		Settler.Task.LEAVE:
			pass  # Waiting for the others.
		_:
			_look_for_work(settler)


func _look_for_work(settler: Settler) -> void:
	if settler.wait > 0:
		settler.wait -= 1
		return
	if _can_stop_to_eat(settler) and _go_to_eat(settler):
		return
	if settler.site < 0:
		_set_out_walking(settler)
		return
	if settler.sick > 0:
		_rest(settler)
		return
	var site := building_by_id(settler.site)
	if site != null and not settler.refuses and _find_work_at(settler, site):
		return
	settler.clear_task()
	if site == null:
		settler.wait = rng.randi_range(80, 400)
		_stroll(settler, _gathering_place(settler), 5)
	else:
		settler.wait = B.RETRY_TICKS
		# Those with nothing to do for now wait by their own site.
		if _is_crowded(settler) or WorldMap.distance(settler.cell(), site.cell) > WAITING_REACH:
			_stroll(settler, site.cell, 3)


## Joins the rest of an exploring party where it is to leave from.
func _set_out_walking(settler: Settler) -> void:
	for party in parties:
		if party.site() == settler.site:
			settler.clear_task()
			settler.task = Settler.Task.LEAVE
			var group := workers_at(settler.site)
			var spots := _cells_around(Rect2i(party.exit, Vector2i.ONE), group.size())
			settler.target = spots[group.find(settler.id) % spots.size()]
			_set_off(settler)


func _is_crowded(settler: Settler) -> bool:
	for other in settlers:
		if other != settler and other.pos == settler.pos:
			return true
	return false


func _stroll(settler: Settler, around: Vector2i, reach: int) -> void:
	var offset := Vector2i(rng.randi_range(-reach, reach), rng.randi_range(-reach, reach))
	var spot := around + offset
	var there := building_at(spot)
	if there != null and there.is_field() and there.id != settler.site:
		return  # Nobody stands about in the corn.
	if map.is_walkable(spot) and map.reachable(settler.cell(), spot):
		settler.task = Settler.Task.WANDER
		settler.path = map.find_path(settler.cell(), spot)


func _find_work_at(settler: Settler, site: Building) -> bool:
	var claims := _claims()
	match site.job():
		Defs.Job.FELL:
			return _find_camp_work(settler, claims, site)
		Defs.Job.COOK:
			return _find_kitchen_work(settler, claims, site)
		Defs.Job.FISH:
			return _find_fishing_work(settler, claims, site)
		Defs.Job.MOVE:
			return _find_moving_work(settler, claims, site)
		Defs.Job.TRADE:
			return _find_trading_work(settler, claims, site)
		Defs.Job.FARM:
			return _find_farm_work(settler, claims, site)
	match stage(site):
		Stage.WORK:
			if not weather.stops_building():
				return _start_at(settler, Settler.Task.BUILD, site.id)
	return _find_timber_for(settler, claims, site)


## Woodcutters bring in timber lying about, then fell more of their camp's
## trees. When both run out, they wait at the camp for more.
func _find_camp_work(settler: Settler, claims: Claims, camp: Building) -> bool:
	var here := settler.cell()
	var tree := _nearest_tree(settler, claims, camp)
	var pile := _nearest_pile(settler, claims, B.Good.TIMBER)
	if pile != NOWHERE:
		var pull := WorldMap.distance(here, pile) - LOOSE_TIMBER_PULL
		if tree == NOWHERE or pull < WorldMap.distance(here, tree):
			var store := _nearest_camp(pile)
			var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
			var count: int = piles[key] - claims.piles.get(key, 0)
			return _start_haul(
				settler, B.Good.TIMBER, count, pile, Settler.FROM_GROUND, store.id
			)
	return _go_and_fell(settler, tree)


## The closest tree marked for this building that nobody is cutting yet.
func _nearest_tree(settler: Settler, claims: Claims, owner: Building) -> Vector2i:
	var here := settler.cell()
	var best := NOWHERE
	var best_gap := INF
	for cell in map.marked:
		if map.marked[cell] != owner.id or claims.trees.has(cell):
			continue
		var gap := WorldMap.distance(here, cell)
		if gap < best_gap or (gap == best_gap and cell < best):
			if map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


func _go_and_fell(settler: Settler, tree: Vector2i) -> bool:
	if tree == NOWHERE:
		return false
	settler.clear_task()
	settler.task = Settler.Task.CHOP
	settler.target = tree
	return _set_off(settler)


## The closest pile of something that nobody is fetching yet.
func _nearest_pile(settler: Settler, claims: Claims, good: int) -> Vector2i:
	var here := settler.cell()
	var best := NOWHERE
	var best_gap := INF
	for key in piles:
		if key.z != good or piles[key] <= claims.piles.get(key, 0):
			continue
		var cell := Vector2i(key.x, key.y)
		var gap := WorldMap.distance(here, cell)
		if gap < best_gap or (gap == best_gap and cell < best):
			if map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


func _nearest_camp(from: Vector2i) -> Building:
	var best: Building = null
	for camp in buildings:
		if camp.done and camp.kind == Defs.LUMBER_CAMP:
			if best == null or WorldMap.distance(from, camp.cell) < WorldMap.distance(from, best.cell):
				best = camp
	return best


## Timber for a building site, out of what was set aside for it.
func _find_timber_for(settler: Settler, claims: Claims, site: Building) -> bool:
	var expected: int = claims.inbound.get(Vector2i(site.id, B.Good.TIMBER), 0)
	var wanted := site.timber_missing() - expected
	return wanted > 0 and _fetch_timber(settler, claims, site, wanted)


## Brings up to `wanted` loads from the store that is the shortest walk, or from
## where they lie if none has any.
func _fetch_timber(settler: Settler, claims: Claims, to: Building, wanted: int) -> bool:
	var best: Building = null
	var best_score := INF
	var best_count := 0
	for store in buildings:
		var claimed: int = claims.stock.get(Vector2i(store.id, B.Good.TIMBER), 0)
		var count := store.amount(B.Good.TIMBER) - claimed
		if not store.keeps(B.Good.TIMBER) or count <= 0:
			continue
		var score := WorldMap.distance(settler.cell(), store.cell)
		score += WorldMap.distance(store.cell, to.cell)
		if score < best_score:
			best = store
			best_score = score
			best_count = count
	if best != null:
		return _start_haul(
			settler, B.Good.TIMBER, mini(wanted, best_count), best.cell, best.id, to.id
		)
	var pile := _nearest_pile(settler, claims, B.Good.TIMBER)
	if pile == NOWHERE:
		return false
	var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
	var lying := piles[key] - int(claims.piles.get(key, 0))
	return _start_haul(
		settler, B.Good.TIMBER, mini(wanted, lying), pile, Settler.FROM_GROUND, to.id
	)


## Takes barrels from the landing place, or from a storehouse that is being emptied,
## to the closest storehouse with room. What there is no room for goes from a
## storehouse to the landing place. Once there are none left that someone isn't
## already seeing to, they are done.
func _find_moving_work(settler: Settler, claims: Claims, from: Building) -> bool:
	var good := B.Good.FOOD
	var count := 0
	var goods := B.FOODS.duplicate()
	if from.emptying:
		goods.append(B.Good.SEED)
	for each: B.Good in goods:
		if count <= 0:
			good = each
			count = from.amount(each) - int(claims.stock.get(Vector2i(from.id, each), 0))
	var store := _closest_storehouse(from, claims, 0 if good == B.Good.SEED else 1)
	if store == null and from.emptying:
		store = buildings[0]
	if count <= 0 or store == null:
		_send_home(settler)
		return false
	if good != B.Good.SEED:
		count = mini(count, store.food_room() - _food_coming(store, claims))
	return _start_haul(settler, good, count, from.cell, from.id, store.id)


## Sends someone to fetch up to `count`, or as much as one person can carry.
func _start_haul(
	settler: Settler, good: int, count: int, from: Vector2i, from_id: int, to_id: int
) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.HAUL
	settler.good = good as B.Good
	settler.load = mini(count, B.LOAD[good])
	settler.target = from
	settler.from_id = from_id
	settler.to_id = to_id
	return _set_off(settler)


## Sends someone to do a job that is done beside a building.
func _start_at(settler: Settler, task: Settler.Task, id: int) -> bool:
	settler.clear_task()
	settler.task = task
	settler.to_id = id
	return _set_off(settler)


## Plans the walk for the current part of a task. Drops the task if there is no
## way there.
func _set_off(settler: Settler) -> bool:
	var here := settler.cell()
	var goal := settler.target
	match settler.task:
		Settler.Task.HAUL:
			if settler.carrying != B.Good.NONE:
				goal = _cell_beside_building(settler, settler.to_id)
			elif settler.from_id != Settler.FROM_GROUND:
				goal = _cell_beside_building(settler, settler.from_id)
		Settler.Task.BUILD, Settler.Task.COOK, Settler.Task.FISH, Settler.Task.FARM:
			var place := building_by_id(settler.to_id)
			if place.is_field():
				goal = _cell_in_field(settler, place)
			else:
				goal = _cell_beside_building(settler, settler.to_id)
		Settler.Task.EAT:
			goal = _seat(settler, settler.to_id)
	if not map.is_walkable(goal) or not map.reachable(here, goal):
		_give_up(settler)
		return false
	settler.path = map.find_path(here, goal)
	if settler.task == Settler.Task.CHOP and not settler.path.is_empty():
		settler.path.pop_back()  # Stand beside the tree, not under it.
	return true


## Where to stand to use a building. Builders spread out around it.
func _cell_beside_building(settler: Settler, id: int) -> Vector2i:
	var here := settler.cell()
	var spots: Array[Vector2i] = []
	for spot in map.cells_beside(building_by_id(id).rect()):
		if map.reachable(here, spot):
			spots.append(spot)
	if spots.is_empty():
		return NOWHERE
	if settler.task == Settler.Task.BUILD:  # A big crew needs more room than that.
		var crew := workers_at(id)
		if crew.size() > spots.size():
			spots = _cells_around(building_by_id(id).rect(), crew.size())
		return spots[maxi(0, crew.find(settler.id)) % spots.size()]
	if settler.task != Settler.Task.HAUL:
		return spots[settler.id % spots.size()]
	var best := spots[0]
	for spot in spots:
		if WorldMap.distance(here, spot) < WorldMap.distance(here, best):
			best = spot
	return best


## Cuts away at a tree. Each load that comes off it is carried in before cutting
## the next, and the tree falls with the last.
func _chop(settler: Settler) -> void:
	var before: int = map.cuts.get(settler.target, 0)
	var cuts := before + settler.chop_rate()
	map.cuts[settler.target] = cuts
	var loads := cuts / B.CUT_TICKS - before / B.CUT_TICKS
	if loads == 0:
		return
	if cuts >= B.CHOP_TICKS:
		map.fell_tree(settler.target)
		trees_felled += 1
	_add_pile(settler.target, B.Good.TIMBER, loads)
	loads_cut += loads
	settler.clear_task()


## Called on reaching either end of a haul.
func _haul(settler: Settler) -> void:
	if settler.carrying == B.Good.NONE:
		if settler.good == B.Good.WATER:  # There is always more where it came from.
			var well := building_by_id(settler.from_id)
			settler.water = well_water(well) if well != null else shore_water()
		elif settler.from_id == Settler.FROM_GROUND:
			_take_from_pile(Vector3i(settler.target.x, settler.target.y, settler.good), settler.load)
		else:
			building_by_id(settler.from_id).add(settler.good, -settler.load)
		settler.carrying = settler.good
		_set_off(settler)
		return
	var building := building_by_id(settler.to_id)
	if settler.carrying == B.Good.WATER:
		building.foul += settler.load * settler.water
	if building.done:
		building.add(settler.carrying, settler.load)
	else:
		building.delivered += settler.load
	settler.carrying = B.Good.NONE
	settler.clear_task()


func _build(settler: Settler) -> void:
	var site := building_by_id(settler.to_id)
	if site.work >= site.work_allowed() or weather.stops_building():
		settler.clear_task()
		return
	site.work = mini(site.work + settler.build_rate(), site.work_allowed())
	if site.work >= int(site.def()["work"]):
		_finish(site)
	elif site.is_field():
		_end_stint(settler, B.DIG_STINT)


func _finish(site: Building) -> void:
	site.done = true
	if not site.is_open():
		map.block(site.rect())
	revision += 1
	for settler in settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == site.id:
			settler.clear_task()
	if site.job() == Defs.Job.COOK:
		site.add(B.Good.TIMBER, B.START_FIREWOOD)
	if site.job() == Defs.Job.NONE:
		_release(site)
	if site.kind == Defs.TRADING_POST:
		neighbors.plan_visit(B.FIRST_VISIT, rng)
	if site.kind == Defs.STOREHOUSE:
		_tell({
			"kind": "storehouse", "name": site.title(), "barrels": buildings[0].food(),
		})
	if site.kind == Defs.WELL:
		_tell({"kind": "well", "sweet": site.sweet})
	_move_piles_off(site)

	if neighbors.path.any(func(step: Vector2i) -> bool: return not map.is_walkable(step)):
		_send_party(neighbors.path.back())

	var beside := map.cells_beside(site.rect())
	for settler in settlers:
		if not map.is_walkable(settler.cell()):
			var here := settler.cell()
			var out := beside[0]
			for spot in beside:
				if WorldMap.distance(here, spot) < WorldMap.distance(here, out):
					out = spot
			settler.pos = Vector2(out)
			_replan(settler)
		else:
			for step in settler.path:
				if not map.is_walkable(step):
					_replan(settler)
					break


func _replan(settler: Settler) -> void:
	if settler.is_busy():
		_set_off(settler)
	else:
		settler.clear_task()


## Drops the task, and puts down whatever was being carried.
func _give_up(settler: Settler) -> void:
	if settler.carrying != B.Good.NONE:
		if settler.carrying != B.Good.WATER:  # That just runs away.
			_add_pile(settler.cell(), settler.carrying, settler.load)
		settler.carrying = B.Good.NONE
	settler.clear_task()
	settler.wait = B.RETRY_TICKS


func _claims() -> Claims:
	var claims := Claims.new()
	for settler in settlers:
		match settler.task:
			Settler.Task.CHOP:
				claims.trees[settler.target] = true
			Settler.Task.HAUL:
				var going := Vector2i(settler.to_id, settler.good)
				claims.inbound[going] = claims.inbound.get(going, 0) + settler.load
				if settler.carrying != B.Good.NONE:
					continue
				if settler.from_id == Settler.FROM_GROUND:
					var pile := Vector3i(settler.target.x, settler.target.y, settler.good)
					claims.piles[pile] = claims.piles.get(pile, 0) + settler.load
				else:
					var store := Vector2i(settler.from_id, settler.good)
					claims.stock[store] = claims.stock.get(store, 0) + settler.load
	return claims


# --- Goods and buildings -----------------------------------------------------


func _add_building(kind: String, cell: Vector2i) -> Building:
	var building := plan_building(kind, cell)
	building.id = _next_building_id
	_next_building_id += 1
	buildings.append(building)
	revision += 1
	return building


## Timber already lying on a site counts as delivered. Nobody has to carry it.
## Any more than it needs is moved out of the way.
func _use_timber_on_site(site: Building) -> void:
	for cell in WorldMap.cells_in(site.rect()):
		var key := Vector3i(cell.x, cell.y, B.Good.TIMBER)
		var used := mini(piles.get(key, 0), site.timber_missing())
		if used <= 0:
			continue
		site.delivered += used
		piles[key] -= used
		if piles[key] == 0:
			piles.erase(key)
		revision += 1
		_call_off_fetching(key)
	_move_piles_off(site)


## Nothing left on a site may be shut in under the building.
func _move_piles_off(site: Building) -> void:
	for key: Vector3i in piles.keys():
		if not site.rect().has_point(Vector2i(key.x, key.y)):
			continue
		var beside := map.cells_beside(site.rect())
		var to := beside[0]
		for spot in beside:
			if building_at(spot) == null:
				to = spot
				break
		var count := piles[key]
		piles.erase(key)
		_add_pile(to, key.z, count)
		_call_off_fetching(key)


## Anyone on their way to fetch from this pile needs something else to do.
func _call_off_fetching(key: Vector3i) -> void:
	for settler in settlers:
		if (
			settler.task == Settler.Task.HAUL
			and settler.carrying == B.Good.NONE
			and settler.from_id == Settler.FROM_GROUND
			and settler.target == Vector2i(key.x, key.y)
			and settler.good == key.z
		):
			_give_up(settler)


func _add_pile(cell: Vector2i, good: int, count: int) -> void:
	var key := Vector3i(cell.x, cell.y, good)
	piles[key] = piles.get(key, 0) + count
	revision += 1


func _take_from_pile(key: Vector3i, count: int) -> void:
	piles[key] -= count
	if piles[key] <= 0:
		piles.erase(key)
	revision += 1


## Where someone idle passes the time: around a storehouse, with as many people at
## each, or at the landing place until there is one.
func _gathering_place(settler: Settler) -> Vector2i:
	var counts: Dictionary[int, int] = {}
	for building in buildings:
		if building.done and building.kind == Defs.STOREHOUSE:
			counts[building.id] = 0
	if counts.is_empty():
		settler.gathers_at = 0
		return _gathering_cell()
	for other in settlers:
		if other.site == 0 and counts.has(other.gathers_at):
			counts[other.gathers_at] += 1
	var quietest: int = counts.keys()[0]
	for id in counts:
		if counts[id] < counts[quietest]:
			quietest = id
	# People only change places to even things out, so they don't mill about.
	if counts.get(settler.gathers_at, counts[quietest] + 2) > counts[quietest] + 1:
		settler.gathers_at = quietest
	var rect := building_by_id(settler.gathers_at).rect()
	return rect.position + rect.size / 2


## A spot by the landing place that is always open ground.
func _gathering_cell() -> Vector2i:
	return map.landing + Vector2i(-1, 0)


func _cells_around(rect: Rect2i, count: int) -> Array[Vector2i]:
	var queue := map.cells_beside(rect)
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in queue:
		seen[cell] = true
	var next := 0
	while queue.size() < count and next < queue.size():
		for step in WorldMap.ORTHOGONAL:
			var beside := queue[next] + step
			if not seen.has(beside) and map.is_walkable(beside):
				seen[beside] = true
				queue.append(beside)
		next += 1
	return queue


# --- Saving ------------------------------------------------------------------


func to_json() -> String:
	return JSON.stringify(to_dict(), "", true, true)


func to_dict() -> Dictionary:
	var settler_list := []
	for settler in settlers:
		settler_list.append(settler.to_dict())
	var building_list := []
	for building in buildings:
		building_list.append(building.to_dict())
	var pile_keys := piles.keys()
	pile_keys.sort()
	var pile_list := []
	for key: Vector3i in pile_keys:
		pile_list.append([key.x, key.y, key.z, piles[key]])
	return {
		"version": SAVE_VERSION,
		# 64-bit numbers don't survive JSON, so these are kept as text.
		"rng_seed": str(rng.seed),
		"rng_state": str(rng.state),
		"tick_count": tick_count,
		"axes": axes,
		"trees_felled": trees_felled,
		"loads_cut": loads_cut,
		"barrels_caught": barrels_caught,
		"barrels_cooked": barrels_cooked,
		"barrels_eaten_cold": barrels_eaten_cold,
		"barrels_spoiled": barrels_spoiled,
		"food_bought": food_bought,
		"seed_bought": seed_bought,
		"corn_grown": corn_grown,
		"corn_before_season": corn_before_season,
		"last_season_corn": last_season_corn,
		"parties": parties.map(func(each: Expedition) -> Dictionary: return each.to_dict()),
		"reports": reports.duplicate(true),
		"unlock_all": unlock_all,
		"unlocked": unlocked.keys(),
		"copper": copper,
		"neighbors": neighbors.to_dict(),
		"ship": ship.to_dict(),
		"next_settler_id": _next_settler_id,
		"loads_burned": loads_burned,
		"ration": ration,
		"dead": dead.duplicate(true),
		"deaths_lately": deaths_lately.duplicate(),
		"last_harvest": last_harvest,
		"last_safe_return": last_safe_return,
		"last_rain": last_rain,
		"news": news.duplicate(true),
		"news_count": news_count,
		"needs_off": needs_off,
		"next_building_id": _next_building_id,
		"map": map.to_dict(),
		"weather": weather.to_dict(),
		"settlers": settler_list,
		"buildings": building_list,
		"piles": pile_list,
	}


## JSON turns every number into a decimal. These lists only hold whole ones.
func _whole_numbers(list: Array) -> Array:
	var fixed := []
	for item: Dictionary in list:
		var copy := {}
		for key: String in item:
			copy[key] = int(item[key]) if item[key] is float else item[key]
		fixed.append(copy)
	return fixed


func from_dict(data: Dictionary) -> void:
	rng.seed = String(data["rng_seed"]).to_int()
	rng.state = String(data["rng_state"]).to_int()
	tick_count = int(data["tick_count"])
	axes = int(data["axes"])
	trees_felled = int(data["trees_felled"])
	loads_cut = int(data["loads_cut"])
	barrels_caught = int(data["barrels_caught"])
	barrels_cooked = int(data["barrels_cooked"])
	barrels_eaten_cold = int(data["barrels_eaten_cold"])
	barrels_spoiled = int(data["barrels_spoiled"])
	food_bought = int(data["food_bought"])
	seed_bought = int(data["seed_bought"])
	corn_grown = int(data["corn_grown"])
	corn_before_season = int(data["corn_before_season"])
	last_season_corn = int(data["last_season_corn"])
	unlock_all = data["unlock_all"]
	unlocked.clear()
	for unlock: Variant in data["unlocked"]:
		unlocked[int(unlock)] = true
	parties.clear()
	for entry: Dictionary in data["parties"]:
		var party := Expedition.new()
		party.from_dict(entry)
		parties.append(party)
	reports.assign(_whole_numbers(data["reports"]))
	copper = int(data["copper"])
	neighbors.from_dict(data["neighbors"])
	ship.from_dict(data["ship"])
	_next_settler_id = int(data["next_settler_id"])
	loads_burned = int(data["loads_burned"])
	ration = int(data["ration"]) as B.Ration
	dead.assign(_whole_numbers(data["dead"]))
	deaths_lately.clear()
	for when: Variant in data["deaths_lately"]:
		deaths_lately.append(int(when))
	last_harvest = int(data["last_harvest"])
	last_safe_return = int(data["last_safe_return"])
	last_rain = int(data["last_rain"])
	news.assign(_whole_numbers(data["news"]))
	news_count = int(data["news_count"])
	needs_off = data["needs_off"]
	_next_building_id = int(data["next_building_id"])
	map.from_dict(data["map"])
	weather.from_dict(data["weather"])
	settlers.clear()
	for entry: Dictionary in data["settlers"]:
		var settler := Settler.new()
		settler.from_dict(entry)
		settlers.append(settler)
	buildings.clear()
	for entry: Dictionary in data["buildings"]:
		var building := Building.new()
		building.from_dict(entry)
		buildings.append(building)
	piles.clear()
	for entry: Array in data["piles"]:
		piles[Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))] = int(entry[3])
	revision += 1
