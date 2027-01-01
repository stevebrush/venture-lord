extends RefCounted
## What the governor's two advisers make of how the colony is doing, and what the engineer says. They point
## at what is wrong and hint at what to do, and leave the numbers to the player.

const Orders := preload("res://scripts/sim/orders.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Research := preload("res://scripts/sim/research.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Town := preload("res://scripts/sim/town.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MOST := 6  ## Things said at once, the worst first.
const DAYS_FOR_EACH := 4  ## Once they begin they say one thing, and one more after each so many days.
const NEWS_LASTS := 14  ## Days that they go on saying what isn't in the list below.
const NEWS: Array[Warnings.Kind] = [Warnings.Kind.GLOOM, Warnings.Kind.STURGEON, Warnings.Kind.NEWCOMERS, Warnings.Kind.FISH_LEAVE, Warnings.Kind.RATS]
## Where people choose their own work, what they say for as long as it is so and nothing has been built for it.
const SPEAK_OF: Array[Warnings.Kind] = [Warnings.Kind.MANY_SICK, Warnings.Kind.HUNT, Warnings.Kind.WORN]
const FAR_WELL := 12.0  ## Tiles.
const LITTLE_FOOD := 30  ## Days of it.
const MANY_IDLE := 30
const MANY_RATS := 60  ## In one store.
const DRY_COUNTRY := 80  ## Percent of the usual rain.
const DROUGHT_TELLS := Vector2i(6, 10)  ## When the ground shows it, until the harvest.
const DROUGHT_ENDS := Vector2i(9, 1)
const WELL_STOCKED := 30.0  ## Days of food.
## When to spend copper, ahead of the first ship. See Neighbors.copper_worth.
const SAILORS_TOLD := Vector2i(11, 1)
const SAILORS_GONE := Vector2i(3, 1)
## When to go to the neighbors for corn, where they have none to sell before the harvest.
const CORN_IS_IN := Vector2i(9, 10)
const SPARE_COPPER := 10
const FEW_FISH := 0.25
const SETTLED_BY := 120  ## Days before anyone expects much to have been done.
## What the engineer says when he has worked out how to build each.
const PLANS := {
	Defs.WELL: ["We can dig a well", "I've sunk rods all about, and I know now how to line a shaft so it won't fall in. Look for low green ground. That's where I'd dig."],
	Defs.WATCH_HOUSE: ["We can build a watch house", "It's drawn up: a guardroom, with stocks and a whipping post outside. Put it by the stores. It will want men, and fowling pieces."],
	Defs.SMOKEHOUSE: ["We can build a smokehouse", "I've cured a side of venison in a bark hut, and it kept. Give me lumber and I'll build it properly. It will burn wood every day."],
	Defs.CHAPEL: ["We can build a chapel", "I can give them a chapel, with a proper roof, and not an old sail slung between trees. It's slow work, but I think they need it."],
	Defs.KITCHEN: ["We can build a kitchen", "I've found clay that will bake, so we can have bread ovens, in a cellar out of the wet. It has to be close to a well."],
	Defs.COOPERAGE: ["We can build a cooperage", "The cooper and I have found oak that splits clean. Put his shop close to the stores, so he can see to the casks. He'll make staves for London too, if you give him lumber."],
	Defs.HOUSE: ["We can build houses", "I can frame a house for six now, walled with mud and stud, with a loft over it. It takes more lumber than a bunkhouse, but people will live better in one."],
}
const NO_LUMBER := "Every roof takes lumber, and we've nobody felling trees. Set a lumber camp in the woods before anything else."
const NOTHING := "Nothing to trouble you with today. I'd enjoy it while it lasts."
const WINTER_NEARS := 9  ## The month from which being without a roof is urgent.
## What they think caused each kind of sickness, when it has begun to spread.
const SICKNESS := {
	Settler.Cause.WATER: "I think it's the water. We need a well, near where they eat.",
	Settler.Cause.FOOD: "They've been eating from barrels that turned. Clear those out, if there's anything else.",
	Settler.Cause.MARSH: "It's the air on that marsh. I'd have them sleep on firm ground.",
	Settler.Cause.COLD: "It's the cold. They need roofs, and fires under them.",
	Settler.Cause.BODIES: "It's the dead lying about. Get them buried.",
	Settler.Cause.HOGS: "It's the hogs. Nobody should sleep or eat beside a pen.",
	Settler.Cause.CHANCE: "It's only the fever, and it comes to every town. Rest is all that will mend them.",
	Settler.Cause.CAUGHT: "They catch it from each other, lying so close.",
	Settler.Cause.WOUND: "They're hurt, and only rest will mend them.",
}


## What they have to say, the most pressing first: [who, what]. Nothing is said of what is
## being seen to already. For the first days they leave the governor in peace.
static func for_colony(sim: Colony) -> Array[Array]:
	var said: Array[Array] = []
	var day := sim.day() - B.ADVISERS_FROM
	if day < 0:
		return [[Widgets.SAILOR, NOTHING]]
	if not _has(sim, Defs.LUMBER_CAMP) and day < MOST * DAYS_FOR_EACH:  # Everything else waits for it.
		said.append([Widgets.SAILOR, NO_LUMBER])
	if Food.count_hungry(sim) > 0:
		said.append([Widgets.SOLDIER, "Men are going hungry. Nothing else matters until that's put right."])
	elif Food.days_of_food(sim) < LITTLE_FOOD:
		said.append([Widgets.SAILOR, "I've seen the bottom of a barrel before, and it comes up quick. Find more food, or make this last."])
	if Burial.needs_another(sim):
		said.append([Widgets.SOLDIER, "The graveyard is full, God help us, and there are more to bury. Mark out another."])
	elif not sim.bodies.is_empty() and not Warnings.is_coming(sim, Defs.GRAVEYARD):
		said.append([Widgets.SOLDIER, "Get the dead into the ground, and quickly. And bury them inside, where the neighbors can't count them."])
	var is_cold_home := sim.buildings.any(func(each: Building) -> bool: return Winter.needs_wood(sim, each))
	if is_cold_home:
		said.append([Widgets.SOLDIER, "There are hearths gone out, with people lying round them, and not a stick to spare. Fell trees before you build another thing."])
	elif Winter.is_short(sim) and Clapboard.is_worked(sim):
		said.append([Widgets.SAILOR, "Every board those men split is a log off somebody's hearth. There's not wood enough laid in for the winter as it is. Call them off, or cut a good deal more."])
	elif Winter.is_short(sim):
		said.append([Widgets.SAILOR, "There's not wood enough laid in. Every roof will want a fire when it turns cold. Send more men to the lumber camps, and keep some back from building."])
	var news := _news(sim)
	for words in WarWords.advice(sim):
		said.append([Widgets.SOLDIER, words])
	var sickness := _sickness(sim)
	if sickness != "":
		said.append([Widgets.SOLDIER, sickness])
	var water := _water(sim)
	if water != "":
		said.append([Widgets.SOLDIER, water])
	var month: int = Calendar.date(sim.day())["month"]
	var is_roofless := maxi(Housing.housed(sim), Warnings.homes_soon(sim)) < sim.settlers.size() and _count(sim, Defs.STOREHOUSE) > 0
	var is_cold := month >= WINTER_NEARS or month <= 3
	if is_roofless and is_cold and not sickness.contains("the cold"):
		said.append([Widgets.SOLDIER, "I've slept out in the cold on campaign. It sickens men, and then it buries them. They need walls before anything else you've a mind to build."])
	var camped := _camped_out(sim)
	if camped != "" and is_cold and not sickness.contains("the cold"):
		said.append([Widgets.SOLDIER, "The crews at %s sleep in tents, too far from their beds. I'd bring them in before it turns cold, or %s." % [camped, "build them a roof out there, within %d feet" % (B.EATS_WITHIN * B.FEET)]])
	if Lading.is_loading(sim) and not Lading.wants_gold(sim):
		said.append([Widgets.SAILOR, "Captain Nelson has shared his stores with us like an honest man, and he'll go home empty. If there's cedar to spare, I'd put it aboard.%s" % (" London would take it kindly." if Standing.is_judged(sim) else "")])
	elif Lading.is_loading(sim):
		if sim.ship.ore > 0 and Lading.aboard(sim) * 2 < sim.ship.hold:
			said.append([Widgets.SOLDIER, "No talk, no hope and no work but dig gold. If it is gold. I've seen its like in the Low Countries, and it bought nothing. Fill her with lumber and be rid of her."])
		else:
			said.append([Widgets.SAILOR, "Forty sailors are eating from our stores. Fill her hold with lumber, and they'll live on their own." if sim.picks_work else "That ship will lie here till she's full, with forty sailors eating from our stores. London wants gold in her. She'd go sooner with lumber."])
	if _can_fetch_corn(sim):
		said.append([Widgets.SOLDIER, "The %s have their harvest in, by the look of their fields. I'd not wait for them to come to us. Send men up to their town in the shallop, with copper." % sim.neighbors.people()["name"]])
	elif _knows_who_else(sim):
		said.append([Widgets.SAILOR, "All that smoke far up the smaller river is somebody's hearths. They'll have their corn in too. I'd take the shallop up, with copper, and ask."])
	if _sailors_will_trade(sim):
		said.append([Widgets.SAILOR, "When a ship comes in, every sailor aboard trades on the sly. I've done it myself. If you've copper to spend, spend it before they do."])
	if sim.picks_work:
		said.append_array(_weddings(sim))
	if sim.hogs > 0 and Hogs.pens(sim).is_empty() and not Warnings.is_coming(sim, Defs.HOG_PEN):
		said.append([Widgets.SOLDIER, "The hogs are loose, and rooting further off every day. Give them a pen, or eat them while we have them."])
	if sim.thefts > sim.thieves_caught and not _has(sim, Defs.WATCH_HOUSE):
		said.append([Widgets.SOLDIER, "Food is going missing, and nobody is watching the stores. %s" % _plans(sim, Defs.WATCH_HOUSE, "Set a watch.", "Have our engineer work out a watch house.", "There's nobody to spare for a watch in a camp like this. Let us have beds and a meeting house, and be a proper settlement first.")])
	if sim.picks_work:
		for kind in SPEAK_OF:
			var what: String = Warnings.BUILDS[kind]
			if Construction.waits_for(sim, what) == Defs.Unlock.NONE and not _has(sim, what) and Warnings.is_so(sim, kind) and not (kind == Warnings.Kind.MANY_SICK and _has(sim, Defs.SICK_HOUSE)):
				var told := warning(sim, {"kind": kind})
				said.append([told["who"], told["say"]])
	if sim.buildings[0].fresh() > 0 and not _has(sim, Defs.STOREHOUSE):
		said.append([Widgets.SAILOR, "Barrels don't keep on a beach. Every damp night spoils a little more. I'd want a roof over them."])
	var left_out := _left_out(sim)
	if left_out != "":
		said.append([Widgets.SAILOR, left_out])
	if sim.buildings.any(func(each: Building) -> bool: return Kitchens.lacks_wood(sim, each)) and Construction.is_all_set_aside(sim):
		said.append([Widgets.SAILOR, "The cooks have no wood, with lumber lying in plain sight. It's all spoken for, for building. Fell more, or give up one of the sites."])
	if not _has(sim, Defs.LUMBER_CAMP) and sim.day() >= MOST * DAYS_FOR_EACH:
		said.append([Widgets.SAILOR, NO_LUMBER])
	var geese := _geese(sim)
	if geese != "":
		said.append([Widgets.SOLDIER, geese])
	var cold := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.COLD).size()
	var kitchens := _count(sim, Defs.KITCHEN)
	if not _has(sim, Defs.COOK_FIRE) and not _has(sim, Defs.KITCHEN):
		said.append([Widgets.SAILOR, "They're eating out of the barrels, and wasting a good part of it. Give a cook a pot and a fire, and it'd go further."])
	elif cold > sim.settlers.size() / 4 and not Warnings.is_coming(sim, Defs.COOK_FIRE) and not Warnings.is_coming(sim, Defs.KITCHEN):
		said.append([Widgets.SAILOR, "There's still men eating cold out of the barrels. More cooks, or more firewood, or another fire. One of them will cure it."])
	if Standing.would_be(sim) < B.WARNED_BELOW and sim.day() > SETTLED_BY:
		said.append([Widgets.SOLDIER, "I know how councils think. If a ship came today, that letter would be hard reading. %s, and keep men alive." % ("Look to their orders" if Orders.are_given(sim) else "Show them the place is growing")])
	if sim.buildings.any(func(each: Building) -> bool: return each.is_boggy_home()):
		said.append([Widgets.SOLDIER, "We've got men living on a marsh. No army camps in one twice."])
	if sim.ration == B.Ration.SHORT and Food.days_of_food(sim) >= WELL_STOCKED:
		said.append([Widgets.SOLDIER, "There's food enough again. Put them back on full rations, before they learn to hate you for it."])
	if sim.buildings.any(func(each: Building) -> bool: return each.rats >= MANY_RATS):
		said.append([Widgets.SAILOR, "You can hear the rats at night. They breed where the barrels are stacked deepest. %s" % ("There's one cure: more than one storehouse. Two that are half full keep half the rats of one that's packed. Build another, and we'll share the barrels out." if sim.picks_work else "I'd not keep them all in one place." if _count(sim, Defs.STOREHOUSE) < 2 else "I'd set the cooper on those casks." if _wants_a_cooper(sim) else "I'd not hoard what we could eat or trade.")])
	for dock in sim.buildings:
		if dock.done and Fishing.season(sim) == Fishing.Season.USUAL and dock.kind == Defs.FISHING_STAGE and Fishing.fish_left(sim, dock) < FEW_FISH:
			said.append([Widgets.SAILOR, "The nets are coming up light. I'd rest that water a good while."])
			break
	if _wastes_at_a_fire(sim):
		said.append([Widgets.SAILOR, "The kitchen could feed us all now. I'd send the cooks at the old fires to other work, and pull those fires down."])
	if Exploring.has_explored(sim, Expedition.Goal.TOWN) and Widgets.regard(sim.neighbors.regard) in ["cold", "angry"]:
		said.append([Widgets.SOLDIER, "The neighbors have no love for us. Deal fairly when they come, and don't send them home with nothing."])
	if not Exploring.has_explored(sim, Exploring.river_goal(sim)) and Exploring.party_to(sim, Exploring.river_goal(sim)) == null:
		said.append([Widgets.SOLDIER, "London wants to know where that river goes, and so do I. Send the shallop up it, before somebody comes down it to look at us."])
	if sim.map.course.is_empty() and not (sim.picks_work and sim.neighbors.is_met) and not Expedition.Goal.values().any(func(goal: Expedition.Goal) -> bool: return Exploring.trips_done(sim, goal) > 0 or Exploring.party_to(sim, goal) != null):
		said.append([Widgets.SOLDIER, "We know nothing past those trees. I'd sooner go and look than wait for it to come and look at us."])
	if not _has(sim, Defs.KITCHEN) and Research.is_heard_of(sim, Defs.KITCHEN) and not Water.wells(sim).is_empty() and _count(sim, Defs.STOREHOUSE) > 0:
		said.append([Widgets.SAILOR, "There's a well, so there could be a proper kitchen%s, with ovens. Men will do a deal for bread." % _plans(sim, Defs.KITCHEN, "", ", once our engineer has worked it out")])
	if not _has(sim, Defs.KITCHEN) and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE and Upgrades.may_begin(sim, each) and not each.upgrading and Kitchens.is_by_a_well(sim, each.rect())):
		said.append([Widgets.SAILOR, "There's a well by that cook fire. Put ovens and a roof there, and we'd have a proper kitchen. Men will do a deal for bread."])
	if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.SICK_TENT and Upgrades.may_begin(sim, each) and not each.upgrading):
		said.append([Widgets.SOLDIER, "The surgeon can do little in a tent. Put up proper walls and beds there, and more of the sick will get up again."])
	if not _has(sim, Defs.CHAPEL) and sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.MEETING_HOUSE and Upgrades.may_begin(sim, each) and not each.upgrading):
		said.append([Widgets.SOLDIER, "The meeting house was well enough for a camp. Give it tall windows and a bell, and it would be a proper chapel. People would come from farther off, and could marry in it."])
	if not _has(sim, Defs.HOUSE) and Research.is_heard_of(sim, Defs.HOUSE) and sim.settlers.any(func(each: Settler) -> bool: return each.is_woman):
		said.append([Widgets.SAILOR, "There are wives come out now, and a bunkhouse is no place for them. %s" % _plans(sim, Defs.HOUSE, "I'd build them houses.", "Have our engineer work out how to frame them a house.")])
	if sim.seed_bought > 0 and not sim.buildings.any(func(each: Building) -> bool:
		return each.is_field() and each.crop.soil >= B.GOOD_SOIL
	):
		said.append([Widgets.SOLDIER, "My father farmed. He'd look for the biggest oaks, clear them, and plant where they'd stood. Black earth, that's what you want."])
	if _is_drought(sim):
		said.append([Widgets.SOLDIER, "I've never seen ground so dry. %s Look to the river for our food." % (
			"The neighbors' corn is coming up thin." if sim.ship.keeps_waiting(Defs.FIELD) else "Whatever corn we plant will come up thin, and the neighbors' will be no better."
		)])
	if is_roofless and not is_cold:
		said.append([Widgets.SOLDIER, "Sleeping out is no hardship in summer. It won't be summer for ever."])
	if sim.settlers.filter(func(each: Settler) -> bool: return each.site == 0 and not Shifts.is_off(sim, each)).size() > MANY_IDLE:
		said.append([Widgets.SOLDIER, "There's a good many men with nothing to do. They eat the same as the ones who work."])
	if said.is_empty():
		said.append([Widgets.SAILOR, NOTHING])
	for each in news:  # After whatever matters most.
		said.insert(mini(1, said.size()), each)
	return said.slice(0, clampi(1 + day / DAYS_FOR_EACH, 1, MOST))


