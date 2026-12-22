extends RefCounted
## The look of the game's panels, and the small controls they are made from.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const PARCHMENT := Color(0.91, 0.85, 0.70)
const PARCHMENT_DARK := Color(0.81, 0.72, 0.54)
const INK := Color(0.20, 0.14, 0.09)
const INK_FADED := Color(0.43, 0.33, 0.22)
const WAX := Color(0.58, 0.16, 0.11)  ## For anything the player has to see to.
const AMBER := Color(0.63, 0.38, 0.04)  ## For a drawback that stops nothing.
const LEAF := Color(0.29, 0.42, 0.16)  ## For anything that is ready.
const ICON_SIZE := 18.0
const NOTE_WIDTH := 80.0

const SKILLS := {
	B.Skill.NONE: "",
	B.Skill.CARPENTER: "carpenter",
	B.Skill.WOODSMAN: "woodsman",
	B.Skill.CHAPLAIN: "chaplain",
}


const COMPASS := {
	Vector2i.RIGHT: "eastward", Vector2i.DOWN: "southward", Vector2i.LEFT: "westward", Vector2i.UP: "northward",
}

## The Council's orders, as it puts them.
const ORDERS := {
	Orders.Order.STOREHOUSE: "Raise a storehouse for the common stores, before any man builds for himself.",
	Orders.Order.COUNTRY: "Learn what people live in that country, and give them no cause to be your enemies.",
	Orders.Order.HOUSES: "Build bunkhouses, set even and by a line, and see every man under a roof.",
	Orders.Order.WATCH: "Keep watch and ward, and build a watch house, that the people of the country never find you unguarded.",
	Orders.Order.RIVER: "Send men to discover the river above you, whether it leads to the other sea, and what the country yields.",
	Orders.Order.WELL: "Dig a well, for we hear the river water has killed many.",
	Orders.Order.FIELDS: "Clear ground and sow corn: have four fields, that you may come to feed yourselves.",
	Orders.Order.FRIENDS: "Trade with the people of the country for corn, and win their friendship.",
	Orders.Order.FREIGHT: "Send us home clapboard and wainscot, that the voyage may pay: fifty loads of lumber to spare when our ship comes.",
	Orders.Order.HARVEST: "Bring in two hundred barrels of corn.",
	Orders.Order.STORES: "Have a hundred barrels of food in store when our next ship comes.",
	Orders.Order.SABBATH: "Build a chapel, that God be duly served, and keep the Sabbath.",
}

static var _icons: Dictionary[String, Texture2D] = {}


# --- Wording -----------------------------------------------------------------


## What the player can see from the landing place, for each way to explore.
static func goal_title(sim: Colony, where: Expedition.Goal) -> String:
	var map := sim.map
	if where == Expedition.Goal.TOWN:
		return "To trade with the %s" % sim.neighbors.people()["name"] if sim.neighbors.is_met else "A column of smoke"
	if where == Expedition.Goal.INLAND:
		return "Overland, into the country"
	if where == Expedition.Goal.RIVER:
		return "Up the %s" % (map.river_name if map.river_name != "" else "river")
	var way: String = COMPASS[map.leftward() if where == Expedition.Goal.LEFT else -map.leftward()]
	if map.water != "":
		return "%s the %s, %s" % ["Up" if Exploring.is_upstream(sim, where) else "Down", map.water, way]
	return "Along the coast, %s" % way


## What is going on at a building, in a few words, or "" if nothing is. Says if it
## is short of people.
static func doing(sim: Colony, site: Building) -> String:
	var now := _doing(sim, site)
	if now == "" or sim.workers_at(site.id).is_empty():
		return now
	var short := Crews.people_short(sim, site)
	var sick := Crews.sick_at(sim, site)
	return now + (", %s short" % people(short) if short > 0 else "") + (", %d sick and slow" % sick if sick > 0 else "")


