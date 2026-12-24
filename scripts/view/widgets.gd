extends RefCounted
## The look of the game's panels, and the small controls they are made from.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Health := preload("res://scripts/sim/health.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Households := preload("res://scripts/sim/households.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const PARCHMENT := Color(0.91, 0.85, 0.70)
const PARCHMENT_DARK := Color(0.81, 0.72, 0.54)
const INK := Color(0.20, 0.14, 0.09)
const INK_FADED := Color(0.43, 0.33, 0.22)
const GOLD := Color(0.86, 0.64, 0.16)
const GO := Color(0.60, 0.68, 0.34)
const DOT := Color(0.80, 0.13, 0.08)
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
	B.Skill.BAKER: "baker",
	B.Skill.COOPER: "cooper",
}
## What a real person's trade is worth here, if their list gives one that doesn't say so.
const GOOD_FOR := {B.Skill.CARPENTER: "who builds as well as any carpenter", B.Skill.WOODSMAN: "and a good woodsman"}

const COMPASS := {
	Vector2i.RIGHT: "eastward", Vector2i.DOWN: "southward", Vector2i.LEFT: "westward", Vector2i.UP: "northward",
}

## The Council's orders, as it puts them.
const ORDERS := {
	Orders.Order.STOREHOUSE: "Raise a storehouse for the common stores, before any man builds for himself.",
	Orders.Order.COUNTRY: "Learn what people live in that country, and give them no cause to be your enemies.",
	Orders.Order.HOUSES: "Build bunkhouses and houses, set even and by a line, and see every man under a roof.",
	Orders.Order.WATCH: "Keep watch and ward, and build a watch house, that the people of the country never find you unguarded.",
	Orders.Order.RIVER: "Send men to discover the river above you, whether it leads to the other sea, and what the country yields.",
	Orders.Order.FIELDS: "Clear ground and sow corn: have four fields, that you may come to feed yourselves.",
	Orders.Order.FRIENDS: "Trade with the people of the country for corn, and win their friendship.",
	Orders.Order.STAVES: "Send us home barrel staves, that the voyage may pay: have %d bundles made when our ship comes." % B.ORDER_STAVES,
	Orders.Order.HARVEST: "Bring in %d barrels of corn." % B.ORDER_HARVEST,
	Orders.Order.STORES: "Have a hundred barrels of food in store when our next ship comes.",
	Orders.Order.GOLD: "Search for gold, and lade the ship with %d loads of the ore. The refiners we send will know it." % B.ORDER_ORE,
	Orders.Order.SABBATH: "Build a chapel, that God be duly served, and keep the Sabbath.",
}

static var _icons: Dictionary[String, Texture2D] = {}


# --- Wording -----------------------------------------------------------------


## What someone does for a living, as "woodsman" or "gentleman", or "" if nobody knows.
static func trade(settler: Settler) -> String:
	if settler.trade == "" or settler.skill in [B.Skill.WOODSMAN, B.Skill.CHAPLAIN]:
		return SKILLS[settler.skill]
	return settler.trade


## The same in full, as "A bricklayer, who builds as well as any carpenter. ", if there is
## more to say than that.
static func trade_note(settler: Settler) -> String:
	if settler.trade in ["", SKILLS[settler.skill]] or not GOOD_FOR.has(settler.skill):
		return ""
	return "A %s, %s. " % [settler.trade, GOOD_FOR[settler.skill]]