## What has happened these last days that they would stop anyone to tell, but that is nothing new to build or decide.
## Most of what they warn of is in the rest of the list for as long as it is so.
static func _news(sim: Colony) -> Array[Array]:
	var found: Array[Array] = []
	for given in sim.warnings:
		var kind: Warnings.Kind = given["kind"]
		if kind in NEWS and sim.day() - int(given["day"]) <= NEWS_LASTS and (kind == Warnings.Kind.STURGEON or Warnings.is_so(sim, kind)):
			var told := warning(sim, given)
			found.append([told["who"], told["say"]])
	for given in sim.war.notices:
		if int(given["kind"]) in WarState.ADVICE_ONLY and sim.day() - int(given["day"]) <= NEWS_LASTS:
			found.append([Widgets.SOLDIER, WarWords.notice(sim, given)["say"]])
	return found


## For one of Colony.warnings: the "title", "who" says it and what they "say".
static func warning(sim: Colony, given: Dictionary) -> Dictionary:
	match int(given["kind"]):
		Warnings.Kind.HUNGRY:
			return _says("Men are going hungry", Widgets.SOLDIER, "Hungry men work slowly, then not at all, and after that you bury them. Put every idle hand to finding food, and see that there are cooks at a fire.")
		Warnings.Kind.LOW_FOOD:
			if sim.picks_work:  # There are no rations to cut.
				var can_hunt := Construction.waits_for(sim, Defs.HUNTING_CAMP) == Defs.Unlock.NONE
				return _says("The food is running out", Widgets.SAILOR, "I can see the bottom of the stores from here, and there's no ship I'd swear to. Get more men fishing%s while they've strength for it." % (" and hunting" if can_hunt else ""))
			return _says("The food is running out", Widgets.SAILOR, "I can see the bottom of the stores from here, and there's no ship I'd swear to. Get more men fishing and hunting while they've strength for it. %s" % ("Or cut the rations, and stretch what we have." if given["had_store"] else "With a storehouse, we could keep count, and cut the rations."))
		Warnings.Kind.DEAD:
			return _says("The dead lie unburied", Widgets.SOLDIER, "We can't leave him lying there. The men won't go near the place, and I don't blame them. Mark out a graveyard, before there are more.")
		Warnings.Kind.SICK:
			return _says("Sickness is spreading", Widgets.SOLDIER, "This is how camps die. %s The sick will stay at their work, but don't look for much from them." % ("I think it's the river. %s" % _better_water(sim) if int(given["sick_of"]) == Settler.Cause.WATER and sim.ship.keeps_waiting(Defs.WELL) else SICKNESS[int(given["sick_of"])]))
		Warnings.Kind.WATER:
			if sim.ship.keeps_waiting(Defs.WELL):
				return _says("The river has gone foul", Widgets.SOLDIER, "Taste that. Salt when the tide is in, and slime when it's out. It's all we have to drink, and I think it's what is laying the men low. %s" % _better_water(sim))
			if Water.shore_water(sim) <= B.Water.POOR:
				return _says("The river won't stay sweet", Widgets.SOLDIER, "It drinks well enough now. I've not forgotten last summer, and I don't mean to bury as many in the next. %s" % _plans(sim, Defs.WELL, "Dig a well, close to where they eat.", "I'd have our engineer work out how to sink a well."))
			return _says("The water is turning foul", Widgets.SOLDIER, "Taste that. Salt, and slime. I've seen bad water empty a camp faster than any enemy. %s" % _plans(sim, Defs.WELL, "Dig a well, close to where they eat.", "Ask our engineer to work out a well, before anything else."))
		Warnings.Kind.FISH_LEAVE:
			return _says("The nets are coming up lighter", Widgets.SAILOR, "At home the fish go deep when the water turns cold. I doubt it's any different here, and we've not food enough to sit and wait. The deer won't leave. I'd put our fowling pieces in a hunter's camp, before we need it.")
		Warnings.Kind.ROT:
			return _says("Food has begun to rot", Widgets.SAILOR, "There's barrels gone bad. We heave out the ones that have turned, or the rot would run from one to the next, but it's food lost all the same. %s" % ("And get whatever is still on the beach into the storehouse." if given["had_store"] else "And we need a storehouse. Nothing keeps in the open."))
		Warnings.Kind.RATS:
			return _says("Rats are in the stores", Widgets.SAILOR, "They came off the ship, same as us, and they're eating better. They breed where there's most to eat. %s" % ("There's one cure: build more than one storehouse, and we'll share the barrels out between them." if sim.picks_work else "I'd not keep all of it in one place."))
		Warnings.Kind.NO_FIRE:
			return _says("Nobody is cooking", Widgets.SAILOR, "They're eating out of the barrels, cold, and wasting a good part of it. Build a cook fire and put cooks to it.")
		Warnings.Kind.THEFT:
			return _says("Somebody is stealing food", Widgets.SOLDIER, "There's a barrel broken open in the woods, and nobody will say who did it. A hungry man will do that. So will an angry one. %s" % _plans(sim, Defs.WATCH_HOUSE, "Build a watch house near the stores, and I'll put men in it.", "Ask our engineer to work out a watch house, and I'll put men in it."))
		Warnings.Kind.GLOOM:
			return _says("The men are losing heart", Widgets.SOLDIER, "I don't like the quiet. Men this low steal, and refuse their work, and walk off into the trees. Find out what they complain of, and put some of it right.")
		Warnings.Kind.WINTER:
			return _says("The nights are drawing in", Widgets.SOLDIER, "I don't know what winter is like in this country. I know what it is to lie on the ground through one. Too many of us have no roof, and they take weeks to build.")
		Warnings.Kind.FIREWOOD:
			return _says("There is too little firewood", Widgets.SAILOR, "Every roof will want a fire when it turns cold, and there's not the wood for it. Set more men to felling, and don't build with the last of it.")
		Warnings.Kind.CATCH:
			return _says("Good meat is going to waste", Widgets.SAILOR, "There's fish and venison come in faster than the cooks can use it, and it's green in three days. Smoked, it would keep. Ask our engineer to work out a smokehouse.")
		Warnings.Kind.COLD_MEALS:
			return _says("The cook fires can't keep up", Widgets.SAILOR, "Men are still eating cold out of the barrels, or standing round a fire with no wood to it. We want a proper kitchen, by the well. Ask our engineer to work one out.")
		Warnings.Kind.GRIEF:
			return _says("Too many have died", Widgets.SOLDIER, "That's too many in the ground too fast, and the living have nowhere to take it. %s Ask our engineer to work out a chapel." % ("An old sail slung between trees is no church." if _has(sim, Defs.SAIL_CHURCH) else "They want a church."))
		Warnings.Kind.HOMES:
			return _says("People need homes of their own", Widgets.SAILOR, "They lie thirty to a room, and what one man has on Monday they all have by Sunday. It's no place to put a family, either. %s" % ("Build some houses." if sim.picks_work else "Ask our engineer to work out a house."))
		Warnings.Kind.HOGS:
			return _says("Captain Newport has left us three sows", Widgets.SOLDIER, "Three sows, and thin from the voyage. My father went hungry a whole winter sooner than touch his. Give them a pen and someone to mind them, and they'll breed, and grub out stumps, and leave good black earth behind them. They'll wander off into the woods without one." if sim.picks_work else "Three sows, and thin from the voyage. That's pork for a day or two, if you say so. My father went hungry a whole winter sooner than touch his. Give them a pen, and leave them be, and they'll have young by the autumn, and there'd be more hogs here than people one day. They'll wander off into the woods without one.")
		Warnings.Kind.SAILORS:
			var hers := "A watch at the landing would stop the most of it, and they'll hate you for that." if Sailors.has_watch(sim) else "We've no watch to stop it."
			return _says("Our tools are going to the ship", Widgets.SAILOR, "%d tools gone since she dropped anchor, and there's butter and ship's cheese in half the tents. They row out after dark, and the sailors sell the lot to the %s for furs. I know how it's done, for I've done it. %s You could send her home now, and answer to London for it. Or let it be, if we need the food more than the axes." % [
				sim.ship.tools_had, sim.neighbors.people()["name"], hers
			])
		Warnings.Kind.NEWCOMERS:
			return _says("They weren't here last summer", Widgets.SOLDIER, "The new men say the worst is over. They never saw this place in the heat. I think the sickness will find them first, as it found us. Before it turns hot, I want them drinking from a good well, and under a roof.")
		Warnings.Kind.STURGEON:
			return _says("Sturgeon!", Widgets.SAILOR, "Come down to the water, quick! Fish as long as two men, leaping clear out of the river, more than I've seen in all my years at sea. The whole river's alive with them. Get every net we have in the water!")
		Warnings.Kind.GLUT:
			return _says("The river is full of sturgeon", Widgets.SAILOR, "Come down to the water, quick! Fish as long as two men, leaping clear out of the river. The whole river's alive with them. We'll take more than we can eat, and it's green in three days. The people here lay theirs over a slow fire, and it keeps. Give me lumber for a smokehouse, and wood to burn in it, and we can put some by while they last.")
		Warnings.Kind.ENGINEER:
			return _says("The engineer is ready for you", Widgets.ENGINEER, "I can work out how to build what this place needs, with what there is to be had here. One thing at a time, mind. Tell me what you want first, and I'll come to you when it's done.")
		Warnings.Kind.SAIL:
			var priest := Worship.chaplain(sim)
			return _says("A few of the men are disgruntled", Widgets.SOLDIER, "A few of the men are out of sorts. It's nothing yet, but I've seen where it goes. %s an old sail to hang between some trees, with logs to sit on, so that they've somewhere to stand together and hear a psalm. I'd give %s it." % (["%s has asked me for" % priest.name, "him"] if priest != null else ["Some of the men ask for", "them"]))
		Warnings.Kind.WORN:
			return _says("Things are wearing out", Widgets.SAILOR, "We put it all up in green wood, and it shows. There's boards working loose already, and one day something will give. Build a workshop, and its carpenters will look over the town, and fix what breaks.")
		Warnings.Kind.MANY_SICK:
			return _says("Too many are sick", Widgets.SOLDIER, "One in ten of us is down with it, and they lie among the rest and give it to them. Pitch a tent for the sick, well away from the wells and from where we sleep. It won't cure anyone, but it will keep it from spreading.")
		Warnings.Kind.HUNT:
			return _says("The woods are full of deer", Widgets.SAILOR, "The fish go deep when the water turns cold, and then the nets come up empty. The deer don't leave, and there'll be geese on the marsh. Put a hunter's camp out by the woods.")
		Warnings.Kind.STORE:
			return _says("They say you keep a private store", Widgets.SOLDIER, "I'll say it to your face, as nobody else will. They're saying that you dine on beef and good wine behind that door, while they bury each other. I know what's in there: a dozen barrels, that you'd put by. Share it out, and they'll drink your health. Keep it for the sick, and more of them will get up again, but nobody will believe you. Or open the door and let the council look. They'd have no more to say here. They would in London.")
		Warnings.Kind.REBUILD:
			return _says("Newport offers his sailors", Widgets.NEWPORT, "%s My men lie idle, and eat your bread, and I'm ashamed of it. I have carpenters among them. I can spare them for one thing, and one only: a roof for your stores, or for your people, or somewhere to pray. Mark out the ground, and bring them the lumber." % ("God knows it is a hard thing to cross the sea with bread for you, and see a town burn." if sim.fires > 0 else "This is a poor place to have crossed the sea for."))
		Warnings.Kind.GOLD:
			return _says("The refiners say it is gold", Widgets.NEWPORT, "Look at that! It lies in the bank by the river, and it shines when you wash it. My refiners will swear to it. Give me men to dig, and I'll carry it home to London, and they will bless your name. Or fill my hold with lumber, if you have no faith in it. I sail when I'm full, or when the spring is come.")
		Warnings.Kind.SMOKE:
			return _says("There is smoke far up the river", Widgets.SAILOR, "Up the smaller river, a long way off, and too much of it for one hearth. If that's a town, there's corn in it, and they'll never have seen our copper. %s" % ("I'd go soon. Those sailors have their pockets full of it, and once they start to trade, ours won't buy half so much." if sim.ship.at == Ship.At.HERE else "I'd go before the next ship comes, and her sailors spoil the price."))
		Warnings.Kind.PLANTING:
			return _says("The ground has thawed", Widgets.SOLDIER, "My father would have been out breaking ground by now. We can clear fields, and plant when it's warm. %s And the fish are back, so there's that." % (("We've seed corn in store." if sim.has_had_seed else "It's the %s who have the seed for this country. Ask them for some." % sim.neighbors.people()["name"]) + (" Those who went exploring saw black earth out there, and that's what corn wants." if sim.map.fields.any(sim.map.is_explored) else "")))
		Warnings.Kind.BOARDS:
			return _says("London would like something to sell", Widgets.SAILOR, "The heat's gone, and there's men on their feet again with little to do. When Captain Newport sailed, he said they'd be better pleased at home with something to sell than with any letter. There's good oak here. Split it into clapboard, if you've hands to spare, and the next ship can carry it.")
		Warnings.Kind.PLANS:
			var told: Array = PLANS[given["building"]].duplicate()
			if sim.picks_work:
				told[1] = told[1].replace(", and fowling pieces", "")
			return _says(told[0], Widgets.ENGINEER, told[1])
	return _says("London will not be pleased", Widgets.SOLDIER, "If a ship came in today, I'd not care to carry that letter to you. They can send for you, and put another man at this desk. %s." % ("Look at their orders again" if Orders.are_given(sim) else "Show them something new before then"))