static func _doing(sim: Colony, site: Building) -> String:
	if Woodcutting.needs_trees(sim, site):
		return "needs trees to cut"
	if site.done and site.spent:
		if site.job() == Defs.Job.HUNT:
			return "no deer left, and resting until they come back"
		return "fished out, and resting until there are more"
	var stage := Crews.stage(sim, site)
	if stage == Colony.Stage.DONE:
		if site.job() == Defs.Job.MOVE and not site.emptying and Hauling.needs_a_storehouse(sim):
			return "food in the open, and no storehouse with room for it"
		if site.choosing_seed:
			return "harvested, with its seed for you to decide"
		if site.is_field():
			if site.amount(B.Good.SEED) >= B.SEED_PER_FIELD:
				return "seeded, and waiting until %s" % Calendar.day_text(B.PLANT_FROM)
			return "has no seed for next year"
		if site.emptying:
			return "empty, and not in use"
		if site.kind == Defs.WELL:
			return "the water is %s" % WATERS[Water.well_water(sim, site)]
		return "nobody there" if site.kind == Defs.LUMBER_CAMP else ""
	if site.emptying:
		return "moving everything out" if not sim.workers_at(site.id).is_empty() else "%d things to move out" % site.slots_taken()
	if site.job() == Defs.Job.MOVE:
		if sim.workers_at(site.id).is_empty():
			return "%s to move" % goods(Hauling.to_move(sim))
		return "moving goods to a storehouse"
	if site.job() == Defs.Job.FARM:
		return _farming(sim, site)
	if sim.workers_at(site.id).is_empty():
		return "needs people"
	if site.job() == Defs.Job.COOK:
		if site.cooked >= B.MOST_MEALS * B.MEAL:
			return "all the meals it can hold are ready"
		if Kitchens.lacks_wood(sim, site):
			return "needs firewood" if Woodcutting.has_lumber_camp(sim) else "needs a lumber camp for firewood"
		if Kitchens.lacks_food(sim, site):
			return "has no provisions to cook"
		if site.amount(B.Good.WATER) == 0:
			return "waiting for water"
		return "cooking"
	if site.job() == Defs.Job.FISH:
		return "waiting for more fish" if Fishing.fish_left(sim, site) * B.MOST_FISH < B.FISH else "fishing"
	match stage:
		Colony.Stage.FELL:
			return "felling trees"
		Colony.Stage.TIMBER:
			return "fetching lumber"
	if sim.weather.stops_building():
		return "stopped by rain"
	if site.is_field():
		return "digging"
	return "laying it out" if site.kind == Defs.LUMBER_CAMP else "building"


static func _farming(sim: Colony, field: Building) -> String:
	var empty := sim.workers_at(field.id).is_empty()
	match field.crop.state:
		Crop.State.GROWING:
			if empty:
				return "needs people to hoe it"
			return "growing, ripe in %s" % days(B.GROW_DAYS - field.crop.days)
		Crop.State.RIPE:
			if empty:
				return "needs people to pick the corn"
			return "picking corn, %s left" % barrels(field.crop.left)
		Crop.State.NONE:
			if field.food() > 0 or Farming.extra_seed(field) > 0:
				return "carrying in the corn" if not empty else "needs people to carry in the corn"
			if Farming.awaits_choice(sim, field):
				return "harvested, with its seed for you to decide"
			if is_short_of_seed(sim, field):
				return "needs seed corn"
			if Farming.lacks_seed(sim, field):
				return "fetching seed corn" if not empty else "needs people to bring the seed"
			if not Farming.can_plant(sim):
				return "waiting until %s" % Calendar.day_text(B.PLANT_FROM)
	return "needs people to plant it" if empty else "planting"


## Whether a field can't be planted because there isn't enough corn for it.
static func is_short_of_seed(sim: Colony, field: Building) -> bool:
	return Farming.lacks_seed(sim, field) and Farming.seed_to_spare(sim) < 0


## What a kind of building is waiting for: shortly, for its button, and in full.
## Both are "" for one that can be built.
static func waits_for(unlock: Defs.Unlock) -> Array[String]:
	match unlock:
		Defs.Unlock.SEED:
			return ["no seed corn", "You have no corn to plant."]
		Defs.Unlock.DEATH:
			return ["nobody has died", "God be thanked, there is nobody to bury yet."]
		Defs.Unlock.LATER:
			return ["not yet", "This isn't in the game yet."]
	return ["", ""]


## Whether something is wrong that the player should see to.
static func is_wanting(sim: Colony, site: Building) -> bool:
	return (
		Crews.needs_people(sim, site) or Woodcutting.needs_trees(sim, site) or site.choosing_seed
		or Kitchens.lacks_wood(sim, site) or Kitchens.lacks_food(sim, site) or is_short_of_seed(sim, site)
	)


