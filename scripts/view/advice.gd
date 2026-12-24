extends RefCounted
## What the governor's two advisers make of how the colony is doing, and what the engineer says. They point
## at what is wrong and hint at what to do, and leave the numbers to the player.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Research := preload("res://scripts/sim/research.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Water := preload("res://scripts/sim/water.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const MOST := 6  ## Things said at once, the worst first.
const FAR_WELL := 12.0  ## Tiles.
const LITTLE_FOOD := 30  ## Days of it.
const MANY_IDLE := 30
const MANY_BAD := 6
const MANY_RATS := 60  ## In one store.
const DRY_COUNTRY := 80  ## Percent of the usual rain.
const DROUGHT_TELLS := Vector2i(6, 10)  ## When the ground shows it, until the harvest.
const DROUGHT_ENDS := Vector2i(9, 1)
const GEESE_NEAR := Vector2i(9, 10)  ## When to think of a camp for them.
const WELL_STOCKED := 30.0  ## Days of food.
## When to spend copper, ahead of the first ship. See Neighbors.copper_worth.
const SAILORS_TOLD := Vector2i(11, 1)
const SAILORS_GONE := Vector2i(3, 1)
## When to go to the neighbors for corn, where they have none to sell before the harvest.
const CORN_IS_IN := Vector2i(9, 10)
const SPARE_COPPER := 10
const NEARLY_OUT := 12.0
const FEW_FISH := 0.25
const SETTLED_BY := 120  ## Days before anyone expects much to have been done.
## What the engineer says when he has worked out how to build each.
const PLANS := {
	Defs.WELL: ["We can dig a well", "I've sunk rods all about, sir, and I know now where the water lies, and how to line a shaft so it won't fall in. Look for low green ground: it stays sweet there. Anywhere else, it may turn in high summer."],
	Defs.WATCH_HOUSE: ["We can build a watch house", "It's drawn up, sir: a guardroom, with stocks and a whipping post outside. Put it by the stores. It takes little lumber, but it wants men and muskets every day after."],
	Defs.SMOKEHOUSE: ["We can build a smokehouse", "I've cured a side of venison in a bark hut, sir, and it kept. Give me lumber and I'll build it properly. It will burn wood every day, so think of that before winter."],
	Defs.CHAPEL: ["We can build a chapel", "I can give them a chapel, sir, with a proper roof, and not an old sail slung between trees. It's slow work. But men bear a good deal more when there's somewhere to take it."],
	Defs.KITCHEN: ["We can build a kitchen", "I've found clay that will bake, sir, so we can have bread ovens, in a cellar out of the wet. It has to be close to a well. One would feed everyone, and burn less wood than those fires."],
	Defs.COOPERAGE: ["We can build a cooperage", "The cooper and I have found oak that splits clean, sir. Put his shop close to the stores, so he can go over the casks: he'll halve what the rot and the rats take. When he isn't at that he'll make staves for London, and he'll want lumber for them."],
	Defs.HOUSE: ["We can build houses", "I can frame a house for six now, sir, walled with mud and stud, with a loft over it. Ten bunkhouse beds would cost you less lumber. But people live better in one, and a good way from here, if you wish it."],
}
## Of the water, when there can't be a well yet.
const NO_WELL := "It's the river. We can't dig a well until a ship brings someone who knows how, and it won't run sweet before September."
const NOTHING := "Nothing to trouble you with today, sir. I'd enjoy it while it lasts."
const WINTER_NEARS := 9  ## The month from which being without a roof is urgent.
## What stops each cause of sickness, when it has begun to spread.
const SICKNESS := {
	Settler.Cause.WATER: "It's the water. A well would cure it, in a green hollow if you can find one, and near where they eat.",
	Settler.Cause.FOOD: "It's the bad barrels they've been eating. Have them thrown out, from the desk, if there's anything else to eat.",
	Settler.Cause.MARSH: "It's the air on that marsh. Build on firm ground, and they'll move there.",
	Settler.Cause.COLD: "It's the cold. Men are sleeping without a roof, or without a fire. Bunkhouses first, and then wood to heat them.",
	Settler.Cause.BODIES: "It's the dead lying about. Mark out a graveyard, give it a crew, and get them buried.",
	Settler.Cause.CAUGHT: "They catch it from each other, thirty to a roof. It burns out in time.",
}