static func _says(title: String, who: String, words: String) -> Dictionary:
	return {"title": title, "who": who, "say": words}


## One thing to say if the engineer has worked out how to build this, another if not, and
## another if it can't be thought of before a ship has come.
static func _plans(sim: Colony, kind: String, ready: String, not_ready: String, no_ship := "") -> String:
	if sim.ship.keeps_waiting(kind) and not sim.unlock_all:
		return no_ship
	return ready if Research.is_known(sim, kind) or sim.unlock_all else no_ship if sim.picks_work else not_ready


static func _wants_a_cooper(sim: Colony) -> bool:
	return Research.is_known(sim, Defs.COOPERAGE) and not _has(sim, Defs.COOPERAGE)


## What to do about the water before anyone can dig a well: find a spring, and have it carried.
static func _better_water(sim: Colony) -> String:
	if Exploring.party_to(sim, Expedition.Goal.SPRING) != null:
		return "The men we sent may find us better."
	if not WaterHouse.knows_a_spring(sim):
		return "There must be springs somewhere in those woods. Send a party to look for one." if not sim.picks_work and WaterHouse.spring_to_find(sim) != Colony.NOWHERE else "Keep them fed, and under a roof. It's all we can do."
	if not _has(sim, Defs.WATER_HOUSE):
		return "There's a clean spring off in the woods, and we drink this. It's a cruel long way, but build a water house by the cooks, and have it carried in."
	var houses := sim.buildings.filter(func(each: Building) -> bool: return each.done and WaterHouse.is_one(each) and not each.dismantling)
	if houses.is_empty():
		return "Get that water house up."
	if houses.any(func(each: Building) -> bool: return sim.workers_at(each.id).size() < Crews.workers_max(sim, each)):
		return "Put more men to carrying from the spring. It's too far for a few to keep us all in water."
	return "Every man that the water house has room for is on that road, and it isn't enough. Build another beside it."