## What a kind of building is for, in a few words.
static func purpose(kind: String) -> String:
	var def: Dictionary = Defs.DEFS[kind]
	match kind:
		Defs.LUMBER_CAMP:
			return "Its people fell the trees you choose and stack the lumber here."
		Defs.COOK_FIRE:
			return "Cooks turn provisions into hot meals. Food goes further than it does straight from the barrel."
		Defs.FISHING_STAGE:
			return "Brings in fish from the water beside it. It will empty a spot in time, and the fish come back if they are left alone."
		Defs.STOREHOUSE:
			return "Has %d slots, one for each barrel or tool. Food spoils fast on the beach and slowly in here." % def["slots"]
		Defs.FIELD:
			return "Corn, planted by %s, hoed all summer and picked before the frost. Good soil matters." % Calendar.day_text(B.PLANT_BY)
		Defs.WELL:
			return "Better water for your cooks than the shore. Where you dig matters."
		Defs.BUNKHOUSE:
			return "A roof over %d men, packed close. Sickness goes round in one." % def["homes"]
		Defs.CHAPEL:
			return "A pretty chapel, as they called the one built in 1608. Grief and sickness are easier to bear near it, more so while the chaplain serves it, and the Sabbath can be kept."
		Defs.WATCH_HOUSE:
			return "Its watch, with muskets, walk round the stores near it. Fewer try to steal from those, and most who do are caught and whipped."
		Defs.HUNTING_CAMP:
			return "Hunters with muskets bring in venison from the woods about it. The deer get fewer, and come back each June."
		Defs.GRAVEYARD:
			return "Its crew carry the dead here and bury them. Until then the dead spread sickness, grieve all who see them and spoil food nearby."
	return ""


## Those the governor can ask. Both are made up.
const SOLDIER := "Captain Hale, an old soldier"
const SAILOR := "Ned Pascoe, ship's master"


## What someone who knows about such things makes of it. They hint at what it wants. The
## smoke can be seen, so they can say how far off it is: `way` is that in days.
static func advice(sim: Colony, goal: Expedition.Goal, way: float, people: Array[int], by_boat := false) -> String:
	if by_boat:
		return _boat_advice(sim, goal, way, people)
	if Exploring.is_upstream(sim, goal):
		return says(SAILOR, "That's the river London means, sir. It's broad enough to be the way to the other sea, and it may be. I make it %s or so to walk up to the next great water that comes into it, and %s would feed that many there and back. Tell them to look for fish as they go." % [days(maxi(1, roundi(way))), barrels(Exploring.food_for(sim, people, way * 1.1 + 0.3))])
	if Expedition.is_shore(goal):
		var food := barrels(Exploring.food_for(sim, people, B.USUAL_DAYS_OUT))
		if Exploring.has_been(sim, goal):
			return says(SAILOR, "They turned back too soon, if you ask me. There's more shore beyond, and more fish in it, I'd wager. Pack more this time. %s gets that many people five days along it." % sentence(food))
		return says(SAILOR, "A shore like that has fish off it, if you know where to look. It's easy walking too. %s would take that many people five days along it, and home again. The more they carry, the more they'll find." % sentence(food))
	if goal == Expedition.Goal.RIVER:
		return says(SAILOR, "That's a proper river, sir. The tide pushes salt a good way up a river, but not for ever. Go far enough and it's fit to drink. And look out for where a man can wade it. That's worth knowing before you need it.")
	if goal == Expedition.Goal.INLAND:
		return says(SOLDIER, "I couldn't tell you what's out there, sir, which is the reason to go. It's slow in the woods, half the pace of the beach, and that's where a few men get cut off. Send them strong, or send them well fed.")
	var words := "I make it about %s to %s. For that many people I'd pack %s." % [
		days(maxi(1, roundi(way))), "their town" if sim.neighbors.is_met else "that smoke", barrels(Exploring.food_for(sim, people, way * 1.1 + 0.3))
	]
	if sim.neighbors.is_met:
		words += " Copper always goes down well there, and an axe better still."
		if sim.neighbors.regard < B.REGARD_REFUSES:
			words += " They won't trade with us as things are. But a gift carried to their own door says more than one handed over at ours."
		return says(SOLDIER, words)
	match regard(sim.neighbors.regard):
		"cold", "angry":
			words += " It's a native town, and they've no love for us. Whoever goes may have to fight their way home. More men would help, but it won't be safe."
		"friends", "friendly":
			words += " It's a native town, and they think well of us. Send enough men to be taken seriously, and not so many that they reach for their bows."
		_:
			words += " Smoke like that means a native town, and we know nothing of them. A handful of men could vanish in there. But march in with a whole company, and they'll take it for a war."
	return says(SOLDIER, words)


