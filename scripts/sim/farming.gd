extends RefCounted
## Fields and seed corn. What else can be grown is in crops.gd. People at a field see it through from digging to
## harvest, and then they are free.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Food := preload("res://scripts/sim/food.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Households := preload("res://scripts/sim/households.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## What there is to do in a field now.
static func farm_work(field: Building) -> String:
	match field.crop.state:
		Crop.State.GROWING:
			return "hoeing"
		Crop.State.RIPE:
			return "picking"
	return "planting"


## The corn brought in this season, or last season while there is more of that.
static func season_corn(sim: Colony) -> int:
	return maxi(sim.corn_grown - sim.corn_before_season, sim.last_season_corn)


## Whether it is the time of year for it. Where the player chooses crops it depends on the `field`, and its seed too.
static func can_plant(sim: Colony, field: Building = null) -> bool:
	if sim.picks_work:
		return field != null and Crops.can_sow(sim, field)
	return Calendar.is_between(sim.day(), B.PLANT_FROM, B.PLANT_BY)


## Fields that have yet to be sown, whether or not they have been dug.
static func unplanted(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool:
		return each.is_field() and each.crop.state == Crop.State.NONE
	)


## Whether a field dug here could still be planted before it is too late this
## year, if everyone who fits were put to digging it.
static func grows_this_year(sim: Colony, plan: Building) -> bool:
	if sim.picks_work:
		return Crops.has_choice(sim, plan)
	var digging := ceili(Construction.days_for(plan, plan.workers_full() * sim.work_speed / 100.0))
	return can_plant(sim) and Calendar.days_until(sim.day(), B.PLANT_BY) >= digging


## Seed corn that isn't spoken for: more than the fields still need. Less than 0
## if they are short.
static func seed_to_spare(sim: Colony) -> int:
	var spare := sim.total_on_ground(B.Good.SEED) + seed_in_store(sim)
	var needed: Dictionary[int, int] = {}
	for field in unplanted(sim):
		needed[field.id] = B.SEED_PER_FIELD - field.amount(B.Good.SEED)
	for settler in sim.settlers:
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
static func has_seed(building: Building) -> bool:
	return building.keeps(B.Good.SEED) and not building.is_field()


