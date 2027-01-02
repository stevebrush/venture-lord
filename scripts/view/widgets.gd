extends RefCounted
## The look of the game's panels, and the small controls they are made from.

const NinePins := preload("res://scripts/sim/nine_pins.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Palette := preload("res://scripts/view/palette.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Health := preload("res://scripts/sim/health.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Story := preload("res://scripts/sim/story.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Households := preload("res://scripts/sim/households.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Water := preload("res://scripts/sim/water.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const PARCHMENT := Color(0.91, 0.85, 0.70)
const PARCHMENT_DARK := Color(0.81, 0.72, 0.54)
const HEADER := Color(0.25, 0.17, 0.10)  ## Behind the title of a window.
const EDGE := Color(0.36, 0.26, 0.16)
const BAND := Color(0.74, 0.64, 0.46)  ## Behind its tabs.
const INK := Color(0.20, 0.14, 0.09)
const INK_FADED := Color(0.43, 0.33, 0.22)
const WINDOW_SIDE := 10.0  ## Room between the edge of a window and what is in it,
const WINDOW_TOP := 8.0  ## and between its header and that.
const GO := Color(0.60, 0.68, 0.34)
const DOT := Palette.BAD_SIGN
const WAX := Palette.BAD_INK  ## For anything the player has to see to.
const AMBER := Palette.POOR_INK  ## For a drawback that stops nothing.
const LEAF := Palette.GOOD_INK  ## For anything that is ready.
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
## The same where north is at a corner. See WorldMap.north().
const COMPASS_ASLANT := {
	Vector2i.RIGHT: "southeastward", Vector2i.DOWN: "southwestward", Vector2i.LEFT: "northwestward", Vector2i.UP: "northeastward",
}

## The Council's orders, as it puts them.
const ORDERS := {
	Orders.Order.STOREHOUSE: "Build a storehouse",
	Orders.Order.COUNTRY: "Meet the people of the country",
	Orders.Order.HOUSES: "Build enough bunkhouses for every man",
	Orders.Order.WATCH: "Build a watch house",
	Orders.Order.RIVER: "",  # See order_text().
	Orders.Order.SURVIVORS: "Have more than %d men alive when the supply ship returns",
	Orders.Order.FIELDS: "Have %d fields of corn" % B.ORDER_FIELDS,
	Orders.Order.FRIENDS: "Win the friendship of the neighbors",
	Orders.Order.STAVES: "Have %d bundles of barrel staves ready for the supply ship" % B.ORDER_STAVES,
	Orders.Order.CLAPBOARD: "Have %d loads of clapboard ready for the supply ship" % B.ORDER_CLAPBOARD,
	Orders.Order.HARVEST: "Harvest %d barrels of corn" % B.ORDER_HARVEST,
	Orders.Order.STORES: "Have %d barrels of food in store" % B.ORDER_STORES,
	Orders.Order.GOLD: "Load the ship with %d loads of gold ore" % B.ORDER_ORE,
	Orders.Order.LUMBER_CAMPS: "Build %d lumber camps" % Orders.LUMBER_CAMPS,
	Orders.Order.FORT: "Finish the palisade by %s",
	Orders.Order.COOK_FIRE: "Build a cook fire",
	Orders.Order.TAR: "Have %d barrels of tar ready for the supply ship" % Exports.CARGO,
	Orders.Order.SABBATH: "Build a chapel, and keep the Sabbath",
	Orders.Order.WELL: "Dig a well",
	Orders.Order.SPRING: "Have at least %d settlers alive on %s",
	Orders.Order.LOAD: "Load Newport's ship with %d lumber",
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
	if Expedition.is_far(where):
		if sim.others[where].is_met:
			return "To trade with the %s" % sim.others[where].people()["name"]
		return "Smoke up the %s" % (map.river_name if Exploring.knows_river(sim) else "smaller river")
	if where == Expedition.Goal.RIVER:
		return "Up the %s" % (map.river_name if map.river_name != "" else "river")
	if where == Expedition.Goal.SPRING:
		return "To look for better water"
	var way: String = (COMPASS if map.north() == Vector2i.UP else COMPASS_ASLANT)[map.leftward() if where == Expedition.Goal.LEFT else -map.leftward()]
	if map.water != "":
		if Exploring.is_upstream(sim, where):
			return "Up the %s, %s" % [map.water, way]
		return "Down the %s, %s" % [map.water, way]
	return "%s the coast, %s" % ["Along" if stage == 0 else "Farther along", way]


## What a trip is for, for whoever hears of it for the first time.
static func goal_purpose(sim: Colony, where: Expedition.Goal) -> String:
	match where:
		Expedition.Goal.SPRING:
			return "A party searches the woods for clean water. If they find any, it can be carried home."
		Expedition.Goal.TOWN:
			return "A party goes to their town with copper, and comes home with corn."
	if Expedition.is_far(where):
		return "A party takes the shallop up to whoever has lit those fires. They may have corn to sell."
	return ""


## Room for a picture of a building or a place.
static func scene_picture(size: Vector2) -> TextureRect:
	var shown := TextureRect.new()
	shown.custom_minimum_size = size
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return shown


## What is going on at a building, in a few words, or "" if nothing is. Says if it
## is short of people.
static func doing(sim: Colony, site: Building) -> String:
	if site.done and Homesteads.is_one(site):
		return "nobody lives there" if sim.workers_at(site.id).is_empty() else "a couple lives there"
	var now := _doing(sim, site)
	if sim.picks_work and site.takes_workers() and sim.workers_at(site.id).is_empty():
		if site.closed:
			return "closed"
		if Choosing.limit(sim, site) > 0 and not Choosing.is_needed(sim, site):
			return "not needed now"
		if Choosing.limit(sim, site) > 0 and Choosing.is_too_far(sim, site):
			return "too remote for anyone to come. Build a cook fire near it"
		if Choosing.is_wanted(sim, site):
			return "nobody has come to %s yet" % ("move it" if site.job() == Defs.Job.MOVE else "work here" if site.done else "take it down" if site.dismantling else "build it")
	if now == "" or sim.workers_at(site.id).is_empty():
		return now
	var short := Crews.people_short(sim, site)
	var sick := Crews.sick_at(sim, site)
	return now + (", %s short" % people(short) if short > 0 else "") + (", %d sick and slow" % sick if sick > 0 else "")


static func _doing(sim: Colony, site: Building) -> String:
	if site.is_ruin() and not site.renewing:
		return "closed, as it is a ruin"
	if site.renewing and not site.ruined:
		return "being rebuilt, %d%% done" % (site.renewed * 100 / Repairs.FULL)
	if site.broken and not Repairs.breaks_down(sim):
		return "closed, as raiders burned it"
	if site.broken:
		var how := "%d%% fixed" % (site.renewed * 100 / Repairs.FULL) if site.renewed > 0 else "waiting for a carpenter" if Repairs.is_seen_to(sim) else "with no carpenter to fix it"
		return "broken down, %s" % how
	if site.dismantling:
		var is_full := Hauling.MOVED.any(func(good: B.Good) -> bool: return site.amount(good) > 0)
		if sim.workers_at(site.id).is_empty():
			return "needs people to clear it" if is_full or site.work == 0 else "needs people to take it down"
		return "carrying out what is inside" if is_full else ("being taken down" if site.work > 0 else "carrying off the lumber")
	if site.kind == Defs.PALISADE:
		if site.done:
			return ""
		if sim.workers_at(site.id).is_empty():
			return "needs people"
		if Palisade.lacks_lumber(sim, site):
			return "waiting for more lumber"
		return "taking down what has to go" if not site.falling.is_empty() else "building"
	if Woodcutting.needs_trees(sim, site):
		return "needs trees to cut"
	if site.done and site.spent:
		if site.job() == Defs.Job.HUNT:
			return "nothing left to hunt"
		if Fishing.season(sim) == Fishing.Season.NONE:
			return "no fish at this time of year"
		return "fished out, and resting until there are more"
	var stage := Crews.stage(sim, site)
	if stage == Colony.Stage.DONE:
		if site.kind == Defs.LANDING and Hauling.needs_a_storehouse(sim):
			return "food in the open, and no storehouse with room for it"
		if site.is_field():
			if sim.picks_work:
				return _resting(sim, site) if not site.is_farm() or not Farms.wants_digging(site) else _farming(sim, site)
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
	if site.job() == Defs.Job.MEND:
		if Repairs.lacks_wood(sim, site):
			return "no lumber to fix things with"
		var all := Repairs.looked_after(sim)
		if all.any(func(each: Building) -> bool: return each.broken):
			return "fixing what has broken down"
		return "inspecting the town" if all.any(func(each: Building) -> bool: return Repairs.needs_work(sim, each)) else "nothing needs looking over"
	if site.job() == Defs.Job.BREW:
		if site.is_dry or PublicHouse.lacks_wheat(sim, site):
			return "serving ale" if PublicHouse.has_ale(sim, site) else "open, with no ale"
		return "serving ale" if PublicHouse.is_full(site) else "brewing ale"
	if site.job() == Defs.Job.TAR:
		return "tar enough for now" if Exports.has_enough(sim) else "no stumps in reach" if Exports.lacks_stumps(sim, site) else "burning tar"
	if site.job() == Defs.Job.NURSE:
		return "nursing the sick"
	if site.job() == Defs.Job.PINS:
		return "nobody plays until April" if not NinePins.in_season(sim) else "a match is on" if NinePins.is_match(sim) else "open for a game" if NinePins.can_play(sim) else "nobody plays today"
	if site.job() == Defs.Job.HERD:
		return "minding the hogs"
	if site.job() == Defs.Job.PATROL:
		return "going the rounds" if sim.picks_work else "guarding the stores"
	if site.job() == Defs.Job.GUARD:
		return "keeping watch over the wall" if site.kind == Defs.BULWARK else "keeping watch"
	if site.job() == Defs.Job.WATER:
		if site.amount(B.Good.WATER) + int(B.LOAD[B.Good.WATER]) > B.WATER_HOUSE_HOLDS:
			return "the casks are full"
		return "no water fit to carry" if WaterHouse.source(sim, site).is_empty() else "carrying water"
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
	if site.job() == Defs.Job.SPLIT:
		return "no lumber to split" if Clapboard.lacks_wood(sim, site) else "splitting clapboard"
	if site.job() == Defs.Job.BOARD:
		return ("becoming a %s" % Defs.DEFS[Defs.BECOMES[site.kind]]["name"].to_lower()) if site.upgrading else FITTING[Fittings.key(site)] if site.fitting else "putting up targets" if site.training else "building carts" if site.carting else "building a weir" if site.staking else "clapboard is going on its walls"
	match stage:
		Colony.Stage.FELL:
			return "felling trees"
		Colony.Stage.TIMBER:
			return "fetching lumber"
	var doing := "digging" if site.kind == Defs.FIELD else ("laying it out" if site.kind == Defs.LUMBER_CAMP else "building")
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
			if empty and field.crop.hoeing() > 0:
				return "needs people to hoe it"
			return "growing, ripe in %s" % days(field.crop.grow_days() - field.crop.days)
		Crop.State.RIPE:
			if empty:
				return "needs people to pick it"
			return "picking, %s left" % barrels(field.crop.left)
		Crop.State.NONE:
			if field.food() > 0 or Farming.extra_seed(field) > 0:
				return "carrying in the harvest" if not empty else "needs people to carry in the harvest"
			if field.is_farm() and Farms.wants_digging(field) and not Farms.is_ready(sim, field):
				return "%d of %d squares dug" % [Farms.dug(field).size(), field.tended] + ("" if not empty else ", and nobody digging")
			if sim.picks_work and not Farming.can_plant(sim, field):
				return _resting(sim, field)
			if is_short_of_seed(sim, field):
				return "needs seed corn"
			if Farming.lacks_seed(sim, field):
				return "fetching seed corn" if not empty else "needs people to bring the seed"
			if not Farming.can_plant(sim, field):
				return "waiting until %s" % Calendar.day_text(B.PLANT_FROM)
	return "needs people to plant it" if empty else "planting"


## Why nothing is sown in a field, where the player chooses what is.
static func _resting(sim: Colony, field: Building) -> String:
	if field.crop.state == Crop.State.GROWING:
		return "%s is growing, and needs nobody until it is ripe" % CROPS[field.crop.kind].to_lower()
	if field.crop.fallow:
		return "resting" if field.crop.soil >= field.crop.natural else "resting, %d of %d days" % [field.crop.rested, B.SOIL_RESTS]
	if not field.crop.planned:
		return "waiting for you to say what to plant" if Crops.has_choice(sim, field) else "nothing can be planted now"
	if sim.seeds[field.crop.kind] == 0:
		return "no seed for %s" % CROPS[field.crop.kind].to_lower()
	return "nobody is needed until %s is sown, from %s" % [CROPS[field.crop.kind].to_lower(), Calendar.day_text(Crops.next_season(sim, field.crop.kind))]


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
		Defs.Unlock.TOLD:
			return ["not thought of", "Nobody has thought of building one yet."]
		Defs.Unlock.CARD:
			return ["needs a ship", "Nobody here knows how to make one. Somebody off a ship might."]
		Defs.Unlock.RANK:
			return ["needs a town", "Your colony isn't a town yet."]
		Defs.Unlock.SAILING:
			return ["not yet", "Captain Newport has to sail first."]
		Defs.Unlock.WAR, Defs.Unlock.RAID:
			return ["not needed", "Nobody has given you cause to."]
		Defs.Unlock.SPRING:
			return ["no clean water", "Nobody knows of any clean water to put in it."]
		Defs.Unlock.HOGS:
			return ["no hogs", "There are no hogs to keep in it."]
		Defs.Unlock.LATER:
			return ["not yet", "This isn't in the game yet."]
	return ["", ""]


## What a kind of building waits for in this game, in full, or "" if it can be built.
static func opens_when(sim: Colony, kind: String) -> String:
	var waits := Construction.waits_for(sim, kind)
	match waits:
		Defs.Unlock.RANK:
			return "Opens when you are a %s." % RANKS[BuildTree.rank_for(kind)].to_lower()
		Defs.Unlock.CARD:
			return "Takes a %s, who may offer to stay off a ship once you are a %s." % [Cards.CARDS[Cards.who_brings(kind)]["trade"], "town" if kind == Defs.NINE_PINS else "settlement"]
		Defs.Unlock.SHIP when sim.picks_work:
			return "Opens when the first ship comes from England."
		Defs.Unlock.SAILING:
			return "Opens when Captain Newport has sailed."
	return waits_for(waits)[1]


## Whether something is wrong that the player should see to.
static func is_wanting(sim: Colony, site: Building) -> bool:
	return (
		site.is_ruin() or site.broken and not Repairs.is_seen_to(sim) or Crews.needs_people(sim, site) or Woodcutting.needs_trees(sim, site)
		or Kitchens.lacks_wood(sim, site) or Kitchens.lacks_food(sim, site) or is_short_of_seed(sim, site)
		or Repairs.lacks_wood(sim, site) or Smoking.lacks_wood(sim, site) or Clapboard.lacks_wood(sim, site) or Exports.lacks_stumps(sim, site) and not Exports.has_enough(sim)
	)


## How many still want a bed, counting those in what is being built, and how many a kind of home has.
static func beds_text(sim: Colony, kind := Defs.BUNKHOUSE) -> String:
	var without := maxi(0, sim.settlers.size() - maxi(Housing.housed(sim), Warnings.homes_soon(sim)))
	if without == 0:
		return "Everyone has a bed already"
	return "%s no bed, and this sleeps %d" % ["1 person has" if without == 1 else "%d people have" % without, Defs.DEFS[kind]["homes"]]


## What a kind of building is for, in a few words. The rest is for the player to find out.
const CROPS := {Crops.Kind.MAIZE: "Corn", Crops.Kind.PEAS: "Peas", Crops.Kind.BEANS: "Beans and squash", Crops.Kind.WHEAT: "Wheat", Crops.Kind.TOBACCO: "Tobacco"}
## What is being done to them. See fittings.gd.
const FITTING := {Defs.STOREHOUSE: "tightening the casks", Defs.WELL: "lining it with stone", Defs.BULWARK: "mounting the cannon", Defs.FISHING_STAGE: "building a cabin", Defs.HUNTING_CAMP: "building a cabin", Defs.LUMBER_CAMP: "building a cabin", Defs.CHAPEL: "hanging the bells", Defs.FARM: "making corn hills", Fittings.A_SCARECROW: "putting up a scarecrow", Fittings.A_DOG: "training a dog"}
const PURPOSES := {
	Defs.LUMBER_CAMP: "Fells the closest trees, for lumber.",
	Defs.COOK_FIRE: "Hot meals, which make food go further than eating it cold.",
	Defs.KITCHEN: "Bread ovens, close to clean water. Feeds everyone, and wastes less.",
	Defs.FISHING_STAGE: "Brings in fish from the water beside it.",
	Defs.STOREHOUSE: "Keeps food and tools dry.",
	Defs.FIELD: "Corn, planted in spring and picked in autumn. Dark earth is best.",
	Defs.WATER_HOUSE: "Casks of clean water for the cooks near it. Somebody has to carry it there.",
	Defs.WATCHTOWER: "A lookout with matchlocks. It gives warning, and keeps off a few. It is no wall.",
	Defs.WELL: "Better water than the shore's, for those near it.",
	Defs.BUNKHOUSE: "A cheap roof for thirty men, packed close, so that sickness spreads.",
	Defs.HUT: "Beds for eight, of clay and thatch. Dearer than a bunkhouse, but sickness spreads far less.",
	Defs.HOMESTEAD: "A couple lives here for good, feeds itself and sends you what is left over.",
	Defs.HOUSE: "A home for six. Dearer than a bunkhouse, but people live better.",
	Defs.OUTPOST: "Shows the country round it, and feeds those who work nearby.",
	Defs.CHAPEL: "Somewhere to pray, which eases grief.",
	Defs.MEETING_HOUSE: "Somewhere to pray, with benches and a thatched roof. A chaplain can make it into a chapel.",
	Defs.SAIL_CHURCH: "An old sail between trees, to pray under until there is something better.",
	Defs.WORKSHOP: "Carpenters who look over every building in town, and fix what breaks down. A wheelwright or a joiner needs one too.",
	Defs.PUBLIC_HOUSE: "An evening here lifts the spirits of those who sleep near, for a week. Its keepers brew ale out of wheat.",
	Defs.NINE_PINS: "A game lifts people's spirits for a week, when it is dry and warm. On Saturdays there is a match, and all who are near stop to watch.",
	Defs.SICK_TENT: "Somewhere for the sick to lie, away from the rest.",
	Defs.SICK_HOUSE: "Beds for the sick. Fewer die there, and fewer still with somebody to nurse them.",
	Defs.WATCH_HOUSE: "Armed men, to guard the stores near it.",
	Defs.HUNTING_CAMP: "Hunts whatever lives in the woods and marshes near it.",
	Defs.COOPERAGE: "Keeps the casks tight in stores near it, and makes barrel staves.",
	Defs.CLAPBOARD_YARD: "Splits lumber into thin boards. London has a use for them.",
	Defs.HOG_PEN: "Hogs breed in it, up to %d, if they are left be." % B.HOGS_IN_PEN,
	Defs.DIGGINGS: "Pits where the refiners think there is gold.",
	Defs.TAR_KILN: "Burns stumps into tar, so build it where trees were felled. Each ship from England buys %d barrels, if you have them." % Exports.CARGO,
	Defs.SMOKEHOUSE: "Smokes fish and venison, so that they keep.",
	Defs.GRAVEYARD: "Its crew bring in the dead, and bury them.",
	Defs.PALISADE: "A wall of logs, as long as you like. Men with matchlocks at its bulwarks keep anyone from climbing it.",
	Defs.BULWARK: "Men with matchlocks, who shoot at anyone near the wall.",
}


## Those that are for something else where people choose their own work.
const PURPOSES_THERE := {
	Defs.WATCH_HOUSE: "Men from here walk rounds of the stores and public houses. They catch the thieves that they see.",
	Defs.SICK_TENT: "The sick walk here and stay until they are well, so that others don't catch it. It cures nobody. Sickness spreads from it to homes and wells within 60 feet, but farther than that is no safer, and the sick walk slowly.",
	Defs.SICK_HOUSE: "The sick walk here and stay until they are well. Fewer die, and nurses get them well sooner. Sickness spreads from it to homes and wells within 60 feet, but farther than that is no safer.",
	Defs.WORKSHOP: "Carpenters from here look over every building in town and fix what breaks down. A wheelwright or a joiner needs one too.",
	Defs.FARM: "A fenced field with a shed in the corner. Dark earth is best. Crops wear the soil out, and rest or hogs mend it.",
	Defs.HOG_PEN: "Let its hogs into a field with worn soil, and mend it in two months. At home they give a little pork.",
}


static func purpose(kind: String, picks_work := false) -> String:
	return PURPOSES_THERE[kind] if picks_work and PURPOSES_THERE.has(kind) else PURPOSES.get(kind, "")


## Those the governor can ask. All are made up.
const SOLDIER := "Captain Hale, an old soldier"
const SAILOR := "Ned Pascoe, ship's master"
const ENGINEER := "Tobias Reeve, engineer"
const NEWPORT := "Captain Christopher Newport"
const SMITH := "Captain John Smith"
const KENDALL := "Captain George Kendall"


## What a party is doing, as "18 people on the way out, home in about 5 days".
static func journey(sim: Colony, party: Expedition) -> String:
	var who := people(sim.workers_at(party.site()).size())
	if not party.is_out():
		return "%s gathering to leave" % who
	var now := "%s on the way out" % who
	match party.phase:
		Expedition.Phase.THERE:
			now = "%s in the native town" % who if Expedition.is_town(party.goal) else "%s at the end of the way" % who
		Expedition.Phase.BACK:
			now = "%s on the way home" % who
	return "%s, back in about %s" % [now, days(maxi(1, party.days - party.ticks / B.TICKS_PER_DAY))]


## A distance in cells as the player reads it.
static func feet(cells: float) -> String:
	return "about %d feet" % maxi(10, roundi(cells * B.FEET / 10.0) * 10)


static func says(who: String, words: String) -> String:
	return "“%s”\n— %s" % [words, who]


## Where the people of a water house go for water, and how long that takes them, as "They'd fetch it from a spring, 480
## feet away".
static func fetched_from(sim: Colony, house: Building) -> String:
	var from := WaterHouse.source(sim, house)
	if from.is_empty():
		return "Nowhere"
	var what := "the spring" if from["is_spring"] else "the %s" % from["well"].title().to_lower() if from["well"] != null else "the shore" if from["is_shore"] else "the river"
	var days_gone := WaterHouse.trip_days(sim, WaterHouse.route(sim, house))
	return "Water from %s, %s there and back" % [what, "less than a day" if days_gone < 1.0 else days(roundi(days_gone))]


## What people living in a house would drink with their meals there.
static func home_water(sim: Colony, house: Building) -> String:
	var source := Water.drunk_at(sim, house)
	var well: Building = source["well"]
	if well != null:
		if WaterHouse.is_one(well):
			return "%s water from the water house" % WATERS[source["water"]]
		return "sweet water from a well" if well.sweet else "water from a well"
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


## The ground of one field, where crops wear it out: what it is, and how much of its strength is left.
static func ground(crop: Crop) -> String:
	var kind: String = {"ordinary": "ordinary ground", "marsh": "poor ground"}.get(soil(crop.natural), "dark earth")
	if crop.natural > B.SOIL_ORDINARY and crop.natural < B.GOOD_SOIL:
		kind = "partly dark earth"
	return "%s, not worn" % kind if crop.soil >= crop.natural else "%s, worn to %d%%" % [kind, crop.strength()]


## What the ground of a farm being placed is like, and what it would give.
static func farm_ground(sim: Colony, farm: Building) -> String:
	var squares := Farms.squares(sim, farm).values()
	var dark := squares.count(Farms.Square.DARK)
	var lost := squares.count(Farms.Square.NOTHING)
	var lines: Array[String] = ["Ordinary ground" if dark == 0 else "All dark earth" if dark == squares.size() else "%d of %d squares are dark earth" % [dark, squares.size()]]
	if lost > 0:
		lines.append("Nothing grows on %d" % lost)
	var trees := Farms.wooded(sim, farm).size()
	if trees > 0:
		lines.append("1 tree to clear" if trees == 1 else "%d trees to clear" % trees)
	lines.append("About %s of corn from the first harvest" % barrels(Crops.expected(farm, Crops.Kind.MAIZE)))
	return ". ".join(lines)


## How good the water is in a cell, for someone pointing at it.
static func water_here(sim: Colony, cell: Vector2i) -> String:
	if not sim.map.river.has(cell):
		return shore(sim)
	var is_fresh: bool = sim.map.river[cell]
	var is_washed := not is_fresh and Water.shore_water(sim) == B.Water.SWEET
	return "%s, the water is %s" % ["above the tide" if is_fresh else ("fresh, for now" if is_washed else "salt from the tide"), WATERS[Water.water_at(sim, cell) if is_fresh else Water.shore_water(sim)]]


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
			return ["a few sturgeon are running", "the sturgeon are running", "more sturgeon than ever are running"][Plenty.sturgeon(sim, sim.day()).size]
		Fishing.Season.NONE:
			return "none at this time of year"
	return fish_state(left)


## Whether a landing would catch little there now. The sturgeon never run out.
static func is_poor_fishing(sim: Colony, left: float) -> bool:
	return Fishing.season(sim) != Fishing.Season.RUN and (Fishing.season(sim) == Fishing.Season.NONE or left < 0.6)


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
	if settler.task == Settler.Task.VISIT:
		return visiting(sim, settler)
	if settler.site < 0:
		var party := Exploring.party_of(sim, settler)
		if party.aim == Expedition.Aim.PEACE:
			return "gone to ask for peace"
		if party.aim != Expedition.Aim.TRADE:
			return "gone with the armed men"
		return "exploring" if party.is_out() else "setting out to explore"
	match settler.task:
		Settler.Task.FIGHT:
			return "fighting"
		Settler.Task.SHELTER:
			return "keeping out of the way"
		Settler.Task.GUARD:
			return "on guard"
	if settler.task == Settler.Task.HAUL and settler.to_id == settler.home and Households.house_of(sim, settler) != null and Households.house_of(sim, settler).done:
		return "carrying food home"
	var site := sim.building_by_id(settler.site)
	if site == null:
		if settler.sick > 0:
			return sick_from(settler)
		if Households.keeps_house(sim, settler):
			return "keeping house"
		if not sim.picks_work or settler.refuses:
			return "idle"
		var why := Choosing.why(sim, settler)
		return IDLE_WHY[why] if why == Choosing.Why.OFF else "idle: %s" % IDLE_WHY.get(why, "")
	if settler.good == B.Good.WATER:
		return "fetching water, %s" % site.title().to_lower()
	if Homesteads.is_settled(sim, settler):
		return "sick, at home" if settler.sick > 0 else "tending the garden" if settler.task == Settler.Task.TEND else "at home"
	var place := site.title().to_lower()
	if settler.task == Settler.Task.HAUL and settler.to_id == Settler.TO_HAND:
		return "fetching %s, %s" % [tools(settler.good, 1), place]
	if Worship.serves(sim, settler) and not settler.is_working():
		return "leading the prayers"
	match settler.task:
		Settler.Task.BUILD:
			if site.renewing:
				return "rebuilding the %s" % site.title().to_lower()
			if site.carting:
				return "building carts, %s" % place
			if site.staking:
				return "building a weir, %s" % place
			if site.upgrading:
				return ("building ovens, %s" if site.kind == Defs.COOK_FIRE else "building walls and beds, %s") % place
			if site.training:
				return "putting up targets, %s" % place
			if site.fitting:
				return "%s, %s" % [FITTING[Fittings.key(site)], place]
			if site.boarding:
				return "%s the walls of the %s" % ["bricking up" if site.boarded else "boarding", place]
			return "%s the %s" % ["taking down" if site.dismantling else "digging" if site.kind == Defs.FIELD else "building", place]
		Settler.Task.CHOP:
			return "felling trees, %s" % place
		Settler.Task.HAUL:
			return "carrying, %s" % place
		Settler.Task.COOK:
			return "cooking"
		Settler.Task.REPORT:
			return "on the way to work"
		Settler.Task.MEND:
			var worn := sim.building_by_id(settler.to_id)
			return "%s the %s" % ["fixing" if worn != null and worn.broken else "inspecting", worn.title().to_lower() if worn != null else "place"]
		Settler.Task.BREW:
			return "brewing ale"
		Settler.Task.TAR:
			return "burning tar"
		Settler.Task.GRUB:
			return "digging up stumps"
		Settler.Task.ROAD:
			return "clearing a road"
		Settler.Task.SMOKE:
			return "smoking fish and meat"
		Settler.Task.COOPER:
			return "making staves" if Coopering.wants_staves(sim) and site.amount(B.Good.TIMBER) > 0 else "mending casks"
		Settler.Task.DIG:
			return "digging for gold"
		Settler.Task.SPLIT:
			return "splitting clapboard"
		Settler.Task.FISH:
			return "fishing"
		Settler.Task.FARM:
			return "%s, %s" % [Farming.farm_work(site), place]
	if site.job() == Defs.Job.BREW and settler.sick == 0:
		return "serving at the public house"
	if site.job() == Defs.Job.NURSE and settler.sick == 0:
		return "nursing the sick"
	if site.job() == Defs.Job.PINS and settler.sick == 0:
		return "setting up the pins"
	if site.job() == Defs.Job.HERD and settler.sick == 0:
		return "minding the hogs"
	return "%s, %s" % ["sick" if settler.sick > 0 else "waiting", place]


## The same, but only by where they are or what for, so that many share it: "at the storehouse", "between shifts".
static func activity(sim: Colony, settler: Settler) -> String:
	if settler.meal > 0 or settler.task == Settler.Task.EAT:
		return "eating"
	if settler.sick > 0 and settler.site >= 0:
		return sick_from(settler)
	var site := sim.building_by_id(settler.site) if settler.site > 0 else null
	if site == null or settler.task in [Settler.Task.VISIT, Settler.Task.FIGHT, Settler.Task.SHELTER]:
		return person_doing(sim, settler)
	var place := ("the %s" if site.number == 1 else "%s") % site.title().to_lower()
	return "%s %s" % ["taking down" if site.dismantling else "at" if site.done else "building", place]


## Where someone has gone for what they need, such as "at the public house".
static func visiting(sim: Colony, settler: Settler) -> String:
	var is_there := settler.staying > 0
	if settler.seeks == Needs.Need.REST:
		return "asleep" if is_there else "going to bed"
	var place := sim.building_by_id(settler.to_id)
	var there := place.title().to_lower() if place != null else "door"
	if settler.seeks == Needs.Need.CARE:
		return "%s, %s the %s" % [sick_from(settler), "in" if is_there else "going to", there]
	if settler.seeks == Needs.Need.FAITH:
		return "at prayer" if is_there else "going to pray"
	return "%s the %s" % ["at" if is_there else "going to", there]


## How many more a graveyard has room for.
static func graves_left(graveyard: Building) -> String:
	var left := Burial.room(graveyard)
	return "full" if left == 0 else "room for %d more" % left


## Why people have no work, where they choose their own.
const IDLE_WHY := {
	Choosing.Why.NO_PLACES: "every place is taken", Choosing.Why.FAR: "only remote places left",
	Choosing.Why.OFF: "between shifts",
}
## And why they do what they do.
const WORK_WHY := {
	Choosing.Why.TRADE: "It's my trade.", Choosing.Why.URGENT: "It can't wait.", Choosing.Why.ASKED: "You asked for it.",
	Choosing.Why.OWN: "It's our own place.", Choosing.Why.SERVICE: "The town needs someone here.",
	Choosing.Why.GOOD: "It's a good place to work.", Choosing.Why.POOR: "The better places were taken.",
}


## What made someone sick, for after "from".
const CAUSES := {
	Settler.Cause.WATER: "bad water", Settler.Cause.FOOD: "bad food", Settler.Cause.MARSH: "the marsh air",
	Settler.Cause.COLD: "the cold", Settler.Cause.BODIES: "the unburied dead", Settler.Cause.HOGS: "living by the hogs", Settler.Cause.CAUGHT: "someone they live with",
	Settler.Cause.WOUND: "wounds", Settler.Cause.CHANCE: "a fever",
}


## And where people choose their own work, where there are only four.
const GROUPS := {Health.Group.WATER: "bad water", Health.Group.AIR: "bad air", Health.Group.COLD: "the cold", Health.Group.CAUGHT: "each other"}


## By Chapter.Season.
## What somebody died of, as Chapter.died_of() gives it.
static func died_of(what: Variant) -> String:
	return sentence(GROUPS[what]) if what is int else {"sickness": "Fevers"}.get(what, sentence(what))


const SEASONS: Array[String] = ["summer", "autumn", "winter", "spring"]

const CURES := {Health.Group.WATER: "hot meals by a good well", Health.Group.AIR: "keeping off marsh, away from hogs, and burying the dead", Health.Group.COLD: "a roof and a fire"}


## What the four do to a building, and what a building that does it would do to so many.
const SUFFERS := {
	Nuisance.Kind.HOGS: "Too close to the hogs. People here would fall sick more often",
	Nuisance.Kind.SMOKE: "Too close to the smoke. People would rest less", Nuisance.Kind.RATS: "rats would come over from the stores",
	Nuisance.Kind.SICK: "Too close to the sick. Sickness would spread from it",
}
const FOULS := {Nuisance.Kind.HOGS: "hogs", Nuisance.Kind.SICK: "sick"}  ## What gets into a well.
const DOES := {
	Nuisance.Kind.HOGS: "the hogs would sicken people at %s",
	Nuisance.Kind.SMOKE: "the smoke would keep people awake at %s", Nuisance.Kind.RATS: "its rats would get into %s",
	Nuisance.Kind.SICK: "sickness would spread to %s",
}


## What stands too close for a place to be any good to a building that is being placed, or "". Rats aren't that, as they come and
## go, and another store mends it: see `nearby()`.
static func too_close(sim: Colony, plan: Building) -> String:
	for each in Nuisance.at(sim, plan, true):
		if each != Nuisance.Kind.RATS:
			return SUFFERS[each] if plan.kind != Defs.WELL else "Too close to the %s. The water would be foul" % FOULS[each]
	return ""


## What a building that is being placed would do to others, or their rats to it, or "". It says nothing against the place itself.
static func nearby(sim: Colony, plan: Building) -> String:
	if Nuisance.at(sim, plan, true).has(Nuisance.Kind.RATS):
		return SUFFERS[Nuisance.Kind.RATS]
	var harmed := Nuisance.harmed_by(sim, plan.kind, plan.rect())
	if harmed.is_empty():
		return ""
	var nuisance := Nuisance.of(sim, plan.kind)
	if FOULS.has(nuisance) and harmed.all(func(each: Building) -> bool: return each.kind == Defs.WELL):
		return "the %s would foul the well" % FOULS[nuisance]
	return DOES[nuisance] % ("the %s" % harmed[0].title().to_lower() if harmed.size() == 1 else "%d buildings" % harmed.size())


## Those with no bed in a sick tent, and how many more tents would take them.
static func bedless(count: int) -> String:
	var tents := ceili(count / float(Needs.SEATS[Defs.SICK_TENT]))
	return "Full. %s sick %s no bed. Build %s" % ["1 more" if count == 1 else "%d more" % count, "has" if count == 1 else "have", "another tent" if tents == 1 else "%d more tents" % tents]


## What made most of the sick so, if no tent can stop it, and what could, or "".
static func not_for_a_tent(sim: Colony) -> String:
	var counts := Health.groups(sim)
	if counts.is_empty():
		return ""
	var worst: Health.Group = counts.keys()[0]
	return "" if worst == Health.Group.CAUGHT or counts[worst] * 2 <= Health.count_sick(sim) else "Most of the sick got it from %s. A tent can't stop that, but %s can" % [GROUPS[worst], CURES[worst]]


static func sick_from(settler: Settler) -> String:
	if settler.sick_of == Settler.Cause.WOUND:
		return "laid up with a wound"
	return "sick from %s" % CAUSES[settler.sick_of]


## What made everyone who is sick so, as "8 sick from bad water, 2 from the cold".
static func sick_counts(sim: Colony) -> String:
	var parts: Array[String] = []
	var counts: Dictionary = Health.causes(sim)
	if sim.picks_work:
		counts = Health.groups(sim)
	for cause in counts:
		parts.append("%d %sfrom %s" % [counts[cause], "sick " if parts.is_empty() else "", GROUPS[cause] if sim.picks_work else CAUSES[cause]])
	var by_chance: int = Health.causes(sim).get(Settler.Cause.CHANCE, 0)
	if sim.picks_work and by_chance > 0:
		parts.append("%d with a fever" % by_chance)
	var hurt: int = Health.causes(sim).get(Settler.Cause.WOUND, 0)
	if sim.picks_work and hurt > 0:
		parts.append("%d wounded" % hurt)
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
		return "a fowling piece" if count == 1 else "%d fowling pieces" % count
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
	if Worship.read_by_chaplain(sim, chapel):
		return "%s, the chaplain, serves it" % Worship.chaplain(sim).name
	if Worship.is_read(sim, chapel):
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
	B.Complaint.SICKLY: "There's sickness everywhere I look",
	B.Complaint.MARSH_AIR: "The air is bad on this marsh",
	B.Complaint.BAD_FOOD: "This food has gone bad",
	B.Complaint.NO_SABBATH: "We work even on the Sabbath",
	B.Complaint.UNBURIED: "The dead lie unburied",
	B.Complaint.WHIPPED: "I was whipped",
	B.Complaint.NO_WORK_NO_FOOD: "No work, so no food",
	B.Complaint.NO_TRADE: "The sailors have butter and cheese, and we may not buy it",
	B.Complaint.PRIVATE_STORE: "The governor dines well, and we starve",
	B.Complaint.LEAKS: "The roof leaks over my bed",
	B.Complaint.NO_HOME: "A couple wants a homestead of its own",
	B.Complaint.ROBBED: "There are thieves about, and nobody is safe",
	B.Complaint.UNWED: "There are women here to marry, and no chapel to be married in",
	B.Complaint.NO_CHAPEL: "We have no proper chapel",
	B.Complaint.WEARY: "I could sleep for a week",
	B.Complaint.NO_PRAYERS: "It's long since I heard a prayer",
	B.Complaint.RATS: "Rats ran over me in the night",
}
const GRADES: Array[String] = ["Plain", "Good", "Hearty"]  ## By Meals.Grade.
const PLEASURES := {
	B.Pleasure.HOT_MEAL: "That was a good hot meal",
	B.Pleasure.BREAD: "Fresh bread, as good as at home",
	B.Pleasure.GOOD_MEAL: "We eat well here",
	B.Pleasure.HEARTY_MEAL: "I haven't eaten so well since England",
	B.Pleasure.ROOF: "It's good to have a roof over my head",
	B.Pleasure.GOOD_AT_IT: "This is the work I was made for",
	B.Pleasure.HARVEST: "The harvest is in",
	B.Pleasure.EXPLORERS: "The explorers came home safe",
	B.Pleasure.PRAYERS: "The prayers are a comfort",
	B.Pleasure.SABBATH: "A day of rest, thank God",
	B.Pleasure.RESTED: "I'm the better for Sunday's rest",
	B.Pleasure.OWN_HOME: "It's good to have a home, and corn in the loft",
	B.Pleasure.LIKES_IT: "I like this work",
	B.Pleasure.REFRESHED: "I slept well",
	B.Pleasure.TREAT: "That was a merry evening",
	B.Pleasure.FAITH: "I have said my prayers",
	B.Pleasure.NURSED: "They are taking good care of me",
	B.Pleasure.SHARED: "The governor shared his own wine with us",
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


## What someone says about a few things only, such as those that have to do with where they sleep.
static func minds(sim: Colony, settler: Settler, about: Array) -> Array[String]:
	var found := Morale.complaints(sim, settler)
	var lines: Array[String] = []
	for complaint: B.Complaint in about:
		if -int(found.get(complaint, 0)) >= B.SPEAKS_UP:
			lines.append(_in_words(settler, complaint))
	return lines


static func likes(sim: Colony, settler: Settler, about: Array) -> Array[String]:
	var lines: Array[String] = []
	for pleasure in Morale.pleasures(sim, settler):
		if about.has(pleasure):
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
	if not site.done and site.work > 0 and not site.dismantling and not site.ruined:
		line += ", %d%% %s" % [int(site.progress() * 100.0), "dug" if site.kind == Defs.FIELD else "built"]
	return line


static func meals(count: int) -> String:
	return "1 meal" if count == 1 else "%d meals" % count


static func casks(count: int) -> String:
	return "1 cask" if count == 1 else "%d casks" % count


static func days(count: int) -> String:
	return "1 day" if count == 1 else "%d days" % count


## How long building will take, if it doesn't rain: "less than a day", "about 1 day",
## "about 12 days".
static func about(length: float) -> String:
	if length < 0.95:
		return "less than a day"
	return "about 1 day" if roundi(length) == 1 else "about %d days" % roundi(length)


## How far it is from a workshop or watch house to what is looked after from there. See Trails.sum_up().
static func walks_text(walks: Dictionary) -> String:
	if walks["all"] == 0:
		return "Nothing to look after yet"
	var average: float = walks["average"]
	var said := "Half a day or less" if average <= 0.5 else "Less than a day" if average < 0.95 else sentence(about(average))
	said += " to each place, on average"
	return said + ("" if walks["far"] == 0 else ".\n%s too far to get to in a shift" % ("1 is" if walks["far"] == 1 else "%d are" % walks["far"]))


## What is said of a place that is only as good as it looks once a planned road is laid.
static func with_road(says: String) -> String:
	return "Needs the planned road" if says == "" else "%s.\nNeeds the planned road" % says.trim_suffix(".")


static func is_long_walk(walks: Dictionary) -> bool:
	return walks["far"] > 0 or walks["average"] > Staff.NEAR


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


## A small round one, for the corners of the small map. It has a light ring round it while it is down.
static func round_button(text: String, size: float) -> Button:
	var made := button(text)
	made.add_theme_font_size_override("font_size", 15)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var look := StyleBoxFlat.new()
		look.set_corner_radius_all(ceili(size))
		look.bg_color = PARCHMENT if state.contains("pressed") else PARCHMENT_DARK if text != "" or state == "hover" else Color.TRANSPARENT
		if state == "hover" and text != "":
			look.bg_color = PARCHMENT
		look.set_expand_margin_all(3.0 if state.contains("pressed") and text == "" else 0.0)
		made.add_theme_stylebox_override(state, look)
	return made


## A number on the corner of a picture, which can be clicked.
static func badge() -> Button:
	var made := button("")
	made.add_theme_font_size_override("font_size", 10)
	for state: String in ["normal", "hover", "pressed"]:
		var look := StyleBoxFlat.new()
		look.set_corner_radius_all(7)
		look.bg_color = PARCHMENT if state == "normal" else Color.WHITE
		look.border_color = INK
		look.set_border_width_all(1)
		made.add_theme_stylebox_override(state, look)
	return made


## Keeps something at a place measured from one corner of what it is in: (0, 0) is the top left one and (1, 1) the bottom right.
static func pin(what: Control, corner: Vector2, at: Vector2, size: Vector2) -> void:
	what.anchor_left = corner.x
	what.anchor_right = corner.x
	what.anchor_top = corner.y
	what.anchor_bottom = corner.y
	what.offset_left = at.x
	what.offset_top = at.y
	what.offset_right = at.x + size.x
	what.offset_bottom = at.y + size.y


static func label(text := "") -> Label:
	var made := Label.new()
	made.text = text
	return made


static func title(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 16)
	return made


## A heading with a rule under it.
static func section(text: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	var heading := label(text)
	heading.add_theme_font_size_override("font_size", 14)
	column.add_child(heading)
	column.add_child(HSeparator.new())
	return column


static func small(text := "") -> Label:
	var made := label(text)
	made.add_theme_font_size_override("font_size", 11)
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
	var line := tab_line()
	list.add_child(line)
	return _one_of(line, names, chosen, "TabButton")


## Buttons in a line, of which one stays pressed, for a choice that isn't a page of a window.
static func choices(list: Container, names: Dictionary, chosen: Callable) -> Dictionary[int, Button]:
	var line := HBoxContainer.new()
	list.add_child(line)
	return _one_of(line, names, chosen, "")


static func _one_of(line: Container, names: Dictionary, chosen: Callable, look: String) -> Dictionary[int, Button]:
	var made: Dictionary[int, Button] = {}
	for each: int in names:
		made[each] = button(names[each], true)
		made[each].theme_type_variation = look
		made[each].size_flags_vertical = Control.SIZE_SHRINK_END
		made[each].pressed.connect(chosen.bind(each))
		line.add_child(made[each])
	return made


## Where the tabs of a window go, right under its header: a darker band from side to side, with a line that the open one breaks.
static func tab_line() -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", 3)
	made.draw.connect(func() -> void:
		var wide := Rect2(-WINDOW_SIDE, -WINDOW_TOP, made.size.x + WINDOW_SIDE * 2.0, made.size.y + WINDOW_TOP)
		made.draw_rect(wide, BAND)
		made.draw_rect(Rect2(wide.position.x, made.size.y - 1.0, wide.size.x, 1.0), EDGE)
	)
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
## "lumber", "idle" and "beds".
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
		elif kind == "lumber":  # Three logs, seen from the side, so as not to look like copper beads.
			var bark := Color(0.42, 0.28, 0.16)
			for at: Vector2 in [Vector2(1.5, -4.8), Vector2(0, 0.4), Vector2(1.5, 5.6)]:
				pen.line(at + Vector2(-8.4, 0), at + Vector2(5.4, 0), 5.6, bark.darkened(0.45))
				pen.line(at + Vector2(-7.6, 0), at + Vector2(5.4, 0), 4.2, bark)
				pen.line(at + Vector2(-7.0, -1.1), at + Vector2(4.4, -1.1), 0.9, bark.lightened(0.25))
				pen.ellipse(at + Vector2(5.6, 0), Vector2(2.1, 2.8), bark.darkened(0.45))
				pen.ellipse(at + Vector2(5.6, 0), Vector2(1.4, 2.1), Color(0.88, 0.71, 0.46))
		elif kind == "idle":  # Somebody with time on their hands: a clock over their head.
			var dark := Color(0.20, 0.15, 0.12)
			pen.ellipse(Vector2(0, 10.4), Vector2(6.4, 5.0), Color(0.33, 0.27, 0.23))
			pen.ellipse(Vector2(0, 3.4), Vector2(3.0, 3.3), Color(0.85, 0.66, 0.50))
			pen.ellipse(Vector2(0, -4.9), Vector2.ONE * 5.0, dark)
			pen.ellipse(Vector2(0, -4.9), Vector2.ONE * 4.0, Color(0.98, 0.95, 0.86))
			pen.line(Vector2(0, -4.9), Vector2(0, -7.9), 1.1, dark)
			pen.line(Vector2(0, -4.9), Vector2(2.1, -3.8), 1.3, dark)
		elif kind == "beds":  # A house.
			var wood := Color(0.36, 0.24, 0.13)
			pen.poly([Vector2(-6.4, -1.5), Vector2(6.4, -1.5), Vector2(6.4, 8.2), Vector2(-6.4, 8.2)], wood)
			pen.poly([Vector2(-5.3, -1.5), Vector2(5.3, -1.5), Vector2(5.3, 7.2), Vector2(-5.3, 7.2)], Color(0.90, 0.84, 0.70))
			pen.poly([Vector2(-1.7, 1.6), Vector2(1.7, 1.6), Vector2(1.7, 7.6), Vector2(-1.7, 7.6)], wood)
			pen.poly([Vector2(-9.4, 0.0), Vector2(0, -9.0), Vector2(9.4, 0.0)], wood)
			pen.poly([Vector2(-7.0, -0.9), Vector2(0, -7.5), Vector2(7.0, -0.9)], Color(0.72, 0.55, 0.28))
		elif kind == "copper":  # Beads, on a string.
			var edge := Color(0.36, 0.17, 0.08)
			for at: Vector2 in [Vector2(-5.2, 2.6), Vector2(5.2, 2.6), Vector2(0, -4.2)]:
				pen.ellipse(at, Vector2.ONE * 5.0, edge)
				pen.ellipse(at, Vector2.ONE * 4.1, Color(0.80, 0.42, 0.20))
				pen.ellipse(at + Vector2(-1.2, -1.3), Vector2.ONE * 1.5, Color(0.96, 0.70, 0.48))
				pen.ellipse(at, Vector2.ONE * 0.9, edge)
		elif kind == "time":  # An hourglass.
			var wood := Color(0.36, 0.24, 0.13)
			pen.poly([Vector2(-5, -7.6), Vector2(5, -7.6), Vector2(0.9, 0), Vector2(5, 7.6), Vector2(-5, 7.6), Vector2(-0.9, 0)], Color(0.80, 0.84, 0.82))
			pen.poly([Vector2(-3.2, -4.2), Vector2(3.2, -4.2), Vector2(0.5, 0), Vector2(-0.5, 0)], Color(0.83, 0.62, 0.30))
			pen.poly([Vector2(-4.2, 7.0), Vector2(0, 2.6), Vector2(4.2, 7.0)], Color(0.83, 0.62, 0.30))
			for y: float in [-8.3, 8.3]:
				pen.poly([Vector2(-6.4, y - 1.2), Vector2(6.4, y - 1.2), Vector2(6.4, y + 1.2), Vector2(-6.4, y + 1.2)], wood)
		_icons[kind] = pen.finish()["texture"]
	return _icons[kind]


static func _stroke(pen: Pen, points: Array[Vector2], color: Color) -> void:
	for i in points.size():
		pen.ellipse(points[i], Vector2.ONE * 1.4, color)
		if i > 0:
			pen.line(points[i - 1], points[i], 2.8, color)


## Where goods of these kinds are, such as "12 in storehouses, 3 at the landing place", out of
## `total` counted altogether.
static func whereabouts(sim: Colony, kinds: Array, total: int) -> String:
	var places: Array[String] = []
	for each: Array in [
		["in storehouses", func(at: Building) -> bool: return at.kind == Defs.STOREHOUSE],
		["at the landing place", func(at: Building) -> bool: return at.kind == Defs.LANDING],
		["at outposts", func(at: Building) -> bool: return at.kind == Defs.OUTPOST],
		["with the cooks", func(at: Building) -> bool: return at.job() == Defs.Job.COOK],
		["at stages and camps, to be fetched", func(at: Building) -> bool: return at.job() in [Defs.Job.FISH, Defs.Job.HUNT]],
	]:
		var count := 0
		for building in sim.buildings:
			if each[1].call(building):
				for good: int in kinds:
					count += building.amount(good)
		if count > 0:
			places.append("%d %s" % [count, each[0]])
			total -= count
	if total > 0:
		places.append("%d elsewhere, or being carried" % total)
	return ", ".join(places)


## What one of the Council's orders says.
static func order_text(sim: Colony, order: int) -> String:
	match order:
		Orders.Order.RIVER:
			return "Explore up and down the %s River" % sim.map.water if sim.map.upstream != Vector2i.ZERO else "Explore the river"
		Orders.Order.SURVIVORS when sim.picks_work:
			return "Have at least %d settlers alive when the next ship arrives" % Orders.survivors_wanted(sim)
		Orders.Order.SURVIVORS:
			return ORDERS[order] % (Orders.survivors_wanted(sim) - 1)
		Orders.Order.FORT:
			return ORDERS[order] % Calendar.text((sim.tick_count + sim.ship.ticks_left) / B.TICKS_PER_DAY).trim_suffix(" 1607")
		Orders.Order.HOUSES when sim.picks_work:
			return "Have a bed for everyone"
		Orders.Order.SPRING:
			return ORDERS[order] % [Chapter.WANTED, Calendar.text(Chapter.last_day()).trim_suffix(" 1608")]
		Orders.Order.LOAD:
			return ORDERS[order] % sim.ship.hold
		Orders.Order.FIELDS when sim.picks_work:  # Of whatever the player likes.
			return "Have a field"
		Orders.Order.HARVEST when sim.picks_work:
			return "Harvest %d barrels from your fields" % B.ORDER_HARVEST
	return ORDERS[order]


## What the colony is called, by Ranks.Rank, and what each brings.
const RANKS: Array[String] = ["Camp", "Settlement", "Town", "Chartered town"]
const RANK_BRINGS: Array[String] = [
	"", "More people may offer to stay off the next ships.",
	"London will send bigger ships, with twice as many people and as much copper. But the investors now want a profit, and tar and tobacco sell well.", "You have won.",
]


## Such as "To become a town".
static func next_rank(sim: Colony) -> String:
	return "To become a %s" % RANKS[Ranks.rank(sim) + 1].to_lower()


static func stumps_text(count: int) -> String:
	return "No stumps in reach" if count == 0 else "1 stump in reach" if count == 1 else "%d stumps in reach" % count


## How much is ready for the next ship.
static func tar_text(sim: Colony) -> String:
	return "%d of the %d barrels that a ship takes" % [sim.tar, Exports.CARGO]


static func leaf_text(sim: Colony) -> String:
	return "%s. Ships take %d at a time" % [barrels(sim.leaf), Exports.CARGO]


static func cargoes(count: int) -> String:
	return "1 cargo" if count == 1 else "%d cargoes" % count


static func goal_text(sim: Colony, goal: Ranks.Goal) -> String:
	var wanted := Ranks.progress(sim, goal).y
	match goal:
		Ranks.Goal.STOREHOUSE:
			return "A storehouse"
		Ranks.Goal.BEDS:
			return "A bed for everyone"
		Ranks.Goal.PRAYER:
			return "A meeting house" if sim.buildings.all(func(each: Building) -> bool: return each.kind != Defs.SAIL_CHURCH) else "Somewhere to pray"
		Ranks.Goal.FOOD:
			return "%d barrels of food in store" % wanted
		Ranks.Goal.PEOPLE:
			return "%d people" % wanted
		Ranks.Goal.CHAPEL:
			return "A chapel"
		Ranks.Goal.PUBLIC_HOUSE:
			return "A public house"
		Ranks.Goal.HOMESTEADS:
			return "%d homesteads, each with a couple" % wanted
		Ranks.Goal.NOBODY_STARVED:
			return "A year in which nobody starves"
		Ranks.Goal.CARGOES:
			return "%d cargoes of tar or tobacco sent to England" % wanted
	return "A guarded palisade that protects your storehouses, bunkhouses, huts and chapel"


## The list for the next rank, each ticked or with how far along it is.
static func fill_goals(list: VBoxContainer, sim: Colony, width: float, without: Array[Ranks.Goal] = []) -> void:
	clear(list)
	for goal in Ranks.goals(sim):
		if without.has(goal):
			continue
		var count := Ranks.progress(sim, goal)
		var is_done := count.x >= count.y
		list.add_child(ticked_row(goal_text(sim, goal), is_done, "" if is_done or count.y == 1 else "%d of %d" % [count.x, count.y], width))


## What would please London before it is an order.
const BONUS := "Have %d loads of clapboard ready for the supply ship" % B.BONUS_CLAPBOARD


## One of them, ticked if it is done, with a note of how far it is.
static func order_row(sim: Colony, order: int, is_met: bool, note: String, width: float) -> HBoxContainer:
	var row := ticked_row(order_text(sim, order), is_met, note, width, is_met or Orders.is_failed(sim, order))
	if Orders.is_failed(sim, order):
		row.get_child(1).add_theme_color_override("default_color", WAX)
	return row


## What the list of them is for.
static func orders_heading(sim: Colony) -> String:
	if Story.is_opening(sim) or Chapter.is_on(sim) and not sim.ship.landings.is_empty():
		return "Before Captain Newport sails:"
	return "Before the next ship comes:"


## What there is to say of how far along one is, such as "3 of 10".
static func order_note(sim: Colony, order: int) -> String:
	var count := Orders.progress(sim, order)
	if order == Orders.Order.GOLD and Orders.is_failed(sim, order):
		return "too late"
	if order in [Orders.Order.SURVIVORS, Orders.Order.SPRING]:
		return "%d alive" % count.x
	return "" if count.y == 1 else "%d of %d" % [mini(count.x, count.y), count.y]


## Words with a line through them, once what they ask for is done.
static func struck(words: String, color: Color, width: float) -> RichTextLabel:
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.custom_minimum_size.x = width
	text.add_theme_color_override("default_color", color)
	text.text = "[s]%s[/s]" % words
	return text


static func ticked_row(words: String, is_met: bool, note: String, width: float, is_struck := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var mark := picture()
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.texture = icon("box_ticked" if is_met else "box")
	row.add_child(mark)
	var room := width - ICON_SIZE - 10.0 - (NOTE_WIDTH + 10.0 if note != "" else 0.0)
	if is_struck:
		row.add_child(struck(words, INK_FADED, room))
	else:
		var text := paragraph(room)
		text.text = words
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


## A label, and at the far right a switch to turn it on or off.
static func switch(text: String, meaning: String) -> CheckButton:
	var made := CheckButton.new()
	made.text = text
	made.tooltip_text = meaning
	made.focus_mode = Control.FOCUS_NONE
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return made


## What the switch looks like, on or off.
static func _switch_picture(is_on: bool) -> Texture2D:
	const FINE := 3  # Drawn larger, for sharp screens.
	var size := Vector2(40, 22)
	var image := Image.create_empty(int(size.x) * FINE, int(size.y) * FINE, false, Image.FORMAT_RGBA8)
	var half := size.y / 2.0
	var knob := Vector2(size.x - half if is_on else half, half)
	for x in image.get_width():
		for y in image.get_height():
			var at := (Vector2(x, y) + Vector2.ONE * 0.5) / FINE
			var spine := Vector2(clampf(at.x, half, size.x - half), half)
			var inside := clampf((half - at.distance_to(spine)) * FINE + 0.5, 0.0, 1.0)
			var on_knob := clampf((half - 2.5 - at.distance_to(knob)) * FINE + 0.5, 0.0, 1.0)
			var color := (GO if is_on else INK_FADED.lerp(PARCHMENT_DARK, 0.45)).lerp(PARCHMENT.lightened(0.5), on_knob)
			image.set_pixel(x, y, Color(color, inside))
	var texture := ImageTexture.create_from_image(image)
	texture.set_size_override(Vector2i(size))
	return texture


static func clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


static func make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Avenir Next", "Segoe UI", "Helvetica Neue", "Noto Sans", "Liberation Sans", "Arial", "sans-serif"])
	theme.default_font = font
	font.font_weight = 500  # Dark letters on parchment look thin otherwise.
	theme.default_font_size = 13
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", box(PARCHMENT, 2, 10))
	theme.set_stylebox("panel", "TooltipPanel", box(PARCHMENT.lightened(0.3), 1, 10))
	theme.set_color("font_color", "TooltipLabel", INK)
	var rule := StyleBoxLine.new()
	rule.color = Color(INK_FADED, 0.6)
	theme.set_stylebox("separator", "HSeparator", rule)
	theme.set_stylebox("background", "ProgressBar", box(PARCHMENT_DARK, 1, 4))
	theme.set_stylebox("fill", "ProgressBar", box(Palette.NEWS_SIGN.lightened(0.25), 1, 4))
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
	var colors := {"GoodBar": Palette.GOOD_SIGN, "PoorBar": Palette.POOR_SIGN, "BadBar": Palette.BAD_SIGN}
	for kind: String in colors:
		theme.set_type_variation(kind, "ProgressBar")
		theme.set_stylebox("background", kind, box(PARCHMENT_DARK.darkened(0.12), 1, 0))
		theme.set_stylebox("fill", kind, box(colors[kind], 1, 0))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(color, "CheckButton", INK)
	theme.set_icon("checked", "CheckButton", _switch_picture(true))
	theme.set_icon("unchecked", "CheckButton", _switch_picture(false))
	# The tabs of a window. The open one is part of the page below it.
	theme.set_type_variation("TabButton", "Button")
	theme.set_stylebox("normal", "TabButton", _tab(PARCHMENT_DARK, 4))
	theme.set_stylebox("hover", "TabButton", _tab(PARCHMENT_DARK.lightened(0.25), 4))
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "TabButton", _tab(PARCHMENT, 7))
	theme.set_color("font_color", "TabButton", INK_FADED)
	theme.set_color("font_pressed_color", "TabButton", INK)
	theme.set_color("font_hover_pressed_color", "TabButton", INK)
	# What closes a window, on its dark header.
	theme.set_type_variation("CloseButton", "Button")
	theme.set_stylebox("normal", "CloseButton", box(Color(Color.WHITE, 0.0), 0, 5))
	theme.set_stylebox("hover", "CloseButton", box(WAX.lightened(0.1), 0, 5))
	theme.set_stylebox("pressed", "CloseButton", box(WAX.darkened(0.2), 0, 5))
	theme.set_color("font_color", "CloseButton", Color(Color.WHITE, 0.75))
	theme.set_color("font_hover_color", "CloseButton", Color.WHITE)
	theme.set_color("font_pressed_color", "CloseButton", Color.WHITE)
	# Rows in a list: plain until pointed at, and only lightly shaded when ticked.
	theme.set_type_variation("RowButton", "Button")
	theme.set_stylebox("normal", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("disabled", "RowButton", _row(Color(PARCHMENT_DARK, 0.0)))
	theme.set_stylebox("hover", "RowButton", _row(Color(PARCHMENT_DARK, 0.5)))
	theme.set_stylebox("pressed", "RowButton", _row(Color(PARCHMENT_DARK, 0.75)))
	theme.set_stylebox("hover_pressed", "RowButton", _row(PARCHMENT_DARK))
	theme.set_color("font_pressed_color", "RowButton", INK)
	theme.set_color("font_hover_pressed_color", "RowButton", INK)
	# Pictures to choose from: dark ink round the one that is chosen.
	theme.set_type_variation("TileButton", "Button")
	theme.set_stylebox("normal", "TileButton", box(PARCHMENT_DARK.lightened(0.12), 1, 4))
	theme.set_stylebox("hover", "TileButton", box(PARCHMENT_DARK.lightened(0.25), 1, 4))
	for state: String in ["pressed", "hover_pressed"]:
		var chosen := box(PARCHMENT_DARK.lightened(0.25), 4, 4)
		chosen.border_color = INK
		theme.set_stylebox(state, "TileButton", chosen)
	# A picture that does something when it is clicked: it stands out while the mouse is on it.
	theme.set_type_variation("UpgradeButton", "Button")
	theme.set_stylebox("normal", "UpgradeButton", box(PARCHMENT_DARK.lightened(0.12), 2, 4))
	for state: String in ["hover", "pressed", "hover_pressed"]:
		var lit := box(PARCHMENT.lightened(0.45) if state == "hover" else INK_FADED, 3, 4)
		lit.border_color = GO
		theme.set_stylebox(state, "UpgradeButton", lit)
	theme.set_color("icon_hover_color", "UpgradeButton", Color(1.12, 1.12, 1.12))
	# The one that sets something going.
	theme.set_type_variation("GoButton", "Button")
	theme.set_stylebox("normal", "GoButton", box(GO, 1, 8))
	theme.set_stylebox("hover", "GoButton", box(GO.lightened(0.15), 1, 8))
	theme.set_stylebox("pressed", "GoButton", box(GO.darkened(0.12), 1, 8))
	return theme


## `high` is the room above and below what it says.
static func _tab(color: Color, high: int) -> StyleBoxFlat:
	var made := box(color, 1, 12)
	made.corner_radius_bottom_left = 0
	made.corner_radius_bottom_right = 0
	made.corner_radius_top_left = 6
	made.corner_radius_top_right = 6
	made.content_margin_top = high
	made.content_margin_bottom = 5
	if color == PARCHMENT:
		made.border_width_bottom = 0
	return made


static func _row(color: Color) -> StyleBoxFlat:
	var made := box(color, 0, 8)
	made.set_corner_radius_all(2)
	return made


static func box(color: Color, border: int, side: int) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = color
	made.border_color = EDGE
	made.set_border_width_all(border)
	made.set_corner_radius_all(3)
	made.content_margin_left = side
	made.content_margin_right = side
	made.content_margin_top = side * 0.5
	made.content_margin_bottom = side * 0.5
	return made