static func _boat_advice(sim: Colony, goal: Expedition.Goal, way: float, people: Array[int]) -> String:
	var there := "%s or so" % days(maxi(1, roundi(way)))
	var food := barrels(Exploring.food_for(sim, people, way * 1.1 + 0.3))
	if Exploring.is_upstream(sim, goal):
		return says(SAILOR, "Now that's how to discover a river, sir. She's broad and deep all the way. I make it %s to where the next great water comes in, and %s would feed them there and back." % [there, food])
	if goal == Expedition.Goal.RIVER:
		return says(SAILOR, "She draws next to nothing, sir. Where it shoals they'll have to get out and drag her over, and that's slow. I make it %s to the head of it, and %s would feed them there and back." % [there, food])
	return says(SAILOR, "Let them keep in close and look for fish breaking. It's %s to the end of that shore, and %s would feed them there and back. Mind, while they have the boat, nobody else does." % [there, food])


## What a party is doing, as "18 people on the way out, with food for 4 days".
static func journey(sim: Colony, party: Expedition) -> String:
	var who := people(sim.workers_at(party.site()).size())
	var now := "%s gathering to leave" % who
	match party.phase:
		Expedition.Phase.OUT:
			now = "%s on the way out" % who
		Expedition.Phase.THERE:
			now = "%s about to turn back" % who
			if party.turned == Expedition.Turned.AT_THE_END:
				now = "%s in the native town" % who if party.goal == Expedition.Goal.TOWN else "%s at the end of the way" % who
		Expedition.Phase.BACK:
			now = "%s on the way home" % who
	if party.by_boat:
		now += ", in the shallop"
	if party.is_stopped and party.phase in [Expedition.Phase.OUT, Expedition.Phase.BACK]:
		now += ", stopping to eat"
	if party.is_out():
		now += ", with %s of food left" % barrels(maxi(0, party.packed - party.eaten) / B.BARREL)
	return now


static func says(who: String, words: String) -> String:
	return "“%s”\n— %s" % [words, who]


const WATERS := {
	B.Water.SWEET: "sweet", B.Water.POOR: "poor", B.Water.FOUL: "foul",
	B.Water.UNBEARABLE: "barely fit to drink",
}


## The ground in a field, by how good it is for corn.
static func soil(percent: int) -> String:
	if percent >= B.GOOD_SOIL:
		return "dark earth"
	return "ordinary" if percent >= (B.SOIL_ORDINARY + B.SOIL_MARSH) / 2 else "marsh"


## How good the water is in a cell, for someone pointing at it.
static func water_here(sim: Colony, cell: Vector2i) -> String:
	if not sim.map.river.has(cell):
		return shore(sim)
	var is_fresh: bool = sim.map.river[cell]
	return "%s, the water is %s" % ["above the tide" if is_fresh else "salt from the tide", WATERS[Water.water_at(sim, cell) if is_fresh else Water.shore_water(sim)]]


## How good the shore's water is, and whether that is about to change.
static func shore(sim: Colony) -> String:
	var change := Water.shore_water_change(sim)
	var ahead := "" if change == 0 else (", and getting worse" if change > 0 else ", but getting better")
	return "the water is %s%s" % [WATERS[Water.shore_water(sim)], ahead]


## When the next ship is expected, as "between mid-December and late February".
static func between(from: int, to: int) -> String:
	if Calendar.about(from) == Calendar.about(to):
		return "in %s" % Calendar.about(from)
	return "between %s and %s" % [Calendar.about(from), Calendar.about(to)]


## What the neighbors are: "cautious about you" and so on.
static func feeling(value: int) -> String:
	match regard(value):
		"friends":
			return "friends of the colony"
		"friendly":
			return "friendly"
		"cautious":
			return "cautious about you"
		"cold":
			return "cold towards you"
	return "angry with you"


## What the neighbors think of the colony, in a word.
static func regard(value: int) -> String:
	if value >= 80:
		return "friends"
	if value >= 55:
		return "friendly"
	if value >= 35:
		return "cautious"
	return "cold" if value >= 20 else "angry"


## How many fish there are, from 0 to 1, in words.
static func fish_state(left: float) -> String:
	if left >= 0.6:
		return "plenty of fish"
	if left >= 0.25:
		return "fish are thinning out"
	return "nearly fished out" if left >= 0.03 else "fished out for now"