## What they think is making people sick, and what might stop it.
static func _sickness(sim: Colony) -> String:
	if Health.count_ill(sim) == 0:
		return ""
	match Health.main_cause(sim):
		Settler.Cause.WATER:
			if Warnings.is_coming(sim, Defs.WELL):
				return ""
			var wells := Water.wells(sim)
			if wells.is_empty() and sim.buildings.any(func(each: Building) -> bool: return each.done and WaterHouse.is_one(each) and each.amount(B.Good.WATER) > 0):
				return "It was the river did this. What comes from the water house is clean, so keep it coming, and it should pass."
			if wells.is_empty():
				return "I think it's the water. I've seen it empty a camp faster than any enemy. %s" % _plans(sim, Defs.WELL, "Dig a well.", "Set our engineer on to a well, and let nothing else come before it.", _better_water(sim))
			if wells.any(func(well: Building) -> bool: return Nuisance.is_at(sim, well, Nuisance.Kind.HOGS)):
				return "It's the water. That well is too close to the hogs. Dig another, well away from them."
			if wells.any(func(well: Building) -> bool: return Nuisance.is_at(sim, well, Nuisance.Kind.SICK)):
				return "It's the water. That well is too close to the sick. Dig another, well away from it."
			if sim.picks_work and wells.any(func(well: Building) -> bool: return Fittings.has_gone_bad(sim, well)):
				return "It's the water. That old well has gone bad for good, and nothing will bring it back. Dig another."
			if sim.picks_work and wells.any(func(well: Building) -> bool: return Water.well_water(sim, well) >= B.Water.FOUL):
				return "It's the water. Even the well's turned bad in this heat. %s" % ("Have it lined with stone." if Cards.has(sim, Cards.Card.MASON) else "I've seen wells lined with stone that kept far longer, but it takes a mason.")
			if wells.any(func(well: Building) -> bool: return Water.well_water(sim, well) >= B.Water.FOUL):
				return "It's the water. Even the well's turned bad in this heat. Look for low green ground with ferns in it. That's where a spring lies close."
			var thirsty := _far_from_a_well(sim)
			if thirsty != "":
				return "I think it was bad water did this. The well's good, but %s too far from it, and drink what the shore gives them." % thirsty
			return "I think it was bad water did this. They have a good well now, so it should pass."
		Settler.Cause.FOOD:
			return "They've sickened on barrels that turned. Clear those out, if we've anything else."
		Settler.Cause.MARSH:
			return "It's the air on that marsh. I'd have them sleep on firm ground."
		Settler.Cause.COLD:
			if Housing.housed(sim) < sim.settlers.size():
				return "" if Warnings.homes_soon(sim) >= sim.settlers.size() else "It's the cold, not the water. Men are sleeping out in it. Get them under a roof."
			var out := _camped_out(sim)
			if out != "":
				return "It's the cold, not the water. Those at %s sleep in tents, too far from their beds. Bring them in, or build them a roof out there." % out
			if sim.picks_work and not sim.buildings.any(func(each: Building) -> bool: return each.is_cold):
				return "It's the cold. It comes straight through mud walls, fire or no fire. %s" % ("Board them, or build them up in brick." if Cards.has(sim, Cards.Card.JOINER) or Cards.has(sim, Cards.Card.MASON) else "A joiner could board them.")
			return "It's the cold, not the water. They've roofs, but there's been no fire under them. Keep them in wood."
		Settler.Cause.BODIES:
			if not sim.bodies.is_empty():
				return ""  # That is said already.
			return "I'd say it was the dead that sickened them, lying where they fell. Keep a crew at the graveyard."
		Settler.Cause.HOGS:
			return "It's the hogs. Nobody should sleep or eat that close to a pen. Move one or the other."
	return "They're catching it from each other, bed to bed. Keep them fed and in good heart."