## What they have to say, the most pressing first: [who, what].
static func for_colony(sim: Colony) -> Array[Array]:
	var said: Array[Array] = []
	if Food.count_hungry(sim) > 0:
		said.append([Widgets.SOLDIER, "Men are going hungry, sir. Nothing else matters until that's put right."])
	elif Food.days_of_food(sim) < LITTLE_FOOD:
		said.append([Widgets.SAILOR, "I've seen the bottom of a barrel before, sir, and it comes up quick. Find more food, or make this last."])
	if not sim.bodies.is_empty():
		said.append([Widgets.SOLDIER, "Get the dead into the ground, sir, and quickly. They sicken the living. And bury them inside, where the neighbors can't count them."])
	var is_cold_home := sim.buildings.any(func(each: Building) -> bool: return Winter.needs_wood(sim, each))
	if is_cold_home:
		said.append([Widgets.SOLDIER, "There are hearths gone out, sir, with people lying round them, and not a stick to spare. Fell trees before you build another thing."])
	elif Winter.is_short(sim):
		said.append([Widgets.SAILOR, "There's not wood enough laid in, sir. Every roof burns it from November to March, and twice as fast in a hard frost. Send more men to the lumber camps, and keep some back from building."])
	var sickness := _sickness(sim)
	if sickness != "":
		said.append([Widgets.SOLDIER, sickness])
	var water := _water(sim)
	if water != "":
		said.append([Widgets.SOLDIER, water])
	var month: int = Calendar.date(sim.day())["month"]
	var is_roofless := Housing.housed(sim) < sim.settlers.size() and _count(sim, Defs.STOREHOUSE) > 0
	var is_cold := month >= WINTER_NEARS or month <= 3
	if is_roofless and is_cold and not sickness.contains("the cold"):
		said.append([Widgets.SOLDIER, "I've slept out in the cold on campaign, sir. It sickens men, and then it buries them. They need walls before anything else you've a mind to build."])
	var camped := _camped_out(sim)
	if camped != "" and is_cold and not sickness.contains("the cold"):
		said.append([Widgets.SOLDIER, "The crews at %s sleep in tents, sir, too far from their beds. From October the cold will be at them. Bring them in before then, or build them a roof out there." % camped])
	if Lading.is_loading(sim):
		if sim.ship.ore > 0 and Lading.aboard(sim) * 2 < sim.ship.hold:
			said.append([Widgets.SOLDIER, "No talk, no hope and no work but dig gold, sir. If it is gold. I've seen its like in the Low Countries, and it bought nothing. Fill her with lumber and be rid of her."])
		else:
			said.append([Widgets.SAILOR, "That ship will lie here till she's full, sir, and forty sailors eat a barrel a day between them. London wants gold in her. She'd go sooner with lumber."])
	if _can_fetch_corn(sim):
		said.append([Widgets.SOLDIER, "The %s have their harvest in, sir, and corn to sell, as they won't have again for a year. Don't wait for them to carry it here. Send six men up to their town in the shallop, with copper, and it will cost us less. Go before we're starving: they can see it in our faces, and ask double." % sim.neighbors.people()["name"]])
	if _sailors_will_trade(sim):
		said.append([Widgets.SAILOR, "I've traded on the sly myself, sir. The week a ship comes in, every sailor aboard will be at it, and copper will buy half of what it does now. If you want corn, take the shallop and buy it before she's here."])
	if sim.thefts > sim.thieves_caught and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.WATCH_HOUSE):
		said.append([Widgets.SOLDIER, "Food is going missing, sir. Hungry men will steal, and nobody is watching the stores. %s" % _plans(sim, Defs.WATCH_HOUSE, "Set a watch, and let them see a thief whipped.", "Have our engineer work out a watch house, and we'll put muskets in it.", "Fill their bellies, and there will be less of it.")])
	var bad := sim.total_stored(B.Good.BAD)
	var food_left := Food.days_of_food(sim)
	if sim.keeps_bad_food and bad >= MANY_BAD and food_left >= WELL_STOCKED:
		if _count(sim, Defs.STOREHOUSE) == 0:
			said.append([Widgets.SAILOR, "Barrels don't keep on a beach, sir, and rot runs from one to the next. Heave the bad ones over the side, and get a roof over the rest."])
		else:
			said.append([Widgets.SAILOR, "Those barrels have turned, sir, and rot runs from one to the next. We've plenty. Heave them over the side, before they take the rest."])
	elif not sim.keeps_bad_food and food_left < NEARLY_OUT:
		said.append([Widgets.SAILOR, "I'd stop throwing the bad barrels out, sir. There's little left for them to spoil, and a starving man isn't particular."])
	var left_out := _left_out(sim)
	if left_out != "":
		said.append([Widgets.SAILOR, left_out])
	if sim.buildings.any(func(each: Building) -> bool: return Kitchens.lacks_wood(sim, each)) and Construction.is_all_set_aside(sim):
		said.append([Widgets.SAILOR, "The cooks have no wood, sir, with lumber lying in plain sight. It's all spoken for, for building. Fell more, or give up one of the sites."])
	if not Warnings.has(sim, Defs.LUMBER_CAMP, true):
		said.append([Widgets.SAILOR, "Every roof takes lumber, sir, and we've nobody felling trees. Set a lumber camp in the woods before anything else. It costs us no lumber, only axes and backs."])
	var is_smoking := _count(sim, Defs.SMOKEHOUSE) > 0
	var can_smoke := Construction.waits_for(sim, Defs.SMOKEHOUSE) == Defs.Unlock.NONE
	if Calendar.is_in_season(sim.day(), B.RUN_TOLD, B.RUN_FROM):
		said.append([Widgets.SAILOR, "There's sturgeon showing, sir, as long as two men. By the middle of June the river will be thick with them. I'd have every stage ready%s." % _to_smoke_it(sim)])
	elif Fishing.season(sim) == Fishing.Season.RUN and not is_smoking:
		said.append([Widgets.SAILOR, "More sturgeon than dog and man could eat, sir, and it stinks by the third day. %s" % ("Smoke it, and it's winter's meat." if can_smoke else ("Our engineer could work out how to smoke it, if you ask him." if Research.can_study(sim, Defs.SMOKEHOUSE) else "Have the cooks use it first, and we'll save the barrels."))])
	var geese := _geese(sim)
	if geese != "":
		said.append([Widgets.SOLDIER, geese])
	var cold := sim.settlers.filter(func(each: Settler) -> bool: return each.last_meal == Settler.Meal.COLD).size()
	var kitchens := _count(sim, Defs.KITCHEN)
	if _count(sim, Defs.COOK_FIRE) + kitchens == 0:
		said.append([Widgets.SAILOR, "They're eating out of the barrels, sir, and wasting a good part of it. Give a cook a pot and a fire, and it'd go a good deal further."])
	elif cold > sim.settlers.size() / 4:
		said.append([Widgets.SAILOR, "There's still men eating cold out of the barrels. More cooks, or more firewood, or another fire. One of them will cure it."])
	if Standing.would_be(sim) < B.WARNED_BELOW and sim.day() > SETTLED_BY:
		said.append([Widgets.SOLDIER, "I know how councils think, sir. If a ship came today, that letter would be hard reading. Look to their orders, and keep men alive."])
	if sim.buildings[0].fresh() > 0 and _count(sim, Defs.STOREHOUSE) == 0:
		if not said.any(func(each: Array) -> bool: return each[1].begins_with("Barrels don't keep")):
			said.append([Widgets.SAILOR, "Barrels don't keep on a beach, sir. Every damp night spoils a little more. I'd want a roof over them."])
	if sim.buildings.any(func(each: Building) -> bool: return each.is_boggy_home()):
		said.append([Widgets.SOLDIER, "We've got men living on a marsh, sir. No army camps in one twice. Build on firm ground and they'll move there without being told."])
	if sim.ration == B.Ration.SHORT and food_left >= WELL_STOCKED:
		said.append([Widgets.SOLDIER, "There's food enough again, sir. Put them back on full rations, before they learn to hate you for it."])
	if sim.buildings.any(func(each: Building) -> bool: return each.rats >= MANY_RATS):
		said.append([Widgets.SAILOR, "You can hear the rats at night, sir. Spread the barrels between two storehouses and there'll be fewer of them in both.%s" % ((" Or put up houses: a family keeps its barrels up in the loft, and no rat has got at those yet." if Research.is_heard_of(sim, Defs.HOUSE) else "") + _cooper(sim))])
	for dock in sim.buildings:
		if dock.done and Fishing.season(sim) == Fishing.Season.USUAL and dock.kind == Defs.FISHING_STAGE and Fishing.fish_left(sim, dock) < FEW_FISH:
			said.append([Widgets.SAILOR, "The nets are coming up light. Rest that water a good while, and the fish will come back."])
			break
	if _wastes_at_a_fire(sim):
		said.append([Widgets.SAILOR, "The kitchen could feed us all now, sir. Every barrel that goes to the old cook fires makes fewer meals. I'd send those cooks to other work and pull that fire down."])
	if Exploring.has_explored(sim, Expedition.Goal.TOWN) and Widgets.regard(sim.neighbors.regard) in ["cold", "angry"]:
		said.append([Widgets.SOLDIER, "The neighbors have no love for us. Deal fairly when they come, and don't send them home with nothing."])
	if not Exploring.has_explored(sim, Exploring.river_goal(sim)) and Exploring.party_to(sim, Exploring.river_goal(sim)) == null:
		said.append([Widgets.SOLDIER, "London wants to know where that river goes, sir, and so do I. Send the shallop up it, before somebody comes down it to look at us."])
	if sim.map.course.is_empty() and not Expedition.Goal.values().any(func(goal: Expedition.Goal) -> bool: return Exploring.trips_done(sim, goal) > 0 or Exploring.party_to(sim, goal) != null):
		said.append([Widgets.SOLDIER, "We know nothing past those trees, sir. I'd sooner go and look than wait for it to come and look at us."])
	if kitchens == 0 and Research.is_heard_of(sim, Defs.KITCHEN) and not Water.wells(sim).is_empty() and _count(sim, Defs.STOREHOUSE) > 0:
		said.append([Widgets.SAILOR, "There's a well, sir, so there could be a proper kitchen%s. A cellar beside it, with ovens in the walls. Bread goes further than broth, and men will do a deal for it." % _plans(sim, Defs.KITCHEN, "", ", once our engineer has worked it out")])
	if _count(sim, Defs.HOUSE) == 0 and Research.is_heard_of(sim, Defs.HOUSE) and sim.settlers.any(func(each: Settler) -> bool: return each.is_woman):
		said.append([Widgets.SAILOR, "There are wives come out now, sir. %sPut a house out by the farthest field or lumber camp, with a well near, and whoever works there will live in it and feed themselves. Mind, what's in the loft is theirs, and not yours." % _plans(sim, Defs.HOUSE, "", "Have our engineer work out how to frame them a house. ")])
	if sim.seed_bought > 0 and not sim.buildings.any(func(each: Building) -> bool:
		return each.is_field() and each.crop.soil >= B.GOOD_SOIL
	):
		said.append([Widgets.SOLDIER, "My father farmed, sir. He'd look for the biggest oaks, clear them, and plant where they'd stood. Black earth, that's what you want for corn."])
	if _is_drought(sim):
		said.append([Widgets.SOLDIER, "I've never seen ground so dry, sir. %s They'll have little to sell, and ask more for it. Look to the river for our food." % (
			"The neighbors' corn is coming up thin." if sim.ship.keeps_waiting(Defs.FIELD) else "Whatever corn we plant will come up thin, and the neighbors' will be no better."
		)])
	if is_roofless and not is_cold:
		said.append([Widgets.SOLDIER, "Sleeping out is no hardship in summer. It won't be summer for ever."])
	if sim.idle_count() > MANY_IDLE:
		said.append([Widgets.SOLDIER, "There's a good many men with nothing to do, sir. They eat the same as the ones who work."])
	if said.is_empty():
		said.append([Widgets.SAILOR, NOTHING])
	return said.slice(0, MOST)


