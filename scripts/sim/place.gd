extends RefCounted
## What sort of place a map is, for map_maker.gd to make. Scenarios and random games
## will each be one of these.

## In the order they come when a map is turned a quarter at a time.
enum Coast { EAST, SOUTH, WEST, NORTH }

const B := preload("res://scripts/sim/balance.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")

const JAMESTOWN_SEED := 13  ## Land where a colony can live or die. On some it always does one.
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
var is_deep_ashore := false  ## Whether ships can lie right at the landing place.
## Whether the landing place is on what is all but an island, joined to the land by a neck
## that is under water at high tide.
var is_near_island := false
var neighbors := Peoples.PASPAHEGH  ## Whose country it is. See peoples.gd.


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


## Jamestown Island and the country round it, as near as this kind of map comes to it. It
## lay on the north bank of the James, far up from the sea, so what is the sea on other maps
## is the river here: wide, and salt from the tide. Ships could lie close in. Up the river to
## the west was the town of the Paspahegh, by the mouth of the Chickahominy. The island
## itself was mostly marsh, with a creek behind it, and a narrow neck at the western end.
static func jamestown() -> RefCounted:
	var place := new()
	place.sea = [Coast.SOUTH] as Array[Coast]
	place.map_seed = JAMESTOWN_SEED
	place.mouth_side = 1
	place.mouth_away = Vector2i(56, 62)
	place.town_side = 1
	place.town_away = Vector2i(38, 48)
	place.town_inland = 9.0
	place.is_deep_ashore = true
	place.is_near_island = true
	return place