## What the player can see from the landing place, for each way to explore. `stage` is how
## many have gone that way before.
static func goal_title(sim: Colony, where: Expedition.Goal, stage := 0) -> String:
	var map := sim.map
	if where == Expedition.Goal.TOWN:
		return "To trade with the %s" % sim.neighbors.people()["name"] if sim.neighbors.is_met else "A column of smoke"
	if where == Expedition.Goal.RIVER:
		return "Up the %s" % (map.river_name if map.river_name != "" else "river")
	var way: String = COMPASS[map.leftward() if where == Expedition.Goal.LEFT else -map.leftward()]
	if map.water != "":
		if Exploring.is_upstream(sim, where):
			return "Up the %s, %s" % [map.water, way]
		return "%s the %s, %s" % ["Down" if stage == 0 else "Farther down", map.water, way]
	return "%s the coast, %s" % ["Along" if stage == 0 else "Farther along", way]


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
	if site.dismantling:
		var is_full := Hauling.MOVED.any(func(good: B.Good) -> bool: return site.amount(good) > 0)
		if sim.workers_at(site.id).is_empty():
			return "needs people to clear it" if is_full or site.work == 0 else "needs people to take it down"
		return "carrying out what is inside" if is_full else ("being taken down" if site.work > 0 else "carrying off the lumber")
	if Woodcutting.needs_trees(sim, site):
		return "needs trees to cut"
	if site.done and site.spent:
		if site.job() == Defs.Job.HUNT:
			return "nothing left to hunt, and resting until the deer come back"
		if Fishing.season(sim) == Fishing.Season.NONE:
			return "no fish in winter, and resting until %s" % Calendar.day_text(B.FISH_RETURN)
		return "fished out, and resting until there are more"
	var stage := Crews.stage(sim, site)
	if stage == Colony.Stage.DONE:
		if site.kind == Defs.LANDING and Hauling.needs_a_storehouse(sim):
			return "food in the open, and no storehouse with room for it"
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
			return "%s to move" % goods(Hauling.to_move(sim, site))
		return "moving goods to a storehouse"
	if site.job() == Defs.Job.FARM:
		return _farming(sim, site)
	if Kitchens.is_redundant(sim, site):
		return "not needed now that the kitchen feeds everyone"
	if sim.workers_at(site.id).is_empty():
		if site.job() == Defs.Job.SMOKE and Smoking.has_nothing(sim, site):
			return "nothing to smoke, and nobody there"
		return "needs people"
	if site.job() == Defs.Job.COOK:
		if Kitchens.is_full(site):
			return "all the meals it can hold are ready"
		if Kitchens.lacks_wood(sim, site):
			return _no_firewood(sim)
		if Kitchens.lacks_food(sim, site):
			return "has no provisions to cook"
		if site.amount(B.Good.WATER) == 0:
			return "waiting for water"
		return "cooking"
	if site.job() == Defs.Job.FISH:
		if Fishing.season(sim) == Fishing.Season.RUN:
			return "fishing, while the sturgeon run"
		return "fishing" if Fishing.can_catch(sim, site) else "waiting for more fish"
	if site.job() == Defs.Job.HUNT:
		return "hunting geese and ducks" if Hunting.prey(sim, site) == Hunting.Prey.FOWL else "hunting deer"
	if site.job() == Defs.Job.SERVE:
		return "prayers are read here"
	if site.job() == Defs.Job.PATROL:
		return "guarding the stores"
	if site.job() == Defs.Job.SMOKE:
		if Smoking.lacks_wood(sim, site):
			return _no_firewood(sim)
		return "nothing to smoke, as the cooks use all the catch" if Smoking.has_nothing(sim, site) else "smoking"
	if site.job() == Defs.Job.COOPER:
		if not Coopering.wants_staves(sim):
			return "mending casks"
		return "mending casks, with no lumber to spare for staves" if Coopering.lacks_wood(sim, site) else "making staves and mending casks"
	if site.job() == Defs.Job.DIG:
		return "digging for gold"
	match stage:
		Colony.Stage.FELL:
			return "felling trees"
		Colony.Stage.TIMBER:
			return "fetching lumber"
	var doing := "digging" if site.is_field() else ("laying it out" if site.kind == Defs.LUMBER_CAMP else "building")
	return doing + (", slowly in the %s" % ("snow" if Winter.is_snowing(sim) else "rain") if sim.weather.raining else "")


