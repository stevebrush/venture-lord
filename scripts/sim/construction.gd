extends RefCounted
## Putting buildings up: where they can go, what they cost, and the work of building them.
## See dismantling.gd for taking them down.
##
## A building is paid for when it is started: the lumber it costs is set aside, and
## nobody else can use it. What can be built grows with what the colony has done.

const Training := preload("res://scripts/sim/training.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Story := preload("res://scripts/sim/story.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Households := preload("res://scripts/sim/households.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Research := preload("res://scripts/sim/research.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const War := preload("res://scripts/sim/war.gd")
const Water := preload("res://scripts/sim/water.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const WaterTable := preload("res://scripts/sim/water_table.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const Worship := preload("res://scripts/sim/worship.gd")


## Days of building left if this many people without the skill did it.
static func days_for(building: Building, count: float) -> float:
	return float(int(building.def()["work"]) - building.work) / (count * B.TICKS_PER_DAY)


## Days of building left if these people did it, not counting fetching timber.
## Returns -1 for nobody.
static func days_to_build(sim: Colony, building: Building, workers: Array[int]) -> float:
	var rate := 0.0
	for settler in sim.settlers:
		if workers.has(settler.id):
			rate += settler.build_rate() * Morale.pace(sim, settler) / 100.0
	if rate == 0.0:
		return -1.0
	return days_for(building, rate)


## Barrels it would take to do the rest of the building, over and above what the
## same people would eat at rest.
static func food_to_build(sim: Colony, building: Building, workers: Array[int]) -> float:
	var person_days := days_for(building, 1)
	if not workers.is_empty():
		person_days = days_to_build(sim, building, workers) * workers.size()
	return person_days * B.TICKS_PER_DAY * (B.TOIL - 1) / B.BARREL


## Loads of timber that aren't set aside for a building already started. Logs
## still lying about count, since people go and get them if they have to. The fort that Jamestown is waiting for has its lumber
## set aside too, unless that is `with_the_forts`.
static func lumber_to_spare(sim: Colony, with_the_forts := false) -> int:
	var spare := sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER)
	for site in sim.buildings:
		if not site.done and site.kind != Defs.PALISADE:  # A wall only takes what nothing else wants.
			spare -= site.timber_missing()
	for settler in sim.settlers:
		if settler.task != Settler.Task.HAUL or settler.good != B.Good.TIMBER:
			continue
		var to := sim.building_by_id(settler.to_id)
		if to != null and to.kind == Defs.PALISADE and not to.dismantling:
			spare -= settler.load if settler.carrying == B.Good.NONE else 0
		elif settler.carrying != B.Good.NONE:
			# On its way into a store, or to a site that was going to need it.
			spare += settler.load if to.keeps(B.Good.TIMBER) or not to.done else 0
		elif to.done and not to.keeps(B.Good.TIMBER):
			spare -= settler.load  # Firewood that cooks are on their way for.
	if not with_the_forts:
		for wall in Palisade.standing(sim):
			if Fort.is_race(sim, wall):
				spare -= clampi(wall.timber_missing() - sim.on_the_way(wall, B.Good.TIMBER), 0, maxi(0, spare))
	return spare


## Lumber to spare that nobody is on the way for: in the stores, or still lying where it was felled.
static func lumber_in_hand(sim: Colony) -> int:
	var claims := Claims.of(sim)
	var there := 0
	for building in sim.buildings:
		there += _unclaimed(building, claims)
	for key in sim.piles:
		there += _unclaimed_pile(sim, key, claims)
	return clampi(there, 0, maxi(0, lumber_to_spare(sim)))


static func _unclaimed_pile(sim: Colony, key: Vector3i, claims: Claims) -> int:
	return maxi(0, sim.piles[key] - int(claims.piles.get(key, 0))) if key.z == B.Good.TIMBER else 0


static func _unclaimed(building: Building, claims: Claims) -> int:
	return maxi(0, building.amount(B.Good.TIMBER) - int(claims.stock.get(Vector2i(building.id, B.Good.TIMBER), 0))) if building.keeps(B.Good.TIMBER) else 0


## Why so much can't be taken from the stores at once, or "" if it can.
static func in_hand_problem(sim: Colony, count: int) -> String:
	var there := lumber_in_hand(sim)
	return "It takes %d lumber, and you have %d." % [count, there] if there < count else ""


## Takes lumber at once, from the stores and then from wherever it lies. Returns how much there was.
static func take_lumber(sim: Colony, count: int) -> int:
	var claims := Claims.of(sim)
	var left := count
	for building in sim.buildings:
		var taken := mini(_unclaimed(building, claims), left)
		if taken > 0:
			building.add(B.Good.TIMBER, -taken)
			left -= taken
	for key: Vector3i in sim.piles.keys():
		var taken := mini(_unclaimed_pile(sim, key, claims), left)
		if taken > 0:
			sim.piles[key] -= taken
			left -= taken
			if sim.piles[key] == 0:
				sim.piles.erase(key)
	return count - left


## Whether there is lumber, but none of it for burning, as it is all for sites already
## started.
static func is_all_set_aside(sim: Colony) -> bool:
	return lumber_to_spare(sim) <= 0 and sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER) > 0