## For one of Colony.warnings: the "title", "who" says it and what they "say".
static func warning(sim: Colony, given: Dictionary) -> Dictionary:
	match int(given["kind"]):
		Warnings.Kind.HUNGRY:
			return _says("Men are going hungry", Widgets.SOLDIER, "Hungry men work slowly, sir, then not at all, and after that you bury them. Put every idle hand to fishing or hunting, and see that there's a fire lit and cooks at it. If the neighbors will trade, this is the time to ask.")
		Warnings.Kind.LOW_FOOD:
			return _says("The food is running out", Widgets.SAILOR, "I can see the bottom of the stores from here, sir. There's not a month left in them, and no ship I'd swear to. Get more men fishing and hunting while they've strength for it. %s" % ("Short rations, from the desk, would stretch what we have." if given["had_store"] else "With a storehouse, we could cut the rations and stretch what we have."))
		Warnings.Kind.DEAD:
			return _says("The dead lie unburied", Widgets.SOLDIER, "We can't leave him lying there, sir. A body sickens the men who pass it, and takes the heart out of them. Mark out a graveyard and give it a crew, before there are more.")
		Warnings.Kind.SICK:
			return _says("Sickness is spreading", Widgets.SOLDIER, "This is how camps die, sir. %s The sick will stay at their work, but don't look for much from them. Keep them fed, and under a roof." % (NO_WELL if int(given["sick_of"]) == Settler.Cause.WATER and sim.ship.keeps_waiting(Defs.WELL) else SICKNESS[int(given["sick_of"])]))
		Warnings.Kind.WATER:
			if sim.ship.keeps_waiting(Defs.WELL):
				return _says("The river is killing us", Widgets.SOLDIER, "Taste that, sir. Salt and slime, and it will be worse by July. We've nobody who can sink a well in this ground, and won't have until a ship brings him. Some of us will die of it, whatever you do. But a man with a full belly, a dry bed and some heart left in him gets up again when others don't. See to those, and bury the dead. The river runs sweet again in September.")
			return _says("The water is turning foul", Widgets.SOLDIER, "Taste that, sir. Salt and slime, and it will be worse by July. Men who drink from this shore all summer won't see the autumn. %s Any ground will do better than this." % _plans(sim, Defs.WELL, "Dig a well close to the cook fire.", "Ask our engineer to work out a well, before anything else, and then dig it close to the cook fire."))
		Warnings.Kind.FISH_LEAVE:
			return _says("The fish will be gone by winter", Widgets.SAILOR, "The fish leave us in the middle of November, sir, and won't be back before March. No ship will be here by then, that I'd swear to, and we've not food enough to sit and wait. We have to hunt. There's deer all winter, and geese from November. Build a hunter's camp, near the marsh if you can, and put our muskets in it.")
		Warnings.Kind.ROT:
			var what := "Barrels don't keep in the open, so put up a storehouse and get them under its roof." if not given["had_store"] else "Get whatever is still on the beach into the storehouse."
			if given["kept_bad"]:
				what += " And look at the rules on your desk: keep the bad barrels to eat, or have them thrown out before they turn the rest."
			return _says("Food has begun to rot", Widgets.SAILOR, "There's barrels gone bad, sir, and rot runs from one to the next. %s" % what)
		Warnings.Kind.RATS:
			return _says("Rats are in the stores", Widgets.SAILOR, "They came off the ship, sir, same as us, and they're eating better. The more there is in one place, the more of them it breeds. Two storehouses half full lose far less than one that's packed to the door. %sAnd don't hoard what we could eat or trade." % ("Houses are better still: a family keeps its own barrels in the loft, and no rat gets at those. " if Research.is_heard_of(sim, Defs.HOUSE) else ""))
		Warnings.Kind.NO_FIRE:
			return _says("Nobody is cooking", Widgets.SAILOR, "They're eating out of the barrels, sir, cold, and wasting near a third of it. Build a cook fire and put cooks to it. We'll eat the better, and a good deal longer.")
		Warnings.Kind.THEFT:
			return _says("Somebody is stealing food", Widgets.SOLDIER, "There's a barrel broken open in the woods, sir, and nobody will say who did it. It won't be the last. %s And ask what has made them so hungry, or so sour." % _plans(sim, Defs.WATCH_HOUSE, "Build a watch house near the stores and put men with muskets in it.", "Ask our engineer to work out a watch house, to stand near the stores with armed men in it.", "I've no guardroom to hold him in, and no irons, until a ship brings some."))
		Warnings.Kind.GLOOM:
			return _says("The men are losing heart", Widgets.SOLDIER, "I don't like the quiet, sir. Men this low steal, and refuse their work, and in the end they walk off into the trees. Look at what they complain of, under People. Every one of those things can be put right.")
		Warnings.Kind.WINTER:
			return _says("Winter is coming", Widgets.SOLDIER, "The frosts come in November, sir, and too many of us sleep on the ground. A hard frost will strike men down in a night, and half of those left out in it won't see the spring. Build bunkhouses now: roofs for a hundred take weeks.")
		Warnings.Kind.FIREWOOD:
			return _says("There is too little wood for winter", Widgets.SAILOR, "Come November every bunkhouse and house will want a fire, sir, and there's not the wood for it. They'll fetch it themselves, if it's there to fetch. Set more men to felling, and don't build with the last of it. Without a fire, a bunkhouse is no warmer than a tent, and a hard frost will kill men in it within the week.")
		Warnings.Kind.CATCH:
			return _says("Good meat is going to waste", Widgets.SAILOR, "There's fish and venison come in faster than the cooks can use it, sir, and it's green in three days. Smoked, it would keep as long as anything from England. Ask our engineer to work out a smokehouse.")
		Warnings.Kind.COLD_MEALS:
			return _says("The cook fires can't keep up", Widgets.SAILOR, "Men are still eating cold out of the barrels, sir, or standing round a fire with no wood to it. A proper kitchen would feed us all, on less wood: ovens, in a cellar by the well. Ask our engineer to work one out.")
		Warnings.Kind.GRIEF:
			return _says("Too many have died", Widgets.SOLDIER, "That's too many in the ground too fast, sir, and the living have nowhere to take it. An old sail slung between trees is no church. Ask our engineer to work out a chapel. Grief sits lighter near one, and sickness too.")
		Warnings.Kind.HOMES:
			return _says("People need homes of their own", Widgets.SAILOR, "They lie thirty to a room, sir, and what one man has on Monday they all have by Sunday. It's no place to put a family, either. Ask our engineer to work out a house: six to a roof, with a door they can shut.")
		Warnings.Kind.PLANS:
			var told: Array = PLANS[given["building"]]
			return _says(told[0], Widgets.ENGINEER, told[1])
	return _says("London will not be pleased", Widgets.SOLDIER, "If a ship came in today, sir, I'd not care to carry that letter to you. They can send for you, and put another man at this desk. Look at their orders again, and at what they'd weigh, under Standing.")


