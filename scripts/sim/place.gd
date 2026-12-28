extends RefCounted
## What sort of place a map is, for map_maker.gd to make. Scenarios and random games
## will each be one of these.

## In the order they come when a map is turned a quarter at a time.
enum Coast { EAST, SOUTH, WEST, NORTH }

## What the neighbors are like: as they were at Jamestown, or as the player has chosen for a run of
## Survival. Friendly ones only fight if they are wronged. Aggressive ones want the colony gone.
enum Temper { HISTORY, FRIENDLY, AGGRESSIVE }

const B := preload("res://scripts/sim/balance.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const JamestownLand := preload("res://scripts/sim/jamestown_land.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")

const JAMESTOWN_SEED := 13  ## For its woods, hills, springs and dark earth, which are not drawn.
const NAMES := {"east": Coast.EAST, "south": Coast.SOUTH, "west": Coast.WEST, "north": Coast.NORTH}

## Where the sea is. Ships land on the first. One is a coast, two a cape or a strip
## between two seas, three a peninsula, and four an island.
var sea: Array[Coast] = [Coast.EAST]
var has_river := true  ## If there is room for one.
## What the land is made from, so that it is the same in every game, or less than 0 for new
## land each time.
var map_seed := -1
## Which way along the shore the river's mouth and the town are, for someone looking out to
## sea: 1 for the right, -1 for the left and 0 for either. Then how far off they are, and
## how far from the shore the town has to be.
var mouth_side := 0
var mouth_away := B.MOUTH_AWAY
var town_side := 0
var town_away := B.TOWN_AWAY
var town_inland := B.TOWN_INLAND
## If what lies off the shore is a river too wide to see up, and not the sea: its `water`
## name, and which way along the shore is `upstream`, as a step on the map. Then the name of
## the smaller river that runs into it.
var water := ""
var upstream := Vector2i.ZERO
var river_name := ""
var is_deep_ashore := false  ## Whether ships can lie right at the landing place.
## The shape of the land, such as jamestown_land.gd, for a place that is drawn and not made up.
var land: Script = null
var neighbors: String = Peoples.BY_A_RIVER[0]  ## Whose country it is. See peoples.gd.
## Who lives farther off, past the edge of the map, and which Expedition.Goal is to go to them.
var others: Dictionary[int, String] = {}
var fighting := false  ## Whether there is any. Only the start screen turns it on: see war.gd.
var temper := Temper.HISTORY  ## Only matters where there is fighting.
var chaplain := ""  ## His name, if it is known.
## Days that the ship which brought them lies at the landing place before it sails for
## home, or 0 if it has gone already. Newport's left Jamestown on 22 June 1607.
var ship_stays := 0
## Whether ships come when the real ones came to Jamestown, with what they brought, and the
## town burns as it did. See voyages.gd and fire.gd.
var keeps_history := false
## Percent of the usual food that ships from England bring.
var ship_food := 100
## Percent of the usual rain. See weather.gd.
var rainfall := 100
## Whether the shore is a river that the tide turns salt each summer, deadly to drink, and
## the autumn makes fresh again. See TIDAL_WATER.
var is_tidal := false
## Whether the neighbors deal as those round Jamestown did: they come first, in the first week,
## have next to nothing to sell until their harvest, give corn in the first autumn to whoever
## comes for it, and ask more of the hungry, and copper is worth less once sailors trade it.
var bargains_hard := false
const NEWPORT_SAILED := 39  ## 22 June, from 14 May.
## What the colony starts with.
var settlers := B.START_SETTLERS
var food := B.START_FOOD
var axes := B.START_AXES
var hooks := B.START_HOOKS
var muskets := B.START_MUSKETS
var copper := B.START_COPPER
var picks_work := false  ## Whether people choose their own work. Only the start screen turns it on, for Survival. See choosing.gd.
## For a run of Survival: how it differs from the usual, such as "lean" or "many", for the
## start screen to put into words. See survival().
var qualities: Array[String] = []


## A place with the sea on these sides, such as "south,west". Leaves out any word it
## doesn't know.
static func by_the_sea(words: String) -> RefCounted:
	var place := new()
	var found: Array[Coast] = []
	for word in words.split(","):
		if NAMES.has(word) and not found.has(NAMES[word]):
			found.append(NAMES[word])
	if not found.is_empty():
		place.sea = found
	return place


## A random run of Survival, the same for the same seed: the lie of the land, and more
## or less of what the colony starts with.
static func survival(seed_value: int) -> RefCounted:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	var seas: Array = [["east"], ["south"], ["west"], ["north"], ["east", "south"], ["north", "west"], ["south", "west", "north"]]
	var place := by_the_sea(",".join(seas[dice.randi_range(0, seas.size() - 1)]))
	place.map_seed = seed_value & 0x7fffffff
	place.has_river = dice.randi_range(1, 100) <= 80
	place.ship_stays = NEWPORT_SAILED  # As at Jamestown.
	if not place.has_river:
		place.qualities.append("no river")
	# Each is usual more often than not, and otherwise more or less.
	for what: String in ["settlers", "food", "tools", "copper"]:
		var roll := dice.randi_range(1, 100)
		var more := roll > 80
		if roll > 20 and not more:
			continue
		var scale := 130 if more else 70
		match what:
			"settlers":
				place.settlers = B.START_SETTLERS * (120 if more else 80) / 100
			"food":
				place.food = B.START_FOOD * scale / 100
			"tools":
				place.axes = B.START_AXES * scale / 100
				place.hooks = B.START_HOOKS * scale / 100
				place.muskets = B.START_MUSKETS * scale / 100
			"copper":
				place.copper = B.START_COPPER * scale / 100
		place.qualities.append(("more " if more else "less ") + what)
	var those := Peoples.BY_A_RIVER if place.has_river else Peoples.BY_THE_WOODS
	place.neighbors = those[dice.randi_range(0, those.size() - 1)]
	return place


## Jamestown Island and the country round it, drawn from the real shape of it. It lay on
## the north bank of the James, far up from the sea, so the river is what is the sea on
## other maps: wide, and salt from the tide. Ships could lie close in. The island was mostly
## marsh, with a creek behind it, and a neck at the western end. Some miles up the river
## was the chief town of the Paspahegh, where the Chickahominy comes in.
static func jamestown() -> RefCounted:
	var place := new()
	place.sea = [Coast.SOUTH] as Array[Coast]
	place.map_seed = JAMESTOWN_SEED
	place.water = "James"
	place.upstream = Vector2i.LEFT
	place.river_name = "Chickahominy"
	place.neighbors = Peoples.PASPAHEGH
	place.others = {Expedition.Goal.UP_RIVER: Peoples.CHICKAHOMINY}
	place.land = JamestownLand
	place.chaplain = "Robert Hunt"  ## Vicar of Reculver, in Kent, who died at Jamestown in 1608.
	place.ship_stays = NEWPORT_SAILED
	place.is_tidal = true
	place.bargains_hard = true
	place.keeps_history = true
	# Enough for two lumber camps, three fishing stages and one hunter's camp, until a ship
	# brings more, and an axe to trade. The numbers are the game's: with one stage less, some colonies starve.
	place.settlers = 104  ## With the boys. The player has Wingfield's place, and isn't one of them.
	place.axes = 11
	place.hooks = 18
	place.muskets = 4
	place.rainfall = 60  ## 1606 to 1612 was the driest seven years in 770, by the tree rings.
	place.ship_food = 50  ## The ships brought more mouths than food, and there are fish enough.
	return place