## What someone is doing, such as "fishing" or "building the storehouse".
static func person_doing(sim: Colony, settler: Settler) -> String:
	if settler.meal > 0:
		return "eating"
	if settler.task == Settler.Task.EAT:
		return "going to eat"
	if settler.site < 0:
		var party := Exploring.party_of(sim, settler)
		if settler.task == Settler.Task.CAMP:
			return "resting, out exploring"
		return "exploring" if party.is_out() else "setting out to explore"
	var site := sim.building_by_id(settler.site)
	if site == null:
		return "sick" if settler.sick > 0 else "idle"
	if settler.good == B.Good.WATER:
		return "fetching water, %s" % site.title().to_lower()
	var place := site.title().to_lower()
	if settler.task == Settler.Task.HAUL and settler.to_id == Settler.TO_HAND:
		return "fetching %s, %s" % [tools(settler.good, 1), place]
	match settler.task:
		Settler.Task.BUILD:
			return "%s the %s" % ["digging" if site.is_field() else "building", place]
		Settler.Task.CHOP:
			return "felling trees, %s" % place
		Settler.Task.HAUL:
			return "carrying, %s" % place
		Settler.Task.COOK:
			return "cooking"
		Settler.Task.FISH:
			return "fishing"
		Settler.Task.FARM:
			return "%s, %s" % [Farming.farm_work(site), place]
	return "waiting, %s" % place


## "12 barrels and 3 tools", or only one or the other. See Hauling.to_move().
static func goods(count: Vector2i) -> String:
	var tools_text := "1 tool" if count.y == 1 else "%d tools" % count.y
	if count.y == 0:
		return barrels(count.x)
	return tools_text if count.x == 0 else "%s and %s" % [barrels(count.x), tools_text]


## "an axe", "5 axes", "a set of fish hooks" and so on.
static func tools(tool: B.Good, count: int) -> String:
	if tool == B.Good.AXE:
		return "an axe" if count == 1 else "%d axes" % count
	return "a set of fish hooks" if count == 1 else "%d sets of fish hooks" % count


## How far the weeds have got, for how well a field has been hoed out of 100.
static func weeds(care: int) -> String:
	if care >= 90:
		return "kept down"
	if care >= 70:
		return "a few getting through"
	return "choking the corn" if care >= 40 else "the field is overgrown"


## How much of the rain it needs a field has had, as a percentage.
static func rainfall(percent: int) -> String:
	if percent >= 115:
		return "plenty"
	if percent >= 80:
		return "enough so far"
	return "less than the corn needs" if percent >= 55 else "far too little"


## Whether the chapel has its chaplain.
static func chaplain_text(sim: Colony) -> String:
	var priest := Worship.chaplain(sim)
	if priest == null:
		return "No chaplain"
	if Worship.is_served(sim):
		return "%s serves it" % priest.name
	if priest.site < 0:
		return "%s is away" % priest.name
	return "%s is %s" % [priest.name, "sick" if priest.sick > 0 else "at other work"]


## What people complain of. Everyone puts it the same way, so that it is plain how
## many there are with the same complaint.
const COMPLAINTS := {
	B.Complaint.HUNGRY: "I'm hungry",
	B.Complaint.STARVING: "I'm starving",
	B.Complaint.SHORT_RATIONS: "I never get enough to eat",
	B.Complaint.STARVATION_RATIONS: "These rations will kill us",
	B.Complaint.COLD_FOOD: "I don't like cold biscuits",
	B.Complaint.OUTSIDE: "I don't like sleeping outside",
	B.Complaint.RAIN: "I hate sleeping in the rain",
	B.Complaint.HARD_LABOR: "This work is beneath me",
	B.Complaint.GRIEF: "I miss a friend",
	B.Complaint.DEATHS: "Too many of us are dying",
	B.Complaint.FOUL_WATER: "This water tastes foul",
	B.Complaint.SICK: "I feel dreadful",
	B.Complaint.MARSH_AIR: "The air is bad on this marsh",
	B.Complaint.BAD_FOOD: "This food has gone bad",
	B.Complaint.NO_SABBATH: "We work even on the Sabbath",
	B.Complaint.UNBURIED: "The dead lie unburied",
	B.Complaint.WHIPPED: "I was whipped",
	B.Complaint.NO_WORK_NO_FOOD: "No work, so no food",
}
const PLEASURES := {
	B.Pleasure.HOT_MEAL: "That was a good hot meal",
	B.Pleasure.ROOF: "It's good to have a roof over my head",
	B.Pleasure.GOOD_AT_IT: "This is the work I was made for",
	B.Pleasure.HARVEST: "The harvest is in",
	B.Pleasure.EXPLORERS: "The explorers came home safe",
	B.Pleasure.PRAYERS: "The prayers are a comfort",
	B.Pleasure.SABBATH: "A day of rest, thank God",
	B.Pleasure.RESTED: "I'm the better for Sunday's rest",
}
const HATED := {
	Defs.Work.FELLING: "I hate chopping trees", Defs.Work.BUILDING: "I hate building",
	Defs.Work.FARMING: "I hate field work", Defs.Work.COOKING: "I hate cooking",
	Defs.Work.FISHING: "I hate fishing", Defs.Work.HUNTING: "I hate hunting",
}
const DEMEANORS := {
	B.Demeanor.STEADY: "steady", B.Demeanor.MOODY: "moody", B.Demeanor.JOLLY: "jolly",
	B.Demeanor.HARDY: "hardy", B.Demeanor.FUSSY: "fussy", B.Demeanor.PROUD: "proud",
}