## There may be lumber lying about that nobody will burn.
static func _no_firewood(sim: Colony) -> String:
	if Construction.is_all_set_aside(sim):
		return "needs firewood, but all the lumber is set aside for building"
	return "needs firewood" if Woodcutting.has_lumber_camp(sim) else "needs a lumber camp for firewood"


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
		Defs.Unlock.TROUBLE:
			return ["not thought of", "Nobody has thought of building one yet."]
		Defs.Unlock.PLANS:
			return ["no plans", "The engineer hasn't worked out how to build one yet."]
		Defs.Unlock.GOLD:
			return ["no ship to load", "There is no ship waiting for gold."]
		Defs.Unlock.SHIP:
			return ["needs a ship", "Nobody here knows how to make one. A ship from England may bring someone who does."]
		Defs.Unlock.LATER:
			return ["not yet", "This isn't in the game yet."]
	return ["", ""]


## Whether something is wrong that the player should see to.
static func is_wanting(sim: Colony, site: Building) -> bool:
	return (
		Crews.needs_people(sim, site) or Woodcutting.needs_trees(sim, site)
		or Kitchens.lacks_wood(sim, site) or Kitchens.lacks_food(sim, site) or is_short_of_seed(sim, site)
		or Smoking.lacks_wood(sim, site)
	)


## What a kind of building is for, in a few words.
static func purpose(kind: String) -> String:
	var def: Dictionary = Defs.DEFS[kind]
	match kind:
		Defs.LUMBER_CAMP:
			return "Its people fell the trees you choose and stack the lumber here."
		Defs.COOK_FIRE:
			return "Cooks turn provisions into hot meals. Food goes further than it does straight from the barrel. One fire feeds about 80 people."
		Defs.KITCHEN:
			return "Bread ovens in a cellar near a well. One feeds the whole colony, makes more of each barrel and burns less wood. People like its bread, and a baker makes it go further still."
		Defs.FISHING_STAGE:
			return "Brings in fish from the water beside it. It will empty a spot in time, and the fish come back if they are left alone. The sturgeon run from %s to %s." % [Calendar.day_text(B.RUN_FROM), Calendar.day_text(B.RUN_TO)]
		Defs.STOREHOUSE:
			return "Has %d slots, one for each barrel or tool. Food spoils fast on the beach and slowly in here." % def["slots"]
		Defs.FIELD:
			return "Corn, planted by %s, hoed all summer and picked before the frost. Good soil matters." % Calendar.day_text(B.PLANT_BY)
		Defs.WELL:
			return "Better water than the shore, for cooks and houses near it. Crews at fishing stages, hunter's camps and outposts carry theirs from it, however far off. Where you dig matters."
		Defs.BUNKHOUSE:
			return "The cheapest roof there is, over %d men packed close. Sickness goes round in one, but the cold of winter kills those without." % def["homes"]
		Defs.HOUSE:
			return "A home of their own for %d, near their work. It lifts their spirits, and sickness goes round less than in a bunkhouse. But a bed here takes three times the lumber, and they fill their own loft with %d barrels from your stores, to eat when no kitchen is close." % [def["homes"], B.LOFT]
		Defs.OUTPOST:
			return "Shows you the country round it, and keeps %d barrels there for people who work nearby. They lie in the open and spoil, so put a storehouse there in time." % B.OUTPOST_FOOD
		Defs.CHAPEL:
			return "A pretty chapel, as they called the one built in 1608. Grief and sickness are easier to bear near it, more so if someone works there to read the prayers, and most if that is a chaplain. It also lets you keep the Sabbath."
		Defs.WATCH_HOUSE:
			return "Its watch, with muskets, walk round the stores near it. Fewer try to steal from those, and most who do are caught and whipped."
		Defs.HUNTING_CAMP:
			return "Hunters with muskets shoot deer in the woods about it, which get fewer and come back each June, and geese in winter if there is marsh or water near."
		Defs.COOPERAGE:
			return "Coopers keep the casks tight in the stores near it, so that half as much rots there and rats get half as much. They also split lumber into the staves that London asks for."
		Defs.DIGGINGS:
			return "Pits at the water's edge, where the refiners think there is gold. What people dig is loaded on the ship. She sails when she is full, and then there is nothing more to dig for."
		Defs.SMOKEHOUSE:
			return "Fresh fish and venison go bad in days. What your cooks can't use in time is hung in the smoke here, and then keeps as long as anything from England."
		Defs.GRAVEYARD:
			return "Its crew carry the dead here and bury them. Until then the dead spread sickness, grieve all who see them and spoil food nearby."
	return ""