static func _says(title: String, who: String, words: String) -> Dictionary:
	return {"title": title, "who": who, "say": words}


## One thing to say if the engineer has worked out how to build this, another if not, and
## another if it can't be thought of before a ship has come.
static func _plans(sim: Colony, kind: String, ready: String, not_ready: String, no_ship := "") -> String:
	if sim.ship.keeps_waiting(kind) and not sim.unlock_all:
		return no_ship
	return ready if Research.is_known(sim, kind) or sim.unlock_all else not_ready


## What a cooper could do about rats, once there is one to be had and nobody has asked him.
static func _cooper(sim: Colony) -> String:
	if not Research.is_heard_of(sim, Defs.COOPERAGE) or _count(sim, Defs.COOPERAGE) > 0:
		return ""
	return " A cooper by the stores would halve what they get."


## What is making people sick, and what would stop it.
static func _sickness(sim: Colony) -> String:
	if Health.count_sick(sim) == 0:
		return ""
	match Health.main_cause(sim):
		Settler.Cause.WATER:
			var wells := Water.wells(sim)
			if wells.is_empty():
				return "It's the water, sir. I've seen it empty a camp faster than any enemy. %s" % _plans(sim, Defs.WELL, "Dig a well, and don't drink from that shore.", "Set our engineer on to a well, and let nothing else come before it.", "No one here can sink a well. Food and a dry bed bring some of them through, and the river runs sweet again in September.")
			if wells.any(func(well: Building) -> bool: return Water.well_water(sim, well) >= B.Water.FOUL):
				return "It's the water, sir. Even the well's turned bad in this heat. Look for low green ground with ferns in it. That's where a spring lies close."
			var thirsty := _far_from_a_well(sim)
			if thirsty != "":
				return "It was bad water did this, sir. The well's good, but %s too far from it, and drink what the shore gives them. A well by them would cure it. Click on ours to see how far it serves." % thirsty
			return "It was bad water did this, sir. Everyone has a good well near now, so it should pass."
		Settler.Cause.FOOD:
			return "It's the food that sickened them, sir. Bad barrels do that, and worse if they're eaten cold. Have them thrown out, if we've anything else."
		Settler.Cause.MARSH:
			return "It's the marsh that sickened them, sir. The air's bad there. Build on firm ground, and take down what stands on the wet."
		Settler.Cause.COLD:
			if Housing.housed(sim) < sim.settlers.size():
				return "It's the cold, sir, not the water. Men are sleeping out in it. Bunkhouses will do more for them than any well."
			var out := _camped_out(sim)
			if out != "":
				return "It's the cold, sir, not the water. Those at %s sleep in tents, too far from their beds. Bring them in, or build them a roof out there." % out
			return "It's the cold, sir, not the water. They've roofs, but there's been no fire under them. Keep them in wood."
		Settler.Cause.BODIES:
			if not sim.bodies.is_empty():
				return ""  # That is said already.
			return "It was the dead that sickened them, sir, lying where they fell. Keep a crew at the graveyard, so that none lie long."
	return "They're catching it from each other, sir, bed to bed. Keep them fed and in good heart, and it burns itself out."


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
		return "You've a good storehouse, sir, and barrels still sitting on the sand to rot. Click on the landing place, and have the idle carry them all in."
	return "The storehouse is full, sir, with barrels still on the sand to rot. We need another."