## What they say of the women who have come to marry, and of those who have.
static func _weddings(sim: Colony) -> Array[Array]:
	var found: Array[Array] = []
	if Weddings.single_women(sim) > 0 and not Weddings.has_chapel(sim):
		found.append([Widgets.SOLDIER, "There are women here who'd marry, and men who talk of nothing else. They'll not do it without a proper chapel. %s" % (
			"It can't be done soon enough." if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.MEETING_HOUSE and each.upgrading) else "Make a chapel of the meeting house." if Upgrades.is_known(sim, Defs.MEETING_HOUSE) else "When a ship has a chaplain aboard, ask him to stay, and he can make a chapel of the meeting house."
		)])
	var couple := Homesteads.couple_free(sim)
	if sim.wed_on >= 0 and not couple.is_empty():
		found.append([Widgets.SAILOR, "%s and his wife lie in a bunkhouse, with the rest of us snoring. %s" % [couple[0].name, "Mark out a homestead. They'd build it themselves, and feed themselves off it." if Construction.waits_for(sim, Defs.HOMESTEAD) == Defs.Unlock.NONE else "Once this is a town, they could have a bit of ground of their own, and live off it."]])
	return found


## The places whose people have beds too far off to sleep in, such as "the hunter's camp",
## or "" if there are none.
static func _camped_out(sim: Colony) -> String:
	var names: Array[String] = []
	for settler in sim.settlers:
		if settler.home != 0 and Camp.sleeps_out(sim, settler):
			var name := "the " + sim.building_by_id(settler.site).title().to_lower()
			if not names.has(name):
				names.append(name)
	if names.size() > 3:
		return "%s, %s and %d other places" % [names[0], names[1], names.size() - 2]
	return Widgets.listed(names) if not names.is_empty() else ""