## Those the governor can ask. All are made up.
const SOLDIER := "Captain Hale, an old soldier"
const SAILOR := "Ned Pascoe, ship's master"
const ENGINEER := "Tobias Reeve, engineer"


## What a party is doing, as "18 people on the way out, home in about 5 days".
static func journey(sim: Colony, party: Expedition) -> String:
	var who := people(sim.workers_at(party.site()).size())
	if not party.is_out():
		return "%s gathering to leave" % who
	var now := "%s on the way out" % who
	match party.phase:
		Expedition.Phase.THERE:
			now = "%s in the native town" % who if party.goal == Expedition.Goal.TOWN else "%s at the end of the way" % who
		Expedition.Phase.BACK:
			now = "%s on the way home" % who
	return "%s, back in about %s" % [now, days(maxi(1, party.days - party.ticks / B.TICKS_PER_DAY))]


## A distance in cells as the player reads it.
static func feet(cells: float) -> String:
	return "about %d feet" % maxi(10, roundi(cells * B.FEET / 10.0) * 10)


static func says(who: String, words: String) -> String:
	return "“%s”\n— %s" % [words, who]


## What people living in a house would drink with their meals there.
static func home_water(sim: Colony, house: Building) -> String:
	var source := Water.drunk_at(sim, house)
	var well: Building = source["well"]
	if well != null:
		return "sweet water from a well" if well.sweet else "water from a well, foul in July and August"
	return "fresh water from the river" if source["is_river"] else "no well near, only the shore, which will make them sick"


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
	var is_washed := not is_fresh and Water.shore_water(sim) == B.Water.SWEET
	return "%s, the water is %s" % ["above the tide" if is_fresh else ("fresh until May" if is_washed else "salt from the tide"), WATERS[Water.water_at(sim, cell) if is_fresh else Water.shore_water(sim)]]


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
## How things are at a fishing spot today, whether the season is in it or how many are left.
static func spot_state(sim: Colony, left: float) -> String:
	match Fishing.season(sim):
		Fishing.Season.RUN:
			return "the sturgeon are running"
		Fishing.Season.NONE:
			return "none in winter, until %s" % Calendar.day_text(B.FISH_RETURN)
	return fish_state(left)


## How good a place is for wildfowl in winter.
static func fowl_state(wet: int) -> String:
	if wet < B.DRIEST:
		return "no geese in winter"
	return "many geese in winter" if wet >= B.WETTEST * 7 / 10 else ("some geese in winter" if wet >= B.WETTEST * 4 / 10 else "a few geese in winter")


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
		return "exploring" if party.is_out() else "setting out to explore"
	if settler.task == Settler.Task.HAUL and settler.to_id == settler.home and Households.house_of(sim, settler) != null and Households.house_of(sim, settler).done:
		return "carrying food home"
	var site := sim.building_by_id(settler.site)
	if site == null:
		if settler.sick > 0:
			return sick_from(settler)
		return "keeping house" if Households.keeps_house(sim, settler) else "idle"
	if settler.good == B.Good.WATER:
		return "fetching water, %s" % site.title().to_lower()
	var place := site.title().to_lower()
	if settler.task == Settler.Task.HAUL and settler.to_id == Settler.TO_HAND:
		return "fetching %s, %s" % [tools(settler.good, 1), place]
	if Worship.serves(sim, settler) and not settler.is_working():
		return "serving the chapel"
	match settler.task:
		Settler.Task.BUILD:
			return "%s the %s" % ["taking down" if site.dismantling else "digging" if site.is_field() else "building", place]
		Settler.Task.CHOP:
			return "felling trees, %s" % place
		Settler.Task.HAUL:
			return "carrying, %s" % place
		Settler.Task.COOK:
			return "cooking"
		Settler.Task.SMOKE:
			return "smoking fish and meat"
		Settler.Task.COOPER:
			return "making staves" if Coopering.wants_staves(sim) and site.amount(B.Good.TIMBER) > 0 else "mending casks"
		Settler.Task.DIG:
			return "digging for gold"
		Settler.Task.FISH:
			return "fishing"
		Settler.Task.FARM:
			return "%s, %s" % [Farming.farm_work(site), place]
	return "waiting, %s" % place