## Why the colony can't pay for a kind of building, or "" if it can.
static func lumber_problem(sim: Colony, kind: String) -> String:
	return _lumber_needed(sim, Defs.DEFS[kind]["timber"])


static func _lumber_needed(sim: Colony, cost: int) -> String:
	var spare := maxi(0, lumber_to_spare(sim))
	if spare < cost:
		return "You need %d lumber, and have %d." % [cost, spare]
	return ""


## What has to happen before a kind of building can be started, or NONE if
## nothing does any more.
static func waits_for(sim: Colony, kind: String) -> Defs.Unlock:
	var unlock: Defs.Unlock = Defs.DEFS[kind].get("unlock", Defs.Unlock.NONE)
	if kind in Defs.FOR_WAR and not sim.war.is_on:
		return Defs.Unlock.WAR  # Whatever else is so.
	if kind in Defs.FOR_NEEDS and not sim.picks_work or kind in Defs.NOT_THERE and sim.picks_work:
		return Defs.Unlock.LATER
	if sim.picks_work:
		return BuildTree.waits_for(sim, kind)
	if sim.unlock_all:
		return Defs.Unlock.NONE
	if sim.ship.keeps_waiting(kind):
		return Defs.Unlock.SHIP
	var has_happened := true
	match unlock:
		Defs.Unlock.SEED:
			has_happened = sim.has_had_seed
		Defs.Unlock.DEATH:
			has_happened = not sim.dead.is_empty()
		Defs.Unlock.GOLD:
			has_happened = Lading.takes_ore(sim)
		Defs.Unlock.TOLD:
			has_happened = Research.is_suggested(sim, kind)
		Defs.Unlock.RAID:
			has_happened = War.knows_towers(sim)
		Defs.Unlock.HOGS:
			has_happened = sim.hogs > 0
		Defs.Unlock.LATER:
			has_happened = false
		Defs.Unlock.WAR:
			has_happened = War.has_begun(sim)
		Defs.Unlock.SPRING:
			# Nobody thinks of it before they would of a well.
			has_happened = not Water.wells(sim).is_empty() or WaterHouse.knows_a_spring(sim) and (sim.ship.keeps_waiting(Defs.WELL) or Research.is_heard_of(sim, Defs.WELL))
	if has_happened:
		if Research.is_known(sim, kind):
			return Defs.Unlock.NONE
		return Defs.Unlock.PLANS if Research.is_suggested(sim, kind) else Defs.Unlock.TROUBLE
	return unlock


## Remembers when each kind of building could first be built, so that what is new can be marked, and says so.
static func note_opened(sim: Colony) -> void:
	var is_first := sim.opened.is_empty()  # What was there from the start is no news.
	var fresh: Array[String] = []
	for kind in Defs.CAN_BUILD + Defs.FOR_WAR + Defs.FOR_NEEDS:
		if not sim.opened.has(kind) and waits_for(sim, kind) == Defs.Unlock.NONE:
			sim.opened.append(kind)
			if Cards.who_brings(kind) < 0:  # The window for the ship shows those.
				fresh.append(kind)
	if sim.picks_work and not is_first and not sim.unlock_all and not fresh.is_empty():
		sim.tell({"kind": "can_build", "kinds": fresh})