## The places too far from any well for the people who eat there, such as "those at the
## hunter's camp are", or "" if there are none.
static func _far_from_a_well(sim: Colony) -> String:
	var names: Array[String] = []
	for place in sim.buildings:
		if Water.serves_from_the_shore(sim, place):
			names.append("the " + place.title().to_lower())
	if names.is_empty():
		return ""
	if names.size() > 3:
		return "those at %s, %s and %d other places are" % [names[0], names[1], names.size() - 2]
	return "those at %s are" % " and ".join(names)


## Food still on the beach when there is somewhere better for it.
static func _left_out(sim: Colony) -> String:
	var landing := sim.buildings[0]
	if landing.fresh() == 0 or _count(sim, Defs.STOREHOUSE) == 0 or not sim.workers_at(landing.id).is_empty():
		return ""
	if sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE and each.done and not each.emptying and each.room() > 0):
		return "You've a good storehouse, and barrels still sitting on the sand to rot. Click on the landing place, and have the idle carry them all in."
	return "" if Warnings.is_coming(sim, Defs.STOREHOUSE) else "The storehouse is full, with barrels still on the sand to rot. We need another."


## Only once the geese are here. Nobody could know that they would come.
static func _geese(sim: Colony) -> String:
	if not Hunting.is_fowl_season(sim):
		return ""
	var camps := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HUNTING_CAMP)
	var by_water := camps.filter(func(each: Building) -> bool: return each.wet >= B.DRIEST)
	if camps.is_empty() and Construction.waits_for(sim, Defs.HUNTING_CAMP) != Defs.Unlock.NONE:
		return "The marsh is covered with geese this morning, thousands of them, and nobody to spare to go after them. A proper settlement would have hunters."
	if by_water.is_empty():
		return "The marsh is covered with geese this morning, thousands of them. %s" % ("A hunter's camp out there would keep us in meat." if camps.is_empty() else "Our hunters are too far from it to get at them. I'd put a camp beside it.")
	if by_water.all(func(each: Building) -> bool: return sim.workers_at(each.id).is_empty()):
		return "The marsh is covered with geese, and there's nobody at the hunter's camp by the water. Send some men out there%s." % ("" if sim.picks_work else ", with fowling pieces")
	return ""