const GOOD_SPIRITS := 5  ## For "in high spirits".


## What morale comes to, in a word.
static func mood(morale: int, spirits := 0) -> String:
	if spirits >= GOOD_SPIRITS:
		return "in high spirits"
	if morale >= 75:
		return "cheerful"
	if morale >= 55:
		return "content"
	return "grumbling" if morale >= 30 else "miserable"


## Everything someone has to say: what they complain of, the worst first, and then
## what they are glad of.
static func thoughts(sim: Colony, settler: Settler) -> Array[String]:
	var lines := complaints(sim, settler)
	for pleasure in Morale.pleasures(sim, settler):
		lines.append(PLEASURES[pleasure])
	return lines


## Everything someone minds enough to complain of, the worst first.
static func complaints(sim: Colony, settler: Settler) -> Array[String]:
	var found := Morale.complaints(sim, settler)
	var order := found.keys().filter(func(each: B.Complaint) -> bool: return -found[each] >= B.SPEAKS_UP)
	order.sort_custom(func(a: B.Complaint, b: B.Complaint) -> bool: return found[a] < found[b])
	var lines: Array[String] = []
	for complaint: B.Complaint in order:
		lines.append(_in_words(settler, complaint))
	return lines


## How many people have each complaint: [how many, what]. Whatever costs the colony
## the most morale altogether comes first, as the thing to see to.
static func all_complaints(sim: Colony) -> Array[Array]:
	var counts: Dictionary[String, int] = {}
	var costs: Dictionary[String, int] = {}
	for settler in sim.settlers:
		var found := Morale.complaints(sim, settler)
		for complaint in found:
			if -found[complaint] < B.SPEAKS_UP:
				continue
			var line := _in_words(settler, complaint)
			counts[line] = counts.get(line, 0) + 1
			costs[line] = costs.get(line, 0) + found[complaint]
	var list: Array[Array] = []
	for line in counts:
		list.append([counts[line], line])
	list.sort_custom(func(a: Array, b: Array) -> bool: return costs[a[1]] < costs[b[1]])
	return list


## The same for good things, the commonest first.
static func all_pleasures(sim: Colony) -> Array[Array]:
	var counts: Dictionary[String, int] = {}
	for settler in sim.settlers:
		for pleasure in Morale.pleasures(sim, settler):
			counts[PLEASURES[pleasure]] = counts.get(PLEASURES[pleasure], 0) + 1
	var list: Array[Array] = []
	for line in counts:
		list.append([counts[line], line])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	return list


static func _in_words(settler: Settler, complaint: B.Complaint) -> String:
	return HATED[settler.hates] if complaint == B.Complaint.HATED_JOB else COMPLAINTS[complaint]


## "hungry" or "miserable" and so on, or "" for someone who is well.
static func person_state(settler: Settler) -> String:
	if settler.hunger_state() == Settler.Hunger.STARVING:
		return "starving"
	if settler.sick > 0:
		return "sick"
	if settler.refuses:
		return "refuses to work"
	if settler.hunger_state() == Settler.Hunger.HUNGRY:
		return "hungry"
	return "miserable" if mood(settler.morale) == "miserable" else ""


## "1 barrel", or "2.5 barrels" while there are only a few.
static func barrels(count: float) -> String:
	if count >= 10.0 or is_equal_approx(count, roundf(count)):
		return "1 barrel" if roundi(count) == 1 else "%d barrels" % roundi(count)
	return "%.1f barrels" % count


## One line on how a building is getting on.
static func site_line(sim: Colony, site: Building) -> String:
	var now := doing(sim, site)
	if now == "":
		return site.title()
	var line := "%s: %s" % [site.title(), now]
	if not site.done and site.work > 0:
		line += ", %d%% %s" % [int(site.progress() * 100.0), "dug" if site.is_field() else "built"]
	return line