## Whether there is water right beside an area, at its corners too.
static func _touches_water(sim: Colony, rect: Rect2i) -> bool:
	return WorldMap.cells_in(rect.grow(1)).any(func(cell: Vector2i) -> bool: return sim.map.in_bounds(cell) and sim.map.is_water(cell))


## Why a building can't go here, or "" if it can. With `if_all_known`, it is as if the
## whole country had been explored, and every fishing spot found.
static func placement_problem(sim: Colony, kind: String, cell: Vector2i, if_all_known := false, facing := 0) -> String:
	if not Defs.CAN_BUILD.has(kind) and not Defs.FOR_WAR.has(kind) and not Defs.FOR_NEEDS.has(kind) or kind == Defs.PALISADE:
		return "That can't be built."
	var rect := Rect2i(cell, Defs.size_of(kind, facing))
	var planned: Array[Rect2i] = []
	for building in sim.buildings:
		if building.rect().intersects(rect) or building.is_farm() and WorldMap.cells_in(rect).any(building.has_ground):
			return "Something is already there."
		if building.kind == Defs.PALISADE:
			var why := Palisade.in_the_way(building, rect)
			if why != "":
				return why
			if not building.done and not building.dismantling:  # What isn't up yet will be in the way.
				for part in building.posts + building.bulwarks:
					planned.append(Rect2i(part, Vector2i.ONE))
		if not building.done and not building.is_open():
			planned.append(building.rect())
	for spot in WorldMap.cells_in(rect):
		if not sim.map.in_bounds(spot):
			return "That's off the edge of the map."
		if not if_all_known and not sim.map.is_explored(spot):
			return "Nobody has been there yet."
		if sim.map.roads.has(spot) or sim.map.road_plan.has(spot):
			return "There is a road here."
		if sim.map.is_water(spot):
			return "Can't build on water."
		if kind == Defs.WELL and sim.picks_work and WaterTable.problem(sim.map, spot) != "":
			return WaterTable.problem(sim.map, spot)
		if kind == Defs.WELL and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			return "The water in a marsh isn't fit to drink."
		if kind == Defs.FIELD and sim.map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "Nothing will grow in sand."
		if kind == Defs.WELL and sim.map.terrain_at(spot) == WorldMap.Terrain.SAND:
			return "There is only salt water under the beach."
	if not Town.is_gone(sim) and WorldMap.distance(sim.map.town, rect.get_center()) < B.TOWN_KEEPS:
		return "This is your neighbors' land."
	if rect.grow(1).has_point(sim.map.spring) or sim.map.rill.any(rect.has_point):
		return "That would foul the spring."
	if kind not in Defs.BY_THE_WATER and _touches_water(sim, rect):
		return "Too close to the water."
	if kind == Defs.FIELD:
		if not sim.map.is_gentle(rect, Crops.HILL_SLOPE if sim.picks_work else B.FIELD_SLOPE):
			return "It's too steep to plant here."
	elif not sim.map.is_level(rect):
		return "The ground isn't level."
	var trees := Woodcutting.trees_for(sim, null, rect).size()
	if trees > 0 and kind not in [Defs.OUTPOST, Defs.FARM] and not (kind == Defs.FIELD and Gifts.knows(sim, Gifts.Gift.GIRDLING)):
		return "%s in the way. Have a lumber camp cut %s down first." % (
			["1 tree", "it"] if trees == 1 else ["%d trees" % trees, "them"]
		)
	if kind == Defs.FARM and Farms.place_problem(sim, rect, facing) != "":
		return Farms.place_problem(sim, rect, facing)
	if kind == Defs.KITCHEN and not Kitchens.is_by_a_well(sim, rect):
		return "It has to be within %d feet of a well or a water house." % (B.KITCHEN_REACH * B.FEET)
	if kind == Defs.DIGGINGS and not Fishing.is_by_the_water(sim, rect):
		return "The refiners want to dig at the water's edge."
	if kind == Defs.FISHING_STAGE:
		if not Fishing.is_by_the_water(sim, rect):
			return "It has to be at the water's edge."
		if Fishing.spot_beside(sim, rect, if_all_known) == Colony.NOWHERE:
			if sim.picks_work and Fishing.spot_beside(sim, rect, if_all_known, true) != Colony.NOWHERE:
				return "These fish have a seine landing already."
			return "There are no fish here that you know of. Look for ripples in the water."
	# Such as across a river, from where they live.
	var from := Tasks.gathering_cell(sim)
	if WorldMap.cells_in(rect).all(func(spot: Vector2i) -> bool: return not sim.map.reachable(from, spot)):
		return "Nobody can get there."
	if not Defs.DEFS[kind].get("open", false) and sim.map.would_cut_off(Tasks.gathering_cell(sim), rect, planned):
		return "That would block the way through."
	if not Defs.DEFS[kind].get("open", false):
		planned.append(rect)
		if _is_walled_in(sim, rect, planned):
			return "There would be no way to it."
		for building in sim.buildings:
			if building.rect().grow(1).intersects(rect) and _is_walled_in(sim, building.rect(), planned):
				return "That would wall in the %s." % building.title().to_lower()
	return ""


