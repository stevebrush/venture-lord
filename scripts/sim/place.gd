extends RefCounted
## What sort of place a map is, for map_maker.gd to make. Scenarios and random games
## will each be one of these.

## In the order they come when a map is turned a quarter at a time.
enum Coast { EAST, SOUTH, WEST, NORTH }

const Peoples := preload("res://scripts/sim/peoples.gd")

const NAMES := {"east": Coast.EAST, "south": Coast.SOUTH, "west": Coast.WEST, "north": Coast.NORTH}

## Where the sea is. Ships land on the first. One is a coast, two a cape or a strip
## between two seas, three a peninsula, and four an island.
var sea: Array[Coast] = [Coast.EAST]
var has_river := true  ## If there is room for one.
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