## Geese feed people through the months when there are no fish, if someone is ready for them.
static func _geese(sim: Colony) -> String:
	if not Calendar.is_in_season(sim.day(), GEESE_NEAR, B.FOWL_LEAVE):
		return ""
	var are_here := Hunting.is_fowl_season(sim)
	var camps := sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.HUNTING_CAMP)
	var by_water := camps.filter(func(each: Building) -> bool: return each.wet >= B.DRIEST)
	if by_water.is_empty():
		var when := "The water's covered with geese, sir, and they stay until February" if are_here else "The geese come down in November, sir, and stay until February"
		return "%s, when there's no fishing to be had. %s" % [when, "A hunter's camp by the marsh would keep us in meat." if camps.is_empty() else "Our hunters are too far from any marsh to get at them. A camp beside it would keep us in meat."]
	if by_water.all(func(each: Building) -> bool: return sim.workers_at(each.id).is_empty()):
		return "The geese %s, sir, and there's nobody at the hunter's camp by the water. Send some men, with muskets, and they'll feed us all winter." % ("are here" if are_here else "come down in November")
	return ""


static func _to_smoke_it(sim: Colony) -> String:
	if _count(sim, Defs.SMOKEHOUSE) > 0:
		return ""
	if Construction.waits_for(sim, Defs.SMOKEHOUSE) == Defs.Unlock.NONE:
		return ", and a smokehouse, or the half of it will rot"
	if Research.can_study(sim, Defs.SMOKEHOUSE):
		return ", and our engineer at work on a smokehouse, or the half of it will rot"
	return ""