## Whether nobody could stand beside an area once all of these have been built.
static func _is_walled_in(sim: Colony, rect: Rect2i, planned: Array[Rect2i]) -> bool:
	return sim.map.cells_beside(rect).all(func(cell: Vector2i) -> bool:
		return planned.any(func(other: Rect2i) -> bool: return other.has_point(cell))
	)


## A building as it would be if it were placed here. It isn't in the colony yet.
static func plan_building(sim: Colony, kind: String, cell: Vector2i, facing := 0) -> Building:
	var building := Building.new()
	building.kind = kind
	building.cell = cell
	building.facing = posmod(facing, 4) if Defs.can_turn(kind) else 0
	var marsh := 0
	for spot in WorldMap.cells_in(building.rect().grow(B.DAMP_REACH)):
		if sim.map.in_bounds(spot) and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			marsh += 1
	building.damp = mini(marsh, B.DAMPEST)
	building.boggy = WorldMap.cells_in(building.rect()).any(func(spot: Vector2i) -> bool:
		return sim.map.in_bounds(spot) and sim.map.terrain_at(spot) == WorldMap.Terrain.MARSH
	)
	if building.is_farm():
		Farms.lay_out(sim, building)
	elif building.is_field() or kind == Defs.HOMESTEAD:
		var total := 0
		for spot in WorldMap.cells_in(building.rect()):
			total += sim.map.soil_at(spot) if sim.map.in_bounds(spot) else 0
		building.crop.soil = total / building.rect().get_area()
		if sim.picks_work and building.is_field():
			Crops.lay_out(sim, building)
	if kind == Defs.WELL:
		var inside := WorldMap.cells_in(building.rect()).filter(func(spot: Vector2i) -> bool: return sim.map.hollows.has(spot))
		building.sweet = inside.size() * 2 >= building.rect().get_area()
	if kind == Defs.HUNTING_CAMP:
		building.wet = Hunting.how_wet(sim, building)
	if kind == Defs.FISHING_STAGE:
		building.spot = Fishing.spot_beside(sim, building.rect())
	for other in sim.buildings:
		if other.kind == kind:
			building.number = maxi(building.number, other.number + 1)
	return building