## Captain Hale has seen what bad water does to an army.
static func _water(sim: Colony) -> String:
	var wells := Water.wells(sim)
	var far := sim.buildings.any(func(each: Building) -> bool:
		var well: Building = Water.water_for(sim, each).get("well") if each.job() == Defs.Job.COOK else null
		return well != null and WorldMap.distance(each.cell, well.cell) > FAR_WELL
	)
	if wells.is_empty():
		if Water.shore_water(sim) > B.Water.POOR and not Warnings.is_coming(sim, Defs.WELL):
			return "The water by the shore is turning. You can taste the salt, and there's slime in it. %s" % _plans(sim, Defs.WELL, "I'd have men digging a well now.", "I'd have our engineer working on a well, and nothing else.", _better_water(sim))
		return ""
	if far:
		return "The cooks are walking half the day for water. I'd put a fire nearer the well."
	return ""


## Whether the first ship will soon spoil the price of copper, and there is some left to spend.
static func _sailors_will_trade(sim: Colony) -> bool:
	return _can_buy_corn(sim) and sim.ship.landings.is_empty() and Calendar.is_in_season(sim.day(), SAILORS_TOLD, SAILORS_GONE)


## Whether it is time to go to the neighbors for corn, and nobody has since the harvest.
static func _can_fetch_corn(sim: Colony) -> bool:
	if not _can_buy_corn(sim) or not Exploring.trades_in_town(sim) or not Calendar.is_in_season(sim.day(), CORN_IS_IN, SAILORS_TOLD):
		return false
	if Exploring.party_to(sim, Expedition.Goal.TOWN) != null or sim.neighbors.is_about():
		return false
	return not sim.reports.any(func(report: Dictionary) -> bool:
		return report["goal"] == Expedition.Goal.TOWN and Calendar.is_in_season(report["day"], CORN_IS_IN, SAILORS_TOLD) and sim.day() - report["day"] < SETTLED_BY
	)