static func days(count: int) -> String:
	return "1 day" if count == 1 else "%d days" % count


## How long building will take, which only counts days without rain: "less than a
## day", "about 1 dry day", "about 12 dry days".
static func about(length: float) -> String:
	if length < 0.95:
		return "less than a day"
	return "about 1 dry day" if roundi(length) == 1 else "about %d dry days" % roundi(length)


static func trees(count: int) -> String:
	return "1 tree" if count == 1 else "%d trees" % count


## The same words with a capital letter to start.
static func sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func people(count: int) -> String:
	return "1 person" if count == 1 else "%d people" % count


# --- Controls ----------------------------------------------------------------


static func button(text: String, stays_down := false) -> Button:
	var made := Button.new()
	made.text = text
	made.toggle_mode = stays_down
	made.focus_mode = Control.FOCUS_NONE  # So Space pauses, not presses it.
	return made


static func label(text := "") -> Label:
	var made := Label.new()
	made.text = text
	return made


static func title(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 20)
	return made


## A heading with a rule under it.
static func section(text: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	var heading := label(text)
	heading.add_theme_font_size_override("font_size", 17)
	column.add_child(heading)
	column.add_child(HSeparator.new())
	return column


static func small(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 12)
	tint(made, INK_FADED)
	return made


## Text that runs on to as many lines as it needs.
static func paragraph(width: float) -> Label:
	var made := label()
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	made.custom_minimum_size.x = width
	return made


## A button for each page of a window. `names` is what to call each, and `chosen`
## is told which was pressed.
static func tabs(list: Container, names: Dictionary, chosen: Callable) -> Dictionary[int, Button]:
	var line := HBoxContainer.new()
	list.add_child(line)
	var made: Dictionary[int, Button] = {}
	for tab: int in names:
		made[tab] = button(names[tab], true)
		made[tab].pressed.connect(chosen.bind(tab))
		line.add_child(made[tab])
	return made


## Empty space that pushes whatever comes after it to the far side.
static func gap() -> Control:
	var made := Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## A small picture, to fill with icon().
static func picture() -> TextureRect:
	var made := TextureRect.new()
	made.custom_minimum_size = Vector2.ONE * ICON_SIZE
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return made


## A short bar for how well someone is. Fill it with fill_bar().
static func bar() -> ProgressBar:
	var made := ProgressBar.new()
	made.max_value = 1.0
	made.step = 0.01
	made.show_percentage = false
	made.custom_minimum_size.y = 11.0
	return made


## `state` is 0 when all is well, 1 when it isn't and 2 when it's dangerous.
static func fill_bar(made: ProgressBar, part: float, state: int) -> void:
	made.value = clampf(part, 0.0, 1.0)
	made.theme_type_variation = ["GoodBar", "PoorBar", "BadBar"][state]


## "box", "box_ticked", "tick", "cross" or "dot".
static func icon(kind: String) -> Texture2D:
	if not _icons.has(kind):
		var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
		if kind.begins_with("box"):
			for side: Array in [[8.0, INK], [6.6, Color(0.98, 0.95, 0.86)]]:
				var s: float = side[0]
				pen.poly([Vector2(-s, -s), Vector2(s, -s), Vector2(s, s), Vector2(-s, s)], side[1])
		if kind == "tick" or kind == "box_ticked":
			_stroke(pen, [Vector2(-5, 0.5), Vector2(-1.5, 4.5), Vector2(5, -4.5)], LEAF)
		elif kind == "cross":
			_stroke(pen, [Vector2(-4.5, -4.5), Vector2(4.5, 4.5)], WAX)
			_stroke(pen, [Vector2(4.5, -4.5), Vector2(-4.5, 4.5)], WAX)
		elif kind == "dot":
			pen.ellipse(Vector2.ZERO, Vector2(2.4, 2.4), INK_FADED)
		_icons[kind] = pen.finish()["texture"]
	return _icons[kind]


static func _stroke(pen: Pen, points: Array[Vector2], color: Color) -> void:
	for i in points.size():
		pen.ellipse(points[i], Vector2.ONE * 1.4, color)
		if i > 0:
			pen.line(points[i - 1], points[i], 2.8, color)


## One of the Council's orders, ticked if it is done, with a note of how far it is.
static func order_row(order: int, is_met: bool, note: String, width: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var mark := picture()
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.texture = icon("box_ticked" if is_met else "box")
	row.add_child(mark)
	var text := paragraph(width - ICON_SIZE - 10.0 - (NOTE_WIDTH + 10.0 if note != "" else 0.0))
	text.text = ORDERS[order]
	row.add_child(text)
	if note != "":
		var beside := label(note)
		beside.custom_minimum_size.x = NOTE_WIDTH
		beside.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tint(beside, INK_FADED)
		row.add_child(beside)
	return row


## A row for one place in the colony: its name, how it is getting on and how many
## people are there. Fill it with fill_place_row().
static func place_row(list: Container, action: Callable) -> Dictionary:
	var row := button("")
	row.theme_type_variation = "RowButton"
	row.custom_minimum_size.y = 28.0
	row.pressed.connect(action)
	list.add_child(row)
	var line := HBoxContainer.new()
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 8
	line.offset_right = -8
	line.add_theme_constant_override("separation", 10)
	row.add_child(line)
	var name_label := label()
	name_label.custom_minimum_size.x = 140
	var state := label()
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state.clip_text = true
	var count := label()
	tint(count, INK_FADED)
	for part: Label in [name_label, state, count]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(part)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": row, "name": name_label, "state": state, "count": count}


static func fill_place_row(row: Dictionary, sim: Colony, place: Building, state: String) -> void:
	row["name"].text = place.title()
	row["state"].text = sentence(state)
	tint(row["state"], WAX if is_wanting(sim, place) else INK_FADED)
	var there := sim.workers_at(place.id).size()
	row["count"].text = people(there) if there > 0 or place.takes_workers() else ""


static func tint(control: Control, color: Color) -> void:
	control.add_theme_color_override("font_color", color)


static func clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "serif"])
	theme.default_font = font
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PARCHMENT, 2, 10))
	theme.set_stylebox("panel", "TooltipPanel", box(PARCHMENT.lightened(0.3), 1, 10))
	theme.set_color("font_color", "TooltipLabel", INK)
	var rule := StyleBoxLine.new()
	rule.color = Color(INK_FADED, 0.6)
	theme.set_stylebox("separator", "HSeparator", rule)
	theme.set_stylebox("background", "ProgressBar", box(PARCHMENT_DARK, 1, 4))
	theme.set_stylebox("fill", "ProgressBar", box(Color(0.60, 0.62, 0.34), 1, 4))
	theme.set_color("font_color", "ProgressBar", INK)
	theme.set_stylebox("normal", "Button", box(PARCHMENT_DARK, 1, 8))
	theme.set_stylebox("hover", "Button", box(PARCHMENT_DARK.lightened(0.2), 1, 8))
	theme.set_stylebox("pressed", "Button", box(INK_FADED, 1, 8))
	theme.set_stylebox("hover_pressed", "Button", box(INK_FADED.lightened(0.1), 1, 8))
	theme.set_stylebox("disabled", "Button", box(PARCHMENT.darkened(0.06), 1, 8))
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", PARCHMENT)
	theme.set_color("font_hover_pressed_color", "Button", PARCHMENT)
	theme.set_color("font_disabled_color", "Button", Color(INK_FADED, 0.6))
	var colors := {"GoodBar": Color(0.50, 0.58, 0.28), "PoorBar": Color(0.84, 0.60, 0.20), "BadBar": WAX}
	for kind: String in colors:
		theme.set_type_variation(kind, "ProgressBar")
		theme.set_stylebox("background", kind, box(PARCHMENT_DARK.darkened(0.12), 1, 0))
		theme.set_stylebox("fill", kind, box(colors[kind], 1, 0))
	# Rows in a list: plain until pointed at, and only lightly shaded when ticked.
	theme.set_type_variation("RowButton", "Button")
	theme.set_stylebox("normal", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("disabled", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("hover", "RowButton", _row(Color(PARCHMENT_DARK, 0.5)))
	theme.set_stylebox("pressed", "RowButton", _row(Color(PARCHMENT_DARK, 0.75)))
	theme.set_stylebox("hover_pressed", "RowButton", _row(PARCHMENT_DARK))
	theme.set_color("font_pressed_color", "RowButton", INK)
	theme.set_color("font_hover_pressed_color", "RowButton", INK)
	return theme


static func _row(color: Color) -> StyleBoxFlat:
	var made := box(color, 0, 8)
	made.set_corner_radius_all(2)
	return made


static func box(color: Color, border: int, side: int) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = color
	made.border_color = Color(0.36, 0.26, 0.16)
	made.set_border_width_all(border)
	made.set_corner_radius_all(3)
	made.content_margin_left = side
	made.content_margin_right = side
	made.content_margin_top = side * 0.5
	made.content_margin_bottom = side * 0.5
	return made