static func seed_in_store(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		total += building.amount(B.Good.SEED) if has_seed(building) else 0
	return total


## Seed saved from a harvest over what the field needs itself, waiting to be taken
## to a store.
static func extra_seed(field: Building) -> int:
	if field.job() != Defs.Job.FARM or field.crop.state != Crop.State.NONE:
		return 0
	return maxi(0, field.amount(B.Good.SEED) - B.SEED_PER_FIELD)


## Whether a field waits for seed corn, with none on its way. It can be brought at
## any time of year, and lies there until it can be planted.
static func lacks_seed(sim: Colony, field: Building) -> bool:
	if sim.picks_work or field.job() != Defs.Job.FARM or field.crop.state != Crop.State.NONE:
		return false
	return field.amount(B.Good.SEED) + sim.on_the_way(field, B.Good.SEED) < B.SEED_PER_FIELD


## Why the seed corn can't be eaten, or "" if it can: only when there is nothing
## else.
static func eat_seed_problem(sim: Colony) -> String:
	if sim.total_stored(B.Good.SEED) == 0:
		return "There is no seed corn."
	return "There is other food to eat first." if sim.total_food() > 0 else ""


## Barrels a field will come to if its people go on as they are.
static func harvest_forecast(sim: Colony, field: Building) -> int:
	return field.crop.forecast(sim.workers_at(field.id).size())


## About how many barrels its people can pick and carry in before the frost.
static func picked_by_frost(sim: Colony, field: Building) -> int:
	var far := INF
	for store in sim.buildings:
		if store.is_food_store() and store.room() > 0:
			far = minf(far, WorldMap.distance(store.cell, field.cell))
	var labor: float = B.PICK_TICKS + far * 2.0 / (B.WALK_SPEED * B.LOAD[B.Good.CORN])
	var days := maxi(0, Calendar.days_until(sim.day(), B.FROST))
	var hands := 0.0
	for settler in sim.settlers:
		if settler.site == field.id and not settler.refuses:
			hands += Morale.pace(sim, settler) / 100.0
	return mini(field.crop.left, int(hands * days * B.TICKS_PER_DAY * B.PICKING_PACE / (100.0 * labor)))


## The corn grows, ripens and dies by the day.
static func new_farm_day(sim: Colony) -> void:
	if Calendar.is_on(sim.day(), B.PLANT_FROM):
		sim.last_season_corn = sim.corn_grown - sim.corn_before_season
		sim.corn_before_season = sim.corn_grown
	for field in sim.buildings:
		if field.is_field() and field.crop.new_day(sim.weather.raining):
			sim.tell({"kind": "ripe", "name": field.title(), "corn": field.crop.size, "crop": field.crop.kind}, field)
	if Calendar.is_on(sim.day(), B.FROST):
		_freeze_fields(sim)
	elif Calendar.is_on(sim.day(), B.FROST_REMINDER):
		var standing := sim.buildings.filter(func(each: Building) -> bool:
			return each.crop.state != Crop.State.NONE and not each.crop.is_hardy()
		)
		if not standing.is_empty():
			sim.tell({"kind": "frost_soon", "fields": standing.size()}, standing[0])
	if sim.picks_work:
		Crops.new_day(sim)
		return
	var waiting := unplanted(sim).size()
	if waiting == 0:
		return
	if Calendar.is_on(sim.day(), B.PLANT_FROM):
		sim.tell({"kind": "plant", "fields": waiting}, unplanted(sim)[0])
	elif Calendar.is_on(sim.day(), B.PLANT_REMINDER):
		sim.tell({"kind": "plant_soon", "fields": waiting}, unplanted(sim)[0])
	elif Calendar.is_on(sim.day() - 1, B.PLANT_BY):
		sim.tell({"kind": "plant_late", "fields": waiting}, unplanted(sim)[0])


static func _freeze_fields(sim: Colony) -> void:
	for field in sim.buildings:
		if field.crop.state == Crop.State.NONE or field.crop.is_hardy():
			continue
		sim.tell({"kind": "frost", "name": field.title(), "corn": field.crop.freeze(), "crop": field.crop.kind}, field)
		if sim.picks_work:
			Crops.clear(field)
		stop_farming(sim, field)


## Farmers bring the seed and sow it, keep the weeds down while it grows, then
## pick it and carry it in. When there is nothing more to do until next spring,
## they are free to go.
static func find_farm_work(sim: Colony, settler: Settler, claims: Claims, field: Building) -> bool:
	var state := field.crop.state
	var good := Food.first_food(field) if sim.picks_work and field.food() > 0 else B.Good.CORN
	var corn := field.amount(good)
	corn -= claims.stock.get(Vector2i(field.id, good), 0)
	if corn >= B.LOAD[B.Good.CORN] or (corn > 0 and state == Crop.State.NONE):
		var store := Households.harvest_home(sim, settler, claims, field) if good == B.Good.CORN else null
		if store == null:
			store = Hauling.closest_storehouse(sim, field, claims, mini(corn, B.LOAD[B.Good.CORN]))
		if store == null:
			store = sim.buildings[0]
		return Hauling.start_haul(sim, settler, good, corn, field.cell, field.id, store.id)
	if state == Crop.State.NONE and sim.picks_work:
		if field.is_farm() and not Farms.is_ready(sim, field):
			return Farms.find_digging(sim, settler, claims, field)
		if Crops.can_sow(sim, field):
			return Tasks.start_at(sim, settler, Settler.Task.FARM, field.id)
	elif state == Crop.State.NONE:
		var spare := extra_seed(field) - int(claims.stock.get(Vector2i(field.id, B.Good.SEED), 0))
		if spare > 0:
			var store := Hauling.closest_storehouse(sim, field, claims, mini(spare, B.LOAD[B.Good.SEED]))
			if store == null:
				store = sim.buildings[0]
			return Hauling.start_haul(sim, settler, B.Good.SEED, spare, field.cell, field.id, store.id)
		var seed := field.amount(B.Good.SEED)
		if seed >= B.SEED_PER_FIELD and can_plant(sim):
			return Tasks.start_at(sim, settler, Settler.Task.FARM, field.id)
		var short := B.SEED_PER_FIELD - seed
		short -= claims.inbound.get(Vector2i(field.id, B.Good.SEED), 0)
		if short > 0 and Hauling.fetch(sim, settler, claims, field, B.Good.SEED, short):
			return true
	match state:
		Crop.State.SOWING, Crop.State.RIPE:
			return Tasks.start_at(sim, settler, Settler.Task.FARM, field.id)
		Crop.State.GROWING:
			if field.crop.weeds() >= B.HOE_STINT:
				return Tasks.start_at(sim, settler, Settler.Task.FARM, field.id)
			return field.is_farm() and Farms.find_digging(sim, settler, claims, field)
		_:
			if Crews.stage(sim, field) == Colony.Stage.DONE:
				Crews.send_home(sim, settler)
	return false


static func farm(sim: Colony, settler: Settler) -> void:
	var field := sim.building_by_id(settler.to_id)
	var crop := field.crop
	if field.is_farm() and Farms.dig(sim, settler, field):
		return
	match crop.state:
		Crop.State.NONE:
			if not can_plant(sim, field) or (not sim.picks_work and field.amount(B.Good.SEED) < B.SEED_PER_FIELD):
				settler.clear_task()
				return
			if field.is_farm():
				Farms.sow(sim, field)
			elif sim.picks_work:
				sim.seeds[crop.kind] -= 1
			else:
				field.add(B.Good.SEED, -B.SEED_PER_FIELD)
			field.making = 0
			crop.sow(crop.kind == Crops.Kind.MAIZE and (field.fitted if field.is_farm() else Gifts.knows(sim, Gifts.Gift.BEANS)))
		Crop.State.SOWING:
			field.making += 1
			if field.making >= (Farms.sowing(field) if field.is_farm() else B.SOW_TICKS):
				field.making = 0
				crop.start_growing()
				stop_farming(sim, field)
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
				# The first of it is kept for seed, to plant this field next year and another.
				var kept := not sim.picks_work and field.amount(B.Good.SEED) < B.SEED_KEPT
				if Crops.is_food(crop.kind):
					field.add(B.Good.SEED if kept else crop.good(), 1)
					sim.corn_grown += 1
				else:
					sim.leaf += 1
				Tally.add(field, Tally.What.HARVEST)
				if crop.pick():
					sim.tell({"kind": "harvest", "name": field.title(), "corn": crop.last, "crop": crop.kind}, field)
					if sim.picks_work:
						Crops.harvested(sim, field)
					sim.last_harvest = sim.day()
					stop_farming(sim, field)
				settler.clear_task()
				return
	Tasks.end_stint(settler, B.HOE_STINT)


## Everyone in a field looks for something else to do there.
static func stop_farming(sim: Colony, field: Building) -> void:
	field.making = 0
	for settler in sim.settlers:
		if settler.task == Settler.Task.FARM and settler.to_id == field.id:
			settler.clear_task()


## Where in a field to work next. People start well apart and go up one row and
## down the next.
static func cell_in_field(sim: Colony, settler: Settler, field: Building) -> Vector2i:
	var rows: Array[Vector2i] = []
	for y in field.rect().size.y:
		for x in field.rect().size.x:
			var along := x if y % 2 == 0 else field.rect().size.x - 1 - x
			rows.append(field.cell + Vector2i(along, y))
	var here := rows.find(settler.cell())
	if here >= 0:
		return rows[(here + 1) % rows.size()]
	var place := maxi(0, sim.workers_at(field.id).find(settler.id))
	return rows[place * rows.size() / maxi(field.workers_full(), sim.workers_at(field.id).size())]


## When there is nothing else left, the seed corn becomes food.
static func eat_seed(sim: Colony) -> String:
	var problem := eat_seed_problem(sim)
	if problem != "":
		return problem
	var claims := Claims.of(sim)
	for building in sim.buildings:
		var count := building.amount(B.Good.SEED)
		count -= claims.stock.get(Vector2i(building.id, B.Good.SEED), 0)
		if count > 0:
			building.add(B.Good.SEED, -count)
			building.add(B.Good.CORN if building.keeps(B.Good.CORN) else B.Good.FOOD, count)
	sim.revision += 1
	return ""