## Whether it is time to look for those past the edge of the map, whom nobody has been to, whether
## or not the closest neighbors still deal with the colony.
static func _knows_who_else(sim: Colony) -> bool:
	if not Exploring.knows_far_towns(sim) or sim.others[Expedition.Goal.UP_RIVER].is_met:
		return false
	return sim.copper >= SPARE_COPPER and Calendar.is_in_season(sim.day(), CORN_IS_IN, SAILORS_TOLD) and Boats.is_free(sim)


static func _can_buy_corn(sim: Colony) -> bool:
	var near := sim.neighbors
	return near.bargains_hard and near.is_met and Town.stands(sim) and near.regard >= B.REGARD_REFUSES and sim.copper >= SPARE_COPPER


## Whether it is a summer in a country where little rain falls.
static func _is_drought(sim: Colony) -> bool:
	return sim.weather.rainfall < DRY_COUNTRY and Calendar.is_in_season(sim.day(), DROUGHT_TELLS, DROUGHT_ENDS)


## Whether people cook over a fire that a kitchen has made unnecessary.
static func _wastes_at_a_fire(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool:
		return Kitchens.is_redundant(sim, each) and not sim.workers_at(each.id).is_empty()
	)


static func _count(sim: Colony, kind: String) -> int:
	return sim.buildings.filter(func(each: Building) -> bool: return each.kind == kind and each.done).size()


## Finished, or being built.
static func _has(sim: Colony, kind: String) -> bool:
	return Warnings.has(sim, kind, true)