## Why a planned building can't be started with these people and, for a lumber
## camp, these trees, which can also be chosen later. Returns "" if it can. Doesn't check the ground it is on.
static func start_problem(sim: Colony, plan: Building, workers: Array[int], trees: Array[Vector2i]) -> String:
	var problem := _lumber_needed(sim, plan.def()["timber"]) if plan.kind != Defs.PALISADE else ""
	if problem == "" and plan.kind == Defs.HOMESTEAD and Homesteads.couple_free(sim).is_empty():
		problem = "It takes a couple with no homestead yet."
	if problem == "" and not sim.picks_work:
		problem = Crews.workers_problem(sim, plan, workers)
	if problem == "" and plan.is_field() and not sim.picks_work and Farming.seed_to_spare(sim) < B.SEED_PER_FIELD:
		problem = "You need seed corn to plant here."
	if problem == "":
		problem = Outposts.food_problem(sim, plan.kind)
	if problem != "" or plan.kind != Defs.LUMBER_CAMP:
		return problem
	for cell in trees:
		if Woodcutting.trees_for(sim, plan, Rect2i(cell, Vector2i.ONE)).is_empty():
			return "Some of those trees can't be cut."
	return ""


static func place_building(
	sim: Colony, kind: String, cell: Vector2i, workers: Array[int], trees: Array[Vector2i],
	facing := 0, crop := -1, clearing := 0
) -> String:
	var problem := placement_problem(sim, kind, cell, false, facing)
	if problem == "" and waits_for(sim, kind) != Defs.Unlock.NONE:
		problem = "That can't be built yet."
	if problem == "":
		problem = start_problem(sim, plan_building(sim, kind, cell, facing), workers, trees)
	if problem != "":
		return problem
	Patience.note_begun(sim, kind, cell)
	var building := add_building(sim, kind, cell, facing)
	if building.is_farm():  # What stands where the shed goes is cut down as it is begun.
		for spot in WorldMap.cells_in(building.rect()):
			if sim.map.trees.has(spot):
				sim.map.fell_tree(spot)
		if Farms.clearing_problem(sim, clearing) == "":
			Farms.set_trees(sim, building, clearing)
	if kind == Defs.LUMBER_CAMP and not sim.picks_work:
		for spot in trees:
			sim.map.marked[spot] = building.id
	sim.map.clear_stumps(building.rect())
	if building.is_field() and sim.picks_work and Crops.KINDS.has(crop):
		Crops.plan(building, crop)
	if building.kind == Defs.FIELD:  # Any trees are girdled, and die where they stand.
		for spot in WorldMap.cells_in(building.rect()):
			if sim.map.trees.has(spot):
				sim.map.girdled[spot] = true
	if kind == Defs.OUTPOST:
		Outposts.found(sim, building)
	elif Outposts.food_for(sim, kind) > 0:
		Outposts.take_food(sim, Outposts.food_for(sim, kind))
	_use_timber_on_site(sim, building)
	if sim.picks_work:
		Homesteads.settle(sim)
		Choosing.look_round(sim)
		return ""
	return Crews.send_workers(sim, building.id, workers)


## Timber for a building site, out of what was set aside for it.
static func find_timber_for(sim: Colony, settler: Settler, claims: Claims, site: Building) -> bool:
	var expected: int = claims.inbound.get(Vector2i(site.id, B.Good.TIMBER), 0)
	var wanted := site.timber_missing() - expected
	return wanted > 0 and Hauling.fetch_timber(sim, settler, claims, site, wanted)


static func build(sim: Colony, settler: Settler) -> void:
	var site := sim.building_by_id(settler.to_id)
	if site.dismantling:
		Dismantling.tear_down(sim, settler, site)
		return
	if site.renewing:
		Repairs.rebuild(sim, settler, site)
		return
	if site.carting:
		Carts.build(sim, settler, site)
		return
	if site.staking:
		Weirs.build(sim, settler, site)
		return
	if site.upgrading:
		Upgrades.build(sim, settler, site)
		return
	if site.training:
		Training.build(sim, settler, site)
		return
	if site.fitting:
		Fittings.fit(sim, settler, site)
		return
	if site.boarding:
		Clapboard.nail_up(sim, settler, site)
		return
	if site.kind == Defs.PALISADE:
		Palisade.build(sim, settler, site)
		return
	if site.work >= site.work_allowed():
		settler.clear_task()
		return
	site.work = mini(site.work + settler.build_rate(), site.work_allowed())
	if site.work >= int(site.def()["work"]):
		finish(sim, site)
	elif site.kind == Defs.FIELD:
		Tasks.end_stint(settler, B.DIG_STINT)