## What made someone sick, for after "from".
const CAUSES := {
	Settler.Cause.WATER: "foul water", Settler.Cause.FOOD: "bad food", Settler.Cause.MARSH: "the marsh air",
	Settler.Cause.COLD: "the cold", Settler.Cause.BODIES: "the unburied dead", Settler.Cause.CAUGHT: "someone they live with",
}


static func sick_from(settler: Settler) -> String:
	return "sick from %s" % CAUSES[settler.sick_of]


## What made everyone who is sick so, as "8 sick from foul water, 2 from the cold".
static func sick_counts(sim: Colony) -> String:
	var parts: Array[String] = []
	var counts := Health.causes(sim)
	for cause in counts:
		parts.append("%d %sfrom %s" % [counts[cause], "sick " if parts.is_empty() else "", CAUSES[cause]])
	return ", ".join(parts)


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
	if tool == B.Good.MUSKET:
		return "a musket" if count == 1 else "%d muskets" % count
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


## Who reads the prayers at a chapel, and what comes of it.
static func prayers_text(sim: Colony, chapel: Building) -> String:
	match Worship.eases_to(sim, chapel):
		B.CHAPLAIN_EASES:
			return "%s, the chaplain, serves it" % Worship.chaplain(sim).name
		B.CHAPEL_EASES:
			return "No chaplain serves it, but the prayers are read"
	return "Nobody reads the prayers"