## Captain Hale has seen what bad water does to an army.
static func _water(sim: Colony) -> String:
	var wells := Water.wells(sim)
	var far := sim.buildings.any(func(each: Building) -> bool:
		var well: Building = Water.water_for(sim, each).get("well") if each.job() == Defs.Job.COOK else null
		return well != null and WorldMap.distance(each.cell, well.cell) > FAR_WELL
	)
	if wells.is_empty():
		if Water.shore_water(sim) > B.Water.POOR:
			return "The water by the shore is turning brackish, sir. You can taste the salt, and it gets worse with the heat. %s" % _plans(sim, Defs.WELL, "I'd have men digging a well now.", "I'd have our engineer working on a well, and nothing else.", "And nobody can dig us a well before a ship comes.")
		return ""
	if far:
		return "The cooks are walking half the day for water. Put a fire near the well, sir, and the men will go where the food is."
	return ""


## Whether the first ship will soon spoil the price of copper, and there is some left to spend.
static func _sailors_will_trade(sim: Colony) -> bool:
	return _can_buy_corn(sim) and sim.ship.landings.is_empty() and Calendar.is_in_season(sim.day(), SAILORS_TOLD, SAILORS_GONE)


## Whether it is time to go to the neighbors for corn, and nobody has since the harvest.
static func _can_fetch_corn(sim: Colony) -> bool:
	if not _can_buy_corn(sim) or not Calendar.is_in_season(sim.day(), CORN_IS_IN, SAILORS_TOLD):
		return false
	if Exploring.party_to(sim, Expedition.Goal.TOWN) != null:
		return false
	return not sim.reports.any(func(report: Dictionary) -> bool:
		return report["goal"] == Expedition.Goal.TOWN and Calendar.is_in_season(report["day"], CORN_IS_IN, SAILORS_TOLD) and sim.day() - report["day"] < SETTLED_BY
	)


static func _can_buy_corn(sim: Colony) -> bool:
	var near := sim.neighbors
	return near.bargains_hard and near.is_met and near.regard >= B.REGARD_REFUSES and sim.copper >= SPARE_COPPER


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
