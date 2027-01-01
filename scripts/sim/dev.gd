extends RefCounted
## Orders for testing, from the dev panel.

const Children := preload("res://scripts/sim/children.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Water := preload("res://scripts/sim/water.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Health := preload("res://scripts/sim/health.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const War := preload("res://scripts/sim/war.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Commands:
##   {"type": "dev_weather", "hold": Weather.Hold}
##   {"type": "dev_bring_rain"}  it comes in a day
##   {"type": "dev_stock", "good": B.Good, "count": int}  less than 0 takes away
##   {"type": "dev_axes", "count": int}  the same
##   {"type": "dev_copper", "count": int}  the same
##   {"type": "dev_learn", "gift": Gifts.Gift}  the neighbors have taught it
##   {"type": "dev_visit"}  the neighbors come to trade now
##   {"type": "dev_staves", "count": int}  and again
##   {"type": "dev_boards", "count": int}  of clapboard
##   {"type": "dev_ship"}  a ship comes into sight now, or sails if it is here
##   {"type": "dev_store"}  the governor is accused of keeping food back
##   {"type": "dev_arrival"}  the next thing after the first supply comes in. See arrival.gd
##   {"type": "dev_hogs", "count": int}  so many more, as if a ship had landed them
##   {"type": "dev_sailors"}  the ones who trade have two more tools, and an adviser says so
##   {"type": "dev_newcomers"}  an adviser speaks of their first summer
##   {"type": "dev_fire"}  in the first home, or the first building with a roof
##   {"type": "dev_regard", "regard": int}  what they think of the colony, and those far off too
##   {"type": "dev_meet"}  those who live past the edge of the map
##   {"type": "dev_term"}  the governor's three years are up
##   {"type": "dev_chapter", "won": bool}  the chapter ends like that
##   {"type": "dev_reputation", "reputation": int}  what London thinks of the governor
##   {"type": "dev_card", "card": Cards.Card}  that one stays, whether or not a ship is in
##   {"type": "dev_cards"}  people offer to stay, as if a ship were in
##   {"type": "dev_wells"}  every well is about to go bad for good
##   {"type": "dev_tar", "count": int}  barrels of tar, ready for a ship
##   {"type": "dev_leaf", "count": int}  of tobacco
##   {"type": "dev_rank"}  the colony has the next rank, whatever it lacks
##   {"type": "dev_unlock", "on": bool}  everything that can be built
##   {"type": "dev_reveal"}  the whole country has been seen
##   {"type": "dev_boat"}  a shallop, ready to go
##   {"type": "dev_spring"}  the closest one is found
##   {"type": "dev_water"}  every water house is full of sweet water
##   {"type": "dev_ambush"}  on whoever is fetching it, if anyone is in the open
##   {"type": "dev_return"}  explorers come back now
##   {"type": "dev_ripen"}  every field that has been sown
##   {"type": "dev_wear", "percent": int}  how neglected every building is
##   {"type": "dev_break", "id": int, "ruin": bool}  a building breaks down or falls in, or with 0 one of them
##   {"type": "dev_finish", "id": int}  or 0 for every site
##   {"type": "dev_meals", "count": int}  ready at the first kitchen
##   {"type": "dev_hunger", "days": int}  of rest since everyone was full
##   {"type": "dev_morale", "percent": int}  for everyone, for now
##   {"type": "dev_steal"}  somebody sets out to steal a barrel
##   {"type": "dev_sick", "count": int}  this many more, or 0 to make everyone well
##   {"type": "dev_kill", "count": int}  this many die where they stand
##   {"type": "dev_rats", "count": int}  in every store with food, brought ashore if need be
##   {"type": "dev_people", "count": int}  this many more, or fewer if less than 0, as if it had been so from the
##       start: nobody dies or grieves
##   {"type": "dev_families", "count": int}  this many couples come ashore
##   {"type": "dev_women", "count": int}  this many single women do
##   {"type": "dev_birth"}  a child is born at the first homestead with a couple
##   {"type": "dev_grow"}  all the children are grown up
##   {"type": "dev_fish", "percent": int}  left at every spot
##   {"type": "dev_war", "on": bool}  whether there is any fighting in this game
##   {"type": "dev_raid", "size": int, "from": Vector2i}  so many come now, from near there. Leave out
##       "from" for them to choose. With "kind": Battle.Kind.SNIPE and no size, a few shoot from the grass
##   {"type": "dev_warning"}  aggressive neighbors tell the colony to go, and come days later
##   {"type": "dev_attack"}  the great attack that comes once, near the start
##   {"type": "dev_demand"}  the neighbors come with one now
##   {"type": "dev_fighters", "count": int}  how many men they have left to fight with
##   {"type": "dev_burn"}  their town, as if it had been stormed
##   {"type": "dev_drill", "skill": int}  how well drilled everyone is, out of 100
##   {"type": "dev_work", "percent": int}  how fast everyone works, against the usual
##   {"type": "dev_needs", "on": bool}  whether people get hungry and food spoils
static func apply(sim: Colony, command: Dictionary) -> String:
	match command["type"]:
		"dev_war":
			if not command["on"]:
				if sim.war.battle != null:
					return "There is a fight going on."
				var temper := sim.war.temper
				sim.war = WarState.new()
				sim.war.temper = temper
			sim.war.is_on = command["on"]
			sim.revision += 1
			return ""
		"dev_raid":
			return _raid(sim, command.get("size", 0), command.get("from", Colony.NOWHERE))
		"dev_warning":
			if not sim.war.is_on or sim.war.temper != Place.Temper.AGGRESSIVE or sim.war.quarrel >= 0:
				return "They have nothing like that to say."
			War.warn_off(sim)
			return ""
		"dev_attack":
			return _attack(sim)
		"dev_demand":
			if not sim.war.is_on or not Town.stands(sim):
				return "Turn fighting on first." if not sim.war.is_on else "Nobody lives there now."
			Patience.ask(sim)
			return ""
		"dev_fighters":
			sim.war.fighters = clampi(command["count"], 0, sim.war.fighters_most)
			return ""
		"dev_burn":
			if not sim.war.is_on or not Town.stands(sim) or sim.neighbors.is_about():
				return "Turn fighting on first." if not sim.war.is_on else "Not now."
			sim.neighbors.is_met = true
			Town.burn(sim)
			return ""
		"dev_drill":
			for settler in sim.settlers:
				sim.war.skill[settler.id] = int(command["skill"])
			return ""
		"dev_copper":
			sim.copper = maxi(0, sim.copper + int(command["count"]))
			return ""
		"dev_staves":
			sim.staves = maxi(0, sim.staves + int(command["count"]))
			return ""
		"dev_boards":
			sim.clapboard = maxi(0, sim.clapboard + int(command["count"]))
			return ""
		"dev_ship":
			sim.ship.ticks_left = 0
			sim.ship.sails_by = 0  # Full or not.
			if not sim.ship.is_about():
				sim.ship.due = sim.day()
			return ""
		"dev_store":
			if PrivateStore.is_asked(sim):
				return "They have asked already."
			Warnings.say(sim, Warnings.Kind.STORE)
			return ""
		"dev_bring_up":  # As the advisers would in the end: the sail, the smokehouse, and splitting clapboard.
			for kind: Warnings.Kind in [Warnings.Kind.SAIL, Warnings.Kind.GLUT, Warnings.Kind.BOARDS]:
				if kind == int(command["kind"]) and not Warnings.was_said(sim, kind):
					Warnings.say(sim, kind, Warnings.BUILDS[kind])
					return ""
			return "That has been said."
		"dev_arrival":
			if not Arrival.is_on(sim):
				return "It has all come."
			Arrival.go_on(sim)
			return ""
		"dev_cards":
			if not sim.picks_work:
				return "Nobody offers to stay here."
			Cards.deal(sim, true)
			return ""
		"dev_card":
			if not sim.picks_work or sim.cards.has(command["card"]):
				return "Nobody like that offers to stay here."
			Cards.take(sim, command["card"], "Thomas Savage")
			Construction.note_opened(sim)
			return ""
		"dev_wells":
			for well in Water.wells(sim):
				well.dug = sim.day() - (Fittings.LINED_LASTS if well.fitted else Fittings.LASTS) + 1
			return ""
		"dev_hogs":
			sim.hogs += int(command["count"])
			Warnings.say(sim, Warnings.Kind.HOGS, Defs.HOG_PEN)
			return ""
		"dev_sailors":
			if not Sailors.keep_her(sim):
				return "There is no ship whose sailors trade."
			for i in B.WARN_TOOLS:
				Sailors.sell_one(sim)
			Warnings.say(sim, Warnings.Kind.SAILORS)
			return ""
		"dev_newcomers":
			if Health.count_new(sim) == 0:
				return "Everyone here has had a summer."
			Warnings.say(sim, Warnings.Kind.NEWCOMERS)
			return ""
		"dev_fire":
			var roofs := sim.buildings.filter(Fire.can_burn)
			roofs.sort_custom(func(a: Building, b: Building) -> bool: return a.def()["homes"] > b.def()["homes"])
			if roofs.is_empty() or Fire.is_burning(sim):
				return "There is nothing to burn."
			Fire.start(sim, roofs[0])
			return ""
		"dev_learn":
			if sim.learned.has(command["gift"]):
				return "The colony knows that already."
			sim.learned.append(int(command["gift"]))
			sim.revision += 1
			return ""
		"dev_visit":
			return _visit(sim)
		"dev_rank":
			if not sim.picks_work or Ranks.rank(sim) >= Ranks.last(sim):
				return "There is no higher rank here."
			Ranks.promote(sim)
			return ""
		"dev_term":
			Standing.judge(sim, true)
			return ""
		"dev_chapter":
			if not Chapter.is_on(sim):
				return "There is no chapter to end."
			Chapter.finish(sim, command["won"])
			return ""
		"dev_reputation":
			sim.reputation = clampi(command["reputation"], 0, 100)
			return ""
		"dev_regard":
			sim.neighbors.regard = clampi(command["regard"], 0, 100)
			for goal in sim.others:
				sim.others[goal].regard = sim.neighbors.regard
			return ""
		"dev_meet":
			for goal in sim.others:
				sim.others[goal].is_met = true
			return "" if not sim.others.is_empty() else "Nobody lives past the edge of this map."
		"dev_weather":
			sim.weather.set_hold(command["hold"], sim.rng)
			return ""
		"dev_bring_rain":
			sim.weather.bring_rain()
			return ""
		"dev_stock":
			if command["good"] == B.Good.SEED and sim.picks_work:
				for kind: int in Crops.KINDS:
					sim.seeds[kind] = maxi(0, sim.seeds[kind] + int(command["count"]))
				return ""
			return _stock(sim, command["good"], command["count"])
		"dev_casks":
			sim.casks = maxi(0, sim.casks + int(command["count"]))
			return ""
		"dev_tar":
			sim.tar = maxi(0, sim.tar + int(command["count"]))
			return ""
		"dev_leaf":
			sim.leaf = maxi(0, sim.leaf + int(command["count"]))
			return ""
		"dev_axes":
			return _stock(sim, B.Good.AXE, maxi(-Tools.to_give(sim, B.Good.AXE), int(command["count"])))
		"dev_finish":
			return _finish(sim, command["id"])
		"dev_meals":
			for building in sim.buildings:
				if building.job() == Defs.Job.COOK:
					building.cooked = maxi(0, building.cooked + int(command["count"]) * B.MEAL)
					return ""
			return "Build a cook fire first."
		"dev_hunger":
			for settler in sim.settlers:
				settler.hunger = int(command["days"]) * B.TICKS_PER_DAY
				settler.burned = settler.hunger
				settler.since_meal = settler.hunger
			return ""
		"dev_morale":
			for settler in sim.settlers:
				settler.morale = clampi(command["percent"], 0, 100)
			return ""
		"dev_boat":
			sim.boat_from = sim.day()
			return ""
		"dev_steal":
			for settler in sim.settlers:
				if settler.site >= 0 and settler.sick == 0 and settler.carrying == B.Good.NONE and not Staff.is_hired(sim, settler) and Discipline.set_out(sim, settler):
					return ""
			return "There is nothing to steal."
		"dev_sick":
			return _sick(sim, command["count"])
		"dev_kill":
			for i in mini(int(command["count"]), sim.settlers.size()):
				Health.die(sim, sim.settlers[sim.settlers.size() - 1], "sickness")
			return ""
		"dev_rats":
			Rats.come_ashore(sim)
			for building in sim.buildings:
				if Rats.can_live_in(building) and building.food() > 0:
					building.rats = command["count"]
			return ""
		"dev_people":
			return _people(sim, command["count"])
		"dev_families":
			Newcomers.bring_settlers(sim, int(command["count"]) * 2, command["count"])
			sim.revision += 1
			return ""
		"dev_birth":
			return Children.dev_bear(sim)
		"dev_grow":
			return Children.dev_grow(sim)
		"dev_women":
			Newcomers.bring_women(sim, command["count"])
			sim.revision += 1
			return ""
		"dev_fish":
			for spot in sim.map.fish:
				sim.map.fish[spot] = B.MOST_FISH * int(command["percent"]) / 100
			return ""
		"dev_unlock":
			sim.unlock_all = command["on"]
			return ""
		"dev_plans":  # The engineer finishes what he is at, at the end of the day.
			if sim.studying == "":
				return "The engineer has nothing to do."
			sim.studied[sim.studying] = int(Defs.DEFS[sim.studying]["study"])
			return ""
		"dev_reveal":
			sim.map.explore(Vector2i.ONE * WorldMap.SIZE / 2, WorldMap.SIZE)
			return ""
		"dev_spring":
			var spring := WaterHouse.spring_to_find(sim)
			if spring == Colony.NOWHERE:
				return "One is known already, or there are none."
			sim.map.explore(spring, ceili(B.HOLLOW_SIZE) + 2)
			sim.revision += 1
			return ""
		"dev_water":
			var houses := sim.buildings.filter(func(each: Building) -> bool: return each.done and WaterHouse.is_one(each))
			for house: Building in houses:
				house.add(B.Good.WATER, B.WATER_HOUSE_HOLDS - house.amount(B.Good.WATER))
				house.foul = 0
			return "" if not houses.is_empty() else "Build a water house first."
		"dev_ambush":
			if not sim.war.is_on or sim.war.battle != null:
				return "Turn fighting on first." if not sim.war.is_on else "There is a fight going on."
			var out := Ambush.exposed(sim)
			if out.is_empty():
				return "Nobody is out in the open with water to fetch."
			Fighting.creep_up(sim, out[0], true)
			return "" if sim.war.battle != null else "There is no way for them to come."
		"dev_return":
			return _return(sim)
		"dev_wear":
			for building in sim.buildings:
				if Repairs.wears(building):
					building.wear = int(command["percent"]) * Repairs.FULL / 100
			sim.revision += 1
			return ""
		"dev_age":
			for building in sim.buildings:
				if Repairs.wears(building):
					building.built_on -= int(command["days"])
			sim.revision += 1
			return ""
		"dev_break":
			var could := sim.buildings.filter(func(each: Building) -> bool:
				return Repairs.wears(each) and (each.id == command["id"] or command["id"] == 0) and (command["ruin"] or not each.broken)
			)
			if could.is_empty():
				return "Nothing there can break down."
			var which: Building = could[sim.rng.randi_range(0, could.size() - 1)]
			if command["ruin"]:
				Repairs.fall_in(sim, which)
			else:
				Repairs.break_down(sim, which)
			return ""
		"dev_ripen":
			return _ripen(sim)
		"dev_work":
			sim.work_speed = maxi(10, int(command["percent"]))
			return ""
		"dev_needs":
			sim.needs_off = not command["on"]
			return ""
	return "Unknown command."


static func _raid(sim: Colony, size: int, from: Vector2i) -> String:
	if not sim.war.is_on or sim.war.battle != null:
		return "Turn fighting on first." if not sim.war.is_on else "There is a fight going on."
	if size == 0:
		Fighting.begin_sniping(sim)
		return "" if sim.war.battle != null else "Nobody is working far enough out."
	sim.war.attacks += 1
	sim.war.last_raid = sim.day()
	if sim.picks_work and size >= W.WATCHED_FROM:
		War.come_in_force(sim, size)
		return "" if sim.war.battle != null else "There is no way for them to come."
	Fighting.begin(sim, Battle.Kind.ATTACK if size >= W.BURNS_TWO_FROM else Battle.Kind.STORES, size, War.burns(size), from)
	return "" if sim.war.battle != null else "There is no way for them to come."


## Without waiting for the quarrel that leads to it.
static func _attack(sim: Colony) -> String:
	if not sim.war.is_on or sim.war.battle != null:
		return "Turn fighting on first." if not sim.war.is_on else "There is a fight going on."
	if sim.war.attacks > 0:
		return "They have come already."
	if sim.war.quarrel < 0:
		sim.war.quarrel = sim.day()
	sim.war.next_raid = -1
	War.raid(sim)
	return "" if sim.war.battle != null else "There is no way for them to come."


## Those who are missed least go first: nobody who is away or in a fight, and the idle before anyone at work.
static func _people(sim: Colony, count: int) -> String:
	if count > 0:
		Newcomers.bring_settlers(sim, count)
	else:
		var those := sim.settlers.filter(func(each: Settler) -> bool: return each.site >= 0 and not War.has_hold_of(sim, each))
		those.sort_custom(func(a: Settler, b: Settler) -> bool:
			return [int(a.site != 0), int(a.spouse >= 0), -a.id] < [int(b.site != 0), int(b.spouse >= 0), -b.id]
		)
		those = those.slice(0, mini(-count, sim.settlers.size() - 1))
		if those.is_empty():
			return "There is nobody to take away."
		for settler: Settler in those:
			Tasks.give_up(sim, settler)
			Tools.drop(sim, settler)
			sim.settlers.erase(settler)
		count = -those.size()
	sim.landed = maxi(1, sim.landed + count)  # Or London would count them as lost.
	sim.revision += 1
	return ""


## Adds to the first building that keeps these goods, or takes away from any
## that has some nobody is on their way to fetch.
static func _stock(sim: Colony, good: B.Good, count: int) -> String:
	var claims := Claims.of(sim)
	for building in sim.buildings:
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


static func _finish(sim: Colony, id: int) -> String:
	var sites := sim.buildings.filter(func(site: Building) -> bool:
		return not site.done and not site.is_ruin() and (id == 0 or site.id == id)
	)
	if id == 0:
		for cell: Vector2i in sim.map.road_plan.keys():
			sim.map.lay_road(cell)
			sim.revision += 1
	if sites.is_empty() and (id != 0 or sim.map.roads.is_empty()):
		return "There's nothing to finish."
	for site: Building in sites:
		if site.dismantling:
			Dismantling.finish_now(sim, site)
			continue
		for settler in sim.settlers:  # They may be bringing timber it no longer needs.
			if settler.to_id == site.id and settler.task == Settler.Task.HAUL:
				Tasks.give_up(sim, settler)
		if site.kind == Defs.PALISADE:
			Palisade.finish_now(sim, site)
			continue
		_stock(sim, B.Good.TIMBER, -site.timber_missing())  # What was set aside for it.
		site.delivered = int(site.def()["timber"])
		site.work = int(site.def()["work"])
		Construction.finish(sim, site)
	return ""


static func _sick(sim: Colony, count: int) -> String:
	for settler: Settler in sim.settlers.duplicate():
		if count == 0:
			settler.tainted = 0
			settler.taints.fill(0)
			if settler.sick > 0:
				Health.get_well(sim, settler)
		elif count > 0 and settler.sick == 0 and settler.site >= 0:
			Health.fall_sick(sim, settler, Settler.Cause.WATER)
			count -= 1
			if count == 0:
				return ""
	return ""


static func _return(sim: Colony) -> String:
	if sim.parties.is_empty():
		return "Nobody is out exploring."
	for party: Expedition in sim.parties.duplicate():
		Exploring.hurry_home(sim, party)
	return ""


static func _visit(sim: Colony) -> String:
	if not Town.stands(sim):
		return "Nobody lives there now."
	Trading.meet(sim)
	if sim.neighbors.is_about():
		return "They're on their way, or here already."
	Trading.invite(sim)
	return ""


static func _ripen(sim: Colony) -> String:
	var ripened := 0
	for field in sim.buildings:
		if field.crop.state in [Crop.State.SOWING, Crop.State.GROWING]:
			Farming.stop_farming(sim, field)
			field.crop.ripen()
			ripened += 1
			sim.tell({"kind": "ripe", "name": field.title(), "corn": field.crop.size, "crop": field.crop.kind}, field)
	return "" if ripened > 0 else "No field has been sown."