## What people complain of. Everyone puts it the same way, so that it is plain how
## many there are with the same complaint.
const COMPLAINTS := {
	B.Complaint.HUNGRY: "I'm hungry",
	B.Complaint.STARVING: "I'm starving",
	B.Complaint.SHORT_RATIONS: "I never get enough to eat",
	B.Complaint.COLD_FOOD: "I don't like cold biscuits",
	B.Complaint.OUTSIDE: "I don't like sleeping outside",
	B.Complaint.RAIN: "I hate sleeping in the rain",
	B.Complaint.NO_HEARTH: "There's no fire at home, and I'm freezing",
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
	B.Complaint.RATS: "Rats ran over me in the night",
}
const PLEASURES := {
	B.Pleasure.HOT_MEAL: "That was a good hot meal",
	B.Pleasure.BREAD: "Fresh bread, as good as at home",
	B.Pleasure.ROOF: "It's good to have a roof over my head",
	B.Pleasure.GOOD_AT_IT: "This is the work I was made for",
	B.Pleasure.HARVEST: "The harvest is in",
	B.Pleasure.EXPLORERS: "The explorers came home safe",
	B.Pleasure.PRAYERS: "The prayers are a comfort",
	B.Pleasure.SABBATH: "A day of rest, thank God",
	B.Pleasure.RESTED: "I'm the better for Sunday's rest",
	B.Pleasure.OWN_HOME: "It's good to have a home, and corn in the loft",
	B.Pleasure.LIKES_IT: "I like this work",
}
## What someone would be doing, if they could choose. See Settler.prefers().
const WORKS := {
	Defs.Work.NONE: "", Defs.Work.FELLING: "felling trees", Defs.Work.BUILDING: "building", Defs.Work.FARMING: "in the fields",
	Defs.Work.COOKING: "cooking", Defs.Work.FISHING: "fishing", Defs.Work.HUNTING: "hunting",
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


## "a", "a and b", or "a, b and c".
static func listed(things: Array[String]) -> String:
	return things[0] if things.size() == 1 else "%s and %s" % [", ".join(things.slice(0, -1)), things[-1]]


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
	if not site.done and site.work > 0 and not site.dismantling:
		line += ", %d%% %s" % [int(site.progress() * 100.0), "dug" if site.is_field() else "built"]
	return line


static func meals(count: int) -> String:
	return "1 meal" if count == 1 else "%d meals" % count


static func days(count: int) -> String:
	return "1 day" if count == 1 else "%d days" % count


## How long building will take, if it doesn't rain: "less than a day", "about 1 day",
## "about 12 days".
static func about(length: float) -> String:
	if length < 0.95:
		return "less than a day"
	return "about 1 day" if roundi(length) == 1 else "about %d days" % roundi(length)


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


## A red dot on the corner of a button, for something new behind it. Hidden to begin with.
static func dot(on: Control) -> Control:
	var made := Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	made.draw.connect(func() -> void:
		made.draw_circle(Vector2(-4, 4), 6.5, PARCHMENT, true, -1.0, true)
		made.draw_circle(Vector2(-4, 4), 5.0, DOT, true, -1.0, true)
	)
	made.hide()
	on.add_child(made)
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


## Barrels a week, given ten times as many: "less than a barrel a week", "about 8 barrels a week".
static func weekly(tenths: int) -> String:
	return "less than a barrel a week" if tenths < 10 else "about %s a week" % barrels(roundi(tenths / 10.0))


## "box", "box_ticked", "tick", "cross" or "dot", or for what is counted in the top bar,
## "lumber" and "idle".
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
		elif kind == "lumber":  # Logs in a stack, seen from the end.
			for at: Vector2 in [Vector2(-5, 4.6), Vector2(5, 4.6), Vector2(0, -3.6)]:
				pen.ellipse(at, Vector2.ONE * 4.9, Color(0.30, 0.19, 0.11))
				pen.ellipse(at, Vector2.ONE * 3.7, Color(0.80, 0.60, 0.36))
				pen.ellipse(at, Vector2.ONE * 2.2, Color(0.62, 0.42, 0.23))
				pen.ellipse(at, Vector2.ONE * 1.2, Color(0.80, 0.60, 0.36))
		elif kind == "idle":
			pen.ellipse(Vector2(0, 9.0), Vector2(7.0, 8.4), Color(0.33, 0.27, 0.23))
			pen.ellipse(Vector2(0, -2.6), Vector2(3.7, 4.2), Color(0.85, 0.66, 0.50))
			pen.poly([Vector2(-7.4, -4.4), Vector2(7.4, -4.4), Vector2(7.4, -5.9), Vector2(-7.4, -5.9)], Color(0.20, 0.15, 0.12))
			pen.poly([Vector2(-3.9, -5), Vector2(-3.1, -9.8), Vector2(3.1, -9.8), Vector2(3.9, -5)], Color(0.20, 0.15, 0.12))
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
	var verdict := label()
	for part: Label in [name_label, state, verdict, count]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(part)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return {"button": row, "name": name_label, "state": state, "verdict": verdict, "count": count}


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
	# Pictures to choose from: gold round the one that is chosen.
	theme.set_type_variation("TileButton", "Button")
	theme.set_stylebox("normal", "TileButton", box(PARCHMENT_DARK.lightened(0.12), 1, 4))
	theme.set_stylebox("hover", "TileButton", box(PARCHMENT_DARK.lightened(0.25), 1, 4))
	for state: String in ["pressed", "hover_pressed"]:
		var chosen := box(PARCHMENT_DARK.lightened(0.25), 4, 4)
		chosen.border_color = GOLD
		theme.set_stylebox(state, "TileButton", chosen)
	# The one that sets something going.
	theme.set_type_variation("GoButton", "Button")
	theme.set_stylebox("normal", "GoButton", box(GO, 1, 8))
	theme.set_stylebox("hover", "GoButton", box(GO.lightened(0.15), 1, 8))
	theme.set_stylebox("pressed", "GoButton", box(GO.darkened(0.12), 1, 8))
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