static func finish(sim: Colony, site: Building) -> void:
	site.done = true
	site.built_on = sim.day()
	if site.kind != Defs.PALISADE:  # What stood there from the start had none brought to it, and people went on bringing it some.
		site.delivered = int(site.def()["timber"])
	site.has_keeper = sim.picks_work and site.kind == Defs.HOG_PEN
	note_opened(sim)  # Some wait for another to stand.
	if not site.is_open():
		sim.map.block(site.rect())
		if site.is_farm():  # People go round its fence.
			sim.map.wall_in(site.field())
	elif site.kind == Defs.GRAVEYARD:
		sim.map.wall_in(site.rect())
	elif site.kind == Defs.HOMESTEAD:
		sim.map.block(site.house_rect())
		Homesteads.move_in(sim, site)
	sim.revision += 1
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == site.id:
			settler.clear_task()
	if site.job() in [Defs.Job.COOK, Defs.Job.SMOKE, Defs.Job.BREW]:
		site.add(B.Good.TIMBER, B.START_FIREWOOD)
	if site.job() == Defs.Job.NONE or site.kind == Defs.OUTPOST or site.def().has("staff") or site.has_keeper or Staff.is_place(sim, site):
		Crews.release(sim, site)
	if site.kind == Defs.WATCHTOWER:
		Militia.take_post(sim, site)
	if site.kind in Defs.CHURCHES:
		Worship.open(sim, site)
	if site.kind == Defs.STOREHOUSE:
		sim.tell({
			"kind": "storehouse", "name": site.title(), "barrels": sim.buildings[0].fresh(),
		}, sim.buildings[0] if sim.buildings[0].fresh() > 0 else site)
	if site.kind == Defs.OUTPOST:
		Outposts.look_round(sim, site)
	if site.kind == Defs.WELL:
		site.dug = sim.day()
		sim.tell({"kind": "well", "sweet": site.sweet, "is_first": Water.wells(sim).size() == 1}, site)
	Hauling.move_piles_off(sim, site)

	if sim.neighbors.path.any(func(step: Vector2i) -> bool: return not sim.map.is_walkable(step)):
		Trading.send_party(sim, sim.neighbors.path.back())

	var beside := sim.map.cells_beside(site.rect())
	for settler in sim.settlers:
		if Boats.is_afloat(sim, settler):
			continue
		if not sim.map.is_walkable(settler.cell()):
			var here := settler.cell()
			var out := beside[0]
			for spot in beside:
				if WorldMap.distance(here, spot) < WorldMap.distance(here, out):
					out = spot
			settler.pos = Vector2(out)
			Tasks.replan(sim, settler)
		else:
			for step in settler.path:
				if not sim.map.is_walkable(step) or site.is_farm() and site.has_ground(step):
					Tasks.replan(sim, settler)
					break
	Exploring.mend_ways(sim)


static func add_building(sim: Colony, kind: String, cell: Vector2i, facing := 0) -> Building:
	var building := plan_building(sim, kind, cell, facing)
	building.id = sim.next_building_id
	sim.next_building_id += 1
	sim.buildings.append(building)
	sim.revision += 1
	return building


## Timber already lying on a site counts as delivered. Nobody has to carry it.
## Any more than it needs is moved out of the way.
static func _use_timber_on_site(sim: Colony, site: Building) -> void:
	for cell in WorldMap.cells_in(site.rect()):
		var key := Vector3i(cell.x, cell.y, B.Good.TIMBER)
		var used := mini(sim.piles.get(key, 0), site.timber_missing())
		if used <= 0:
			continue
		site.delivered += used
		sim.piles[key] -= used
		if sim.piles[key] == 0:
			sim.piles.erase(key)
		sim.revision += 1
		Hauling.call_off_fetching(sim, key)
	Hauling.move_piles_off(sim, site)
